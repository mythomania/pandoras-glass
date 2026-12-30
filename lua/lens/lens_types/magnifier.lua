-- Makes what lies under it larger, evenly.
local lenses = require("lens.lens")

-- Below 1 there would be nothing to see that isn't larger beside it.
local kind = { id = "magnifier", label = "Magnifier", keywords = "zoom enlarge lens loupe", clicks = "shown", amount_range = { default_amount = 2, min_amount = 1, max_amount = 16 },
	plain = function(amount) return amount end, map_to_content = function(x, y, _, amount) return x / amount, y / amount end }
--: is(kind, lenses.LensType)

local M = {}
M.lens_type = kind

return M
