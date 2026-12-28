-- The entry point of finding.filing's process, a new LuaJIT process started by finding.indexes. It runs outside of the sandbox (sandbox.lua) and isn't type-checked, so it should only connect other modules:
--
--   filing_start.lua ROOT PARENT HOW, as described in companions.lua. HOW: "search" or "write"
local root, parent, how = ...

local modules = dofile(root .. "/lua/sandbox.lua").modules(root .. "/lua/")
modules.install()
local sys = dofile(root .. "/lua/computer.lua")({ root = root, libraries = { "sqlite" }, companion_of = parent, process_name = require("everything.starting.process_names").name("finding/filing_start") })
if sys then require("finding.filing_companion")({ sys = sys, library = sys.libraries.sqlite, is_only_read = how == "search" }) end
