-- What a process of files.disks runs. It is outside (sandbox.lua) and nothing checks it, so it only puts together what others do:
--
--   disk_start.lua ROOT PARENT, as companions.lua says
local root, parent = ...

local modules = dofile(root .. "/lua/sandbox.lua").modules(root .. "/lua/")
modules.install()
local sys = dofile(root .. "/lua/computer.lua")({ root = root, companion_of = parent })
if sys then require("files.disk_companion")(sys) end
