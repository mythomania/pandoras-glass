-- The program that a sandboxed process runs, in a new LuaJIT. It runs outside of the program's own sandbox (sandbox.lua) and isn't
-- type-checked, so it only connects linux.lua or windows.lua with sandboxed_process.child. linux.sandboxed_process and
-- windows.sandboxed_process start it:
--
-- child_start.lua ROOT MODULE_FOLDER MODULE PARENT_ID MAX_MEMORY MAX_SHARED_MEMORY ALLOWS_JIT READABLE_COUNT [READABLE_PATH]...
--   [LIBRARY]...
--
-- MODULE_FOLDER: Ends in "/". MODULE: A file in it, without ".lua". The file can also require the modules in lua/. It returns
--   function(platform), which returns a PrepareRequestHandler of sandboxed_process.child. platform: A ModulePlatform of that file.
-- PARENT_ID: The process id of the parent. MAX_MEMORY, MAX_SHARED_MEMORY: In bytes.
-- ALLOWS_JIT: 1 if LuaJIT may keep compiling, otherwise 0. Ignored on Windows, where it never may.
-- READABLE_PATH: Files that the process may read in addition to the input file. They are opened before it enters the sandbox.
-- LIBRARY: As for linux.lua.
local root, module_folder_path, module_name, parent_process_id, max_memory_text, max_shared_memory_text, compiles_flag, readable_count = ...
local readable_paths = {}
for i = 1, tonumber(readable_count) do readable_paths[i] = (select(8 + i, ...)) end

local modules = dofile(root .. "/lua/sandbox.lua").modules(root .. "/lua/")
modules.install()
local open = dofile(root .. "/lua/" .. (jit.os == "Windows" and "windows" or "linux") .. ".lua")
local is_loaded, system = pcall(open, { root = root, libraries = { select(9 + #readable_paths, ...) }, only_c = true })
-- If the libraries can't be loaded, open the system without them, so that the process can report the reason, such as "libffmpeg.so: it's
-- incomplete".
local error_message
if not is_loaded then error_message, system = tostring(system):gsub("^[^:]*[/\\]", ""), open({ root = root, libraries = {}, only_c = true }) end
if jit.os == "Linux" then require("linux.process_startup").set_process_name(system.c, require("pdog.startup.process_names").name(module_name)) end
-- Compiled code needs executable memory, which the sandbox doesn't allow. Until this point, compiling saves most of the start time, because
-- every byte of a library is checked.
local can_compile = compiles_flag == "1" and jit.os ~= "Windows"
if not can_compile then
	jit.off()
	jit.flush()
end
local create_prepare_function = error_message and function() return function() error(error_message, 0) end end or modules.load_file(module_folder_path .. module_name .. ".lua")()
local limits = { max_memory_bytes = tonumber(max_memory_text), max_shared_memory_bytes = tonumber(max_shared_memory_text), allows_jit = can_compile }
local platform
if jit.os == "Windows" then
	-- In the container, neither the program's modules nor the Windows bindings can open files.
	local files = {}
	for i, path in ipairs(readable_paths) do
		local file = io.open(path, "rb")
		files[i] = { size = file and file:seek("end") or 0, read = function(offset, max_byte_count)
			return file and file:seek("set", offset) and file:read(max_byte_count) or nil
		end }
	end
	platform = require("windows.sandboxed_process_child")(system, files)
else
	local socket_event_loop = require("pdog.startup.socket_event_loop_implementation").create_socket_event_loop(system.c, system.memory, function() end)
	platform = require("linux.sandboxed_process_child").create_child_platform(system, tonumber(parent_process_id), limits, readable_paths, socket_event_loop)
end
if platform then
	local child = require("sandboxed_process.child")
	child.run(platform, create_prepare_function(child.create_module_platform(platform, system.libraries)))
end
