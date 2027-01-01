-- The language server (language_server.lua): an editor starts it and speaks with it over its standard input and output. Only for Linux so far.
--
--   bin/luajit lua/pdog/start.lua start=annotated_lua.serving_editor
return function(outside)
	if not outside.is_linux then
		outside.write_error("the language server only runs on Linux so far\n")
		return false
	end
	local few = outside.computer({ root = outside.root, only_c = true, libraries = { "sqlite" } })
	local socket = require("linux.sockets").create_socket_event_loop(few.c, few.memory, function(why)
		outside.write_error(why .. "\n")
		outside.exit(1)
	end)
	local files = require("linux.files")(few.c, few.memory)
	local root = assert(files.realpath(outside.root))
	local function ended(is_good, why)
		if not is_good then outside.write_error((why or "the editor ended it without \"shutdown\"") .. "\n") end
		outside.exit(is_good)
	end
	require("annotated_lua.starting")(outside, { program = "language_server.lua", arguments = {}, files = files, root = root, sqlite = few.libraries.sqlite, more = {
		stream = require("linux.standard_streams").open_standard_streams(few.c, few.memory, socket), ended = ended,
		tools = { now_ms = require("linux.processes").create_process_functions(few.c).now_ms, schedule = socket.schedule } } })
	while true do socket.wait_for_events(-1) end
end
