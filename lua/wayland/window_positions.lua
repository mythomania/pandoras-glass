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
--: DesktopWindowState = { id = String, title = String, tag = Optional(String), is_own = Boolean, is_visible = Boolean, x = Number, y = Number, width = Number, height = Number, screen_name = Optional(String), workspace = Optional(String), is_floating = Boolean, is_sticky = Boolean, is_fullscreen = Boolean }
--: extends(DesktopWindowState, display_lists.LogicalRect)
-- on: the name of the screen for each existing workspace; nil: workspaces span all screens. visible: the visible workspaces. windows: of all programs; the visible ones are ordered from back to front.
--: DesktopState = { screens = List(Screen), screen_name_by_workspace = Optional(Map(String, String)), visible_workspaces = Set(String), windows = List(DesktopWindowState) }
-- box: nil: the desktop decides. workspace: nil: unchanged. is_new: it doesn't exist yet, and should be on screen `on`. floats, is_sticky: nil: unchanged
--: WindowChange = { box = Optional(Box), workspace = Optional(String), is_new_workspace = Boolean, screen = Optional(Screen), is_floating = Optional(Boolean), is_sticky = Optional(Boolean) }
-- name: identifies the desktop. keeps_press, popups_above, set_hidden: as in window.desktop_window_positions.
-- popups_over_windows: a window's popups are drawn above all windows, also when the window is behind another one. What belongs beside such
-- a window is made a part of it instead (wayland.popup's set_surroundings).
--: DesktopAdapter = {
--:   name = String,
--:   has_press_relative_pointer_positions = Boolean,
--:   has_popups_above_pinned_windows = Boolean,
--:   has_popups_above_all_windows = Boolean,
--:   read_state = Function({ Function({ Optional(DesktopState) }, {}) }, {}),
--:   change_window = Function({ DesktopWindowState, WindowChange, Function({}, {}) }, {}),
--:   focus_window = Function({ String }, {}),
--:   read_focused_program = Optional(Function({ Function({ Optional(String) }, {}) }, {})),
--:   set_windows_hidden = Optional(Function({ Boolean, Function({ Boolean }, {}) }, {})),
--: }
--: WindowPositioner = {
--:   read_placement = Function({ Function({ Optional(Place) }, {}) }, {}),
--:   set_target_placement = Function({ Place }, {}),
--:   apply_target_placement = Function({ Function({}, {}), Function({ Optional(String) }, {}) }, {}),
--:   move_and_resize = Function({ windows.WindowRectCallback, Function({}, {}) }, {}),
--:   end_resizing = Function({}, {}),
--:   switch_to_window = Function({}, {}),
--:   read_covered_work_areas = Function({ Function({ Optional(List(Box)) }, {}) }, {}),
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
	--: is(own, DesktopWindowState); is(s, Screen)
	--: returns(Boolean)
	if own.screen_name then return own.screen_name == s.name end
	local x, y = own.x + own.width / 2, own.y + own.height / 2
	return x >= s.x and y >= s.y and x < s.x + s.width and y < s.y + s.height
end

function M.create_desktop_window_service(desktop)
	--: is(desktop, DesktopAdapter)
	--: returns(stands.DesktopWindowService)
	-- The program's windows at the last look, by tag.
	local ids = {} --: is(ids, Map(String, String))
	return { read_pointer_position = nil, set_windows_hidden = desktop.set_windows_hidden, has_press_relative_pointer_positions = desktop.has_press_relative_pointer_positions, has_popups_above_pinned_windows = desktop.has_popups_above_pinned_windows, animates_gap_changes = false, read_desktop_snapshot = function(told)
		desktop.read_state(function(seen)
			--: is(seen, Optional(DesktopState))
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
		if id then desktop.focus_window(id) end
	end }
end

function M.create_window_positioner(desktop, title_marker, on_identified)
	--: is(desktop, DesktopAdapter); is(title_marker, String); is(on_identified, Function({}, {}))
	--: returns(WindowPositioner)
	local id, wanted = nil, nil --: is(id, Optional(String)); is(wanted, Optional(Place))

	-- told(nil): it doesn't exist, or can't be identified.
	local function look(told)
		--: is(told, Function({ Optional(DesktopWindowState), Optional(DesktopState) }, {}))
		--: returns()
		desktop.read_state(function(seen)
			--: is(seen, Optional(DesktopState))
			local own = nil --: is(own, Optional(DesktopWindowState))
			for _, one in ipairs(seen and seen.windows or {}) do
				if one.is_own and (id and one.id == id or not id and one.title:sub(-#title_marker) == title_marker) then own = one end
			end
			if not id then
				if own then id = own.id end
				on_identified()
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
			--: is(own, Optional(DesktopWindowState)); is(seen, Optional(DesktopState))
			if not own or not seen then return done() end
			local to = placed.with_size_if_missing(goal, own.width, own.height)
			local workspace, on, active, is_there = to.workspace, nil, nil, seen.screen_name_by_workspace == nil
			--: is(on, Optional(Screen)); is(active, Optional(Screen))
			for _, s in ipairs(seen.screens) do
				if workspace and seen.screen_name_by_workspace and seen.screen_name_by_workspace[workspace] == s.name then on, is_there = s, true end
				if s.is_active then active = s end
			end
			local screen = on or placed.find_screen(to, seen.screens) or active or seen.screens[1]
			if not screen then return done() end
			local new = { box = to.is_floating and rounded(placed.compute_target_box(to, seen.screens, screen)) or nil, workspace = workspace ~= own.workspace and workspace or nil, is_new_workspace = not is_there, screen = screen,
				is_floating = to.is_floating, is_sticky = to.is_sticky } --: is(new, WindowChange)
			desktop.change_window(own, new, function()
				done()
				told(workspace and not seen.visible_workspaces[workspace] and workspace or nil)
			end)
		end)
	end

	return { read_placement = function(told)
		look(function(own, seen)
			--: is(own, Optional(DesktopWindowState)); is(seen, Optional(DesktopState))
			if not own or not seen or own.is_fullscreen then return told(nil) end
			for _, s in ipairs(seen.screens) do
				if is_on(own, s) then return told(placed.placement_from_box(own, seen.screens, s, { desktop_name = desktop.name, workspace = own.workspace, is_floating = own.is_floating, is_sticky = own.is_sticky })) end
			end
			told(nil)
		end)
	end, set_target_placement = function(to) wanted = placed.adapt_to_desktop(to, desktop.name) end, apply_target_placement = put, move_and_resize = function(within, cannot)
		look(function(own, seen)
			--: is(own, Optional(DesktopWindowState)); is(seen, Optional(DesktopState))
			if not own or not seen or not own.is_floating or own.is_fullscreen then return cannot() end
			for _, s in ipairs(seen.screens) do
				if is_on(own, s) then
					local work = s.work_area
					local box = within({ x = work.x - own.x, y = work.y - own.y, width = work.width, height = work.height })
					if not box then return end
					local new = { box = rounded({ x = own.x + box.x, y = own.y + box.y, width = box.width, height = box.height }), workspace = nil, is_new_workspace = false, screen = nil, is_floating = nil, is_sticky = nil } --: is(new, WindowChange)
					return desktop.change_window(own, new, function() end)
				end
			end
			cannot()
		end)
	end, end_resizing = function() end, switch_to_window = function()
		look(function(own)
			--: is(own, Optional(DesktopWindowState))
			if own then desktop.focus_window(own.id) end
		end)
	end, read_covered_work_areas = function(told)
		look(function(own, seen)
			--: is(own, Optional(DesktopWindowState)); is(seen, Optional(DesktopState))
			if not own or not seen or not own.is_floating or own.is_fullscreen then return told(nil) end
			local own_screen = nil --: is(own_screen, Optional(Screen))
			for _, s in ipairs(seen.screens) do if is_on(own, s) then own_screen = s end end
			local work_areas = placed.list_covered_work_areas(own, seen.screens, own_screen)
			told(#work_areas > 0 and work_areas or nil)
		end)
	end }
end

return M
