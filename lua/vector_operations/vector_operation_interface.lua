-- Generates functions from vector operations (integer_expressions.lua). There are two implementations,
-- plain_lua_vector_operation_compiler.lua and sse2_vector_operation_compiler.lua. Their functions return the same results and raise the same errors. The
-- composition root chooses one at startup.
--
-- The functions only read the records that they are handed, whatever they are called with: records is memory of bytes
-- (bind/memory.lua), and a record_count that doesn't fit into it raises an error.

--: local integer_expressions = require("vector_operations.integer_expressions")
--: local memories = require("bind.memory")

-- find(records, record_count, ...integer_arguments) -> the index of a record, see SmallestValueRecordSearch.
--: SmallestValueRecordSearchFunction = Function({ memories.View, Number, Rest(Number) }, { Number })

local VectorOperationCompiler = {} --: is_interface(VectorOperationCompiler)
function VectorOperationCompiler.compile_smallest_value_record_search(record_search)
	--: is(record_search, integer_expressions.SmallestValueRecordSearch)
	--: returns(SmallestValueRecordSearchFunction)
end

-- What has a compiler to hand on: the computer, and what it is made from.
return { VectorOperationCompiler = VectorOperationCompiler }
