-- Runs a program of this folder (starting.lua says what one is): start=annotated_lua.run PROGRAM [ARGUMENT]..., such as
--   bin/everything start=annotated_lua.run all.lua --check    checks the whole repository
return function(outside)
	local program = outside.arguments[1]
	if not program then
		outside.write_error("start=annotated_lua.run <program of lua/annotated_lua/, such as all.lua> [argument]...\n")
		return false
	end
	return require("annotated_lua.starting")(outside, { program = program, arguments = { unpack(outside.arguments, 2) } })
end
