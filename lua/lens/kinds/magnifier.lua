-- Makes what lies under it larger, evenly.
local lenses = require("lens.lens")

local M = { id = "magnifier", label = "Magnifier", words = "zoom enlarge lens loupe", clicks = "shown", amount = { first = 2, least = 1.25, most = 16 },
	plain = function(amount) return amount end, at = function(x, y, _, amount) return x / amount, y / amount end }
--: is(M, lenses.Kind)

return M
