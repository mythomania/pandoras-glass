-- Entry point of the process of files.disks. It runs outside of the sandbox (sandbox.lua) and isn't type-checked, so it must only connect other modules.
--
--   disk_start.lua ROOT PARENT [low], as in companions.lua. low: it has low priority
local root, parent, how = ...

local modules = dofile(root .. "/lua/sandbox.lua").modules(root .. "/lua/")
modules.install()
local sys = dofile(root .. "/lua/computer.lua")({ root = root, companion_of = parent, process_name = require("everything.starting.process_names").name("files/disk_start") })
if sys and how == "low" then sys.take_low_priority() end
if sys then require("files.disk_companion")(sys) end
