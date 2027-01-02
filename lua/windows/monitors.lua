-- Lists the monitors of this computer.
local memories = require("bind.memory")
local buffer_strings = require("windows.buffer_strings")
local popups = require("window.popup")
local win = require("c.win")

--: local DeviceRect = popups.DeviceRect
-- All positions are in device pixels, in the coordinate space that all monitors share.
-- monitor_description: Identifies the monitor itself, as opposed to its connector; "" if unknown.
-- work_area: The bounds without the taskbar and other app bars.
-- scale: Device pixels per logical pixel.
--: Monitor = { name = String, monitor_description = String, bounds = DeviceRect, work_area = DeviceRect, scale = Number }
-- list_monitors(): Returns the monitors, the primary one first.
-- find_nearest_monitor(x, y): Returns the monitor that contains the point, or else the nearest one. Returns nil if there is none.
--: MonitorList = { list_monitors = Function({}, { List(Monitor) }), find_nearest_monitor = Function({ Number, Number }, { Optional(Monitor) }) }

return function(c, memory)
	--: is(c, win.Library)
	--: is(memory, memories.Memory)
	--: returns(MonitorList)
	local read_buffer_text = buffer_strings(c, memory).read_buffer_text

	local function list_monitors()
		--: returns(List(Monitor))
		local monitors, monitor_info, monitor_index = {}, memory.Doubles(c.WIN_SCREEN), 0
		--: is(monitors, List(Monitor))
		while true do
			local name_and_description = read_buffer_text(function(buffer)
				local length = c.win_screen(monitor_index, monitor_info, buffer)
				return length > 0 and length or nil, nil
			end)
			if not name_and_description then return monitors end
			local name, monitor_description = name_and_description:match("^([^\n]*)\n?(.*)$")
			local function read_rect(offset)
				--: is(offset, Number)
				--: returns(DeviceRect)
				return { x = monitor_info:get(offset), y = monitor_info:get(offset + 1), width = monitor_info:get(offset + 2), height = monitor_info:get(offset + 3) }
			end
			local monitor = { name = name or name_and_description, monitor_description = monitor_description or "", bounds = read_rect(0), work_area = read_rect(4), scale = monitor_info:get(8) }
			--: is(monitor, Monitor)
			local is_primary = monitor_info:get(9) == 1
			table.insert(monitors, is_primary and 1 or #monitors + 1, monitor)
			monitor_index = monitor_index + 1
		end
	end

	local function find_nearest_monitor(x, y)
		--: is(x, Number); is(y, Number)
		--: returns(Optional(Monitor))
		local nearest_monitor, min_squared_distance = nil, math.huge
		--: is(nearest_monitor, Optional(Monitor))
		for _, monitor in ipairs(list_monitors()) do
			local bounds = monitor.bounds
			local distance_x, distance_y = math.max(bounds.x - x, 0, x - bounds.x - bounds.width + 1), math.max(bounds.y - y, 0, y - bounds.y - bounds.height + 1)
			local squared_distance = distance_x * distance_x + distance_y * distance_y
			if squared_distance < min_squared_distance then nearest_monitor, min_squared_distance = monitor, squared_distance end
		end
		return nearest_monitor
	end

	return { list_monitors = list_monitors, find_nearest_monitor = find_nearest_monitor }
end
