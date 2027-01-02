-- Converts the rotation and mirroring of a screen from and to wl_output.transform (wayland.xml), which GNOME's Mutter uses as well. It
-- counts quarter turns counterclockwise, and adds 4 if the content is mirrored before the rotation.
local screens = require("screens.screens")

local M = {}

local CLOCKWISE_ROTATIONS = { "not", "three quarters", "a half", "a quarter" } --: is(CLOCKWISE_ROTATIONS, List(screens.ScreenRotation))

function M.transform_from_configuration(configuration)
	--: is(configuration, screens.ScreenOn)
	--: returns(Number)
	local transform = 0
	for index, clockwise_rotation in ipairs(CLOCKWISE_ROTATIONS) do
		if clockwise_rotation == configuration.clockwise_rotation then transform = index - 1 end
	end
	return transform + (configuration.is_mirrored and 4 or 0)
end

-- Returns the clockwise rotation and whether the content is mirrored.
function M.rotation_from_transform(transform)
	--: is(transform, Number)
	--: returns(screens.ScreenRotation, Boolean)
	return CLOCKWISE_ROTATIONS[transform % 4 + 1] or "not", transform >= 4
end

return M
