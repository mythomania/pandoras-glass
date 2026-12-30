-- Entry point of the process of files.disks. It runs outside of the sandbox (sandbox.lua) and isn't type-checked, so it must only connect other modules.
--
--   disk_worker_start.lua ROOT PARENT [low], as in worker_process.lua. low: it has low priority
local root, parent, how = ...

local modules = dofile(root .. "/lua/sandbox.lua").modules(root .. "/lua/")
modules.install()
local sys = dofile(root .. "/lua/platform.lua")({ root = root, companion_of = parent, process_name = require("pdog.startup.process_names").name("files/disk_worker_start") })
if sys and how == "low" then sys.take_low_priority() end
if sys then require("files.disk_worker")(sys) end
