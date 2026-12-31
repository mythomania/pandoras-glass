-- The entry point of the process that writes the indexes of folders and keeps them up to date (search.index_process, pdog.index_keeping),
-- started by search.indexes as a new LuaJIT process. It runs outside of the sandbox (sandbox.lua) and isn't type-checked, so it should only
-- connect other modules.
--
-- Usage: index_start.lua ROOT PARENT
-- ROOT and PARENT are described in worker_process.lua.
local root, parent = ...

local modules = dofile(root .. "/lua/sandbox.lua").modules(root .. "/lua/")
modules.install()
local worker_context = dofile(root .. "/lua/platform.lua")({ root = root, libraries = { "sqlite" }, companion_of = parent, process_name = require("pdog.startup.process_names").name("pdog/index_start") })
if worker_context then
	require("search.index_worker")({ worker_context = worker_context, library = worker_context.libraries.sqlite, is_read_only = false, create_maintenance_server = require("pdog.index_keeping")(worker_context) })
end
