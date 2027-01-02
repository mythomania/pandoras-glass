-- The implementation of vector_operation_interface.lua with SSE2, which every x86-64 processor has. The composition root only
-- chooses it in a process that may run new machine code.

local vector_operation_analysis = require("vector_operations.vector_operation_analysis")
local record_search_lua_source = require("vector_operations.record_search_lua_source")
local sse2_record_search_code = require("vector_operations.sse2_record_search_code")
local vector_operation_interface = require("vector_operations.vector_operation_interface")
local memories = require("bind.memory")
--: local search_code_types = require("vector_operations.sse2_record_search_code")

-- See bind/raw_executable_memory.lua. load_search_code(machine_code) -> the function in it, or nil if the system refuses to make
-- memory executable. create_int32_array(count) -> an array for its arguments.
--: LoadedSearchCode = { loaded_search_code_is_opaque = Boolean }
--: Int32Array = { int32_array_is_opaque = Boolean }
--: ExecutableMemory = { load_search_code = Function({ String }, { Optional(LoadedSearchCode) }), create_int32_array = Function({ Number }, { Int32Array }) }
--: Sse2SearchFunctionFactory = Function({ memories.FindByteMemoryAddress, LoadedSearchCode, Int32Array }, { vector_operation_interface.SmallestValueRecordSearchFunction })
--: Sse2CompilerDependencies = { find_byte_memory_address = memories.FindByteMemoryAddress, load_sse2_search_function_factory = Function({ String }, { Sse2SearchFunctionFactory }), executable_memory = ExecutableMemory, machine_code_calling_convention = search_code_types.CallingConvention }
--: extends(Sse2CompilerDependencies, memories.ByteMemoryAddressFinder)

local sse2_vector_operation_compiler = {}

function sse2_vector_operation_compiler.create_sse2_vector_operation_compiler(dependencies)
	--: is(dependencies, Sse2CompilerDependencies)
	--: returns(vector_operation_interface.VectorOperationCompiler)
	return { compile_smallest_value_record_search = function(record_search)
		local analyzed_search = vector_operation_analysis.analyze_smallest_value_record_search(record_search)
		local machine_code = sse2_record_search_code.assemble_smallest_value_record_search(analyzed_search, dependencies.machine_code_calling_convention)
		local search_code = dependencies.executable_memory.load_search_code(machine_code)
		if not search_code then error("the system refused to make memory executable", 2) end
		local lines = {}
		for position = 1, #analyzed_search.checked_arguments do lines[#lines + 1] = "arguments[" .. position - 1 .. "] = argument_" .. position end
		lines[#lines + 1] = "local found = search_code(records_address, record_count, arguments)"
		lines[#lines + 1] = "return found"
		local create = dependencies.load_sse2_search_function_factory(record_search_lua_source.build(analyzed_search, "search_code, arguments", lines))
		return create(dependencies.find_byte_memory_address, search_code, dependencies.executable_memory.create_int32_array(#analyzed_search.checked_arguments))
	end }
end

return sse2_vector_operation_compiler
