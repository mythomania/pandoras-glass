-- What a locked process runs: LuaJIT, started anew. It is outside (sandbox.lua)
-- and nothing checks it, so it only puts together what linux.lua and
-- locked.child do. locked.process starts it, with these arguments:
--
--   start.lua ROOT DIRECTORY MODULE PARENT MEMORY FILE [LIBRARY]...
--
-- MODULE is what the process is for, a file of DIRECTORY (which ends in "/"),
-- after those of lua/: it returns function(sys) -> prepare, of locked.child.
-- sys: { c, memory, libraries }. LIBRARY: names in native/, as for linux.lua.
-- The rest is what locked.child gets.
local root, directory, module, parent, most_memory, most_file = ...

local modules = dofile(root .. "/lua/sandbox.lua").modules(root .. "/lua/")
modules.install()
local sys = dofile(root .. "/lua/linux.lua")({ root = root, libraries = { select(7, ...) }, only_c = true })
-- Compiled code needs memory that can be executed, which the lock refuses. Until
-- here it saves most of the time, as every byte of a library is looked at.
jit.off()
jit.flush()
local work = modules.load(directory .. module .. ".lua")()
require("locked.child")({ c = sys.c, memory = sys.memory, architecture = sys.architecture, parent = tonumber(parent),
	limits = { memory = tonumber(most_memory), file = tonumber(most_file) } }, work(sys))
