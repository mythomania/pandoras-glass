-- The process of things.helping: LuaJIT, started anew. It is outside (sandbox.lua) and nothing checks it, so it only puts together
-- what others do. linux.stores starts it, with these arguments:
--
--   helping_start.lua ROOT PATH PARENT: PATH of the store; PARENT: the id of the process that started this one, to which descriptor 3
--     is a socket
local root, path, parent = ...

local modules = dofile(root .. "/lua/sandbox.lua").modules(root .. "/lua/")
modules.install()
local sys = dofile(root .. "/lua/linux.lua")({ root = root, libraries = { "rows" }, only_c = true })
require("linux.helper")({ c = sys.c, memory = sys.memory, library = sys.libraries.rows, path = path, parent = tonumber(parent) })
