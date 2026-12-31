-- Reads and restores the positions of the program's windows on desktops that have their own interface for it: sway over its socket, KWin and GNOME over D-Bus. The modules for these only read and move;
-- the common logic is here. Hyprland needs more than that, so wayland.hyprland_ipc implements the same functions itself.
--
--   placing.mark(n) -> invisible characters, different for each n. They're appended to the title to identify a window, because Wayland has no other identifier that both the program and all of these desktops know:
--     xdg-toplevel-tag-v1 is too new for current distributions
--   placing.stands(desktop) -> window.desktop_window_positions' Stands
--   placing.window(desktop, mark, found) -> Placer. found(): the mark can be removed from the title
--     placer.place(told): told(place): the current position (window.saved_position); nil: it can't be read, or the window is fullscreen
--     placer.prepare(place): sets the target before the window is shown
--     placer.put(done, told): moves the window there once it's shown. told(workspace): it's on a workspace that isn't visible; nil: it's visible
--     placer.reshape(within, cannot): as in window.window; rest(): the zoom has ended
--     placer.around(told): told(work_areas): those of the screens that the window lies on, from the window's top left corner, if the window
--     floats and isn't fullscreen; told(nil) otherwise, or if it can't be read
--     placer.go_to(): switches to the window's workspace and focuses it
--
-- put() never changes which workspace is visible.
local display_lists = require("draw.display_list")
local placed = require("window.saved_position")
local stands = require("window.desktop_window_positions")
local windows = require("window.window")

local M = {}

