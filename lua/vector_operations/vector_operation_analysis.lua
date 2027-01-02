-- Checks an operation and turns its expression into a list of instructions in which operands come before what uses them, with
-- the range of each value. Both compilers generate code from this list.
--
-- Everything that a compiler relies on for memory safety or equal results is checked here, on copies, whatever the operation
-- was made with.

local integer_expressions = require("vector_operations.integer_expressions")

-- computed_by: how the value is computed. immediate_number: the value of a constant, the position of an argument, or the offset
-- of a byte of the record; 0 for arithmetic. left_value_position, right_value_position: the operands of arithmetic, as positions
-- in the list, and 0 otherwise. checked_arguments: copies of the operation's arguments.
--: ValueInstruction = { computed_by = integer_expressions.IntegerOperation, immediate_number = Number, left_value_position = Number, right_value_position = Number, least_possible_value = Number, greatest_possible_value = Number }
--: AnalyzedRecordSearch = { bytes_per_record = Number, checked_arguments = List(integer_expressions.IntegerExpression), value_instructions = List(ValueInstruction), compared_value_position = Number }

local SMALLEST_INT32, GREATEST_INT32 = -2 ^ 31, 2 ^ 31 - 1
-- So that the locals of the generated Lua and the stack frame of the machine code stay within their limits.
local MOST_INSTRUCTIONS, MOST_ARGUMENTS, MOST_RECORD_BYTES = 150, 16, 4

local function whole_number_between(value, least_value, greatest_value, name)
	--: is(value, Number); is(least_value, Number); is(greatest_value, Number); is(name, String)
	--: returns(Number)
	if not (value >= least_value and value <= greatest_value and value % 1 == 0) then
		error(name .. " has to be a whole number from " .. ("%.17g"):format(least_value) .. " to " .. ("%.17g"):format(greatest_value) .. ", not " .. ("%.17g"):format(value), 0)
	end
	-- Turns -0 into 0.
	return value + 0
end

local vector_operation_analysis = {}

