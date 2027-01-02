-- The vector operation that finds the color of a palette that is closest to a given color. palette: red, green and blue of
-- each color, one byte each. Compiled, it is called as find(palette, color_count, red, green, blue) and returns the index of
-- the color, from 0. The weighted squares of the differences are compared.

local integer_expressions = require("vector_operations.integer_expressions")

-- How much a difference in red, green and blue counts.
local RED_WEIGHT, GREEN_WEIGHT, BLUE_WEIGHT = 2, 4, 1

local function weighted_square_of_difference(weight, wanted_channel, channel_byte_offset)
	--: is(weight, Number); is(wanted_channel, integer_expressions.IntegerExpression); is(channel_byte_offset, Number)
	--: returns(integer_expressions.IntegerExpression)
	local difference = integer_expressions.subtract(wanted_channel, integer_expressions.byte_of_record(channel_byte_offset))
	return integer_expressions.multiply(integer_expressions.constant_integer(weight), integer_expressions.multiply(difference, difference))
end

local red, green, blue = integer_expressions.integer_argument(0, 255), integer_expressions.integer_argument(0, 255), integer_expressions.integer_argument(0, 255)

local closest_palette_color_search = {
	searched_record_byte_count = 3,
	integer_arguments = { red, green, blue },
	compared_value_expression = integer_expressions.add(integer_expressions.add(
		weighted_square_of_difference(RED_WEIGHT, red, 0),
		weighted_square_of_difference(GREEN_WEIGHT, green, 1)),
		weighted_square_of_difference(BLUE_WEIGHT, blue, 2)),
} --: is(closest_palette_color_search, integer_expressions.SmallestValueRecordSearch)

return closest_palette_color_search
