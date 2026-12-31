-- What the computer says by itself: what is followed, how far something is, and that a late answer is there. The other side is web.event_stream, which has the messages.
-- The WebSocket is only open while somebody listens. If it breaks, it's opened again, and everything followed from then on may have missed something.
--
--   told.new(browser) -> a Told
--     told.follow(at, name, hear) -> a Running: as the Side of web.codec has it
--     told.wait_for(call, progress, signal, ready): ready(), once it's worth asking for the call again, or the signal, if there is one, is aborted
local browsers = require("web.browser")
local carried = require("web.codec")
local json = require("web.json")
local results = require("results")

local M = {}

--: local Json = json.Json
--: local Progress = results.Progress
--: local Hear = Function({ carried.DecodedSubscriptionEvent }, {})
--: Followed = { id = Number, at = String, name = String, hear = Hear, has_started = Boolean, is_interrupted = Boolean }
--: Waiting = { ready = Function({}, {}), progress = Function({ Progress }, {}) }
--: Told = { follow = Function({ String, String, Hear }, { results.Operation }), wait_for = Function({ String, Function({ Progress }, {}), Optional(browsers.AbortSignal), Function({}, {}) }, {}) }

local NO_CONNECTION, NOT_CONNECTED = "The computer can't be reached.", "This device is no longer connected. Open a new link from the computer."
-- The computer says something at least every 25 s. Without anybody who listens, it's closed after a while.
local SILENT_MS, UNUSED_MS = 60000, 10000
local SOONEST_MS, LATEST_MS = 1000, 30000
-- Of web.event_stream: the closing code for a device that isn't let in; and that of the standard for an open socket.
local NOT_LET_IN, OPEN = 4001, 1
local UNITS = { bytes = "bytes", files = "files", pages = "pages", versions = "versions", pictures = "pictures", rows = "rows", seconds = "seconds" } --: is(UNITS, Map(String, OneOf("bytes", "files", "pages", "versions", "pictures", "rows", "seconds")))

