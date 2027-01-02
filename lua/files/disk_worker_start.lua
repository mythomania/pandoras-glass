-- The entry point of the process that accesses a disk for files.disks. It runs outside of the sandbox (sandbox.lua) and isn't type-checked,
-- so it must only connect other modules.
--
-- Arguments: ROOT PARENT [low], as described in worker_process.lua. low: Run with low priority.
local root, parent, priority = ...

local modules = dofile(root .. "/lua/sandbox.lua").modules(root .. "/lua/")
modules.install()
local sys = dofile(root .. "/lua/platform.lua")({ root = root, companion_of = parent, create_socket_event_loop = require("pdog.startup.socket_event_loop_implementation").create_socket_event_loop, process_name = require("pdog.startup.process_names").name("files/disk_worker_start") })
if sys and priority == "low" then sys.lower_priority() end
if sys then require("files.disk_worker")(sys) end
