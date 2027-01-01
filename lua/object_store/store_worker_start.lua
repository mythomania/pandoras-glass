-- The program of a store's worker process (object_store.store_worker), started by object_store.open_store:
--
--   store_worker_start.lua ROOT PARENT PATH
--
-- ROOT and PARENT are described in worker_process.lua. PATH is the path of the store. This file runs outside of the sandbox (sandbox.lua)
-- and isn't checked for types, so it only connects other modules.
local root, parent, path = ...

local modules = dofile(root .. "/lua/sandbox.lua").modules(root .. "/lua/")
modules.install()
local sys, libraries = dofile(root .. "/lua/platform.lua")({ root = root, libraries = { "sqlite" }, companion_of = parent, process_name = require("pdog.startup.process_names").name("object_store/store_worker_start") })
if sys then require("object_store.store_worker")({ process_context = sys, library = libraries.sqlite, path = path }) end
