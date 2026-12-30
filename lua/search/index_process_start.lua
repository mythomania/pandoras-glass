-- The entry point of search.index_process's process, a new LuaJIT process started by search.indexes. It runs outside of the sandbox (sandbox.lua) and isn't type-checked, so it should only connect other modules:
--
--   index_process_start.lua ROOT PARENT HOW, as described in worker_process.lua. HOW: "search" or "write"
local root, parent, mode = ...

local modules = dofile(root .. "/lua/sandbox.lua").modules(root .. "/lua/")
modules.install()
local worker_context = dofile(root .. "/lua/platform.lua")({ root = root, libraries = { "sqlite" }, companion_of = parent, process_name = require("pdog.startup.process_names").name("search/index_process_start") })
if worker_context then require("search.index_worker")({ worker_context = worker_context, library = worker_context.libraries.sqlite, is_read_only = mode == "search" }) end
