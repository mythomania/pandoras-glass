-- Reads and restores the positions of the program's windows on desktops with an interface of their own for that: sway over its socket, KWin
-- and GNOME over D-Bus. The adapters for these desktops only read and change windows, and the common logic is here. Hyprland needs more
-- than that, so wayland.hyprland_ipc implements the same functions itself.
local desktop_windows = require("window.desktop_window_positions")
local display_lists = require("draw.display_list")
local saved_positions = require("window.saved_position")
local windows = require("window.window")

local M = {}

--: local LogicalRect = display_lists.LogicalRect
--: local MonitorGeometry = saved_positions.MonitorGeometry
--: local WindowPlacement = saved_positions.WindowPlacement
-- id: The desktop's.
-- tag: From xdg-toplevel-tag-v1.
-- is_own: Whether it belongs to this program.
-- is_visible: Whether its workspace is visible, and it isn't in an inactive tab.
-- screen_name: nil: Unknown.
-- is_maximized_or_fullscreen: Whether its rectangle isn't its normal one.
--: DesktopWindowState = {
--:   id = String, title = String, tag = Optional(String), is_own = Boolean, is_visible = Boolean, x = Number, y = Number, width = Number,
--:   height = Number, screen_name = Optional(String), workspace = Optional(String), is_floating = Boolean, is_sticky = Boolean,
--:   is_maximized_or_fullscreen = Boolean,
--: }
--: extends(DesktopWindowState, display_lists.LogicalRect)
-- screen_name_by_workspace: For each existing workspace. nil: Workspaces span all screens.
-- windows: Of all programs. The visible ones are in order from back to front.
--: DesktopState = {
--:   screens = List(MonitorGeometry), screen_name_by_workspace = Optional(Map(String, String)), visible_workspaces = Set(String),
--:   windows = List(DesktopWindowState),
--: }
-- box: nil: The desktop decides.
-- workspace, is_floating, is_sticky: nil: Unchanged.
-- is_new_workspace: Whether the workspace doesn't exist yet. It should be on `screen`.
--: WindowChange = {
--:   box = Optional(LogicalRect), workspace = Optional(String), is_new_workspace = Boolean, screen = Optional(MonitorGeometry),
--:   is_floating = Optional(Boolean), is_sticky = Optional(Boolean),
--: }
-- name: Identifies the desktop in saved placements.
-- has_press_relative_pointer_positions, has_popups_above_pinned_windows, set_windows_hidden: As in window.desktop_window_positions.
-- has_popups_above_all_windows: Whether the popups of a window are above all windows, even if the window is behind another one. What
--   belongs beside such a window becomes part of it instead (set_surroundings in wayland.popup).
-- read_state(callback): callback receives nil if the state can't be read.
-- focus_window(window_id): Also switches to its workspace.
-- read_focused_program(callback): callback receives the app id of the focused window, or nil.
local DesktopAdapter = {} --: is_interface(DesktopAdapter)
DesktopAdapter.name = {} --: is_interface_field(DesktopAdapter.name, String)
DesktopAdapter.has_press_relative_pointer_positions = {} --: is_interface_field(DesktopAdapter.has_press_relative_pointer_positions, Boolean)
DesktopAdapter.has_popups_above_pinned_windows = {} --: is_interface_field(DesktopAdapter.has_popups_above_pinned_windows, Boolean)
DesktopAdapter.has_popups_above_all_windows = {} --: is_interface_field(DesktopAdapter.has_popups_above_all_windows, Boolean)
function DesktopAdapter.read_state(on_state)
	--: is(on_state, Function({ Optional(DesktopState) }, {}))
	--: returns()
end
function DesktopAdapter.change_window(window_state, window_change, on_done)
	--: is(window_state, DesktopWindowState); is(window_change, WindowChange); is(on_done, Function({}, {}))
	--: returns()
end
function DesktopAdapter.focus_window(window_id)
	--: is(window_id, String)
	--: returns()
end
DesktopAdapter.read_focused_program = {} --: is_interface_field(DesktopAdapter.read_focused_program, Optional(Function({ Function({ Optional(String) }, {}) }, {})))
DesktopAdapter.set_windows_hidden = {} --: is_interface_field(DesktopAdapter.set_windows_hidden, Optional(Function({ Boolean, Function({ Boolean }, {}) }, {})))
-- Reads and changes the position of one window.
-- read_placement(callback): callback receives nil if it can't be read, or if the window is maximized or fullscreen.
-- set_target_placement(placement): Call this before the window is shown.
-- apply_target_placement(on_done, on_placed): Call this after the window is shown. Never changes which workspace is visible. on_placed
--   receives the window's workspace if that isn't visible, or nil if it is. It isn't called if the window can't be moved.
-- move_and_resize(compute_rect, on_unsupported), end_resizing(): As in window.window.
-- read_covered_work_areas(callback): callback receives the work areas of the screens that the window lies on, relative to its top left
--   corner. It receives nil if they can't be read, or if the window is tiled, maximized or fullscreen.
-- switch_to_window(): Shows the window's workspace and focuses the window.
--: WindowPositioner = {
--:   read_placement = Function({ Function({ Optional(WindowPlacement) }, {}) }, {}),
--:   set_target_placement = Function({ WindowPlacement }, {}),
--:   apply_target_placement = Function({ Function({}, {}), Function({ Optional(String) }, {}) }, {}),
--:   move_and_resize = Function({ windows.WindowRectCallback, Function({}, {}) }, {}),
--:   end_resizing = Function({}, {}),
--:   switch_to_window = Function({}, {}),
--:   read_covered_work_areas = Function({ Function({ Optional(List(LogicalRect)) }, {}) }, {}),
--: }

