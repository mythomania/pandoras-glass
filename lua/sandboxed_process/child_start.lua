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
local root, module_folder_path, module_name, parent_process_id, max_memory_text, max_shared_memory_text, compiles_flag, readable_count = ...
local readable_paths = {}
for i = 1, tonumber(readable_count) do readable_paths[i] = (select(8 + i, ...)) end

local modules = dofile(root .. "/lua/sandbox.lua").modules(root .. "/lua/")
modules.install()
local open = dofile(root .. "/lua/" .. (jit.os == "Windows" and "windows" or "linux") .. ".lua")
local is_loaded, system = pcall(open, { root = root, libraries = { select(9 + #readable_paths, ...) }, only_c = true })
-- Without them, the process can only say why it doesn't start, such as "libffmpeg.so: it's incomplete".
local error_message
if not is_loaded then error_message, system = tostring(system):gsub("^[^:]*[/\\]", ""), open({ root = root, libraries = {}, only_c = true }) end
if jit.os == "Linux" then system.c.prctl_PR_SET_NAME(require("pdog.startup.process_names").name(module_name)) end
-- Compiled code needs memory that can be executed, which the lock refuses. Until
-- here it saves most of the time, as every byte of a library is looked at.
local can_compile = compiles_flag == "1" and jit.os ~= "Windows"
if not can_compile then
	jit.off()
	jit.flush()
end
local create_prepare_function = error_message and function() return function() error(error_message, 0) end end or modules.load(module_folder_path .. module_name .. ".lua")()
local limits = { max_memory_bytes = tonumber(max_memory_text), max_shared_memory_bytes = tonumber(max_shared_memory_text), allows_jit = can_compile }
local platform
if jit.os == "Windows" then
	-- Neither the program's modules nor what is bound of Windows can open files in a container.
	local files = {}
	for i, path in ipairs(readable_paths) do
		local file = io.open(path, "rb")
		files[i] = { size = file and file:seek("end") or 0, read = function(offset, max_byte_count)
			return file and file:seek("set", offset) and file:read(max_byte_count) or nil
		end }
	end
	platform = require("windows.sandboxed_process_child")(system, files)
else platform = require("linux.sandboxed_process_child")(system, tonumber(parent_process_id), limits, readable_paths) end
if platform then
	platform.libraries = system.libraries
	require("sandboxed_process.child")(platform, create_prepare_function(platform))
end
