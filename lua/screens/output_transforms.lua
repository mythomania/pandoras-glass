-- How a picture is turned, as wl_output has it (wayland.xml, wl_output.transform): counted counterclockwise, and from 4 mirrored first. GNOME's Mutter counts the same.
--
--   turns.number(shown) -> it; turns.read(number) -> turned, is_mirrored, as screens.screens has them
local screens = require("screens.screens")

local M = {}

local TURNS = { "not", "three quarters", "a half", "a quarter" }
--: is(TURNS, List(screens.ScreenRotation))

function M.transform_from_configuration(shown)
	--: is(shown, screens.ScreenConfiguration)
	--: returns(Number)
	local own = 0
	for i, turn in ipairs(TURNS) do if turn == shown.clockwise_rotation then own = i - 1 end end
	return own + (shown.is_mirrored and 4 or 0)
end

function M.rotation_from_transform(transform)
	--: is(transform, Number)
	--: returns(screens.ScreenRotation, Boolean)
	return TURNS[transform % 4 + 1] or "not", transform >= 4
end

return M
