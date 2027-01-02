-- Pictures that a document has on the web: fetched, and kept for a while as they came. docs/web_access.md has the reasons.
--
--   remote_pictures.new(options) -> a RemotePictures
--     to, secure, tools: linux.network's. files, saving, folder: where they are kept; folder nil: nowhere. now_unix_seconds
--   RemotePictures:
--     get(address, wanted, told) -> a Running: told(bytes), or told(nil, why), later. address: http: is asked over https first
--       wanted.may(address): whether that may be asked; also asked where a redirect leads. wanted.may_keep: whether anything may be left behind of what this document has in it
-- This computer and the local network are never asked, whatever a name leads to.
local addresses = require("net.urls")
local dns = require("net.dns")
local hash = require("web.hash")
local on_disk = require("files.file_system")
local results = require("results")
local savings = require("files.save_queue")
local streams = require("net.streams")
local visiting = require("net.url_fetcher")

local M = {}

--: May = Function({ String }, { Boolean })
--: Wanted = { may = May, may_keep = Boolean }
--: is_data_type(Wanted)
--: Heard = Function({ Optional(String), Optional(String) }, {})
--: Allowed = Optional(Function({ String }, { Boolean }))
--: Options = { to = Function({ String, Number, Allowed }, { streams.Connector }), secure = Function({ String, Number, Allowed }, { Optional(streams.Connector), Optional(String) }), tools = visiting.UrlFetcherDependencies, files = on_disk.FileSystem, saving = savings.SaveQueue, folder = Optional(String), now_unix_seconds = Function({}, { Number }), log = Function({ String }, {}) }
--: is_data_type(Options)
--: RemotePictures = { get = Function({ String, Wanted, Heard }, { results.Operation }) }
-- hears: who waits for it. stop: ends the fetching once nobody does.
--: Fetching = { address = String, hears = List(Heard), stop = Function({}, {}), wanted = Wanted }

-- Bytes of one, and for how long it may be on its way (ms).
local LARGEST, LONGEST_MS = 20 * 2 ^ 20, 30000
local AT_ONCE = 6
-- After that it's asked for again, and the old one is only for when that fails (seconds).
local FRESH = 86400
-- Of all that are kept (bytes): above it the oldest go, until so much of it is left.
local MOST_KEPT, LEFT = 100 * 2 ^ 20, 0.9

