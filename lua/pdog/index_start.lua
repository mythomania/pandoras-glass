-- The entry point of the process that writes the indexes of folders and keeps them up to date (search.index_process, pdog.index_keeping), a new LuaJIT process started by search.indexes. It runs outside of the
-- sandbox (sandbox.lua) and isn't type-checked, so it should only connect other modules:
--
--   index_start.lua ROOT PARENT, as described in worker_process.lua
local root, parent = ...

local modules = dofile(root .. "/lua/sandbox.lua").modules(root .. "/lua/")
modules.install()
local sys = dofile(root .. "/lua/platform.lua")({ root = root, libraries = { "sqlite" }, companion_of = parent, process_name = require("pdog.startup.process_names").name("pdog/index_start") })
if sys then require("search.index_worker")({ sys = sys, library = sys.libraries.sqlite, is_only_read = false, keeping = require("pdog.index_keeping")(sys) }) end
