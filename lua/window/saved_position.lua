-- The saved position of a window, and where to put it on the current monitors in a later run. For desktops that don't restore positions themselves (xdg-session-management), but provide a way to read and set them.
--
--   placed.out(place) -> JSON; placed.read(json) -> Place, or nil if it isn't valid
--   placed.of(box, screens, on, kind) -> Place: for a window with this box that belongs to screen `on`
--   placed.at(spot) -> Place: for a new window with its middle at this point of a screen, or as near to it as all of it is visible. Its size is the window's own
--   placed.sized(place, w, h) -> the same place for a window of this size, if `place` is one of at()
--   placed.on_desktop(place, name) -> the same without values that are specific to a different desktop
--   placed.screen_of(place, screens) -> the screen it was on, or nil if that no longer exists
--   placed.target(place, screens, on) -> Box: the position on that screen. If the screen hasn't changed, the exact previous one. Otherwise inside its usable area, and smaller if necessary
--
-- All in logical pixels.
local json = require("web.json")
local argument_validation = require("web.argument_validation")

local M = {}

local max, min, floor = math.max, math.min, math.floor

--: local Json = json.Json
--: WindowBox = { x = Number, y = Number, w = Number, h = Number }
-- name: of its connector. about: manufacturer, model and serial number, "" if unknown. work: its area without panels. is_active: the one in use.
--: MonitorGeometry = { name = String, monitor_description = String, x = Number, y = Number, w = Number, h = Number, work_area = WindowBox, is_active = Boolean }
-- x, y: relative to its screen, whose size is screen_w, screen_h. shows: the visible fraction of its area, 0 to 1. w, h: 0 for a place of at(); x, y are then the window's middle. workspace: in the format of `desktop`. is_sticky: on all workspaces of its screen.
--: WindowPlacement = { monitor_connector_name = String, saved_monitor_description = String, screen_w = Number, screen_h = Number, x = Number, y = Number, w = Number, h = Number, visible_fraction = Number, workspace = Optional(String), is_floating = Boolean, is_sticky = Boolean, desktop_name = Optional(String) }
-- screen: the name of its connector. x, y: relative to it.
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

function M.placement_from_box(box, screens, screen, desktop_state)
	--: is(box, WindowBox); is(screens, List(MonitorGeometry)); is(screen, MonitorGeometry); is(desktop_state, WindowDesktopState)
	--: returns(WindowPlacement)
	return { monitor_connector_name = screen.name, saved_monitor_description = screen.monitor_description, screen_w = screen.w, screen_h = screen.h, x = box.x - screen.x, y = box.y - screen.y, w = box.w, h = box.h, visible_fraction = compute_visible_fraction(box, screens), workspace = desktop_state.workspace,
		is_floating = desktop_state.is_floating, is_sticky = desktop_state.is_sticky, desktop_name = desktop_state.desktop_name }
end

function M.placement_from_center_position(center_position)
	--: is(center_position, ScreenPosition)
	--: returns(WindowPlacement)
	-- No screen has this size, so M.target keeps the window within the usable area.
	return { monitor_connector_name = center_position.monitor_connector_name, saved_monitor_description = "", screen_w = 0, screen_h = 0, x = center_position.x, y = center_position.y, w = 0, h = 0, visible_fraction = 1, workspace = nil, is_floating = true, is_sticky = false, desktop_name = nil }
end

function M.with_size(placement, w, h)
	--: is(placement, WindowPlacement); is(w, Number); is(h, Number)
	--: returns(WindowPlacement)
	if placement.w > 0 then return placement end
	return { monitor_connector_name = placement.monitor_connector_name, saved_monitor_description = placement.saved_monitor_description, screen_w = placement.screen_w, screen_h = placement.screen_h, x = floor(placement.x - w / 2), y = floor(placement.y - h / 2), w = w, h = h, visible_fraction = placement.visible_fraction, workspace = placement.workspace,
		is_floating = placement.is_floating, is_sticky = placement.is_sticky, desktop_name = placement.desktop_name }
end

function M.for_desktop(placement, desktop_name)
	--: is(placement, WindowPlacement); is(desktop_name, String)
	--: returns(WindowPlacement)
	if (placement.desktop_name or desktop_name) == desktop_name then return placement end
	return { monitor_connector_name = placement.monitor_connector_name, saved_monitor_description = placement.saved_monitor_description, screen_w = placement.screen_w, screen_h = placement.screen_h, x = placement.x, y = placement.y, w = placement.w, h = placement.h, visible_fraction = placement.visible_fraction, workspace = nil,
		is_floating = placement.is_floating, is_sticky = false, desktop_name = desktop_name }
end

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
	-- Prefer the same monitor on another connector to a different monitor on the same one.
	return by_monitor or by_name
end

function M.compute_target_box(placement, screens, screen)
	--: is(placement, WindowPlacement); is(screens, List(MonitorGeometry)); is(screen, MonitorGeometry)
	--: returns(WindowBox)
	local box = { x = screen.x + placement.x, y = screen.y + placement.y, w = placement.w, h = placement.h } --: is(box, WindowBox)
	-- The user may have moved it partly off the screen on purpose, but don't hide more of it than before.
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

function M.serialize_placement(placement)
	--: is(placement, WindowPlacement)
	--: returns(Json)
	local fields = { screen = placement.monitor_connector_name, about = placement.saved_monitor_description, screen_w = placement.screen_w, screen_h = placement.screen_h, x = placement.x, y = placement.y, w = placement.w, h = placement.h, shows = placement.visible_fraction, workspace = placement.workspace,
		floats = placement.is_floating, is_sticky = placement.is_sticky, desktop = placement.desktop_name } --: is(fields, Map(String, Json))
	return { discriminator = "object", fields = fields }
end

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
