-- The entry point of the indexing processes (search.index_process), started by search.indexes as a new LuaJIT process. It runs outside of
-- the sandbox (sandbox.lua) and isn't type-checked, so it should only connect other modules.
--
-- Usage: index_process_start.lua ROOT PARENT MODE
-- ROOT and PARENT are described in worker_process.lua. MODE is "search" or "write".
local root, parent, mode = ...

local modules = dofile(root .. "/lua/sandbox.lua").modules(root .. "/lua/")
modules.install()
local worker_context, libraries = dofile(root .. "/lua/platform.lua")({ root = root, libraries = { "sqlite" }, companion_of = parent, create_socket_event_loop = require("pdog.startup.socket_event_loop_implementation").create_socket_event_loop, process_name = require("pdog.startup.process_names").name("search/index_process_start") })
if worker_context then require("search.index_worker")({ worker_context = worker_context, library = libraries.sqlite, is_read_only = mode == "search" }) end
