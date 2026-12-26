-- Magnifies most in the middle and less toward the edge, where it meets the content around it, so that everything under it stays visible (Sarkar and Brown, "Graphical fisheye views of graphs", 1992).
-- amount: how many times larger the middle is.
local lenses = require("lens.lens")

local sqrt = math.sqrt

local kind = { id = "fisheye", label = "Fisheye", words = "lens distort zoom", clicks = "through", amount = { first = 3, least = 1.25, most = 8 }, at = function(x, y, r, amount)
	local far = sqrt(x * x + y * y) / r
	local by = far < 1 and 1 / (1 + (amount - 1) * (1 - far)) or 1
	return x * by, y * by
end }
--: is(kind, lenses.Kind)

local M = {}
M.kind = kind

return M
