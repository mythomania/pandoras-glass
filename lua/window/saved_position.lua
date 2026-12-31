-- The saved position of a window, and where to restore it on the current screens. For desktops that provide a way to read and set window
-- positions, but don't restore them themselves (xdg-session-management).
-- All values are in logical pixels.
local json = require("web.json")
local argument_validation = require("web.json_validation")

local M = {}

local max, min, floor = math.max, math.min, math.floor

--: local Json = json.Json
--: WindowBox = { x = Number, y = Number, w = Number, h = Number }
-- name: The name of the connector. monitor_description: Manufacturer, model and serial number, "" if unknown. work_area: The area without
-- panels. is_active: The screen that is in use.
--: MonitorGeometry = { name = String, monitor_description = String, x = Number, y = Number, w = Number, h = Number, work_area = WindowBox, is_active = Boolean }
-- x, y: Relative to the screen, whose size was screen_w, screen_h.
-- w, h: 0 for a new window whose size isn't known yet. x, y are the window's center then.
-- visible_fraction: The fraction of the window's area that was visible, 0 to 1.
-- workspace: In the format of the desktop `desktop_name`.
-- is_sticky: The window is on all workspaces of its screen.
--: WindowPlacement = { monitor_connector_name = String, saved_monitor_description = String, screen_w = Number, screen_h = Number, x = Number, y = Number, w = Number, h = Number, visible_fraction = Number, workspace = Optional(String), is_floating = Boolean, is_sticky = Boolean, desktop_name = Optional(String) }
-- x, y: Relative to the screen.
--: ScreenPosition = { monitor_connector_name = String, x = Number, y = Number }
--: WindowDesktopState = { desktop_name = String, workspace = Optional(String), is_floating = Boolean, is_sticky = Boolean }

local function compute_visible_fraction(box, screens)
	--: is(box, WindowBox); is(screens, List(MonitorGeometry))
	--: returns(Number)
	local area = 0
	for _, screen in ipairs(screens) do
		area = area + max(0, min(box.x + box.w, screen.x + screen.w) - max(box.x, screen.x)) * max(0, min(box.y + box.h, screen.y + screen.h) - max(box.y, screen.y))
	end
	return min(1, area / max(1, box.w * box.h))
end

