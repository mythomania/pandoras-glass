-- The language in which a vector operation is written: expressions over whole numbers, and what is done with the value of such
-- an expression for each record of an array of bytes. An operation is plain data. A compiler (vector_operation_interface.lua)
-- generates a function from it, as plain Lua or as vector instructions.
--
-- Nothing here says how many records a processor handles at once, so that a wider instruction set needs no other operations.
--
-- The arithmetic is that of whole numbers: vector_operation_analysis.lua refuses an operation in which some value might not fit into
-- 32 bits, so there is no overflow that the versions could treat differently.
--
--   constant_integer(value), integer_argument(least_value, greatest_value), byte_of_record(byte_offset) -> an expression
--   add(left, right), subtract(left, right), multiply(left, right) -> an expression
--
-- An argument is a number that the generated function is called with. A call with one that isn't a whole number in its range
-- raises an error.
--
-- An operation:
--   SmallestValueRecordSearch: the index, from 0, of the record for which compared_value_expression is smallest, the first of several with
--     that value, and 0 if there are no records. Its function is called as
--     find(records, record_count, ...integer_arguments in their order). searched_record_byte_count: 1 to 4. The value has
--     to be below 2^31 - 1.

-- constant_integer_value: of a constant. argument_least_value, argument_greatest_value: of an argument. record_byte_offset: of a
-- byte of the record. The others are 0. The operands are those of add, subtract and multiply.
--: IntegerOperation = OneOf("constant", "argument", "record_byte", "add", "subtract", "multiply")
--: IntegerExpression = { integer_operation = IntegerOperation, constant_integer_value = Number, argument_least_value = Number, argument_greatest_value = Number, record_byte_offset = Number, left_operand_expression = Optional(IntegerExpression), right_operand_expression = Optional(IntegerExpression) }
--: SmallestValueRecordSearch = { searched_record_byte_count = Number, integer_arguments = List(IntegerExpression), compared_value_expression = IntegerExpression }

local integer_expressions = {}

local function create_expression(integer_operation, constant_integer_value, argument_least_value, argument_greatest_value, record_byte_offset, left_operand_expression, right_operand_expression)
	--: is(integer_operation, IntegerOperation); is(constant_integer_value, Number); is(argument_least_value, Number); is(argument_greatest_value, Number); is(record_byte_offset, Number); is(left_operand_expression, Optional(IntegerExpression)); is(right_operand_expression, Optional(IntegerExpression))
	--: returns(IntegerExpression)
	return { integer_operation = integer_operation, constant_integer_value = constant_integer_value, argument_least_value = argument_least_value, argument_greatest_value = argument_greatest_value, record_byte_offset = record_byte_offset, left_operand_expression = left_operand_expression, right_operand_expression = right_operand_expression }
end

function integer_expressions.constant_integer(value)
	--: is(value, Number)
	--: returns(IntegerExpression)
	return create_expression("constant", value, 0, 0, 0, nil, nil)
end

function integer_expressions.integer_argument(least_value, greatest_value)
	--: is(least_value, Number); is(greatest_value, Number)
	--: returns(IntegerExpression)
	return create_expression("argument", 0, least_value, greatest_value, 0, nil, nil)
end

function integer_expressions.byte_of_record(byte_offset)
	--: is(byte_offset, Number)
	--: returns(IntegerExpression)
	return create_expression("record_byte", 0, 0, 0, byte_offset, nil, nil)
end

function integer_expressions.add(left_operand, right_operand)
	--: is(left_operand, IntegerExpression); is(right_operand, IntegerExpression)
	--: returns(IntegerExpression)
	return create_expression("add", 0, 0, 0, 0, left_operand, right_operand)
end

function integer_expressions.subtract(left_operand, right_operand)
	--: is(left_operand, IntegerExpression); is(right_operand, IntegerExpression)
	--: returns(IntegerExpression)
	return create_expression("subtract", 0, 0, 0, 0, left_operand, right_operand)
end

function integer_expressions.multiply(left_operand, right_operand)
	--: is(left_operand, IntegerExpression); is(right_operand, IntegerExpression)
	--: returns(IntegerExpression)
	return create_expression("multiply", 0, 0, 0, 0, left_operand, right_operand)
end

return integer_expressions
