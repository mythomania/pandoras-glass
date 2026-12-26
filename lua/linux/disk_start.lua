-- What a process of linux.disks runs: LuaJIT, started anew. It is outside (sandbox.lua) and nothing checks it, so it only puts together what others do:
--
--   disk_start.lua ROOT PARENT: PARENT: the id of the process that started this one, to which descriptor 3 is a socket
local root, parent = ...

local modules = dofile(root .. "/lua/sandbox.lua").modules(root .. "/lua/")
modules.install()
local sys = dofile(root .. "/lua/linux.lua")({ root = root, only_c = true })
require("linux.disk_helper")({ c = sys.c, memory = sys.memory, parent = tonumber(parent) })
