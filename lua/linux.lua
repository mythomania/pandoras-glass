-- What the library needs of LuaJIT's outside, for Linux (platform.lua loads it): the one file that
-- takes the FFI, files and the environment from it. It hands the FFI and
-- compiling to bind.bind, and the C libraries which that opens to
-- linux.system, which makes everything else of them. It is outside
-- (sandbox.lua) and nothing checks it: the file that starts a program
-- installs the library's modules, loads this file with dofile, and hands the
-- program what it needs.
--
--   open(opts) -> a computer.platform_interface Computer, as linux.system makes it, untouched. opts: linux.system's without c,
--     hb, memory, getenv and architecture. opts.libraries: names of others in
--     native/ (bind.libraries) which the program uses itself, or nil; "sqlite" for sys.open_store;
--     with only_c and companion_of, sys.libraries has them by their names. NAME=PATH: with this file, and not the one in native/. opts.only_c: sys only has c,
--     memory, architecture and libraries, for a process that needs no more
--     (sandboxed_process/child_start.lua). opts.companion_of: sys is an Inside of worker_process.lua, with libraries, or nil.
--     With the library "harfbuzz", sys then also has open_pictures: linux.worker_images'.
--     opts.process_name: what the kernel calls this process from then on, of which it keeps 15 bytes (pdog.startup.process_names)
local ffi = require("ffi")

return function(options)
	local architecture = assert(({ x64 = "x86_64", arm64 = "aarch64" })[jit.arch], "no native libraries for " .. jit.arch)
	local binder = require("bind.bind")({
		ffi = ffi, uncompiled = jit.off, compile = loadstring, require = _G.require, platform = "linux-" .. architecture,
		provided = { ["libc.musl-" .. architecture .. ".so.1"] = true },
		read = function(path)
			local file = io.open(path, "rb")
			local bytes = file and file:read("*a")
			if file then file:close() end
			return bytes
		end,
	})
	local libraries = require("bind.libraries")(options.root .. "/")
	-- All of them before anything is called: bind.bind.
	local function open_library(library_entry, path)
		local library, problems = binder.all(library_entry, path)
		if not library then error(problems[1].file .. ": " .. problems[1].message, 0) end
		return library
	end
	local system_options = { c = open_library(libraries.libc), memory = binder.memory, share = binder.core.share, getenv = os.getenv, architecture = architecture }
	if not options.only_c and not options.companion_of then
		system_options.hb = open_library(libraries.harfbuzz, options.root .. "/native/linux-" .. architecture .. "/libharfbuzz.so")
	end
	local requested_libraries = {}
	for _, library_argument in ipairs(options.libraries or {}) do
		local name, path = library_argument:match("^([^=]*)=(.*)$")
		name = name or library_argument
		requested_libraries[name] = open_library(libraries[name], path or options.root .. "/native/linux-" .. architecture .. "/lib" .. name .. ".so")
	end
	-- The first call into C, after which no library is loaded any more.
	if options.process_name then system_options.c.prctl_PR_SET_NAME(options.process_name) end
	if options.only_c then return { c = system_options.c, memory = system_options.memory, architecture = architecture, libraries = requested_libraries } end
	if options.companion_of then
		local worker_context, socket = require("linux.worker_process").inside(system_options.c, system_options.memory, tonumber(options.companion_of), architecture, options.root)
		if worker_context then worker_context.libraries = requested_libraries end
		if worker_context and requested_libraries.harfbuzz then
			worker_context.open_pictures = function(image_options)
				return require("linux.worker_images")({ c = system_options.c, own_harfbuzz = requested_libraries.harfbuzz, memory = system_options.memory, architecture = architecture, root = options.root, socket = socket, now_ms = worker_context.now_ms, seconds_since_1970 = worker_context.unix_time }, image_options)
			end
		end
		return worker_context
	end
	for key, value in pairs(options) do system_options[key] = value end
	system_options.sqlite, system_options.tls = requested_libraries.sqlite, requested_libraries.tls
	return require("linux.system")(system_options)
end