function M.new(browser)
	--: is(browser, browsers.Window)
	--: returns(Told)
	local document, performance = browser.document, browser.performance
	local followed, waiting = {}, {} --: is(followed, Map(Number, Followed)); is(waiting, Map(String, List(Waiting)))
	local socket = nil --: is(socket, Optional(browsers.WebSocket))
	local last_id, wait_ms, broken_since = 0, SOONEST_MS, nil --: is(broken_since, Optional(Number))
	local silent, unused, again = nil, nil, nil --: is(silent, Optional(browsers.Timer)); is(unused, Optional(browsers.Timer)); is(again, Optional(browsers.Timer))
	local open = function() end --: is(open, Function({}, {}))

	local function is_needed() return next(followed) ~= nil or next(waiting) ~= nil end
	local function say(fields)
		--: is(fields, Map(String, Json))
		--: returns()
		local own = socket
		if own and own.readyState == OPEN then own.send(json.serialize({ discriminator = "object", fields = fields })) end
	end
	local function say_follow(one)
		--: is(one, Followed)
		--: returns()
		say({ discriminator = "follow", id = one.id, at = one.at, name = one.name })
	end
	-- As they are now, since hearing of it can change them.
	local function all_followed()
		local all = {} --: is(all, List(Followed))
		for _, one in pairs(followed) do all[#all + 1] = one end
		return all
	end
	local function waiting_for(call)
		--: is(call, String)
		--: returns(List(Waiting))
		local all = {} --: is(all, List(Waiting))
		for i, one in ipairs(waiting[call] or {}) do all[i] = one end
		return all
	end
	-- Whoever waits looks for itself.
	local function ready_all()
		local calls = {} --: is(calls, List(String))
		for call in pairs(waiting) do calls[#calls + 1] = call end
		for _, call in ipairs(calls) do for _, one in ipairs(waiting_for(call)) do one.ready() end end
	end
	local function interrupt(one, why)
		--: is(one, Followed); is(why, String)
		--: returns()
		one.is_interrupted = true
		one.hear({ discriminator = "interrupted", error_message = why })
	end

	local function deal(data)
		--: is(data, String)
		--: returns()
		local said = json.parse(data)
		if type(said) ~= "table" or said.discriminator ~= "object" then return end
		local f = said.fields
		local is, call, id, why, value = f.discriminator, f.call, f.id, f.why, f.value
		if is == "here" then return say({ discriminator = "here" }) end
		if type(call) == "string" then
			local count, total, unit = f.done, f.total, f.unit
			if is == "ready" then
				for _, one in ipairs(waiting_for(call)) do one.ready() end
			elseif is == "progress" and type(count) == "number" and type(unit) == "string" then
				local known = UNITS[unit]
				if not known then return end
				for _, one in ipairs(waiting_for(call)) do one.progress({ completed_count = count, total_count = type(total) == "number" and total or nil, unit = known }) end
			end
			return
		end
		local one = type(id) == "number" and followed[id] or nil
		if not one then return end
		if is == "started" then
			-- What was said while nobody was connected, the computer doesn't know of.
			local can_have_missed_events = one.has_started or f.can_have_missed_events == true
			one.has_started, one.is_interrupted = true, false
			one.hear({ discriminator = "started", can_have_missed_events = can_have_missed_events })
		elseif is == "heard" and value ~= nil then one.hear({ discriminator = "heard", value = value })
		elseif is == "interrupted" and type(why) == "string" then interrupt(one, why) end
	end

	local function broke(why)
		--: is(why, String)
		--: returns()
		browser.clearTimeout(silent)
		socket = nil
		local since = broken_since or performance.now()
		broken_since = since
		for _, one in ipairs(all_followed()) do if not one.is_interrupted then interrupt(one, why) end end
		if performance.now() - since > SILENT_MS then ready_all() end
		if not is_needed() then return end
		-- Not all devices at the same time.
		local random = browser.Uint8Array.new(browser.ArrayBuffer.new(1))
		browser.crypto.getRandomValues(random)
		again = browser.setTimeout(function() open() end, wait_ms * (0.5 + (random.at(0) or 0) / 510))
		wait_ms = math.min(2 * wait_ms, LATEST_MS)
	end

	open = function()
		browser.clearTimeout(again)
		if socket or not is_needed() then return end
		local location = browser.location
		local own = browser.WebSocket.new((location.protocol == "https:" and "wss://" or "ws://") .. location.host .. (location.pathname:match("^(.*/)") or "/") .. "told")
		socket = own
		local function listen()
			browser.clearTimeout(silent)
			silent = browser.setTimeout(function()
				own.close()
				if socket == own then broke(NO_CONNECTION) end
			end, SILENT_MS)
		end
		listen()
		own.listen.open(function()
			if socket ~= own then return own.close() end
			wait_ms, broken_since = SOONEST_MS, nil
			for _, one in pairs(followed) do say_follow(one) end
			for call in pairs(waiting) do say({ discriminator = "wait", call = call }) end
		end)
		own.listen.message(function(e)
			if socket ~= own then return end
			listen()
			deal(e.data)
		end)
		own.listen.close(function(e) if socket == own then broke(e.code == NOT_LET_IN and NOT_CONNECTED or NO_CONNECTION) end end)
	end

	local function look()
		browser.clearTimeout(unused)
		if is_needed() then return open() end
		unused = browser.setTimeout(function()
			local own = socket
			socket = nil
			browser.clearTimeout(silent)
			if own then own.close() end
		end, UNUSED_MS)
	end
	-- Without waiting for the next time, if it's broken.
	local function hurry()
		if document.visibilityState ~= "visible" or socket then return end
		wait_ms = SOONEST_MS
		open()
	end
	browser.listen.online(hurry)
	document.listen.visibilitychange(hurry)

	return { follow = function(at, name, hear)
		last_id = last_id + 1
		local one = { id = last_id, at = at, name = name, hear = hear, has_started = false, is_interrupted = false } --: is(one, Followed)
		followed[one.id] = one
		say_follow(one)
		look()
		return { cancel = function()
			if not followed[one.id] then return end
			followed[one.id] = nil
			say({ discriminator = "leave", id = one.id })
			look()
		end, subscribe_to_progress = nil }
	end, wait_for = function(call, progress, signal, ready)
		local all, is_over = waiting[call], false
		local own = { ready = function() end, progress = progress } --: is(own, Waiting)
		own.ready = function()
			if is_over then return end
			is_over = true
			local others = {} --: is(others, List(Waiting))
			for _, one in ipairs(waiting[call] or {}) do if one ~= own then others[#others + 1] = one end end
			waiting[call] = #others > 0 and others or nil
			look()
			ready()
		end
		if not all then say({ discriminator = "wait", call = call }) end
		local now = all or {}
		now[#now + 1] = own
		waiting[call] = now
		if signal then signal.listen.abort(own.ready, { once = true }) end
		look()
	end }
end

return M
