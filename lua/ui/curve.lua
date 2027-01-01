local M = {}

local max, min = math.max, math.min

local STEPS_PER_SEGMENT = 4

-- Returns a smooth curve through the `count` values after values[start_offset], for spectrums that are drawn as one shape. The values are
-- from 0 to 1, and so is the result. It contains STEPS_PER_SEGMENT values from each to the next, and the last one.
function M.interpolate_catmull_rom(values, start_offset, count)
	--: is(values, List(Number)); is(start_offset, Number); is(count, Number)
	--: returns(List(Number))
	local interpolated_values = {} --: is(interpolated_values, List(Number))
	local function get_value(index)
		--: is(index, Number)
		--: returns(Number)
		return values[start_offset + max(1, min(count, index))] or 0
	end
	for i = 1, count - 1 do
		local previous, start, end_, next_ = get_value(i - 1), get_value(i), get_value(i + 1), get_value(i + 2)
		for step = 0, STEPS_PER_SEGMENT - 1 do
			-- Catmull-Rom spline: at each value, the curve has the slope of the line between its neighbors.
			local fraction = step / STEPS_PER_SEGMENT
			local y = 0.5 * (2 * start + (end_ - previous) * fraction + (2 * previous - 5 * start + 4 * end_ - next_) * fraction * fraction + (3 * start - previous - 3 * end_ + next_) * fraction * fraction * fraction)
			interpolated_values[#interpolated_values + 1] = max(0, min(1, y))
		end
	end
	if count > 0 then interpolated_values[#interpolated_values + 1] = get_value(count) end
	return interpolated_values
end

return M
