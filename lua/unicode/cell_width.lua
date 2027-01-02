-- The width of characters in the cells of a terminal.
local data = require("unicode.cell_width_data")

local M = {}

local floor = math.floor
local starts, values = data.starts, data.values

local value_cache = {}
--: is(value_cache, Map(Number, Number))

local function find_value(code_point)
	--: is(code_point, Number)
	--: returns(Number)
	local low, high = 1, #starts
	while low < high do
		local middle = floor((low + high + 1) / 2)
		local start = starts[middle]
		if start and start <= code_point then low = middle else high = middle - 1 end
	end
	return values[low] or 1
end

-- Returns the width in cells, 0, 1 or 2, and whether the code point can be part of the same grapheme cluster as the one before it (UAX
-- #29).
function M.get_cell_width(code_point)
	--: is(code_point, Number)
	--: returns(Number, Boolean)
	local value = value_cache[code_point]
	if not value then
		value = find_value(code_point)
		value_cache[code_point] = value
	end
	return value % 4, value >= 4
end

return M
