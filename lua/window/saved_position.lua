-- The saved position of a window, and where to restore it on the current screens. For desktops that provide a way to read and set window
-- positions, but don't restore them themselves (xdg-session-management).
-- All values are in logical pixels.
local display_list = require("draw.display_list")
local json = require("web.json")
local argument_validation = require("web.json_validation")

local M = {}

local max, min, floor = math.max, math.min, math.floor

--: local Json = json.Json
--: local LogicalRect = display_list.LogicalRect
-- name: The name of the connector. monitor_description: Manufacturer, model and serial number, "" if unknown. work_area: The area without
-- panels. is_active: The screen that is in use.
--: MonitorGeometry = { name = String, monitor_description = String, x = Number, y = Number, width = Number, height = Number, work_area = LogicalRect, is_active = Boolean }
-- x, y: Relative to the screen, whose size was screen_width, screen_height.
-- width, height: 0 for a new window whose size isn't known yet. x, y are the window's center then.
-- visible_fraction: The fraction of the window's area that was visible, 0 to 1.
-- workspace: In the format of the desktop `desktop_name`.
-- is_sticky: The window is on all workspaces of its screen.
--: WindowPlacement = { monitor_connector_name = String, saved_monitor_description = String, screen_width = Number, screen_height = Number, x = Number, y = Number, width = Number, height = Number, visible_fraction = Number, workspace = Optional(String), is_floating = Boolean, is_sticky = Boolean, desktop_name = Optional(String) }
-- x, y: Relative to the screen.
--: ScreenPosition = { monitor_connector_name = String, x = Number, y = Number }
--: WindowDesktopState = { desktop_name = String, workspace = Optional(String), is_floating = Boolean, is_sticky = Boolean }

local function compute_visible_fraction(box, screens)
	--: is(box, LogicalRect); is(screens, List(MonitorGeometry))
	--: returns(Number)
	local area = 0
	for _, screen in ipairs(screens) do
		area = area + max(0, min(box.x + box.width, screen.x + screen.width) - max(box.x, screen.x)) * max(0, min(box.y + box.height, screen.y + screen.height) - max(box.y, screen.y))
	end
	return min(1, area / max(1, box.width * box.height))
end

