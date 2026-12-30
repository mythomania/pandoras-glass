-- Magnifies most in the middle and less toward the edge, where it meets the content around it, so that everything under it stays visible (Sarkar and Brown, "Graphical fisheye views of graphs", 1992).
-- amount: how many times larger the middle is.
local lenses = require("lens.lens")

local sqrt = math.sqrt

local kind = { id = "fisheye", label = "Fisheye", keywords = "lens distort zoom", clicks = "through", amount_range = { default_amount = 3, min_amount = 1.25, max_amount = 8 }, map_to_content = function(x, y, r, amount)
	local far = sqrt(x * x + y * y) / r
	local by = far < 1 and 1 / (1 + (amount - 1) * (1 - far)) or 1
	return x * by, y * by
end }
--: is(kind, lenses.LensType)

local M = {}
M.lens_type = kind

return M
