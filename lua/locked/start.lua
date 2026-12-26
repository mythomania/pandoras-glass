-- What a locked process runs: LuaJIT, started anew. It is outside (sandbox.lua)
-- and nothing checks it, so it only puts together what linux.lua or windows.lua and
-- locked.child do. linux.locked and windows.locked start it, with these arguments:
--
--   start.lua ROOT DIRECTORY MODULE PARENT MEMORY FILE [LIBRARY]...
--
-- MODULE is what the process is for, a file of DIRECTORY (which ends in "/"),
-- after those of lua/: it returns function(sys) -> prepare, of locked.child.
-- sys: a System of locked.child, with memory and libraries. LIBRARY: as for linux.lua; windows.lua only takes names.
-- PARENT: the id of the process that started it. MEMORY, FILE: the limits.
local root, directory, module, parent, most_memory, most_file = ...

local modules = dofile(root .. "/lua/sandbox.lua").modules(root .. "/lua/")
modules.install()
local open = dofile(root .. "/lua/" .. (jit.os == "Windows" and "windows" or "linux") .. ".lua")
local is_open, sys = pcall(open, { root = root, libraries = { select(7, ...) }, only_c = true })
-- Without them, the process can only say why it doesn't start, such as "libffmpeg.so: it's incomplete".
local trouble
if not is_open then trouble, sys = tostring(sys):gsub("^[^:]*[/\\]", ""), open({ root = root, libraries = {}, only_c = true }) end
-- Compiled code needs memory that can be executed, which the lock refuses. Until
-- here it saves most of the time, as every byte of a library is looked at.
jit.off()
jit.flush()
local work = trouble and function() return function() error(trouble, 0) end end or modules.load(directory .. module .. ".lua")()
local limits = { memory = tonumber(most_memory), file = tonumber(most_file) }
local inside
if jit.os == "Windows" then inside = require("windows.locked_inside")(sys)
else inside = require("linux.locked_inside")(sys, tonumber(parent), limits) end
if inside then
	inside.libraries = sys.libraries
	require("locked.child")(inside, work(inside))
end
