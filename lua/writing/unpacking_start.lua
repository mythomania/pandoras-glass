-- The entry point of the process that unpacks grammars, a new LuaJIT process started by writing.unpacking. It runs outside of the sandbox (sandbox.lua) and isn't type-checked, so it should only connect other modules:
--
--   unpacking_start.lua ROOT PARENT, as described in companions.lua
local root, parent = ...

local modules = dofile(root .. "/lua/sandbox.lua").modules(root .. "/lua/")
modules.install()
local sys = dofile(root .. "/lua/computer.lua")({ root = root, companion_of = parent, process_name = require("everything.starting.process_names").name("writing/unpacking_start") })
if sys then require("writing.unpacking_companion")(sys) end
