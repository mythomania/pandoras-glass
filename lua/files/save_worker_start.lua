-- The entry point of the process that saves files for files.save_queue. It runs outside of the sandbox (sandbox.lua) and isn't
-- type-checked, so it must only connect other modules.
--
-- Arguments: ROOT PARENT, as described in worker_process.lua.
local root, parent = ...

local modules = dofile(root .. "/lua/sandbox.lua").modules(root .. "/lua/")
modules.install()
local sys = dofile(root .. "/lua/platform.lua")({ root = root, companion_of = parent, create_socket_event_loop = require("pdog.startup.socket_event_loop_implementation").create_socket_event_loop, process_name = require("pdog.startup.process_names").name("files/save_worker_start") })
if sys then require("files.save_worker")(sys) end
