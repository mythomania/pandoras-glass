-- window.desktop_window_positions on Windows.
--
--   standing(sys) -> Stands, or nil if the screens differ in density: then nothing says how logical pixels go on from one to the next. sys: of windows.native_window's System
local desks = require("windows.window_events")
local memories = require("bind.memory")
local stands = require("window.desktop_window_positions")
local win = require("c.win")
local windows = require("window.window")

--: System = { c = win.Library, memory = memories.Memory, desk = desks.Desk, windows = Map(windows.Window, Function({}, {})) }

return function(sys)
	--: is(sys, System)
	local c, room = sys.c, 64
	local function scale_of(screens)
		--: is(screens, List(desks.Screen))
		--: returns(Optional(Number))
		local first = screens[1]
		for _, one in ipairs(screens) do if first and one.scale ~= first.scale then return nil end end
		return first and first.scale
	end
	if not scale_of(sys.desk.screens()) then return nil end

	local function look(told)
		--: is(told, Function({ Optional(stands.DesktopSnapshot) }, {}))
		--: returns()
		local screens = sys.desk.screens()
		local scale = scale_of(screens)
		if not scale then return told(nil) end
		local numbers = sys.memory.Doubles(room * c.WIN_STAND)
		local count = c.win_stands(numbers)
		if not count then return told(nil) end
		if count > room then
			room = count + 16
			return look(told)
		end
		local ours, standing = {}, { screens = {}, windows = {} } --: is(ours, Set(String)); is(standing, stands.DesktopSnapshot)
		for window in pairs(sys.windows) do if window.tag then ours[window.tag] = true end end
		for _, one in ipairs(screens) do standing.screens[#standing.screens + 1] = { name = one.name, x = one.all.x / scale, y = one.all.y / scale, width = one.all.width / scale, height = one.all.height / scale } end
		for i = count - 1, 0, -1 do
			local at = i * c.WIN_STAND
			local number = numbers:get(at)
			local tag = number ~= 0 and ("%d"):format(number) or nil
			-- What of this program is pinned isn't there for whoever asks.
			if not tag or ours[tag] then
				standing.windows[#standing.windows + 1] = { tag = tag, x = numbers:get(at + 1) / scale, y = numbers:get(at + 2) / scale, width = numbers:get(at + 3) / scale, height = numbers:get(at + 4) / scale }
			end
		end
		told(standing)
	end

	local out = { read_desktop_snapshot = look, focus_window = function(tag)
		for window in pairs(sys.windows) do if window.tag == tag then window:switch_to_window() end end
	-- Each event of the pointer says where the window was then, so nobody has to look whether that's right.
	end, read_pointer_position = nil, has_press_relative_pointer_positions = false, has_popups_above_pinned_windows = false, animates_gap_changes = false } --: is(out, stands.DesktopWindowService)
	return out
end