local ZERO_WIDTH_SPACE, ZERO_WIDTH_NON_JOINER = "\226\128\139", "\226\128\140"
-- Enough for 65536 windows.
local MARKER_DIGIT_COUNT = 16

-- Returns invisible characters that differ for each number below 65536. They are appended to a window's title to identify the window,
-- because Wayland has no other identifier that both the program and all of these desktops know: xdg-toplevel-tag-v1 is too new for current
-- distributions.
function M.create_title_marker(window_number)
	--: is(window_number, Number)
	--: returns(String)
	local digits = {} --: is(digits, List(String))
	for position = 1, MARKER_DIGIT_COUNT do
		digits[position] = window_number % 2 == 1 and ZERO_WIDTH_NON_JOINER or ZERO_WIDTH_SPACE
		window_number = math.floor(window_number / 2)
	end
	return table.concat(digits)
end

local function round_rect(rect)
	--: is(rect, LogicalRect)
	--: returns(LogicalRect)
	return { x = math.floor(rect.x + 0.5), y = math.floor(rect.y + 0.5), width = math.floor(rect.width + 0.5),
		height = math.floor(rect.height + 0.5) }
end

-- If the desktop doesn't report the window's screen, this uses the center of the window.
local function is_on_screen(window, screen)
	--: is(window, DesktopWindowState); is(screen, MonitorGeometry)
	--: returns(Boolean)
	if window.screen_name then return window.screen_name == screen.name end
	local x, y = window.x + window.width / 2, window.y + window.height / 2
	return x >= screen.x and y >= screen.y and x < screen.x + screen.width and y < screen.y + screen.height
end

function M.create_desktop_window_service(desktop_adapter)
	--: is(desktop_adapter, DesktopAdapter)
	--: returns(desktop_windows.DesktopWindowService)
	-- The program's windows in the last snapshot.
	local window_id_by_tag = {} --: is(window_id_by_tag, Map(String, String))
	local function read_desktop_snapshot(callback)
		--: is(callback, Function({ Optional(desktop_windows.DesktopSnapshot) }, {}))
		--: returns()
		desktop_adapter.read_state(function(state)
			--: is(state, Optional(DesktopState))
			if not state then return callback(nil) end
			local snapshot = { screens = {}, windows = {} } --: is(snapshot, desktop_windows.DesktopSnapshot)
			window_id_by_tag = {}
			for _, screen in ipairs(state.screens) do
				snapshot.screens[#snapshot.screens + 1] = { name = screen.name, x = screen.x, y = screen.y, width = screen.width,
					height = screen.height }
			end
			for _, window in ipairs(state.windows) do
				local tag = window.is_own and window.tag or nil
				if tag then window_id_by_tag[tag] = window.id end
				if window.is_visible then
					snapshot.windows[#snapshot.windows + 1] = { tag = tag, x = window.x, y = window.y, width = window.width,
						height = window.height }
				end
			end
			callback(snapshot)
		end)
	end
	local function focus_window(tag)
		--: is(tag, String)
		--: returns()
		local window_id = window_id_by_tag[tag]
		if window_id then desktop_adapter.focus_window(window_id) end
	end
	return { read_pointer_position = nil, set_windows_hidden = desktop_adapter.set_windows_hidden,
		has_press_relative_pointer_positions = desktop_adapter.has_press_relative_pointer_positions,
		has_popups_above_pinned_windows = desktop_adapter.has_popups_above_pinned_windows, animates_gap_changes = false,
		read_desktop_snapshot = read_desktop_snapshot, focus_window = focus_window }
end

