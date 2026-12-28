-- The entry point of the process that writes the indexes of folders and keeps them up to date (finding.filing, everything.index_keeping), a new LuaJIT process started by finding.indexes. It runs outside of the
-- sandbox (sandbox.lua) and isn't type-checked, so it should only connect other modules:
--
--   index_start.lua ROOT PARENT, as described in companions.lua
local root, parent = ...

local modules = dofile(root .. "/lua/sandbox.lua").modules(root .. "/lua/")
modules.install()
local sys = dofile(root .. "/lua/computer.lua")({ root = root, libraries = { "sqlite" }, companion_of = parent, process_name = require("everything.starting.process_names").name("everything/index_start") })
if sys then require("finding.filing_companion")({ sys = sys, library = sys.libraries.sqlite, is_only_read = false, keeping = require("everything.index_keeping")(sys) }) end
