-- Creates a set of functions with the times at which to call them, for implementations of WaitableEventLoop (lua/event_loop.lua). Changing
-- a time takes logarithmic time in their number; finding the earliest takes constant time.
--
--   set_time(handler, time): Sets the time of a handler, replacing an earlier one. nil removes the handler.
--   find_time(handler): Returns its time, or nil if it has none.
--   find_earliest_time(): Returns the earliest time, or nil if there are no handlers.
--   list_due_handlers(now_ms): Returns the handlers whose time has come, in no particular order. They keep their times.
return function()
	-- A binary heap: the entries at 2 * index and 2 * index + 1 are not earlier than the one at index.
	local handlers, times, indices_by_handler = {}, {}, {}
	--: is(handlers, List(Function({}, {}))); is(times, List(Number)); is(indices_by_handler, Map(Function({}, {}), Number))

	local function set_heap_entry(index, handler, time)
		--: is(index, Number); is(handler, Function({}, {})); is(time, Number)
		--: returns()
		handlers[index], times[index], indices_by_handler[handler] = handler, time, index
	end

	-- Inserts an entry, starting at a free index and moving other entries until the order of the heap holds.
	local function insert_from_index(index, handler, time)
		--: is(index, Number); is(handler, Function({}, {})); is(time, Number)
		--: returns()
		while index > 1 do
			local parent_index = math.floor(index / 2)
			local parent_handler, parent_time = handlers[parent_index], times[parent_index]
			if not parent_handler or not parent_time or parent_time <= time then break end
			set_heap_entry(index, parent_handler, parent_time)
			index = parent_index
		end
		while true do
			local child_index = 2 * index
			local child_time, second_child_time = times[child_index], times[child_index + 1]
			if child_time and second_child_time and second_child_time < child_time then child_index, child_time = child_index + 1, second_child_time end
			local child_handler = handlers[child_index]
			if not child_handler or not child_time or child_time >= time then break end
			set_heap_entry(index, child_handler, child_time)
			index = child_index
		end
		set_heap_entry(index, handler, time)
	end

	local function set_time(handler, time)
		--: is(handler, Function({}, {})); is(time, Optional(Number))
		--: returns()
		local index = indices_by_handler[handler]
		if time then return insert_from_index(index or #handlers + 1, handler, time) end
		if not index then return end
		indices_by_handler[handler] = nil
		local last_handler, last_time = table.remove(handlers), table.remove(times)
		if last_handler and last_time and last_handler ~= handler then insert_from_index(index, last_handler, last_time) end
	end

	local function find_time(handler)
		--: is(handler, Function({}, {}))
		return times[indices_by_handler[handler] or 0]
	end

	local function find_earliest_time() return times[1] end

	local function list_due_handlers(now_ms)
		--: is(now_ms, Number)
		--: returns(List(Function({}, {})))
		local due_handlers, indices_to_check = {}, { 1 }
		--: is(due_handlers, List(Function({}, {})))
		for _, index in ipairs(indices_to_check) do
			local handler, time = handlers[index], times[index]
			if handler and time and time <= now_ms then
				due_handlers[#due_handlers + 1] = handler
				indices_to_check[#indices_to_check + 1] = 2 * index
				indices_to_check[#indices_to_check + 1] = 2 * index + 1
			end
		end
		return due_handlers
	end

	return { set_time = set_time, find_time = find_time, find_earliest_time = find_earliest_time, list_due_handlers = list_due_handlers }
end