-- Returns the work areas of the screens that the window lies on, relative to its top left corner.
-- own_screen: The one that the desktop assigns the window to. Its work area is included in any case.
function M.list_covered_work_areas(box, screens, own_screen)
	--: is(box, WindowBox); is(screens, List(MonitorGeometry)); is(own_screen, Optional(MonitorGeometry))
	--: returns(List(WindowBox))
	local work_areas = {} --: is(work_areas, List(WindowBox))
	for _, screen in ipairs(screens) do
		local is_covered = box.x < screen.x + screen.w and screen.x < box.x + box.w and box.y < screen.y + screen.h and screen.y < box.y + box.h
		if is_covered or screen == own_screen then
			local work_area = screen.work_area
			work_areas[#work_areas + 1] = { x = work_area.x - box.x, y = work_area.y - box.y, w = work_area.w, h = work_area.h }
		end
	end
	return work_areas
end

-- screen: The one that the window belongs to.
function M.placement_from_box(box, screens, screen, desktop_state)
	--: is(box, WindowBox); is(screens, List(MonitorGeometry)); is(screen, MonitorGeometry); is(desktop_state, WindowDesktopState)
	--: returns(WindowPlacement)
	return { monitor_connector_name = screen.name, saved_monitor_description = screen.monitor_description, screen_w = screen.w, screen_h = screen.h, x = box.x - screen.x, y = box.y - screen.y, w = box.w, h = box.h, visible_fraction = compute_visible_fraction(box, screens), workspace = desktop_state.workspace,
		is_floating = desktop_state.is_floating, is_sticky = desktop_state.is_sticky, desktop_name = desktop_state.desktop_name }
end

-- Returns the placement of a new window with its center at this position, or as close to it as the whole window fits. It needs with_size_if_missing()
-- before it's used.
function M.placement_from_center_position(center_position)
	--: is(center_position, ScreenPosition)
	--: returns(WindowPlacement)
	-- No screen has the size 0, so compute_target_box keeps the window within the work area.
	return { monitor_connector_name = center_position.monitor_connector_name, saved_monitor_description = "", screen_w = 0, screen_h = 0, x = center_position.x, y = center_position.y, w = 0, h = 0, visible_fraction = 1, workspace = nil, is_floating = true, is_sticky = false, desktop_name = nil }
end

-- Sets the size if the placement comes from placement_from_center_position(). Returns others unchanged.
function M.with_size_if_missing(placement, w, h)
	--: is(placement, WindowPlacement); is(w, Number); is(h, Number)
	--: returns(WindowPlacement)
	if placement.w > 0 then return placement end
	return { monitor_connector_name = placement.monitor_connector_name, saved_monitor_description = placement.saved_monitor_description, screen_w = placement.screen_w, screen_h = placement.screen_h, x = floor(placement.x - w / 2), y = floor(placement.y - h / 2), w = w, h = h, visible_fraction = placement.visible_fraction, workspace = placement.workspace,
		is_floating = placement.is_floating, is_sticky = placement.is_sticky, desktop_name = placement.desktop_name }
end

-- Removes the values that are specific to another desktop.
function M.adapt_to_desktop(placement, desktop_name)
	--: is(placement, WindowPlacement); is(desktop_name, String)
	--: returns(WindowPlacement)
	if (placement.desktop_name or desktop_name) == desktop_name then return placement end
	return { monitor_connector_name = placement.monitor_connector_name, saved_monitor_description = placement.saved_monitor_description, screen_w = placement.screen_w, screen_h = placement.screen_h, x = placement.x, y = placement.y, w = placement.w, h = placement.h, visible_fraction = placement.visible_fraction, workspace = nil,
		is_floating = placement.is_floating, is_sticky = false, desktop_name = desktop_name }
end

-- Returns the screen that the window was on, or nil if it isn't connected.
function M.find_screen(placement, screens)
	--: is(placement, WindowPlacement); is(screens, List(MonitorGeometry))
	--: returns(Optional(MonitorGeometry))
	local by_name, by_monitor = nil, nil --: is(by_name, Optional(MonitorGeometry)); is(by_monitor, Optional(MonitorGeometry))
	for _, screen in ipairs(screens) do
		local is_same_monitor = placement.saved_monitor_description ~= "" and screen.monitor_description == placement.saved_monitor_description
		if screen.name == placement.monitor_connector_name then
			if is_same_monitor then return screen end
			by_name = screen
		elseif is_same_monitor and not by_monitor then by_monitor = screen end
	end
	-- Prefer the same monitor on another connector to another monitor on the same connector.
	return by_monitor or by_name
end

-- Returns the exact previous position if the size of the screen hasn't changed. Otherwise fits the window into the work area, and reduces
-- its size if necessary.
function M.compute_target_box(placement, screens, screen)
	--: is(placement, WindowPlacement); is(screens, List(MonitorGeometry)); is(screen, MonitorGeometry)
	--: returns(WindowBox)
	local box = { x = screen.x + placement.x, y = screen.y + placement.y, w = placement.w, h = placement.h } --: is(box, WindowBox)
	-- The user may have moved the window partly off the screen on purpose. Hide no more of it than before.
	if screen.w == placement.screen_w and screen.h == placement.screen_h and compute_visible_fraction(box, screens) >= placement.visible_fraction - 0.01 then return box end
	local work_area = screen.work_area
	local scale = min(1, work_area.w / max(1, box.w), work_area.h / max(1, box.h))
	local w, h = floor(box.w * scale), floor(box.h * scale)
	return { x = max(work_area.x, min(box.x, work_area.x + work_area.w - w)), y = max(work_area.y, min(box.y, work_area.y + work_area.h - h)), w = w, h = h }
end

function M.is_same_placement(placement, other_placement)
	--: is(placement, WindowPlacement); is(other_placement, Optional(WindowPlacement))
	--: returns(Boolean)
	if not other_placement then return false end
	return placement.monitor_connector_name == other_placement.monitor_connector_name and placement.saved_monitor_description == other_placement.saved_monitor_description and placement.screen_w == other_placement.screen_w and placement.screen_h == other_placement.screen_h and placement.x == other_placement.x and placement.y == other_placement.y and placement.w == other_placement.w and placement.h == other_placement.h and placement.visible_fraction == other_placement.visible_fraction
		and placement.workspace == other_placement.workspace and placement.is_floating == other_placement.is_floating and placement.is_sticky == other_placement.is_sticky and placement.desktop_name == other_placement.desktop_name
end

function M.json_from_placement(placement)
	--: is(placement, WindowPlacement)
	--: returns(Json)
	local fields = { screen = placement.monitor_connector_name, about = placement.saved_monitor_description, screen_w = placement.screen_w, screen_h = placement.screen_h, x = placement.x, y = placement.y, w = placement.w, h = placement.h, shows = placement.visible_fraction, workspace = placement.workspace,
		floats = placement.is_floating, is_sticky = placement.is_sticky, desktop = placement.desktop_name } --: is(fields, Map(String, Json))
	return { discriminator = "object", fields = fields }
end

-- Returns nil if the value isn't valid.
function M.placement_from_json(json_value)
	--: is(json_value, Optional(Json))
	--: returns(Optional(WindowPlacement))
	if json_value == nil then return nil end
	local present_value = json_value
	local is_valid, value = pcall(function()
		local fields = argument_validation.expect_fields(present_value)
		local workspace, desktop = fields.workspace, fields.desktop
		local placement = { monitor_connector_name = argument_validation.expect_text(fields.screen), saved_monitor_description = argument_validation.expect_text(fields.about), screen_w = argument_validation.expect_number(fields.screen_w), screen_h = argument_validation.expect_number(fields.screen_h), x = argument_validation.expect_number(fields.x), y = argument_validation.expect_number(fields.y),
			w = argument_validation.expect_number(fields.w), h = argument_validation.expect_number(fields.h), visible_fraction = argument_validation.expect_number(fields.shows), workspace = type(workspace) == "string" and workspace or nil, is_floating = argument_validation.expect_boolean(fields.floats), is_sticky = argument_validation.expect_boolean(fields.is_sticky), desktop_name = type(desktop) == "string" and desktop or nil }
		--: is(placement, WindowPlacement)
		return placement
	end)
	return is_valid and value or nil
end

return M
