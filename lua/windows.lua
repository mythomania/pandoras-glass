-- What linux.lua does, for Windows (computer.lua loads it): the one file that takes the FFI, files and the environment from LuaJIT's outside. It is outside (sandbox.lua) and
-- nothing checks it.
--
--   open(opts) -> sys, as linux.lua has them, with windows.system
local ffi = require("ffi")

return function(opts)
	assert(jit.arch == "x64", "no native libraries for " .. jit.arch)
	local platform = "windows-x86_64"
	-- What each Windows has. As the libraries' own table of imports calls them, in lowercase.
	local provided = {}
	for name in ("advapi32 bcrypt crypt32 dwmapi gdi32 imm32 kernel32 msvcrt mswsock ntdll ole32 shell32 shlwapi user32 userenv ws2_32"):gmatch("%S+") do provided[name .. ".dll"] = true end
	local bind = require("bind.bind")({
		ffi = ffi, uncompiled = jit.off, compile = loadstring, require = _G.require, platform = platform, provided = provided,
		read = function(path)
			local file = io.open(path, "rb")
			local bytes = file and file:read("*a")
			if file then file:close() end
			return bytes
		end,
	})
	local libraries = require("bind.libraries")(opts.root .. "/")
	-- All of them before anything is called: bind.bind.
	local function all(name, path)
		local library, problems = bind.all(libraries[name], path or opts.root .. "/native/" .. platform .. "/" .. name .. ".dll")
		if not library then error(problems[1].file .. ": " .. problems[1].message, 0) end
		return library
	end
	-- A process that is shut in (windows.locked_inside) can't load what needs windows.
	if opts.only_c then
		local own = {}
		for _, one in ipairs(opts.libraries or {}) do
			local name, path = one:match("^([^=]*)=(.*)$")
			own[name or one] = all(name or one, path)
		end
		return { c = all("shut"), memory = bind.memory, libraries = own }
	end
	local given = { c = all("win"), memory = bind.memory }
	if not opts.companion_of then given.hb = all("harfbuzz") end
	local own = {}
	for _, name in ipairs(opts.libraries or {}) do own[name] = all(name) end
	if opts.companion_of then
		local inside = require("windows.companions").inside(given.c, given.memory, assert(require("windows.texts")(given.c, given.memory).take(function(room) return given.c.win_written(opts.root, room) end)))
		if inside then inside.libraries = own end
		return inside
	end
	local texts = require("windows.texts")(given.c, given.memory)
	for key, value in pairs(opts) do given[key] = value end
	given.sqlite, given.tls = own.sqlite, own.tls
	given.root = assert(texts.take(function(room) return given.c.win_written(opts.root, room) end))
	local sys = require("windows.system")(given)
	sys.libraries = own
	return sys
end
