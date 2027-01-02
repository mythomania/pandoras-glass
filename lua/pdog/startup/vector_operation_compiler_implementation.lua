-- Chooses what implements vector operations in a process.
local plain_lua_vector_operation_compiler = require("vector_operations.plain_lua_vector_operation_compiler")
local sse2_vector_operation_compiler = require("vector_operations.sse2_vector_operation_compiler")
--: local vector_operation_interface = require("vector_operations.vector_operation_interface")

--: VectorOperationCompilerConstructorDependency = { create_vector_operation_compiler = Function({ plain_lua_vector_operation_compiler.PlainLuaCompilerDependencies, Optional(sse2_vector_operation_compiler.Sse2CompilerDependencies) }, { vector_operation_interface.VectorOperationCompiler }) }
--: is_data_type(VectorOperationCompilerConstructorDependency)

local vector_operation_compiler_implementation = {}

-- sse2_dependencies: nil unless the processor is x86-64 and the process may run new machine code.
function vector_operation_compiler_implementation.create_vector_operation_compiler(plain_lua_dependencies, sse2_dependencies)
	--: is(plain_lua_dependencies, plain_lua_vector_operation_compiler.PlainLuaCompilerDependencies); is(sse2_dependencies, Optional(sse2_vector_operation_compiler.Sse2CompilerDependencies))
	--: returns(vector_operation_interface.VectorOperationCompiler)
	if sse2_dependencies then return sse2_vector_operation_compiler.create_sse2_vector_operation_compiler(sse2_dependencies) end
	return plain_lua_vector_operation_compiler.create_plain_lua_vector_operation_compiler(plain_lua_dependencies)
end

return vector_operation_compiler_implementation
