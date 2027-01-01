-- Implements window.desktop_window_positions on Windows.
local desktop_window_positions = require("window.desktop_window_positions")
local monitor_lists = require("windows.monitors")
local native_windows = require("windows.native_window")

--: local NativeWindowSystem = native_windows.NativeWindowSystem

-- Returns nil if the monitors differ in scale, because then there are no logical coordinates that all of them share.
return function(system)
	--: is(system, NativeWindowSystem)
	--: returns(Optional(desktop_window_positions.DesktopWindowService))
	local c, max_window_count = system.c, 64
	-- Returns nil if there is no common scale.
	local function find_common_scale(monitors)
		--: is(monitors, List(monitor_lists.Monitor))
		--: returns(Optional(Number))
		local first_monitor = monitors[1]
		for _, monitor in ipairs(monitors) do if first_monitor and monitor.scale ~= first_monitor.scale then return nil end end
		return first_monitor and first_monitor.scale
	end
	if not find_common_scale(system.monitors.list_monitors()) then return nil end

	local function read_desktop_snapshot(callback)
		--: is(callback, Function({ Optional(desktop_window_positions.DesktopSnapshot) }, {}))
		--: returns()
		local monitors = system.monitors.list_monitors()
		local scale = find_common_scale(monitors)
		if not scale then return callback(nil) end
		local window_values = system.memory.Doubles(max_window_count * c.WIN_STAND)
		local count = c.win_stands(window_values)
		if not count then return callback(nil) end
		if count > max_window_count then
			max_window_count = count + 16
			return read_desktop_snapshot(callback)
		end
		local own_tags, snapshot = {}, { screens = {}, windows = {} } --: is(own_tags, Set(String)); is(snapshot, desktop_window_positions.DesktopSnapshot)
		for window in pairs(system.monitor_change_handlers) do if window.tag then own_tags[window.tag] = true end end
		for _, monitor in ipairs(monitors) do
			local bounds = monitor.bounds
			snapshot.screens[#snapshot.screens + 1] = { name = monitor.name, x = bounds.x / scale, y = bounds.y / scale, width = bounds.width / scale, height = bounds.height / scale }
		end
		for window_index = count - 1, 0, -1 do
			local offset = window_index * c.WIN_STAND
			local window_number = window_values:get(offset)
			local tag = window_number ~= 0 and ("%d"):format(window_number) or nil
			-- Windows of this program without a tag are pinned ones, which aren't part of the snapshot.
			if not tag or own_tags[tag] then
				snapshot.windows[#snapshot.windows + 1] = { tag = tag, x = window_values:get(offset + 1) / scale, y = window_values:get(offset + 2) / scale, width = window_values:get(offset + 3) / scale, height = window_values:get(offset + 4) / scale }
			end
		end
		callback(snapshot)
	end

	local service = { read_desktop_snapshot = read_desktop_snapshot, focus_window = function(tag)
		for window in pairs(system.monitor_change_handlers) do if window.tag == tag then window:switch_to_window() end end
	-- nil, because every pointer event contains the position that the window had at that moment.
	end, read_pointer_position = nil, has_press_relative_pointer_positions = false, has_popups_above_pinned_windows = false, animates_gap_changes = false } --: is(service, desktop_window_positions.DesktopWindowService)
	return service
end
