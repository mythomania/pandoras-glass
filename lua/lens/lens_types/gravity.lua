-- A black hole in front of the content: its light is bent around a point mass, so what is behind that shows as a ring (the lens equation of a point mass, u = r - E^2 / r, with E the radius of the Einstein ring).
-- The deflection fades out toward the edge, where it meets the content around it.
-- amount: the radius E, as a part of the lens's.
local lenses = require("lens.lens")

local max, sqrt = math.max, math.sqrt

-- The dark disk, as a part of E. Inside it the content isn't visible.
local DARK = 0.45

local kind = { id = "gravity", label = "Black hole", keywords = "gravitational lens gravity distort einstein ring space", clicks = "through", amount_range = { default_amount = 0.45, min_amount = 0.15, max_amount = 0.8 }, map_to_content = function(x, y, r, amount)
	local far = sqrt(x * x + y * y)
	if far >= r or far == 0 then return x, y end
	local ring, from = amount * r, max(far, amount * r * DARK * 0.9)
	local by = (from - ring * ring * (1 / from - from / (r * r))) / far
	return x * by, y * by
end, draw = function(on, x, y, r, amount)
	local dark = amount * r * DARK
	on:shape({ x = x - dark, y = y - dark, width = 2 * dark, height = 2 * dark, corner_radius = dark }, 0xff000000)
end }
--: is(kind, lenses.LensType)

local M = {}
M.lens_type = kind

return M