function vector_operation_analysis.analyze_smallest_value_record_search(record_search)
	--: is(record_search, integer_expressions.SmallestValueRecordSearch)
	--: returns(AnalyzedRecordSearch)
	local bytes_per_record = whole_number_between(record_search.searched_record_byte_count, 1, MOST_RECORD_BYTES, "searched_record_byte_count")
	local checked_arguments = {} --: is(checked_arguments, List(integer_expressions.IntegerExpression))
	local argument_positions = {} --: is(argument_positions, Map(integer_expressions.IntegerExpression, Number))
	for position, argument in ipairs(record_search.integer_arguments) do
		if position > MOST_ARGUMENTS then error("an operation has at most " .. MOST_ARGUMENTS .. " arguments", 0) end
		local least_value = whole_number_between(argument.argument_least_value, SMALLEST_INT32, GREATEST_INT32, "the least value of an argument")
		local greatest_value = whole_number_between(argument.argument_greatest_value, least_value, GREATEST_INT32, "the greatest value of an argument")
		checked_arguments[position] = integer_expressions.integer_argument(least_value, greatest_value)
		argument_positions[argument] = position
	end

	local value_instructions = {} --: is(value_instructions, List(ValueInstruction))
	local position_by_key = {} --: is(position_by_key, Map(String, Number))
	local position_by_expression = {} --: is(position_by_expression, Map(integer_expressions.IntegerExpression, Number))
	-- Equal instructions are computed once.
	local function append_instruction(computed_by, immediate_number, left_value_position, right_value_position, least_possible_value, greatest_possible_value)
		--: is(computed_by, integer_expressions.IntegerOperation); is(immediate_number, Number); is(left_value_position, Number); is(right_value_position, Number); is(least_possible_value, Number); is(greatest_possible_value, Number)
		--: returns(Number)
		local key = computed_by .. " " .. ("%d"):format(immediate_number) .. " " .. left_value_position .. " " .. right_value_position
		local known = position_by_key[key]
		if known then return known end
		if not (least_possible_value >= SMALLEST_INT32 and greatest_possible_value <= GREATEST_INT32) then
			error("a value of the operation might not fit into 32 bits: it can be from " .. ("%.17g"):format(least_possible_value) .. " to " .. ("%.17g"):format(greatest_possible_value), 0)
		end
		if #value_instructions >= MOST_INSTRUCTIONS then error("an operation has at most " .. MOST_INSTRUCTIONS .. " different values", 0) end
		value_instructions[#value_instructions + 1] = { computed_by = computed_by, immediate_number = immediate_number, left_value_position = left_value_position, right_value_position = right_value_position, least_possible_value = least_possible_value, greatest_possible_value = greatest_possible_value }
		position_by_key[key] = #value_instructions
		return #value_instructions
	end
	local depth = 0
	local function visit(expression)
		--: is(expression, integer_expressions.IntegerExpression)
		--: returns(Number)
		local known = position_by_expression[expression]
		if known then return known end
		local operation, position = expression.integer_operation, 0
		if operation == "constant" then
			local value = whole_number_between(expression.constant_integer_value, SMALLEST_INT32, GREATEST_INT32, "a constant")
			position = append_instruction(operation, value, 0, 0, value, value)
		elseif operation == "argument" then
			local argument_position = argument_positions[expression]
			local argument = argument_position and checked_arguments[argument_position]
			if not argument_position or not argument then error("the operation uses an argument that isn't in integer_arguments", 0) end
			position = append_instruction(operation, argument_position, 0, 0, argument.argument_least_value, argument.argument_greatest_value)
		elseif operation == "record_byte" then
			local offset = whole_number_between(expression.record_byte_offset, 0, bytes_per_record - 1, "a byte offset in a record")
			position = append_instruction(operation, offset, 0, 0, 0, 255)
		else
			local left_expression, right_expression = expression.left_operand_expression, expression.right_operand_expression
			if not left_expression or not right_expression then error("an operand is missing", 0) end
			depth = depth + 1
			if depth > MOST_INSTRUCTIONS then error("the expression of the operation is nested too deeply", 0) end
			local left, right = visit(left_expression), visit(right_expression)
			depth = depth - 1
			local one, other = value_instructions[left], value_instructions[right]
			if not one or not other then error("an operand is missing", 0) end
			local least_value, greatest_value = 0, 0
			if operation == "add" then
				least_value, greatest_value = one.least_possible_value + other.least_possible_value, one.greatest_possible_value + other.greatest_possible_value
			elseif operation == "subtract" then
				least_value, greatest_value = one.least_possible_value - other.greatest_possible_value, one.greatest_possible_value - other.least_possible_value
			elseif operation == "multiply" then
				local low_by_low, low_by_high = one.least_possible_value * other.least_possible_value, one.least_possible_value * other.greatest_possible_value
				local high_by_low, high_by_high = one.greatest_possible_value * other.least_possible_value, one.greatest_possible_value * other.greatest_possible_value
				least_value, greatest_value = math.min(low_by_low, low_by_high, high_by_low, high_by_high), math.max(low_by_low, low_by_high, high_by_low, high_by_high)
			else
				error("there is no such operation", 0)
			end
			position = append_instruction(operation, 0, left, right, least_value, greatest_value)
		end
		position_by_expression[expression] = position
		return position
	end

	local compared_value_position = visit(record_search.compared_value_expression)
	local compared = value_instructions[compared_value_position]
	-- The greatest 32-bit number stands for "no record".
	if not compared or compared.greatest_possible_value >= GREATEST_INT32 then error("compared_value_expression has to be below 2^31 - 1", 0) end
	return { bytes_per_record = bytes_per_record, checked_arguments = checked_arguments, value_instructions = value_instructions, compared_value_position = compared_value_position }
end

return vector_operation_analysis
