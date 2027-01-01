-- Downloads from a made-up site (lua/pdog_tests/made_up_site.lua).
local made_up_site = require("pdog_tests.made_up_site")
local neighbors = require("pdog_tests.neighbors")
local support = ...
local eq = support.eq

-- Bytes of which no two pieces are the same.
local function made_up(count, seed)
	local parts, state = {}, seed
	for i = 1, math.ceil(count / 4) do
		state = (state * 16807) % 2147483647
		parts[i] = string.char(state % 256, math.floor(state / 256) % 256, math.floor(state / 65536) % 256, 7)
	end
	return table.concat(parts):sub(1, count)
end

local function site(world)
	local own = { files = {}, sent_from = {} }
	local serving = made_up_site(world, function(request)
		local file = own.files[request.target]
		if not file then return 404, {}, "nothing" end
		if file.is_busy then
			file.is_busy = nil
			return 503, { ["Retry-After"] = "1" }, "busy"
		end
		local first, last = (request.headers.range or ""):match("^bytes=(%d+)%-(%d*)$")
		local headers = { ETag = file.etag, ["Accept-Ranges"] = "bytes", ["Content-Disposition"] = file.disposition }
		if first and (not request.headers["if-range"] or request.headers["if-range"] == file.etag) then
			first, last = tonumber(first), math.min(tonumber(last) or math.huge, #file.content - 1)
			own.sent_from[#own.sent_from + 1] = first
			headers["Content-Range"] = ("bytes %d-%d/%d"):format(first, last, #file.content)
			if first >= #file.content then return 416, { ["Content-Range"] = "bytes */" .. #file.content }, "" end
			return 206, headers, file.content:sub(first + 1, last + 1), { per_ms = own.per_ms }
		end
		own.sent_from[#own.sent_from + 1] = 0
		local cut = file.cut_after
		file.cut_after = nil
		return 200, headers, file.content, { per_ms = own.per_ms, cut_after = cut }
	end)
	own.port = serving.port
	return own
end

local IMPLS, CHECKS = {}, {}

local function in_folder(world, folder_of)
	local own, there, kept = site(world), world.directory(), world.directory()
	local visitor = require("net.url_fetcher").create_url_fetcher({ dependencies = world.tools, headers = {}, has_cookies = false, get_allowed_connector = function(scheme, host, port) return scheme == "http" and host == "127.0.0.1" and world.to(port) or nil end })
	local function open() return world.value(function(told) return require("downloads.folder_download").open({ tools = world.tools, visitor = visitor, folder = world.folder(there.path), kept = world.folder(kept.path), piece_bytes = 100000, retry_ms = 50 }, told) end) end
	local made = { site = own, there = there, downloads = open() }
	made.start = function(name) return world.value(function(told) return made.downloads.start("http://127.0.0.1:" .. own.port .. "/" .. name, told) end) end
	-- As if the program had ended without a word: nobody hears of what the first ones still do.
	made.restart = function()
		for _, one in ipairs(world.value(made.downloads.list)) do world.value(one.pause) end
		made.downloads = open()
	end
	return made
end
function IMPLS.by_itself(world) return in_folder(world) end

local function names(own)
	local _, all = support.run(5, "find", own.there.path, "-type", "f")
	return all
end
local function follow(world, download)
	local own = { states = {} }
	own.running = download.follow({ on_started = function() end, on_interrupted = function() end, on_event = function(state) own.states[#own.states + 1], own.now = state, state end })
	return own
end
local function until_(world, own, is)
	world.run(function() return own.now and (own.now.stage == is or own.now.stage == "failed") end, function() return own.now and own.now.stage .. " " .. own.now.why .. " " .. own.now.done_bytes or "nothing heard" end)
	eq(own.now.stage, is, own.now.why)
	return own.now
end

function CHECKS.a_file_gets_there(world, own)
	local content = made_up(300001, 5)
	own.site.files["/some.bin"] = { content = content, etag = '"1"' }
	local download = own.start("some.bin")
	local heard = follow(world, download)
	local state = until_(world, heard, "complete")
	eq(state.name, "some.bin")
	eq(state.total_bytes, #content)
	eq(state.done_bytes, #content)
	eq(state.files[1].path, "some.bin")
	assert(own.there.read("some.bin") == content, "the file isn't what it was")
	heard.running.cancel()
	eq(#world.value(own.downloads.list), 1)
	-- What is complete can't be paused; it's no error.
	world.value(download.pause)
	world.value(download.remove)
	eq(#world.value(own.downloads.list), 0)
	assert(own.there.read("some.bin") == content, "the file went")
end

function CHECKS.paused_and_going_on(world, own)
	local content = made_up(3000000, 9)
	own.site.files["/large.bin"] = { content = content, etag = '"1"' }
	own.site.per_ms = 2000
	local download = own.start("large.bin")
	local heard = follow(world, download)
	world.run(function() return heard.now and heard.now.done_bytes > 300000 end, function() return heard.now and heard.now.stage .. " " .. heard.now.why .. " " .. heard.now.done_bytes .. " " .. table.concat(own.site.sent_from, ",") end)
	world.value(download.pause)
	local paused = until_(world, heard, "paused")
	assert(paused.done_bytes >= 300000 and paused.done_bytes < #content, paused.done_bytes)
	eq(world.value(download.read_state).stage, "paused")
	own.restart()
	local again = world.value(own.downloads.list)
	eq(#again, 1)
	heard.running.cancel()
	heard = follow(world, again[1])
	local after = until_(world, heard, "paused")
	assert(after.done_bytes >= 200000, "it lost what it had: " .. after.done_bytes)
	own.site.per_ms, own.site.sent_from = nil, {}
	world.value(again[1].go_on)
	until_(world, heard, "complete")
	assert(own.there.read("large.bin") == content, "the file isn't what it was")
	local furthest = 0
	for _, from in ipairs(own.site.sent_from) do
		assert(from > 0, "it began from the start")
		furthest = math.max(furthest, from)
	end
	assert(furthest > 200000, "it began from the start: " .. table.concat(own.site.sent_from, ","))
end

function CHECKS.removed_before_it_is_complete(world, own)
	own.site.files["/large.bin"] = { content = made_up(3000000, 3), etag = '"1"' }
	own.site.per_ms = 1000
	local download = own.start("large.bin")
	local heard = follow(world, download)
	world.run(function() return heard.now and heard.now.done_bytes > 100000 end)
	heard.running.cancel()
	world.value(download.remove)
	eq(#world.value(own.downloads.list), 0)
	local left = nil
	world.run(function()
		left = names(own)
		return left == ""
	end, function() return left end)
end

function CHECKS.what_goes_wrong(world, own)
	eq(world.ask(function(told) return own.downloads.start("nothing at all", told) end).discriminator, "failed")
	local content = made_up(400000, 4)
	own.site.files["/cut.bin"] = { content = content, etag = '"1"', cut_after = 150000 }
	own.site.files["/busy.bin"] = { content = "x", etag = '"1"', is_busy = true }
	until_(world, follow(world, own.start("cut.bin")), "complete")
	assert(own.there.read("cut.bin") == content, "the file isn't what it was")
	until_(world, follow(world, own.start("busy.bin")), "complete")
	local missing = own.start("missing.bin")
	local heard = follow(world, missing)
	world.run(function() return heard.now and heard.now.stage == "failed" end)
	own.site.files["/missing.bin"] = { content = "there now", etag = '"1"' }
	world.value(missing.go_on)
	world.run(function() return heard.now.stage == "complete" end)
	eq(own.there.read("missing.bin"), "there now")
	-- Nothing is written over.
	own.site.files["/missing.bin"].content = "another"
	local second = until_(world, follow(world, own.start("missing.bin")), "complete")
	eq(own.there.read("missing.bin"), "there now")
	eq(own.there.read(second.files[1].path), "another")
end

local tests = neighbors.each(support, IMPLS, CHECKS)

function tests.another_file_under_the_same_address()
	local world = neighbors.new(support)
	local own = in_folder(world)
	local new = made_up(500000, 8)
	own.site.files["/x"] = { content = made_up(500000, 7), etag = '"1"', disposition = "attachment; filename=\"../a b.txt\"" }
	own.site.per_ms = 500
	local download = own.start("x")
	local heard = follow(world, download)
	world.run(function() return heard.now and heard.now.done_bytes > 150000 end)
	world.value(download.pause)
	own.site.files["/x"].content, own.site.files["/x"].etag, own.site.per_ms = new, '"2"', nil
	world.value(download.go_on)
	local state = until_(world, heard, "complete")
	eq(state.files[1].path, "a b.txt")
	assert(own.there.read("a b.txt") == new, "it's a mix of both")
	world.close()
end

-- net.downloader: a URL that it refuses is reported like any other failure, after the call has returned, and not at all once it is canceled.
function tests.a_url_that_cannot_be_downloaded()
	local world = neighbors.new(support)
	local function refuse_connector() error("nothing may be opened for this") end
	local download = require("net.downloader").create_downloader({ dependencies = world.tools, max_content_bytes = 1000, create_tcp_connector = refuse_connector, create_tls_connector = refuse_connector })
	local messages, has_returned = {}, false
	local function note(content, error_message)
		assert(has_returned, "the callback was called before the call returned")
		assert(content == nil)
		messages[#messages + 1] = error_message
	end
	download("ftp://127.0.0.1/x", note)
	has_returned = true
	world.run(function() return #messages > 0 end)
	eq(messages[1], "only http and https URLs can be downloaded")

	local canceled_messages, is_later = {}, false
	download("ftp://127.0.0.1/x", function(_, error_message) canceled_messages[#canceled_messages + 1] = error_message end).cancel()
	world.tools.schedule(function() is_later = true end, world.tools.now_ms() + 20)
	world.run(function() return is_later end)
	eq(#canceled_messages, 0)
	world.close()
end

return tests
