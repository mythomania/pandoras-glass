-- How a picture is turned, as wl_output has it (wayland.xml, wl_output.transform): counted counterclockwise, and from 4 mirrored first. GNOME's Mutter counts the same.
--
--   turns.number(shown) -> it; turns.read(number) -> turned, is_mirrored, as screens.screens has them
local screens = require("screens.screens")

local M = {}

local ROTATION_BY_QUARTER_TURNS_COUNTERCLOCKWISE = { "not", "three quarters", "a half", "a quarter" }
--: is(ROTATION_BY_QUARTER_TURNS_COUNTERCLOCKWISE, List(screens.ScreenRotation))

function M.transform_from_configuration(configuration)
	--: is(configuration, screens.ScreenConfiguration)
	--: returns(Number)
	local quarter_turns = 0
	for index, rotation in ipairs(ROTATION_BY_QUARTER_TURNS_COUNTERCLOCKWISE) do if rotation == configuration.clockwise_rotation then quarter_turns = index - 1 end end
	return quarter_turns + (configuration.is_mirrored and 4 or 0)
end

function M.rotation_from_transform(transform)
	--: is(transform, Number)
	--: returns(screens.ScreenRotation, Boolean)
	return ROTATION_BY_QUARTER_TURNS_COUNTERCLOCKWISE[transform % 4 + 1] or "not", transform >= 4
end

return M
