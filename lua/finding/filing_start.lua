-- The process of finding.filing: LuaJIT, started anew. It is outside (sandbox.lua) and nothing checks it, so it only puts together what others do. finding.indexes starts it:
--
--   filing_start.lua ROOT PARENT, as companions.lua says
local root, parent = ...

local modules = dofile(root .. "/lua/sandbox.lua").modules(root .. "/lua/")
modules.install()
local sys = dofile(root .. "/lua/computer.lua")({ root = root, libraries = { "rows" }, companion_of = parent })
if sys then require("finding.filing_companion")({ sys = sys, library = sys.libraries.rows }) end
