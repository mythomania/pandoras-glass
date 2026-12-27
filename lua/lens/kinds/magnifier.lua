-- Makes what lies under it larger, evenly.
local lenses = require("lens.lens")

-- Below 1 there would be nothing to see that isn't larger beside it.
local kind = { id = "magnifier", label = "Magnifier", words = "zoom enlarge lens loupe", clicks = "shown", amount = { first = 2, least = 1, most = 16 },
	plain = function(amount) return amount end, at = function(x, y, _, amount) return x / amount, y / amount end }
--: is(kind, lenses.Kind)

local M = {}
M.kind = kind

return M
