-- window.desktop_window_positions on Windows.
--
--   standing(sys) -> Stands, or nil if the screens differ in density: then nothing says how logical pixels go on from one to the next. sys: of windows.native_window's System
local window_events = require("windows.window_events")
local memories = require("bind.memory")
local desktop_window_positions = require("window.desktop_window_positions")
local win = require("c.win")
local windows = require("window.window")

--: DesktopWindowDependencies = { c = win.Library, memory = memories.Memory, desk = window_events.MonitorList, windows = Map(windows.Window, Function({}, {})) }

return function(dependencies)
	--: is(dependencies, DesktopWindowDependencies)
	local c, max_window_count = dependencies.c, 64
	local function find_common_scale(screens)
		--: is(screens, List(window_events.Monitor))
		--: returns(Optional(Number))
		local first_screen = screens[1]
		for _, screen in ipairs(screens) do if first_screen and screen.scale ~= first_screen.scale then return nil end end
		return first_screen and first_screen.scale
	end
	if not find_common_scale(dependencies.desk.list_monitors()) then return nil end

	local function read_desktop_snapshot(callback)
		--: is(callback, Function({ Optional(desktop_window_positions.DesktopSnapshot) }, {}))
		--: returns()
		local screens = dependencies.desk.list_monitors()
		local scale = find_common_scale(screens)
		if not scale then return callback(nil) end
		local window_values = dependencies.memory.Doubles(max_window_count * c.WIN_STAND)
		local count = c.win_stands(window_values)
		if not count then return callback(nil) end
		if count > max_window_count then
			max_window_count = count + 16
			return read_desktop_snapshot(callback)
		end
		local own_tags, snapshot = {}, { screens = {}, windows = {} } --: is(own_tags, Set(String)); is(snapshot, desktop_window_positions.DesktopSnapshot)
		for window in pairs(dependencies.windows) do if window.tag then own_tags[window.tag] = true end end
		for _, screen in ipairs(screens) do snapshot.screens[#snapshot.screens + 1] = { name = screen.name, x = screen.bounds.x / scale, y = screen.bounds.y / scale, width = screen.bounds.width / scale, height = screen.bounds.height / scale } end
		for window_index = count - 1, 0, -1 do
			local offset = window_index * c.WIN_STAND
			local window_number = window_values:get(offset)
			local tag = window_number ~= 0 and ("%d"):format(window_number) or nil
			-- What of this program is pinned isn't there for whoever asks.
			if not tag or own_tags[tag] then
				snapshot.windows[#snapshot.windows + 1] = { tag = tag, x = window_values:get(offset + 1) / scale, y = window_values:get(offset + 2) / scale, width = window_values:get(offset + 3) / scale, height = window_values:get(offset + 4) / scale }
			end
		end
		callback(snapshot)
	end

	local service = { read_desktop_snapshot = read_desktop_snapshot, focus_window = function(tag)
		for window in pairs(dependencies.windows) do if window.tag == tag then window:switch_to_window() end end
	-- Each event of the pointer says where the window was then, so nobody has to look whether that's right.
	end, read_pointer_position = nil, has_press_relative_pointer_positions = false, has_popups_above_pinned_windows = false, animates_gap_changes = false } --: is(service, desktop_window_positions.DesktopWindowService)
	return service
end
