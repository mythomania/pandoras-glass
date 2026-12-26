-- Entry point of the process of files.disks. It runs outside of the sandbox (sandbox.lua) and isn't type-checked, so it must only connect other modules.
--
--   disk_start.lua ROOT PARENT, as in companions.lua
local root, parent = ...

local modules = dofile(root .. "/lua/sandbox.lua").modules(root .. "/lua/")
modules.install()
local sys = dofile(root .. "/lua/computer.lua")({ root = root, companion_of = parent })
if sys then require("files.disk_companion")(sys) end
