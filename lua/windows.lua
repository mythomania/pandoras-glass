-- What linux.lua does, for Windows (computer.lua loads it): the one file that takes the FFI, files and the environment from LuaJIT's outside. It is outside (sandbox.lua) and
-- nothing checks it.
--
--   open(opts) -> sys, as linux.lua has them, with windows.system
local ffi = require("ffi")

return function(opts)
	assert(jit.arch == "x64", "no native libraries for " .. jit.arch)
	local platform = "windows-x86_64"
	local bind = require("bind.bind")({
		ffi = ffi, uncompiled = jit.off, compile = loadstring, require = _G.require, platform = platform, provided = {},
		read = function(path)
			local file = io.open(path, "rb")
			local bytes = file and file:read("*a")
			if file then file:close() end
			return bytes
		end,
	})
	local libraries = require("bind.libraries")(opts.root .. "/")
	-- All of them before anything is called: bind.bind.
	local function all(name)
		local library, problems = bind.all(libraries[name], opts.root .. "/native/" .. platform .. "/" .. name .. ".dll")
		if not library then error(problems[1].file .. ": " .. problems[1].message, 0) end
		return library
	end
	local given = { c = all("win"), memory = bind.memory }
	if not opts.companion_of then given.hb = all("harfbuzz") end
	local own = {}
	for _, name in ipairs(opts.libraries or {}) do own[name] = all(name) end
	if opts.companion_of then
		local inside = require("windows.companions").inside(given.c, given.memory)
		if inside then inside.libraries = own end
		return inside
	end
	local texts = require("windows.texts")(given.c, given.memory)
	for key, value in pairs(opts) do given[key] = value end
	given.rows, given.tls = own.rows, own.tls
	given.root = assert(texts.take(function(room) return given.c.win_written(opts.root, room) end))
	local sys = require("windows.system")(given)
	sys.libraries = own
	return sys
end
