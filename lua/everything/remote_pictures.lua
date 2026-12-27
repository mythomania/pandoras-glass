-- Pictures that a document has on the web: fetched, and kept for a while as they came. docs/web_access.md has the reasons.
--
--   remote_pictures.new(options) -> a RemotePictures
--     to, secure, tools: linux.network's. files, saving, folder: where they are kept; folder nil: nowhere. unix_time
--   RemotePictures:
--     get(address, wanted, told) -> a Running: told(bytes), or told(nil, why), later. address: http: is asked over https first
--       wanted.may(address): whether that may be asked; also asked where a redirect leads. wanted.may_keep: whether anything may be left behind of what this document has in it
-- This computer and the local network are never asked, whatever a name leads to.
local addresses = require("net.addresses")
local dns = require("net.dns")
local hash = require("web.hash")
local on_disk = require("files.on_disk")
local results = require("results")
local savings = require("files.saving")
local streams = require("net.streams")
local visiting = require("net.visiting")

local M = {}

--: May = Function({ String }, { Boolean })
--: Wanted = { may = May, may_keep = Boolean }
--: Heard = Function({ Optional(String), Optional(String) }, {})
--: Allowed = Optional(Function({ String }, { Boolean }))
--: Options = { to = Function({ String, Number, Allowed }, { streams.Reach }), secure = Function({ String, Number, Allowed }, { Optional(streams.Reach), Optional(String) }), tools = visiting.Tools, files = on_disk.Files, saving = savings.Saving, folder = Optional(String), unix_time = Function({}, { Number }), log = Function({ String }, {}) }
--: RemotePictures = { get = Function({ String, Wanted, Heard }, { results.Running }) }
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
	local fetching, waiting, count = {}, {}, 0 --: is(fetching, List(Fetching)); is(waiting, List(Function({}, {})))
	local total = nil --: is(total, Optional(Number))

	local function path_of(address)
		--: is(address, String)
		return o.folder and o.folder .. "/" .. hash.hex(hash.sha256(address)) or nil
	end
	--: is_function(path_of, { String }, { Optional(String) })
	local function make_room(folder)
		--: is(folder, String)
		local all, sum = {}, 0 --: is(all, List({ path = String, size = Number, at = Number }))
		for _, name in ipairs(o.files.list(folder) or {}) do
			local path = folder .. "/" .. name.name
			local status = o.files.status(path)
			if status and status.kind == "file" then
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
		local folder, path = o.folder, path_of(address)
		if not folder or not path then return end
		local ok, why = o.files.make_private(folder)
		if not ok then return o.log("can't keep a picture from the web: " .. tostring(why)) end
		o.saving.replace(path, content, function(saved, trouble)
			if not saved then return o.log("can't keep a picture from the web: " .. tostring(trouble)) end
			total = total and total + #content
			if not total or total > MOST_KEPT then make_room(folder) end
		end)
	end

	-- One request with its redirects.
	local function ask(goal, may, told)
		--: is(goal, addresses.Address); is(may, May); is(told, Heard)
		local no = nil --: is(no, Optional(String))
		local visitor = visiting({ tools = o.tools, keeps_cookies = false, headers = { { "Accept", "image/avif,image/webp,image/png,image/jpeg,image/*;q=0.8" } }, reach_of = function(scheme, host, port)
			if scheme == "http" then return o.to(host, port, dns.is_public) end
			if scheme ~= "https" then return nil end
			local reach, why = o.secure(host, port, dns.is_public)
			no = why
			return reach
		end, follows = function(address)
			local is_fine = may(addresses.write(address))
			if not is_fine then no = "It has moved to " .. address.host .. ", from which nothing may be loaded." end
			return is_fine
		end })
		return visitor.fetch(goal, LARGEST, function(result)
			if result.is == "done" then told(result.value.content, nil) else told(nil, no or result.is ~= "stopped" and result.why or "It was stopped.") end
		end)
	end
	--: is_function(ask, { addresses.Address, May, Heard }, { results.Running })

	local function fetch(goal, may, told)
		--: is(goal, addresses.Address); is(may, May); is(told, Heard)
		local tries, at, last = {}, 0, "It may not be loaded." --: is(tries, List(addresses.Address)); is(at, Number); is(last, String)
		if goal.scheme == "http" and (goal.port or 80) == 80 then
			local safe = addresses.read((addresses.write(goal):gsub("^http://([^/:?#]*):?%d*", "https://%1")))
			if safe then tries[1] = safe end
		end
		tries[#tries + 1] = goal
		local is_over, running = false, nil --: is(running, Optional(results.Running))
		local too_long = function() end --: is(too_long, Function({}, {}))
		local function finish(content, why)
			--: is(content, Optional(String)); is(why, Optional(String))
			if is_over then return end
			is_over = true
			o.tools.wake(too_long, nil)
			told(content, why)
		end
		--: is_function(finish, { Optional(String), Optional(String) }, {})
		local function next_one()
			at = at + 1
			local one = tries[at]
			if not one then return finish(nil, last) end
			if not may(addresses.write(one)) then return next_one() end
			running = ask(one, may, function(content, why)
				if is_over then return end
				if content then return finish(content, nil) end
				last = why or last
				next_one()
			end)
		end
		too_long = function()
			finish(nil, "It takes too long.")
			if running then running.stop() end
		end
		o.tools.wake(too_long, o.tools.now_ms() + LONGEST_MS)
		next_one()
		return function()
			is_over = true
			o.tools.wake(too_long, nil)
			if running then running.stop() end
		end
	end
	--: is_function(fetch, { addresses.Address, May, Heard }, { Function({}, {}) })

	local function drop(one)
		--: is(one, Fetching)
		for i, each in ipairs(fetching) do if each == one then return table.remove(fetching, i) ~= nil end end
		return false
	end
	--: is_function(drop, { Fetching }, { Boolean })
	local function next_waiting()
		count = count - 1
		local go = table.remove(waiting, 1)
		if go then go() end
	end
	local function start(goal, one)
		--: is(goal, addresses.Address); is(one, Fetching)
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
	--: is_function(start, { addresses.Address, Fetching }, {})

	local own = { get = function(text, wanted, told)
		local goal, is_over, stop = addresses.read(text), false, function() end --: is(stop, Function({}, {}))
		local function hear(content, why)
			--: is(content, Optional(String)); is(why, Optional(String))
			if not is_over then
				is_over = true
				told(content, why)
			end
		end
		--: is(hear, Heard)
		o.tools.wake(function()
			if is_over then return end
			if not goal or goal.host == "" then return hear(nil, "It isn't an address on the web.") end
			goal.fragment, goal.login = nil, nil
			local address = addresses.write(goal)
			local path = path_of(address)
			local known = path and o.files.status(path)
			if path and known and o.unix_time() - known.mtime < FRESH then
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
		return { stop = function()
			if is_over then return end
			is_over = true
			stop()
		end }
	end } --: is(own, RemotePictures)
	return own
end
--: is_function(M.new, { Options }, { RemotePictures })

return M
