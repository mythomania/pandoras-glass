-- The process of things.helping. It is outside (sandbox.lua) and nothing checks it, so it only puts together what others do. things.keepers starts it:
--
--   helping_start.lua ROOT PARENT PATH, as companions.lua says; PATH: of the store
local root, parent, path = ...

local modules = dofile(root .. "/lua/sandbox.lua").modules(root .. "/lua/")
modules.install()
local sys = dofile(root .. "/lua/computer.lua")({ root = root, libraries = { "sqlite" }, companion_of = parent, process_name = require("everything.starting.process_names").name("things/helping_start") })
if sys then require("things.companion")({ sys = sys, library = sys.libraries.sqlite, path = path }) end
