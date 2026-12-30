-- Functions and the times at which they are to be called, for what implements event_loop.lua's Waiting. What it costs to change
-- one or to find the first grows with the logarithm of their number.
--
--   wakes() -> { set, time_of, first, due }
--   set(handler, time): handler has this time, instead of the one before; nil: it has none
--   time_of(handler) -> its time, or nil
--   first() -> the earliest time, or nil if there is none
--   due(now) -> those whose time is now or earlier, in no order. They keep their times
return function()
	-- A binary heap: neither `2 * at` nor `2 * at + 1` has an earlier time than `at`.
	local handlers, times, places = {}, {}, {}
	--: is(handlers, List(Function({}, {}))); is(times, List(Number)); is(places, Map(Function({}, {}), Number))

	local function put(at, handler, time)
		--: is(at, Number); is(handler, Function({}, {})); is(time, Number)
		--: returns()
		handlers[at], times[at], places[handler] = handler, time, at
	end

	-- at: a free place, from which others move until it's where it belongs.
	local function settle(at, handler, time)
		--: is(at, Number); is(handler, Function({}, {})); is(time, Number)
		--: returns()
		while at > 1 do
			local above = math.floor(at / 2)
			local other, its_time = handlers[above], times[above]
			if not other or not its_time or its_time <= time then break end
			put(at, other, its_time)
			at = above
		end
		while true do
			local below = 2 * at
			local its_time, second = times[below], times[below + 1]
			if its_time and second and second < its_time then below, its_time = below + 1, second end
			local other = handlers[below]
			if not other or not its_time or its_time >= time then break end
			put(at, other, its_time)
			at = below
		end
		put(at, handler, time)
	end

	local function set(handler, time)
		--: is(handler, Function({}, {})); is(time, Optional(Number))
		--: returns()
		local at = places[handler]
		if time then return settle(at or #handlers + 1, handler, time) end
		if not at then return end
		places[handler] = nil
		local last, its_time = table.remove(handlers), table.remove(times)
		if last and its_time and last ~= handler then settle(at, last, its_time) end
	end

	local function time_of(handler)
		--: is(handler, Function({}, {}))
		return times[places[handler] or 0]
	end

	local function first() return times[1] end

	local function due(now)
		--: is(now, Number)
		--: returns(List(Function({}, {})))
		local list, looked_at = {}, { 1 }
		--: is(list, List(Function({}, {})))
		for _, at in ipairs(looked_at) do
			local handler, time = handlers[at], times[at]
			if handler and time and time <= now then
				list[#list + 1] = handler
				looked_at[#looked_at + 1] = 2 * at
				looked_at[#looked_at + 1] = 2 * at + 1
			end
		end
		return list
	end

	return { set = set, time_of = time_of, first = first, due = due }
end
