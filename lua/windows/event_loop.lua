-- The event loop on Windows: lua/event_loop.lua's WaitableEventLoop, and event sources that are polled whenever something has happened.
local win = require("c.win")

--: EventSource = { is_ready = Function({}, { Boolean }), handler = Function({}, {}) }
-- watch(is_ready, handler): Calls handler() whenever is_ready() returns true after something has happened. Returns a function that removes
--   the event source. Only what data/c/win/source reports ends the waiting, so nothing else may make a source ready.
--: WindowsEventLoop = { watch = Function({ Function({}, { Boolean }), Function({}, {}) }, { Function({}, {}) }), schedule = Function({ Function({}, {}), Optional(Number) }, {}), wait = Function({ Number }, { Boolean }) }

-- log(error_message): Called when a handler raises an error. An event source whose handler fails is removed.
return function(c, log)
	--: is(c, win.Library)
	--: is(log, Function({ String }, {}))
	--: returns(WindowsEventLoop)
	local event_sources, scheduled_times, last_source_id, is_in_handler = {}, {}, 0, false
	--: is(event_sources, Map(Number, EventSource)); is(scheduled_times, Map(Function({}, {}), Number))

	local function watch(is_ready, handler)
		--: is(is_ready, Function({}, { Boolean })); is(handler, Function({}, {}))
		--: returns(Function({}, {}))
		last_source_id = last_source_id + 1
		local source_id = last_source_id
		event_sources[source_id] = { is_ready = is_ready, handler = handler }
		return function() event_sources[source_id] = nil end
	end
	local function schedule(handler, time_ms)
		--: is(handler, Function({}, {})); is(time_ms, Optional(Number))
		--: returns()
		scheduled_times[handler] = time_ms
	end

	-- Returns the error message if the handler fails, otherwise nil.
	local function call_handler(handler)
		--: is(handler, Function({}, {}))
		--: returns(Optional(LuaErrorMessage))
		is_in_handler = true
		local has_succeeded, error_message = pcall(function()
			handler()
		end)
		is_in_handler = false
		return not has_succeeded and (error_message or "a handler failed") or nil
	end

	local function wait(timeout_ms)
		--: is(timeout_ms, Number)
		--: returns(Boolean)
		if is_in_handler then error("a handler can't wait: what it would wait for runs after it") end
		local now_ms = c.win_now_ms()
		for _, time_ms in pairs(scheduled_times) do
			local remaining_ms = math.max(0, math.ceil(time_ms - now_ms))
			timeout_ms = timeout_ms < 0 and remaining_ms or math.min(timeout_ms, remaining_ms)
		end
		local source_ids = {}
		--: is(source_ids, List(Number))
		for source_id, event_source in pairs(event_sources) do
			source_ids[#source_ids + 1] = source_id
			-- A source that still has unread data is ready although nothing new happens.
			if event_source.is_ready() then timeout_ms = 0 end
		end
		local event_count, error_code = c.win_wait(timeout_ms)
		if not event_count then error("cannot wait: error " .. (error_code or 0) .. " of Windows", 0) end
		local has_called_handler = false
		for _, source_id in ipairs(source_ids) do
			local event_source = event_sources[source_id]
			if event_source and event_source.is_ready() then
				has_called_handler = true
				local error_message = call_handler(event_source.handler)
				if error_message then
					event_sources[source_id] = nil
					log(error_message)
				end
			end
		end
		local due_handlers = {}
		--: is(due_handlers, List(Function({}, {})))
		now_ms = c.win_now_ms()
		for handler, time_ms in pairs(scheduled_times) do
			if time_ms <= now_ms then due_handlers[#due_handlers + 1] = handler end
		end
		for _, handler in ipairs(due_handlers) do
			-- An earlier handler may have removed it.
			if scheduled_times[handler] then
				scheduled_times[handler] = nil
				has_called_handler = true
				local error_message = call_handler(handler)
				if error_message then log(error_message) end
			end
		end
		return has_called_handler
	end
	local event_loop = { watch = watch, schedule = schedule, wait = wait } --: is(event_loop, WindowsEventLoop)
	return event_loop
end
