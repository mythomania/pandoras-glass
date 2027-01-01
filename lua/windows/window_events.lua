-- Delivers the events of this program's windows to the handlers of these windows.
local memories = require("bind.memory")
local event_loops = require("windows.event_loop")
local win = require("c.win")

-- event_type, event_values: As described in win.h for win_next_event: one of the constants such as WIN_SIZED, and the values listed there.
-- time_ms: From an unknown start; starts again at 0 after 2^32.
--: NativeWindowEvent = { event_type = Number, time_ms = Number, is_shift_pressed = Boolean, is_ctrl_pressed = Boolean, is_alt_pressed = Boolean, is_super_pressed = Boolean, event_values = List(Number), text = String }
--: NativeWindowEventHandler = Function({ NativeWindowEvent }, {})
-- window_number: As returned by win_window_number, or 0 for the events that belong to no window.
-- set_event_handler(window_number, handler): Replaces the previous handler of the window.
--: WindowEventDispatcher = { set_event_handler = Function({ Number, NativeWindowEventHandler }, {}), remove_event_handler = Function({ Number }, {}) }

-- log(error_message): Called when a handler raises an error. Later events still reach it.
return function(c, memory, event_loop, log)
	--: is(c, win.Library)
	--: is(memory, memories.Memory)
	--: is(event_loop, event_loops.WindowsEventLoop)
	--: is(log, Function({ String }, {}))
	--: returns(WindowEventDispatcher)
	local event_handlers, is_watching = {}, false
	--: is(event_handlers, Map(Number, NativeWindowEventHandler))
	local event_buffer, text_buffer = memory.Doubles(c.WIN_EVENT), memory.Bytes(4096)

	-- Returns the event and its window number, or nil if there is none.
	local function read_next_event()
		--: returns(Optional(NativeWindowEvent), Number)
		local text_length = c.win_next_event(event_buffer, text_buffer) - 1
		if text_length > text_buffer:size() then
			text_buffer = memory.Bytes(text_length)
			text_length = c.win_next_event(event_buffer, text_buffer) - 1
		end
		if text_length < 0 then return nil, 0 end
		local modifier_bits, event_values = event_buffer:get(3), {}
		for index = 4, c.WIN_EVENT - 1 do event_values[#event_values + 1] = event_buffer:get(index) end
		local event = { event_type = event_buffer:get(0), time_ms = event_buffer:get(2), is_shift_pressed = modifier_bits % 2 >= 1, is_ctrl_pressed = modifier_bits % 4 >= 2, is_alt_pressed = modifier_bits % 8 >= 4, is_super_pressed = modifier_bits >= 8, event_values = event_values,
			text = text_buffer:text(0, text_length) }
		--: is(event, NativeWindowEvent)
		return event, event_buffer:get(1)
	end

	local function dispatch_events()
		while true do
			local event, window_number = read_next_event()
			if not event then return end
			local event_handler = event_handlers[window_number]
			-- An error in the handler of one window must not stop the input of the others.
			if event_handler then
				local has_succeeded, error_message = pcall(function()
					event_handler(event)
				end)
				if not has_succeeded then log(error_message) end
			end
		end
	end

	return { set_event_handler = function(window_number, handler)
		event_handlers[window_number] = handler
		if not is_watching then
			is_watching = true
			event_loop.watch(function() return c.win_has_event() ~= 0 end, dispatch_events)
		end
	end, remove_event_handler = function(window_number) event_handlers[window_number] = nil end }
end
