-- How many cells of a terminal a character takes.
--
--   width.of(cp) -> 0, 1 or 2, and whether it can belong to the character before it (UAX #29)
local data = require("unicode.width_data")

local M = {}

local floor = math.floor
local starts, values = data.starts, data.values

local known = {}
--: is(known, Map(Number, Number))

local function lookup(cp)
	local low, high = 1, #starts
	while low < high do
		local middle = floor((low + high + 1) / 2)
		local start = starts[middle]
		if start and start <= cp then low = middle else high = middle - 1 end
	end
	return values[low] or 1
end

function M.get_cell_width(cp)
	--: is(cp, Number)
	--: returns(Number, Boolean)
	local value = known[cp]
	if not value then
		value = lookup(cp)
		known[cp] = value
	end
	return value % 4, value >= 4
end

return M
