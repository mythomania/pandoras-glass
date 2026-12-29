-- One of the processes that workers_apart.lua starts: start=annotated_lua.worker PARENT KEPT_IN PROGRAM [ARGUMENT]...
-- What it needs to know comes as arguments, as it gets none of the environment.
return function(outside)
	local parent, kept_in, program = outside.arguments[1], outside.arguments[2], outside.arguments[3]
	local sys = outside.computer({ root = outside.root, companion_of = parent })
	if not sys then return false end
	local line, write = require("annotated_lua.workers_apart").lines(sys)
	return require("annotated_lua.starting")(outside, { program = program, arguments = { unpack(outside.arguments, 4) }, files = sys.files, root = outside.root,
		-- How much is kept is for the one that started it to see to.
		kept_in = kept_in ~= "" and { directory = kept_in, most = math.huge }, more = { line = line, writer = function() return write end } })
end
