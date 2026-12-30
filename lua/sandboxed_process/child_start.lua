-- What a locked process runs: LuaJIT, started anew. It is outside (sandbox.lua)
-- and nothing checks it, so it only puts together what linux.lua or windows.lua and
-- sandboxed_process.child do. linux.sandboxed_process and windows.sandboxed_process start it, with these arguments:
--
--   child_start.lua ROOT DIRECTORY MODULE PARENT MEMORY FILE COMPILES COUNT [READABLE]... [LIBRARY]...
--
-- MODULE is what the process is for, a file of DIRECTORY (which ends in "/"),
-- after those of lua/: it returns function(sys) -> prepare, of sandboxed_process.child.
-- sys: a System of sandboxed_process.child, with memory and libraries. LIBRARY: as for linux.lua.
-- PARENT: the id of the process that started it. MEMORY, FILE: the limits. COMPILES: 1 if LuaJIT
-- may go on compiling, otherwise 0; on Windows it never may. READABLE: as many as
-- COUNT, the files besides the film that it may read, which it opens before it's locked.
local root, directory, module, parent, most_memory, most_file, compiles, count = ...
local readable = {}
for i = 1, tonumber(count) do readable[i] = (select(8 + i, ...)) end

local modules = dofile(root .. "/lua/sandbox.lua").modules(root .. "/lua/")
modules.install()
local open = dofile(root .. "/lua/" .. (jit.os == "Windows" and "windows" or "linux") .. ".lua")
local is_open, sys = pcall(open, { root = root, libraries = { select(9 + #readable, ...) }, only_c = true })
-- Without them, the process can only say why it doesn't start, such as "libffmpeg.so: it's incomplete".
local trouble
if not is_open then trouble, sys = tostring(sys):gsub("^[^:]*[/\\]", ""), open({ root = root, libraries = {}, only_c = true }) end
if jit.os == "Linux" then sys.c.prctl_PR_SET_NAME(require("pdog.startup.process_names").name(module)) end
-- Compiled code needs memory that can be executed, which the lock refuses. Until
-- here it saves most of the time, as every byte of a library is looked at.
local can_compile = compiles == "1" and jit.os ~= "Windows"
if not can_compile then
	jit.off()
	jit.flush()
end
local work = trouble and function() return function() error(trouble, 0) end end or modules.load(directory .. module .. ".lua")()
local limits = { memory = tonumber(most_memory), file = tonumber(most_file), compiles = can_compile }
local inside
if jit.os == "Windows" then
	-- Neither the program's modules nor what is bound of Windows can open files in a container.
	local files = {}
	for i, path in ipairs(readable) do
		local file = io.open(path, "rb")
		files[i] = { size = file and file:seek("end") or 0, read = function(at, most)
			return file and file:seek("set", at) and file:read(most) or nil
		end }
	end
	inside = require("windows.sandboxed_process_child")(sys, files)
else inside = require("linux.sandboxed_process_child")(sys, tonumber(parent), limits, readable) end
if inside then
	inside.libraries = sys.libraries
	require("sandboxed_process.child")(inside, work(inside))
end
