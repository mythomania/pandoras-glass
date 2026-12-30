-- The entry point of a process that converts pictures (picture.converting), a new LuaJIT process. It runs outside of the sandbox (sandbox.lua) and isn't type-checked, so it should only connect other modules:
--
--   converting_start.lua ROOT PARENT WORD..., as described in companions.lua. WORD...: picture.converting_companion's
local root, parent = ...

local modules = dofile(root .. "/lua/sandbox.lua").modules(root .. "/lua/")
modules.install()
local sys = dofile(root .. "/lua/computer.lua")({ root = root, libraries = { "harfbuzz" }, companion_of = parent, process_name = require("pdog.starting.process_names").name("picture/converting_start") })
if sys and sys.open_pictures then require("picture.converting_companion").run(sys, sys.open_pictures, { select(3, ...) }) end