--: local Place = placed.WindowPlacement
--: local Screen = placed.MonitorGeometry
--: local Box = display_lists.LogicalRect
-- A window. id: the desktop's. tag: from xdg-toplevel-tag-v1. is_own: it belongs to this program. is_visible: its workspace is visible, and it isn't in an inactive tab. at: the name of its screen; nil: unknown. is_full: it's fullscreen, so its box isn't its normal one.
--: Shown = { id = String, title = String, tag = Optional(String), is_own = Boolean, is_visible = Boolean, x = Number, y = Number, width = Number, height = Number, at = Optional(String), workspace = Optional(String), floats = Boolean, is_sticky = Boolean, is_full = Boolean }
--: extends(Shown, display_lists.LogicalRect)
-- on: the name of the screen for each existing workspace; nil: workspaces span all screens. visible: the visible workspaces. windows: of all programs; the visible ones are ordered from back to front.
--: Seen = { screens = List(Screen), on = Optional(Map(String, String)), visible = Set(String), windows = List(Shown) }
-- box: nil: the desktop decides. workspace: nil: unchanged. is_new: it doesn't exist yet, and should be on screen `on`. floats, is_sticky: nil: unchanged
--: To = { box = Optional(Box), workspace = Optional(String), is_new = Boolean, on = Optional(Screen), floats = Optional(Boolean), is_sticky = Optional(Boolean) }
-- name: identifies the desktop. keeps_press, popups_above, set_hidden: as in window.desktop_window_positions.
-- popups_over_windows: a window's popups are drawn above all windows, also when the window is behind another one. What belongs beside such
-- a window is made a part of it instead (wayland.popup's set_surroundings).
--: Desktop = {
--:   name = String,
--:   keeps_press = Boolean,
--:   popups_above = Boolean,
--:   popups_over_windows = Boolean,
--:   look = Function({ Function({ Optional(Seen) }, {}) }, {}),
--:   put = Function({ Shown, To, Function({}, {}) }, {}),
--:   focus = Function({ String }, {}),
--:   in_front = Optional(Function({ Function({ Optional(String) }, {}) }, {})),
--:   set_hidden = Optional(Function({ Boolean, Function({ Boolean }, {}) }, {})),
--: }
--: Placer = {
--:   place = Function({ Function({ Optional(Place) }, {}) }, {}),
--:   prepare = Function({ Place }, {}),
--:   put = Function({ Function({}, {}), Function({ Optional(String) }, {}) }, {}),
--:   reshape = Function({ windows.WindowRectCallback, Function({}, {}) }, {}),
--:   rest = Function({}, {}),
--:   go_to = Function({}, {}),
--:   around = Function({ Function({ Optional(List(Box)) }, {}) }, {}),
--: }

-- Zero width space and zero width non-joiner.
local NONE, ONE = "\226\128\139", "\226\128\140"
-- Enough for 65536 windows.
local DIGITS = 16

function M.create_title_marker(n)
	--: is(n, Number)
	--: returns(String)
	local out = {}
	for i = 1, DIGITS do
		out[i] = n % 2 == 1 and ONE or NONE
		n = math.floor(n / 2)
	end
	return table.concat(out)
end

local function rounded(box)
	--: is(box, Box)
	--: returns(Box)
	return { x = math.floor(box.x + 0.5), y = math.floor(box.y + 0.5), width = math.floor(box.width + 0.5), height = math.floor(box.height + 0.5) }
end

local function is_on(own, s)
	--: is(own, Shown); is(s, Screen)
	--: returns(Boolean)
	if own.at then return own.at == s.name end
	local x, y = own.x + own.width / 2, own.y + own.height / 2
	return x >= s.x and y >= s.y and x < s.x + s.width and y < s.y + s.height
end

function M.create_desktop_window_service(desktop)
	--: is(desktop, Desktop)
	--: returns(stands.DesktopWindowService)
	-- The program's windows at the last look, by tag.
	local ids = {} --: is(ids, Map(String, String))
	return { read_pointer_position = nil, set_windows_hidden = desktop.set_hidden, has_press_relative_pointer_positions = desktop.keeps_press, has_popups_above_pinned_windows = desktop.popups_above, animates_gap_changes = false, read_desktop_snapshot = function(told)
		desktop.look(function(seen)
			--: is(seen, Optional(Seen))
			if not seen then return told(nil) end
			local standing = { screens = {}, windows = {} } --: is(standing, stands.DesktopSnapshot)
			ids = {}
			for _, s in ipairs(seen.screens) do standing.screens[#standing.screens + 1] = { name = s.name, x = s.x, y = s.y, width = s.width, height = s.height } end
			for _, one in ipairs(seen.windows) do
				local tag = one.is_own and one.tag or nil
				if tag then ids[tag] = one.id end
				if one.is_visible then standing.windows[#standing.windows + 1] = { tag = tag, x = one.x, y = one.y, width = one.width, height = one.height } end
			end
			told(standing)
		end)
	end, focus_window = function(tag)
		local id = ids[tag]
		if id then desktop.focus(id) end
	end }
end

function M.window(desktop, mark, found)
	--: is(desktop, Desktop); is(mark, String); is(found, Function({}, {}))
	--: returns(Placer)
	local id, wanted = nil, nil --: is(id, Optional(String)); is(wanted, Optional(Place))

	-- told(nil): it doesn't exist, or can't be identified.
	local function look(told)
		--: is(told, Function({ Optional(Shown), Optional(Seen) }, {}))
		--: returns()
		desktop.look(function(seen)
			--: is(seen, Optional(Seen))
			local own = nil --: is(own, Optional(Shown))
			for _, one in ipairs(seen and seen.windows or {}) do
				if one.is_own and (id and one.id == id or not id and one.title:sub(-#mark) == mark) then own = one end
			end
			if not id then
				if own then id = own.id end
				found()
			end
			told(own, seen)
		end)
	end

	local function put(done, told)
		--: is(done, Function({}, {})); is(told, Function({ Optional(String) }, {}))
		--: returns()
		local goal = wanted
		if not goal then return done() end
		look(function(own, seen)
			--: is(own, Optional(Shown)); is(seen, Optional(Seen))
			if not own or not seen then return done() end
			local to = placed.with_size_if_missing(goal, own.width, own.height)
			local workspace, on, active, is_there = to.workspace, nil, nil, seen.on == nil
			--: is(on, Optional(Screen)); is(active, Optional(Screen))
			for _, s in ipairs(seen.screens) do
				if workspace and seen.on and seen.on[workspace] == s.name then on, is_there = s, true end
				if s.is_active then active = s end
			end
			local screen = on or placed.find_screen(to, seen.screens) or active or seen.screens[1]
			if not screen then return done() end
			local new = { box = to.is_floating and rounded(placed.compute_target_box(to, seen.screens, screen)) or nil, workspace = workspace ~= own.workspace and workspace or nil, is_new = not is_there, on = screen,
				floats = to.is_floating, is_sticky = to.is_sticky } --: is(new, To)
			desktop.put(own, new, function()
				done()
				told(workspace and not seen.visible[workspace] and workspace or nil)
			end)
		end)
	end

	return { place = function(told)
		look(function(own, seen)
			--: is(own, Optional(Shown)); is(seen, Optional(Seen))
			if not own or not seen or own.is_full then return told(nil) end
			for _, s in ipairs(seen.screens) do
				if is_on(own, s) then return told(placed.placement_from_box(own, seen.screens, s, { desktop_name = desktop.name, workspace = own.workspace, is_floating = own.floats, is_sticky = own.is_sticky })) end
			end
			told(nil)
		end)
	end, prepare = function(to) wanted = placed.adapt_to_desktop(to, desktop.name) end, put = put, reshape = function(within, cannot)
		look(function(own, seen)
			--: is(own, Optional(Shown)); is(seen, Optional(Seen))
			if not own or not seen or not own.floats or own.is_full then return cannot() end
			for _, s in ipairs(seen.screens) do
				if is_on(own, s) then
					local work = s.work_area
					local box = within({ x = work.x - own.x, y = work.y - own.y, width = work.width, height = work.height })
					if not box then return end
					local new = { box = rounded({ x = own.x + box.x, y = own.y + box.y, width = box.width, height = box.height }), workspace = nil, is_new = false, on = nil, floats = nil, is_sticky = nil } --: is(new, To)
					return desktop.put(own, new, function() end)
				end
			end
			cannot()
		end)
	end, rest = function() end, go_to = function()
		look(function(own)
			--: is(own, Optional(Shown))
			if own then desktop.focus(own.id) end
		end)
	end, around = function(told)
		look(function(own, seen)
			--: is(own, Optional(Shown)); is(seen, Optional(Seen))
			if not own or not seen or not own.floats or own.is_full then return told(nil) end
			local own_screen = nil --: is(own_screen, Optional(Screen))
			for _, s in ipairs(seen.screens) do if is_on(own, s) then own_screen = s end end
			local work_areas = placed.list_covered_work_areas(own, seen.screens, own_screen)
			told(#work_areas > 0 and work_areas or nil)
		end)
	end }
end

return M
