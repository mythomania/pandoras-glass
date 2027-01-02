-- The implementation of vector_operation_interface.lua without vector instructions, for every processor, and for processes
-- that may not run new machine code. It generates Lua source, which LuaJIT compiles like any other.

local vector_operation_analysis = require("vector_operations.vector_operation_analysis")
local record_search_lua_source = require("vector_operations.record_search_lua_source")
local vector_operation_interface = require("vector_operations.vector_operation_interface")
--: local integer_expressions = require("vector_operations.integer_expressions")
local memories = require("bind.memory")

-- load_plain_lua_search_function_factory(source) -> what the chunk `source` returns.
--: PlainSearchFunctionFactory = Function({ memories.FindByteMemoryAddress }, { vector_operation_interface.SmallestValueRecordSearchFunction })
--: PlainLuaCompilerDependencies = { find_byte_memory_address = memories.FindByteMemoryAddress, load_plain_lua_search_function_factory = Function({ String }, { PlainSearchFunctionFactory }) }
--: extends(PlainLuaCompilerDependencies, memories.ByteMemoryAddressFinder)

local OPERATOR_SYMBOLS = { add = " + ", subtract = " - ", multiply = " * " }

local plain_lua_vector_operation_compiler = {}

function plain_lua_vector_operation_compiler.create_plain_lua_vector_operation_compiler(dependencies)
	--: is(dependencies, PlainLuaCompilerDependencies)
	--: returns(vector_operation_interface.VectorOperationCompiler)
	return { compile_smallest_value_record_search = function(record_search)
		local analyzed_search = vector_operation_analysis.analyze_smallest_value_record_search(record_search)
		local lines = {
			"local best_index, best_value = 0, 2147483647",
			"for record_index = 0, record_count - 1 do",
			"local record_offset = record_index * " .. ("%d"):format(analyzed_search.bytes_per_record),
		}
		for position, instruction in ipairs(analyzed_search.value_instructions) do
			local value
			local computed_by, immediate_number = instruction.computed_by, ("%d"):format(instruction.immediate_number)
			if computed_by == "constant" then
				value = "(" .. immediate_number .. ")"
			elseif computed_by == "argument" then
				value = "argument_" .. immediate_number
			elseif computed_by == "record_byte" then
				value = "records_address[record_offset + " .. immediate_number .. "]"
			else
				value = "value_" .. instruction.left_value_position .. (OPERATOR_SYMBOLS[computed_by] or "") .. "value_" .. instruction.right_value_position
			end
			lines[#lines + 1] = "local value_" .. position .. " = " .. value
		end
		lines[#lines + 1] = "if value_" .. analyzed_search.compared_value_position .. " < best_value then best_index, best_value = record_index, value_" .. analyzed_search.compared_value_position .. " end"
		lines[#lines + 1] = "end"
		lines[#lines + 1] = "return best_index"
		local create = dependencies.load_plain_lua_search_function_factory(record_search_lua_source.build(analyzed_search, "", lines))
		return create(dependencies.find_byte_memory_address)
	end }
end

return plain_lua_vector_operation_compiler
