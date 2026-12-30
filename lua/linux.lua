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

return function(opts)
	local arch = assert(({ x64 = "x86_64", arm64 = "aarch64" })[jit.arch], "no native libraries for " .. jit.arch)
	local bind = require("bind.bind")({
		ffi = ffi, uncompiled = jit.off, compile = loadstring, require = _G.require, platform = "linux-" .. arch,
		provided = { ["libc.musl-" .. arch .. ".so.1"] = true },
		read = function(path)
			local file = io.open(path, "rb")
			local bytes = file and file:read("*a")
			if file then file:close() end
			return bytes
		end,
	})
	local libraries = require("bind.libraries")(opts.root .. "/")
	-- All of them before anything is called: bind.bind.
	local function all(entry, path)
		local library, problems = bind.all(entry, path)
		if not library then error(problems[1].file .. ": " .. problems[1].message, 0) end
		return library
	end
	local given = { c = all(libraries.libc), memory = bind.memory, share = bind.core.share, getenv = os.getenv, architecture = arch }
	if not opts.only_c and not opts.companion_of then
		given.hb = all(libraries.harfbuzz, opts.root .. "/native/linux-" .. arch .. "/libharfbuzz.so")
	end
	local own = {}
	for _, one in ipairs(opts.libraries or {}) do
		local name, path = one:match("^([^=]*)=(.*)$")
		name = name or one
		own[name] = all(libraries[name], path or opts.root .. "/native/linux-" .. arch .. "/lib" .. name .. ".so")
	end
	-- The first call into C, after which no library is loaded any more.
	if opts.process_name then given.c.prctl_PR_SET_NAME(opts.process_name) end
	if opts.only_c then return { c = given.c, memory = given.memory, architecture = arch, libraries = own } end
	if opts.companion_of then
		local inside, socket = require("linux.worker_process").inside(given.c, given.memory, tonumber(opts.companion_of), arch, opts.root)
		if inside then inside.libraries = own end
		if inside and own.harfbuzz then
			inside.open_pictures = function(how)
				return require("linux.worker_images")({ c = given.c, own_harfbuzz = own.harfbuzz, memory = given.memory, architecture = arch, root = opts.root, socket = socket, now_ms = inside.now_ms, seconds_since_1970 = inside.unix_time }, how)
			end
		end
		return inside
	end
	for key, value in pairs(opts) do given[key] = value end
	given.sqlite, given.tls = own.sqlite, own.tls
	return require("linux.system")(given)
end
