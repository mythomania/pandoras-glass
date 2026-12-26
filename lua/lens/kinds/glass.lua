-- A piece of glass that is flat in the middle, with a rounded edge that bends what is under it, up to a reflection of the inside.
-- amount: how far the outermost edge looks inward, as a part of the radius.
local lenses = require("lens.lens")

local sqrt = math.sqrt

-- Up to where it's flat, as a part of the radius.
local FLAT = 0.6

local kind = { id = "glass", label = "Glass", words = "lens distort refraction bevel", clicks = "through", amount = { first = 0.4, least = 0.1, most = 0.9 }, at = function(x, y, r, amount)
	local far = sqrt(x * x + y * y) / r
	if far <= FLAT then return x, y end
	local steep = (far - FLAT) / (1 - FLAT)
	local by = 1 - amount * steep * steep * steep / far
	return x * by, y * by
end, draw = function(on, x, y, r)
	-- Light from the top left.
	on:shape({ x = x - r, y = y - r, w = 2 * r, h = 2 * r, round = r }, { kind = "linear", x0 = x - r * 0.7, y0 = y - r * 0.7, x1 = x + r * 0.7, y1 = y + r * 0.7,
		stops = { { 0, 0x40ffffff }, { 0.35, 0x08ffffff }, { 0.7, 0x00ffffff }, { 1, 0x28ffffff } } })
end }
--: is(kind, lenses.Kind)

local M = {}
M.kind = kind

return M