-- title_marker: From create_title_marker. The window's title has to end with it until the window is identified.
-- on_identified: Called after each answer of the desktop up to the one that contains the window. The marker can be removed then.
function M.create_window_positioner(desktop_adapter, title_marker, on_identified)
	--: is(desktop_adapter, DesktopAdapter); is(title_marker, String); is(on_identified, Function({}, {}))
	--: returns(WindowPositioner)
	local window_id, target_placement = nil, nil --: is(window_id, Optional(String)); is(target_placement, Optional(WindowPlacement))

	-- callback receives nil if the window doesn't exist or can't be identified.
	local function find_window(callback)
		--: is(callback, Function({ Optional(DesktopWindowState), Optional(DesktopState) }, {}))
		--: returns()
		desktop_adapter.read_state(function(state)
			--: is(state, Optional(DesktopState))
			local found = nil --: is(found, Optional(DesktopWindowState))
			for _, window in ipairs(state and state.windows or {}) do
				if window.is_own and (window_id and window.id == window_id
					or not window_id and window.title:sub(-#title_marker) == title_marker) then
					found = window
				end
			end
			if not window_id then
				if found then window_id = found.id end
				on_identified()
			end
			callback(found, state)
		end)
	end

	local function read_placement(callback)
		--: is(callback, Function({ Optional(WindowPlacement) }, {}))
		--: returns()
		find_window(function(window, state)
			--: is(window, Optional(DesktopWindowState)); is(state, Optional(DesktopState))
			if not window or not state or window.is_maximized_or_fullscreen then return callback(nil) end
			for _, screen in ipairs(state.screens) do
				if is_on_screen(window, screen) then
					return callback(saved_positions.placement_from_box(window, state.screens, screen, { desktop_name = desktop_adapter.name,
						workspace = window.workspace, is_floating = window.is_floating, is_sticky = window.is_sticky }))
				end
			end
			callback(nil)
		end)
	end

	local function apply_target_placement(on_done, on_placed)
		--: is(on_done, Function({}, {})); is(on_placed, Function({ Optional(String) }, {}))
		--: returns()
		local target = target_placement
		if not target then return on_done() end
		find_window(function(window, state)
			--: is(window, Optional(DesktopWindowState)); is(state, Optional(DesktopState))
			if not window or not state then return on_done() end
			local placement = saved_positions.with_size_if_missing(target, window.width, window.height)
			local workspace, screen_by_workspace = placement.workspace, state.screen_name_by_workspace
			local has_workspace = screen_by_workspace == nil
			local workspace_screen, active_screen = nil, nil
			--: is(workspace_screen, Optional(MonitorGeometry)); is(active_screen, Optional(MonitorGeometry))
			for _, screen in ipairs(state.screens) do
				if workspace and screen_by_workspace and screen_by_workspace[workspace] == screen.name then
					workspace_screen, has_workspace = screen, true
				end
				if screen.is_active then active_screen = screen end
			end
			local screen = workspace_screen or saved_positions.find_screen(placement, state.screens) or active_screen or state.screens[1]
			if not screen then return on_done() end
			local target_box = placement.is_floating and round_rect(saved_positions.compute_target_box(placement, state.screens, screen)) or nil
			local change = { box = target_box, workspace = workspace ~= window.workspace and workspace or nil,
				is_new_workspace = not has_workspace, screen = screen, is_floating = placement.is_floating, is_sticky = placement.is_sticky }
			--: is(change, WindowChange)
			desktop_adapter.change_window(window, change, function()
				on_done()
				on_placed(workspace and not state.visible_workspaces[workspace] and workspace or nil)
			end)
		end)
	end

	local function move_and_resize(compute_rect, on_unsupported)
		--: is(compute_rect, windows.WindowRectCallback); is(on_unsupported, Function({}, {}))
		--: returns()
		find_window(function(window, state)
			--: is(window, Optional(DesktopWindowState)); is(state, Optional(DesktopState))
			if not window or not state or not window.is_floating or window.is_maximized_or_fullscreen then return on_unsupported() end
			for _, screen in ipairs(state.screens) do
				if is_on_screen(window, screen) then
					local work_area = screen.work_area
					local rect = compute_rect({ x = work_area.x - window.x, y = work_area.y - window.y, width = work_area.width,
						height = work_area.height })
					if not rect then return end
					local box = round_rect({ x = window.x + rect.x, y = window.y + rect.y, width = rect.width, height = rect.height })
					local change = { box = box, workspace = nil, is_new_workspace = false, screen = nil, is_floating = nil, is_sticky = nil }
					--: is(change, WindowChange)
					return desktop_adapter.change_window(window, change, function() end)
				end
			end
			on_unsupported()
		end)
	end

	local function switch_to_window()
		--: returns()
		find_window(function(window)
			--: is(window, Optional(DesktopWindowState))
			if window then desktop_adapter.focus_window(window.id) end
		end)
	end

	local function read_covered_work_areas(callback)
		--: is(callback, Function({ Optional(List(LogicalRect)) }, {}))
		--: returns()
		find_window(function(window, state)
			--: is(window, Optional(DesktopWindowState)); is(state, Optional(DesktopState))
			if not window or not state or not window.is_floating or window.is_maximized_or_fullscreen then return callback(nil) end
			local own_screen = nil --: is(own_screen, Optional(MonitorGeometry))
			for _, screen in ipairs(state.screens) do
				if is_on_screen(window, screen) then own_screen = screen end
			end
			local work_areas = saved_positions.list_covered_work_areas(window, state.screens, own_screen)
			callback(#work_areas > 0 and work_areas or nil)
		end)
	end

	return { read_placement = read_placement, apply_target_placement = apply_target_placement, move_and_resize = move_and_resize,
		set_target_placement = function(placement)
			target_placement = saved_positions.adapt_to_desktop(placement, desktop_adapter.name)
		end, end_resizing = function() end, switch_to_window = switch_to_window, read_covered_work_areas = read_covered_work_areas }
end

M.DesktopAdapter = DesktopAdapter

return M
