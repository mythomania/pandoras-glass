-- event_loop.lua's Waiting on Windows, and what is asked whether it's ready each time something happened.
--
--   turns(c, log) -> { watch, wake, wait }; log(message) hears of a handler that failed, which is then no longer called
--   watch(is_ready, handler) -> stop. handler() runs whenever is_ready() after something happened. What makes it ready has to be something of data/c/win/source, as only that ends the waiting
local win = require("c.win")

--: Watched = { is_ready = Function({}, { Boolean }), handler = Function({}, {}) }
--: M = { watch = Function({ Function({}, { Boolean }), Function({}, {}) }, { Function({}, {}) }), wake = Function({ Function({}, {}), Optional(Number) }, {}), wait = Function({ Number }, { Boolean }) }

return function(c, log)
	--: is(c, win.Library)
	--: is(log, Function({ String }, {}))
	local watched, wakes, last, in_handler = {}, {}, 0, false
	--: is(watched, Map(Number, Watched)); is(wakes, Map(Function({}, {}), Number))

	local function watch(is_ready, handler)
		--: is(is_ready, Function({}, { Boolean })); is(handler, Function({}, {}))
		--: returns(Function({}, {}))
		last = last + 1
		local own = last
		watched[own] = { is_ready = is_ready, handler = handler }
		return function() watched[own] = nil end
	end
	local function wake(handler, time)
		--: is(handler, Function({}, {})); is(time, Optional(Number))
		--: returns()
		wakes[handler] = time
	end

	-- Returns what went wrong, or nil.
	local function serve(handler)
		--: is(handler, Function({}, {}))
		--: returns(Optional(LuaErrorMessage))
		in_handler = true
		local ok, err = pcall(function()
			handler()
		end)
		in_handler = false
		return not ok and (err or "a handler failed") or nil
	end

	local function wait(timeout_ms)
		--: is(timeout_ms, Number)
		--: returns(Boolean)
		if in_handler then error("a handler can't wait: what it would wait for runs after it") end
		local now = c.win_now_ms()
		for _, time in pairs(wakes) do
			local left = math.max(0, math.ceil(time - now))
			timeout_ms = timeout_ms < 0 and left or math.min(timeout_ms, left)
		end
		local list = {}
		--: is(list, List(Number))
		for key, one in pairs(watched) do
			list[#list + 1] = key
			-- One that didn't take all it could says so without anything new.
			if one.is_ready() then timeout_ms = 0 end
		end
		local happened, code = c.win_wait(timeout_ms)
		if not happened then error("cannot wait: error " .. (code or 0) .. " of Windows", 0) end
		local served = false
		for _, key in ipairs(list) do
			local one = watched[key]
			if one and one.is_ready() then
				served = true
				local err = serve(one.handler)
				if err then
					watched[key] = nil
					log(err)
				end
			end
		end
		local due = {}
		--: is(due, List(Function({}, {})))
		now = c.win_now_ms()
		for handler, time in pairs(wakes) do
			if time <= now then due[#due + 1] = handler end
		end
		for _, handler in ipairs(due) do
			-- One before it may have stopped it.
			if wakes[handler] then
				wakes[handler] = nil
				served = true
				local err = serve(handler)
				if err then log(err) end
			end
		end
		return served
	end
	local own = { watch = watch, wake = wake, wait = wait } --: is(own, M)
	return own
end
