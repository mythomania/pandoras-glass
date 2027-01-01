-- One of the processes that workers_apart.lua starts: start=annotated_lua.worker PARENT KEPT_IN PROGRAM [ARGUMENT]...
-- What it needs to know comes as arguments, as it gets none of the environment.
return function(outside)
	local parent, kept_in, program = outside.arguments[1], outside.arguments[2], outside.arguments[3]
	local sys, libraries = outside.computer({ root = outside.root, companion_of = parent, libraries = { "sqlite" } })
	if not sys then return false end
	local line, write = require("annotated_lua.workers_apart").lines(sys)
	return require("annotated_lua.starting")(outside, { program = program, arguments = { unpack(outside.arguments, 4) }, files = sys.files, sqlite = libraries.sqlite, root = outside.root,
		kept_in = kept_in ~= "" and { directory = kept_in }, more = { line = line, writer = function() return write end } })
end