function M.new(o)
	--: is(o, Options)
	--: returns(RemotePictures)
	local fetching, waiting, count = {}, {}, 0 --: is(fetching, List(Fetching)); is(waiting, List(Function({}, {})))
	local total = nil --: is(total, Optional(Number))

	local function path_of(address)
		--: is(address, String)
		--: returns(Optional(String))
		return o.folder and o.folder .. "/" .. hash.hex_from_bytes(hash.sha256(address)) or nil
	end
	local function make_room(folder)
		--: is(folder, String)
		--: returns()
		local all, sum = {}, 0 --: is(all, List({ path = String, size = Number, at = Number }))
		for _, name in ipairs(o.files.list_directory(folder) or {}) do
			local path = folder .. "/" .. name.name
			local status = o.files.status(path)
			if status and status.file_type == "file" then
				all[#all + 1], sum = { path = path, size = status.size, at = status.mtime }, sum + status.size
			end
		end
		if sum > MOST_KEPT then
			table.sort(all, function(a, b) return a.at < b.at end)
			for _, one in ipairs(all) do
				if sum <= MOST_KEPT * LEFT then break end
				o.saving.remove(one.path)
				sum = sum - one.size
			end
		end
		total = sum
	end
	local function keep(address, content)
		--: is(address, String); is(content, String)
		--: returns()
		local folder, path = o.folder, path_of(address)
		if not folder or not path then return end
		local ok, why = o.files.create_private_directories(folder)
		if not ok then return o.log("can't keep a picture from the web: " .. tostring(why)) end
		o.saving.replace(path, content, function(saved, trouble)
			if not saved then return o.log("can't keep a picture from the web: " .. tostring(trouble)) end
			total = total and total + #content
			if not total or total > MOST_KEPT then make_room(folder) end
		end)
	end

	-- One request with its redirects.
	local function ask(goal, may, told)
		--: is(goal, addresses.Url); is(may, May); is(told, Heard)
		--: returns(results.Operation)
		local no = nil --: is(no, Optional(String))
		local visitor = visiting.create_url_fetcher({ dependencies = o.tools, has_cookies = false, headers = { { "Accept", "image/avif,image/webp,image/png,image/jpeg,image/*;q=0.8" } }, get_allowed_connector = function(scheme, host, port)
			if scheme == "http" then return o.to(host, port, dns.is_public_address) end
			if scheme ~= "https" then return nil end
			local reach, why = o.secure(host, port, dns.is_public_address)
			no = why
			return reach
		end, should_follow_redirect = function(address)
			local is_fine = may(addresses.serialize_url(address))
			if not is_fine then no = "It redirects to " .. address.host .. ", which isn't allowed." end
			return is_fine
		end })
		return visitor.fetch(goal, LARGEST, function(result)
			if result.discriminator == "done" then told(result.value.content, nil) else told(nil, no or result.discriminator ~= "stopped" and result.error_message or "It was stopped.") end
		end)
	end

	local function fetch(goal, may, told)
		--: is(goal, addresses.Url); is(may, May); is(told, Heard)
		--: returns(Function({}, {}))
		local tries, at, last = {}, 0, "Loading it isn't allowed." --: is(tries, List(addresses.Url)); is(at, Number); is(last, String)
		if goal.scheme == "http" and (goal.port or 80) == 80 then
			local safe = addresses.parse_url((addresses.serialize_url(goal):gsub("^http://([^/:?#]*):?%d*", "https://%1")))
			if safe then tries[1] = safe end
		end
		tries[#tries + 1] = goal
		local is_over, running = false, nil --: is(running, Optional(results.Operation))
		local too_long = function() end --: is(too_long, Function({}, {}))
		local function finish(content, why)
			--: is(content, Optional(String)); is(why, Optional(String))
			--: returns()
			if is_over then return end
			is_over = true
			o.tools.schedule(too_long, nil)
			told(content, why)
		end
		local function next_one()
			at = at + 1
			local one = tries[at]
			if not one then return finish(nil, last) end
			if not may(addresses.serialize_url(one)) then return next_one() end
			running = ask(one, may, function(content, why)
				if is_over then return end
				if content then return finish(content, nil) end
				last = why or last
				next_one()
			end)
		end
		too_long = function()
			finish(nil, "Timed out.")
			if running then running.cancel() end
		end
		o.tools.schedule(too_long, o.tools.now_ms() + LONGEST_MS)
		next_one()
		return function()
			is_over = true
			o.tools.schedule(too_long, nil)
			if running then running.cancel() end
		end
	end

	local function drop(one)
		--: is(one, Fetching)
		--: returns(Boolean)
		for i, each in ipairs(fetching) do if each == one then return table.remove(fetching, i) ~= nil end end
		return false
	end
	local function next_waiting()
		count = count - 1
		local go = table.remove(waiting, 1)
		if go then go() end
	end
	local function start(goal, one)
		--: is(goal, addresses.Url); is(one, Fetching)
		--: returns()
		local path = path_of(one.address)
		local function go()
			if #one.hears == 0 then return end
			count = count + 1
			local stop = fetch(goal, one.wanted.may, function(content, why)
				drop(one)
				if content and one.wanted.may_keep then keep(one.address, content) end
				-- Without a network, an old one is better than none.
				if not content and path then content = o.saving.read(path) end
				for _, hear in ipairs(one.hears) do hear(content, why) end
				next_waiting()
			end)
			one.stop = function()
				stop()
				next_waiting()
			end
		end
		if count < AT_ONCE then go() else waiting[#waiting + 1] = go end
	end

	local own = { get = function(text, wanted, told)
		local goal, is_over, stop = addresses.parse_url(text), false, function() end --: is(stop, Function({}, {}))
		local function hear(content, why)
			--: is(content, Optional(String)); is(why, Optional(String))
			if not is_over then
				is_over = true
				told(content, why)
			end
		end
		--: is(hear, Heard)
		o.tools.schedule(function()
			if is_over then return end
			if not goal or goal.host == "" then return hear(nil, "It isn't a web URL.") end
			goal.fragment, goal.userinfo = nil, nil
			local address = addresses.serialize_url(goal)
			local path = path_of(address)
			local known = path and o.files.status(path)
			if path and known and o.now_unix_seconds() - known.mtime < FRESH then
				local content = o.saving.read(path)
				if content then return hear(content, nil) end
			end
			local one = nil --: is(one, Optional(Fetching))
			-- Only together with those who may load the same, as a redirect depends on that.
			for _, each in ipairs(fetching) do if each.address == address and each.wanted.may == wanted.may then one = each end end
			local mine = one or { address = address, hears = {}, stop = function() end, wanted = wanted } --: is(mine, Fetching)
			mine.hears[#mine.hears + 1] = hear
			stop = function()
				for i, other in ipairs(mine.hears) do if other == hear then
					table.remove(mine.hears, i)
					break
				end end
				if #mine.hears == 0 and drop(mine) then mine.stop() end
			end
			if one then return end
			fetching[#fetching + 1] = mine
			start(goal, mine)
		end, o.tools.now_ms())
		return { cancel = function()
			if is_over then return end
			is_over = true
			stop()
		end }
	end } --: is(own, RemotePictures)
	return own
end

return M
