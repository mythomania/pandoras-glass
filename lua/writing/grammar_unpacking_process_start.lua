-- The entry point of the process that unpacks grammars, a new LuaJIT process started by writing.grammar_unpacker. It runs outside of the
-- sandbox (sandbox.lua) and isn't type-checked, so it should only connect other modules:
--
--   grammar_unpacking_process_start.lua ROOT PARENT, as described in worker_process.lua
local root, parent = ...

local modules = dofile(root .. "/lua/sandbox.lua").modules(root .. "/lua/")
modules.install()
local sys = dofile(root .. "/lua/platform.lua")({ root = root, companion_of = parent, create_socket_event_loop = require("pdog.startup.socket_event_loop_implementation").create_socket_event_loop, process_name = require("pdog.startup.process_names").name("writing/grammar_unpacking_process_start") })
if sys then require("writing.grammar_unpacking_worker").run(sys) end
