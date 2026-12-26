-- Downloads: the same tests for this program's own, for aria2 and for Transmission, from a made-up site (tests/made_up_site.lua). The torrents have that as their
-- source, too (BEP 19), so no tracker and nobody else takes part.
local hash = require("web.hash")
local made_up_site = require("made_up_site")
local neighbors = require("neighbors")
local support = ...
local eq = support.eq

local PIECE = 16384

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

local function bencode(value)
	if type(value) == "number" then return ("i%de"):format(value) end
	if type(value) == "string" then return #value .. ":" .. value end
	local keys, parts = {}, {}
	for key in pairs(value) do keys[#keys + 1] = key end
	table.sort(keys)
	for i, key in ipairs(keys) do parts[i] = bencode(key) .. bencode(value[key]) end
	return "d" .. table.concat(parts) .. "e"
end
local function torrent(own, name)
	local content, sums = own.files["/" .. name].content, {}
	for at = 1, #content, PIECE do sums[#sums + 1] = hash.sha1(content:sub(at, at + PIECE - 1)) end
	return bencode({ info = { name = name, length = #content, ["piece length"] = PIECE, pieces = table.concat(sums) }, ["url-list"] = "http://127.0.0.1:" .. own.port .. "/" .. name })
end

local IMPLS, CHECKS = {}, {}

local function in_folder(world, folder_of)
	local own, there, kept = site(world), world.directory(), world.directory()
	local visitor = require("net.visiting")({ tools = world.tools, headers = {}, keeps_cookies = false, reach_of = function(scheme, host, port) return scheme == "http" and host == "127.0.0.1" and world.to(port) or nil end })
	local function open() return world.value(function(told) return require("downloads.in_folder").open({ tools = world.tools, visitor = visitor, folder = world.folder(there.path), kept = world.folder(kept.path), piece_bytes = 100000, retry_ms = 50 }, told) end) end
	local made = { site = own, there = there, downloads = open(), is_own = true, makes_files = true }
	made.start = function(name) return world.value(function(told) return made.downloads.start("http://127.0.0.1:" .. own.port .. "/" .. name, told) end) end
	-- As if the program had ended without a word: nobody hears of what the first ones still do.
	made.restart = function()
		for _, one in ipairs(world.value(made.downloads.list)) do world.value(one.pause) end
		made.downloads = open()
	end
	return made
end
function IMPLS.by_itself(world) return in_folder(world) end

local function aria2(world, is_torrent)
	local own, there, home, port = site(world), world.directory(), world.directory(), world.port()
	home.write("session", "")
	local server = world.serve(world.need("aria2c", "ARIA2"), { "--enable-rpc", "--rpc-listen-port=" .. port, "--rpc-secret=made up", "--no-conf", "--dir=" .. there.path, "--save-session=" .. home.path .. "/session", "--input-file=" .. home.path .. "/session",
		"--enable-dht=false", "--enable-dht6=false", "--bt-enable-lpd=false", "--enable-peer-exchange=false", "--interface=127.0.0.1", "--listen-port=" .. world.port(), "--file-allocation=none", "--retry-wait=1", "--max-tries=5", "--auto-save-interval=1",
		"--rpc-save-upload-metadata=true", "--seed-time=0", "--split=1" }, {}, port)
	local ask = require("net.json_rpc")({ tools = world.tools, reach = world.to(port), path = "/jsonrpc", headers = {} })
	local made = { site = own, there = there, makes_files = not is_torrent, limits = true, forgets = true, slowly = is_torrent and 100 }
	made.downloads = require("downloads.aria2")({ tools = world.tools, ask = ask, secret = "made up", folder = world.folder(there.path), directory = there.path, poll_ms = 50 })
	made.start = function(name)
		if is_torrent then return world.value(function(told) return made.downloads.start_torrent(torrent(own, name), told) end) end
		return world.value(function(told) return made.downloads.start("http://127.0.0.1:" .. own.port .. "/" .. name, told) end)
	end
	made.restart = function()
		server.stop()
		server.start()
	end
	return made
end
function IMPLS.by_aria2(world) return aria2(world, false) end
function IMPLS.of_torrents_by_aria2(world) return aria2(world, true) end

-- It counts what it gets from such a source only once each megabyte is whole.
function IMPLS.of_torrents_by_transmission(world)
	local own, there, home, port = site(world), world.directory(), world.directory(), world.port()
	local server = world.serve(world.need("transmission-daemon", "TRANSMISSION"), { "--foreground", "--config-dir", home.path, "--port", tostring(port), "--rpc-bind-address", "127.0.0.1", "--download-dir", there.path, "--no-portmap", "--no-dht", "--no-lpd", "--no-utp",
		"--bind-address-ipv4", "127.0.0.1", "--peerport", tostring(world.port()) }, { "HOME=" .. home.path }, port)
	local ask = require("net.json_rpc")({ tools = world.tools, reach = world.to(port), path = "/transmission/rpc", headers = {}, token_header = "X-Transmission-Session-Id" })
	local made = { site = own, there = there, limits = true, slowly = 1000, large = 12000000 }
	made.downloads = require("downloads.transmission")({ tools = world.tools, ask = ask, directory = there.path, poll_ms = 50 })
	made.start = function(name) return world.value(function(told) return made.downloads.start_torrent(torrent(own, name), told) end) end
	made.restart = function()
		server.stop()
		server.start()
	end
	return made
end

local function names(own)
	local _, all = support.run(5, "find", own.there.path, "-type", "f")
	return all
end
local function follow(world, download)
	local own = { states = {} }
	own.running = download.follow({ started = function() end, interrupted = function() end, heard = function(state) own.states[#own.states + 1], own.now = state, state end })
	return own
end
local function until_(world, own, is)
	world.run(function() return own.now and (own.now.is == is or own.now.is == "failed") end, function() return own.now and own.now.is .. " " .. own.now.why .. " " .. own.now.done_bytes or "nothing heard" end)
	eq(own.now.is, is, own.now.why)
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
	heard.running.stop()
	eq(#world.value(own.downloads.list), 1)
	-- What is complete can't be paused; it's no error.
	world.value(download.pause)
	world.value(download.remove)
	eq(#world.value(own.downloads.list), 0)
	assert(own.there.read("some.bin") == content, "the file went")
end

function CHECKS.paused_and_going_on(world, own)
	local content = made_up(own.large or 3000000, 9)
	own.site.files["/large.bin"] = { content = content, etag = '"1"' }
	own.site.per_ms = own.slowly or 2000
	local download = own.start("large.bin")
	local heard = follow(world, download)
	world.run(function() return heard.now and heard.now.done_bytes > 300000 end, function() return heard.now and heard.now.is .. " " .. heard.now.why .. " " .. heard.now.done_bytes .. " " .. table.concat(own.site.sent_from, ",") end)
	world.value(download.pause)
	local paused = until_(world, heard, "paused")
	assert(paused.done_bytes >= 300000 and paused.done_bytes < #content, paused.done_bytes)
	eq(world.value(download.read_state).is, "paused")
	own.restart()
	-- Transmission answers before it has read its torrents.
	local again, last = {}, world.tools.now_ms() + 5000
	repeat again = world.value(own.downloads.list) until #again > 0 or own.is_own or world.tools.now_ms() > last
	eq(#again, 1)
	heard.running.stop()
	heard = follow(world, again[1])
	local after = until_(world, heard, "paused")
	assert(own.forgets or after.done_bytes >= 200000, "it lost what it had: " .. after.done_bytes)
	own.site.per_ms, own.site.sent_from = nil, {}
	world.value(again[1].go_on)
	until_(world, heard, "complete")
	assert(own.there.read("large.bin") == content, "the file isn't what it was")
	-- aria2 asks from the start at first, and ends that once it knows where to go on.
	local furthest = 0
	for _, from in ipairs(own.site.sent_from) do
		assert(from > 0 or not own.is_own, "it began from the start")
		furthest = math.max(furthest, from)
	end
	assert(furthest > 200000, "it began from the start: " .. table.concat(own.site.sent_from, ","))
end

function CHECKS.removed_before_it_is_complete(world, own)
	own.site.files["/large.bin"] = { content = made_up(own.large or 3000000, 3), etag = '"1"' }
	own.site.per_ms = own.slowly or 1000
	local download = own.start("large.bin")
	local heard = follow(world, download)
	world.run(function() return heard.now and heard.now.done_bytes > 100000 end)
	heard.running.stop()
	world.value(download.remove)
	eq(#world.value(own.downloads.list), 0)
	local left = nil
	world.run(function()
		left = names(own)
		return left == ""
	end, function() return left end)
end

function CHECKS.what_goes_wrong(world, own)
	eq(world.ask(function(told) return own.downloads.start(own.makes_files and "nothing at all" or "magnet:nothing", told) end).is, "failed")
	if not own.makes_files then return end
	local content = made_up(400000, 4)
	own.site.files["/cut.bin"] = { content = content, etag = '"1"', cut_after = 150000 }
	own.site.files["/busy.bin"] = { content = "x", etag = '"1"', is_busy = true }
	until_(world, follow(world, own.start("cut.bin")), "complete")
	assert(own.there.read("cut.bin") == content, "the file isn't what it was")
	until_(world, follow(world, own.start("busy.bin")), "complete")
	local missing = own.start("missing.bin")
	local heard = follow(world, missing)
	world.run(function() return heard.now and heard.now.is == "failed" end)
	own.site.files["/missing.bin"] = { content = "there now", etag = '"1"' }
	world.value(missing.go_on)
	world.run(function() return heard.now.is == "complete" end)
	eq(own.there.read("missing.bin"), "there now")
	-- Nothing is written over.
	own.site.files["/missing.bin"].content = "another"
	local second = until_(world, follow(world, own.start("missing.bin")), "complete")
	eq(own.there.read("missing.bin"), "there now")
	eq(own.there.read(second.files[1].path), "another")
end

function CHECKS.not_too_fast(world, own)
	local limit = own.downloads.limit_speed
	eq(limit ~= nil, own.limits == true)
	if limit then
		eq(world.ask(function(told) return limit(200000, told) end).is, "done")
		eq(world.ask(function(told) return limit(nil, told) end).is, "done")
	end
end

neighbors.add_watched(IMPLS, "by_itself", require("downloads.download_watched").Downloads, "downloads")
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

return tests
