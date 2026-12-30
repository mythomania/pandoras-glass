-- Opens the platform implementation for Windows, as lua/linux.lua does for Linux. The only file there that takes the FFI, files and the
-- environment from LuaJIT. Loaded by lua/platform.lua, outside the sandbox and unchecked.
--
--   open(options) -> as in linux.lua, with windows.system
local ffi = require("ffi")

return function(options)
	assert(jit.arch == "x64", "no native libraries for " .. jit.arch)
	local platform = "windows-x86_64"
	-- The libraries that every Windows has, named as in import tables, in lowercase.
	local provided = {}
	for name in ("advapi32 bcrypt crypt32 dwmapi gdi32 imm32 kernel32 msvcrt mswsock ntdll ole32 shell32 shlwapi user32 userenv ws2_32"):gmatch("%S+") do provided[name .. ".dll"] = true end
	local binder = require("bind.bind")({
		ffi = ffi, uncompiled = jit.off, compile = loadstring, require = _G.require, platform = platform, provided = provided,
		read = function(path)
			local file = io.open(path, "rb")
			local bytes = file and file:read("*a")
			if file then file:close() end
			return bytes
		end,
	})
	local libraries = require("bind.libraries")(options.root .. "/")
	-- All libraries have to be opened before any function is called, see bind.bind.
	local function open_library(name, path)
		local library, problems = binder.all(libraries[name], path or options.root .. "/native/" .. platform .. "/" .. name .. ".dll")
		if not library then error(problems[1].file .. ": " .. problems[1].message, 0) end
		return library
	end
	-- A sandboxed process (windows.sandboxed_process_child) can't load libraries that need windows.
	if options.only_c then
		local requested_libraries = {}
		for _, library_argument in ipairs(options.libraries or {}) do
			local name, path = library_argument:match("^([^=]*)=(.*)$")
			requested_libraries[name or library_argument] = open_library(name or library_argument, path)
		end
		return { c = open_library("shut"), memory = binder.memory, libraries = requested_libraries }
	end
	local system_options = { c = open_library("win"), memory = binder.memory, getenv = os.getenv }
	if not options.companion_of then system_options.hb = open_library("harfbuzz") end
	local requested_libraries = {}
	for _, name in ipairs(options.libraries or {}) do requested_libraries[name] = open_library(name) end
	if options.companion_of then
		local worker_context = require("windows.worker_process").inside(system_options.c, system_options.memory, assert(require("windows.buffer_strings")(system_options.c, system_options.memory).take(function(buffer) return system_options.c.win_written(options.root, buffer) end)))
		if worker_context then worker_context.libraries = requested_libraries end
		return worker_context
	end
	local buffer_strings = require("windows.buffer_strings")(system_options.c, system_options.memory)
	for key, value in pairs(options) do system_options[key] = value end
	system_options.sqlite, system_options.tls = requested_libraries.sqlite, requested_libraries.tls
	system_options.root = assert(buffer_strings.take(function(buffer) return system_options.c.win_written(options.root, buffer) end))
	return require("windows.system")(system_options)
end
