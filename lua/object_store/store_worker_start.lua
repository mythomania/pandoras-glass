-- The process of object_store.store_worker_tasks. It is outside (sandbox.lua) and only names are checked in it, so it only puts together what others do. object_store.open_store starts it:
--
--   store_worker_start.lua ROOT PARENT PATH, as worker_process.lua says; PATH: of the store
local root, parent, path = ...

local modules = dofile(root .. "/lua/sandbox.lua").modules(root .. "/lua/")
modules.install()
local sys, libraries = dofile(root .. "/lua/platform.lua")({ root = root, libraries = { "sqlite" }, companion_of = parent, process_name = require("pdog.startup.process_names").name("object_store/store_worker_start") })
if sys then require("object_store.store_worker")({ sys = sys, library = libraries.sqlite, path = path }) end
