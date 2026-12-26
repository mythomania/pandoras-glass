-- window.stands on Windows.
--
--   standing(sys) -> Stands, or nil if the screens differ in density: then nothing says how logical pixels go on from one to the next. sys: of windows.pane's System
local desks = require("windows.desk")
local memories = require("bind.memory")
local stands = require("window.stands")
local win = require("c.win")
local windows = require("window.window")

--: System = { c = win.Library, memory = memories.Memory, desk = desks.Desk, windows = Map(windows.Window, Function({}, {})) }

return function(sys)
	--: is(sys, System)
	local c, room = sys.c, 64
	local function scale_of(screens)
		--: is(screens, List(desks.Screen))
		local first = screens[1]
		for _, one in ipairs(screens) do if first and one.scale ~= first.scale then return nil end end
		return first and first.scale
	end
	--: is_function(scale_of, { List(desks.Screen) }, { Optional(Number) })
	if not scale_of(sys.desk.screens()) then return nil end

	local function look(told)
		--: is(told, Function({ Optional(stands.Standing) }, {}))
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
		local ours, standing = {}, { screens = {}, windows = {} } --: is(ours, Set(String)); is(standing, stands.Standing)
		for window in pairs(sys.windows) do if window.tag then ours[window.tag] = true end end
		for _, one in ipairs(screens) do standing.screens[#standing.screens + 1] = { name = one.name, x = one.all.x / scale, y = one.all.y / scale, w = one.all.w / scale, h = one.all.h / scale } end
		for i = count - 1, 0, -1 do
			local at = i * c.WIN_STAND
			local number = numbers:get(at)
			local tag = number ~= 0 and ("%d"):format(number) or nil
			-- What of this program is pinned isn't there for whoever asks.
			if not tag or ours[tag] then
				standing.windows[#standing.windows + 1] = { tag = tag, x = numbers:get(at + 1) / scale, y = numbers:get(at + 2) / scale, w = numbers:get(at + 3) / scale, h = numbers:get(at + 4) / scale }
			end
		end
		told(standing)
	end
	--: is_function(look, { Function({ Optional(stands.Standing) }, {}) }, {})

	local out = { look = look, focus = function(tag)
		for window in pairs(sys.windows) do if window.tag == tag then window:go_to() end end
	-- Each event of the pointer says where the window was then, so nobody has to look whether that's right.
	end, pointer = nil, keeps_press = false, popups_above = false, animates_gaps = false } --: is(out, stands.Stands)
	return out
end
