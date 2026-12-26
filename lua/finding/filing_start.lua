-- The process of finding.filing: LuaJIT, started anew. It is outside (sandbox.lua) and nothing checks it, so it only puts together what others do. linux.indexes starts it, with these arguments:
--
--   filing_start.lua ROOT PARENT: PARENT: the id of the process that started this one, to which descriptor 3 is a socket
local root, parent = ...

local modules = dofile(root .. "/lua/sandbox.lua").modules(root .. "/lua/")
modules.install()
local sys = dofile(root .. "/lua/linux.lua")({ root = root, libraries = { "rows" }, only_c = true })
require("linux.index_helper")({ c = sys.c, memory = sys.memory, library = sys.libraries.rows, parent = tonumber(parent) })