-- Returns the work areas of the screens that the window lies on, relative to its top left corner.
-- own_screen: The one that the desktop assigns the window to. Its work area is included in any case.
function M.list_covered_work_areas(box, screens, own_screen)
	--: is(box, LogicalRect); is(screens, List(MonitorGeometry)); is(own_screen, Optional(MonitorGeometry))
	--: returns(List(LogicalRect))
	local work_areas = {} --: is(work_areas, List(LogicalRect))
	for _, screen in ipairs(screens) do
		local is_covered = box.x < screen.x + screen.width and screen.x < box.x + box.width and box.y < screen.y + screen.height and screen.y < box.y + box.height
		if is_covered or screen == own_screen then
			local work_area = screen.work_area
			work_areas[#work_areas + 1] = { x = work_area.x - box.x, y = work_area.y - box.y, width = work_area.width, height = work_area.height }
		end
	end
	return work_areas
end

-- screen: The one that the window belongs to.
function M.placement_from_box(box, screens, screen, desktop_state)
	--: is(box, LogicalRect); is(screens, List(MonitorGeometry)); is(screen, MonitorGeometry); is(desktop_state, WindowDesktopState)
	--: returns(WindowPlacement)
	return { monitor_connector_name = screen.name, saved_monitor_description = screen.monitor_description, screen_width = screen.width, screen_height = screen.height, x = box.x - screen.x, y = box.y - screen.y, width = box.width, height = box.height, visible_fraction = compute_visible_fraction(box, screens), workspace = desktop_state.workspace,
		is_floating = desktop_state.is_floating, is_sticky = desktop_state.is_sticky, desktop_name = desktop_state.desktop_name }
end

-- Returns the placement of a new window with its center at this position, or as close to it as the whole window fits. It needs
-- with_size_if_missing() before it's used.
function M.placement_from_center_position(center_position)
	--: is(center_position, ScreenPosition)
	--: returns(WindowPlacement)
	-- No screen has the size 0, so compute_target_box keeps the window within the work area.
	return { monitor_connector_name = center_position.monitor_connector_name, saved_monitor_description = "", screen_width = 0, screen_height = 0, x = center_position.x, y = center_position.y, width = 0, height = 0, visible_fraction = 1, workspace = nil, is_floating = true, is_sticky = false, desktop_name = nil }
end

-- Sets the size if the placement comes from placement_from_center_position(). Returns others unchanged.
function M.with_size_if_missing(placement, width, height)
	--: is(placement, WindowPlacement); is(width, Number); is(height, Number)
	--: returns(WindowPlacement)
	if placement.width > 0 then return placement end
	return { monitor_connector_name = placement.monitor_connector_name, saved_monitor_description = placement.saved_monitor_description, screen_width = placement.screen_width, screen_height = placement.screen_height, x = floor(placement.x - width / 2), y = floor(placement.y - height / 2), width = width, height = height, visible_fraction = placement.visible_fraction, workspace = placement.workspace,
		is_floating = placement.is_floating, is_sticky = placement.is_sticky, desktop_name = placement.desktop_name }
end

-- Removes the values that are specific to another desktop.
function M.adapt_to_desktop(placement, desktop_name)
	--: is(placement, WindowPlacement); is(desktop_name, String)
	--: returns(WindowPlacement)
	if (placement.desktop_name or desktop_name) == desktop_name then return placement end
	return { monitor_connector_name = placement.monitor_connector_name, saved_monitor_description = placement.saved_monitor_description, screen_width = placement.screen_width, screen_height = placement.screen_height, x = placement.x, y = placement.y, width = placement.width, height = placement.height, visible_fraction = placement.visible_fraction, workspace = nil,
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
	--: returns(LogicalRect)
	local box = { x = screen.x + placement.x, y = screen.y + placement.y, width = placement.width, height = placement.height } --: is(box, LogicalRect)
	-- The user may have moved the window partly off the screen on purpose. Hide no more of it than before.
	if screen.width == placement.screen_width and screen.height == placement.screen_height and compute_visible_fraction(box, screens) >= placement.visible_fraction - 0.01 then return box end
	local work_area = screen.work_area
	local scale = min(1, work_area.width / max(1, box.width), work_area.height / max(1, box.height))
	local width, height = floor(box.width * scale), floor(box.height * scale)
	return { x = max(work_area.x, min(box.x, work_area.x + work_area.width - width)),
		y = max(work_area.y, min(box.y, work_area.y + work_area.height - height)), width = width, height = height }
end

function M.is_same_placement(placement, other_placement)
	--: is(placement, WindowPlacement); is(other_placement, Optional(WindowPlacement))
	--: returns(Boolean)
	if not other_placement then return false end
	return placement.monitor_connector_name == other_placement.monitor_connector_name and placement.saved_monitor_description == other_placement.saved_monitor_description and placement.screen_width == other_placement.screen_width and placement.screen_height == other_placement.screen_height and placement.x == other_placement.x and placement.y == other_placement.y and placement.width == other_placement.width and placement.height == other_placement.height and placement.visible_fraction == other_placement.visible_fraction
		and placement.workspace == other_placement.workspace and placement.is_floating == other_placement.is_floating and placement.is_sticky == other_placement.is_sticky and placement.desktop_name == other_placement.desktop_name
end

function M.json_from_placement(placement)
	--: is(placement, WindowPlacement)
	--: returns(Json)
	local fields = { screen = placement.monitor_connector_name, about = placement.saved_monitor_description, screen_w = placement.screen_width, screen_h = placement.screen_height, x = placement.x, y = placement.y, w = placement.width, h = placement.height, shows = placement.visible_fraction, workspace = placement.workspace,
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
		local placement = { monitor_connector_name = argument_validation.expect_text(fields.screen), saved_monitor_description = argument_validation.expect_text(fields.about), screen_width = argument_validation.expect_number(fields.screen_w), screen_height = argument_validation.expect_number(fields.screen_h), x = argument_validation.expect_number(fields.x), y = argument_validation.expect_number(fields.y),
			width = argument_validation.expect_number(fields.w), height = argument_validation.expect_number(fields.h), visible_fraction = argument_validation.expect_number(fields.shows), workspace = type(workspace) == "string" and workspace or nil, is_floating = argument_validation.expect_boolean(fields.floats), is_sticky = argument_validation.expect_boolean(fields.is_sticky), desktop_name = type(desktop) == "string" and desktop or nil }
		--: is(placement, WindowPlacement)
		return placement
	end)
	return is_valid and value or nil
end

return M
