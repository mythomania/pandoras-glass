-- A smooth curve through heights, for what draws a spectrum as one shape in a window and in a page.
--
--   curve.through(values, from, count) -> heights: through the `count` heights from 0 to 1 that begin after values[from]: STEPS heights from each to the next,
--     and the last one; never outside 0 to 1
local M = {}

local max, min = math.max, math.min

local STEPS_PER_SEGMENT = 4

function M.interpolate_catmull_rom(values, start_offset, count)
	--: is(values, List(Number)); is(start_offset, Number); is(count, Number)
	--: returns(List(Number))
	local out = {} --: is(out, List(Number))
	local function at(i)
		--: is(i, Number)
		--: returns(Number)
		return values[start_offset + max(1, min(count, i))] or 0
	end
	for i = 1, count - 1 do
		local before, a, b, after = at(i - 1), at(i), at(i + 1), at(i + 2)
		for step = 0, STEPS_PER_SEGMENT - 1 do
			-- Catmull-Rom: through a and b, as steep at each as the line between its neighbors.
			local t = step / STEPS_PER_SEGMENT
			local y = 0.5 * (2 * a + (b - before) * t + (2 * before - 5 * a + 4 * b - after) * t * t + (3 * a - before - 3 * b + after) * t * t * t)
			out[#out + 1] = max(0, min(1, y))
		end
	end
	if count > 0 then out[#out + 1] = at(count) end
	return out
end

return M
