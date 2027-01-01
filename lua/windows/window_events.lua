-- What happens to the windows of this program, told to whom it concerns, and the screens they are on.
--
--   desk(c, memory, turns, log) -> desk
--   desk.own(number, heard): heard gets what has that number from now on, by win_window_number; 0: what concerns no window alone. nil: nobody does
--   desk.screens() -> list of Screens, the first one of Windows first
--   desk.screen_at(x, y) -> the one that this is on, or the closest
local memories = require("bind.memory")
local popups = require("window.popup")
local event_loops = require("windows.event_loop")
local buffer_strings = require("windows.buffer_strings")
local win = require("c.win")

--: local Rect = popups.DeviceRect
-- kind and numbers: as win.h has them for win_next_event; shift and so on: what was held then
--: NativeWindowEvent = { event_type = Number, time_ms = Number, is_shift_pressed = Boolean, is_ctrl_pressed = Boolean, is_alt_pressed = Boolean, is_super_pressed = Boolean, event_values = List(Number), text = String }
--: NativeWindowEventHandler = Function({ NativeWindowEvent }, {})
-- about: which monitor it is; "": nobody knows. free: without what bars keep for themselves
--: Monitor = { name = String, monitor_description = String, bounds = Rect, work_area = Rect, scale = Number }
--: MonitorList = { set_event_handler = Function({ Number, Optional(NativeWindowEventHandler) }, {}), list_monitors = Function({}, { List(Monitor) }), find_nearest_monitor = Function({ Number, Number }, { Optional(Monitor) }) }

return function(c, memory, event_loop, log)
	--: is(c, win.Library)
	--: is(memory, memories.Memory)
	--: is(event_loop, event_loops.WindowsEventLoop)
	--: is(log, Function({ String }, {}))
	local read_text = buffer_strings(c, memory).read_text
	local event_handlers, is_watching = {}, false
	--: is(event_handlers, Map(Number, NativeWindowEventHandler))
	local event_buffer, text_buffer = memory.Doubles(c.WIN_EVENT), memory.Bytes(4096)

	local function next_event()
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
			local event, window_number = next_event()
			if not event then return end
			local event_handler = event_handlers[window_number]
			-- What fails for one window mustn't take the input of all.
			if event_handler then
				local has_succeeded, error_message = pcall(function()
					event_handler(event)
				end)
				if not has_succeeded then log(error_message) end
			end
		end
	end

	local function list_monitors()
		--: returns(List(Monitor))
		local monitors, monitor_info, monitor_index = {}, memory.Doubles(c.WIN_SCREEN), 0
		--: is(monitors, List(Monitor))
		while true do
			local name_and_description = read_text(function(name_buffer)
				local length = c.win_screen(monitor_index, monitor_info, name_buffer)
				return length > 0 and length or nil, nil
			end)
			if not name_and_description then return monitors end
			local name, monitor_description = name_and_description:match("^([^\n]*)\n?(.*)$")
			local function read_rect(offset)
				--: is(offset, Number)
				--: returns(Rect)
				return { x = monitor_info:get(offset), y = monitor_info:get(offset + 1), width = monitor_info:get(offset + 2), height = monitor_info:get(offset + 3) }
			end
			local monitor = { name = name or name_and_description, monitor_description = monitor_description or "", bounds = read_rect(0), work_area = read_rect(4), scale = monitor_info:get(8) }
			--: is(monitor, Monitor)
			table.insert(monitors, monitor_info:get(9) == 1 and 1 or #monitors + 1, monitor)
			monitor_index = monitor_index + 1
		end
	end

	local monitor_list = { set_event_handler = function(window_number, event_handler)
		--: is(window_number, Number); is(event_handler, Optional(NativeWindowEventHandler))
		event_handlers[window_number] = event_handler
		if not is_watching then
			is_watching = true
			event_loop.watch(function() return c.win_has_event() ~= 0 end, dispatch_events)
		end
	end, list_monitors = list_monitors, find_nearest_monitor = function(x, y)
		--: is(x, Number); is(y, Number)
		local nearest_monitor, min_squared_distance = nil, math.huge
		--: is(nearest_monitor, Optional(Monitor))
		for _, monitor in ipairs(list_monitors()) do
			local bounds = monitor.bounds
			local distance_x, distance_y = math.max(bounds.x - x, 0, x - bounds.x - bounds.width + 1), math.max(bounds.y - y, 0, y - bounds.y - bounds.height + 1)
			local squared_distance = distance_x * distance_x + distance_y * distance_y
			if squared_distance < min_squared_distance then nearest_monitor, min_squared_distance = monitor, squared_distance end
		end
		return nearest_monitor
	end }
	--: is(monitor_list, MonitorList)
	return monitor_list
end
