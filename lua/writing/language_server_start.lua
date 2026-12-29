-- The entry point of the language server (lua/annotated_lua/language_server.lua): an editor starts it with bin/luajit and speaks with it over its standard input and output.
-- It runs outside of the sandbox (lua/sandbox.lua) and isn't type-checked, so it should only connect other modules. Only for Linux so far.
--
--   bin/luajit lua/writing/language_server_start.lua
local root = arg[0]:match("^(.*)/lua/writing/[^/]*$") or "."
if jit.os ~= "Linux" then
	io.stderr:write("the language server only runs on Linux so far\n")
	os.exit(1)
end
local sandbox = dofile(root .. "/lua/sandbox.lua")
sandbox.modules(root .. "/lua/").install()
local sys = dofile(root .. "/lua/linux.lua")({ root = root, only_c = true })
local socket = require("linux.sockets")(sys.c, sys.memory, function(why)
	io.stderr:write(why, "\n")
	os.exit(1)
end)
local files = require("linux.files")(sys.c, sys.memory)
root = assert(files.realpath(root))
local function ended(is_good, why)
	if not is_good then io.stderr:write(why or "the editor ended it without \"shutdown\"", "\n") end
	os.exit(is_good)
end
loadfile(root .. "/lua/annotated_lua/start.lua")({ sandbox = sandbox, directory = root .. "/lua/annotated_lua/", program = "language_server.lua", arguments = {},
	outside = { files = files, root = root, stream = require("linux.standard_streams")(sys.c, sys.memory, socket), ended = ended,
		tools = { now_ms = require("linux.processes")(sys.c).now_ms, wake = socket.wake } } })
while true do socket.wait(-1) end
