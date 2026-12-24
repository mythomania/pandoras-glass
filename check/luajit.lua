-- The names that the bundled LuaJIT (relver 1795877850) provides, for names.lua.
--
-- A name is FREE when it gives no access to anything outside the program, and otherwise ACCESS. A table is a library:
-- its functions are used by name, and whoever got hold of the table itself could change it for all files.
-- REQUIRE marks the function that loads modules.
local FREE, ACCESS, REQUIRE = true, false, "require"

local function all(value, names)
	local fields = {}
	for name in names:gmatch("%S+") do
		fields[name] = value
	end
	return fields
end

local globals = all(FREE, [[_VERSION assert collectgarbage error gcinfo getmetatable ipairs newproxy next pairs pcall
	rawequal rawget rawset select setmetatable tonumber tostring type unpack xpcall]])
globals.require = REQUIRE
globals.string = all(FREE, "byte char dump find format gmatch gsub len lower match rep reverse sub upper")
globals.table = all(FREE, "concat foreach foreachi getn insert maxn move remove sort")
globals.math = all(FREE, [[abs acos asin atan atan2 ceil cos cosh deg exp floor fmod frexp huge ldexp log log10 max min
	modf pi pow rad random randomseed sin sinh sqrt tan tanh]])
globals.bit = all(FREE, "arshift band bnot bor bswap bxor lshift rol ror rshift tobit tohex")
globals.coroutine = all(FREE, "create isyieldable resume running status wrap yield")

for name in pairs(all(ACCESS, "_G arg dofile getfenv load loadfile loadstring module print setfenv")) do
	globals[name] = ACCESS
end
-- Outside of all functions: what the file was started with, which is what `arg` holds.
globals["..."] = ACCESS
globals.io = all(ACCESS, "close flush input lines open output popen read stderr stdin stdout tmpfile type write")
globals.os = all(ACCESS, "clock date difftime execute exit getenv remove rename setlocale time tmpname")
globals.package = all(ACCESS, "config cpath loaded loaders loadlib path preload searchpath seeall")
globals.debug = all(ACCESS, [[debug getfenv gethook getinfo getlocal getmetatable getregistry getupvalue setfenv sethook
	setlocal setmetatable setupvalue traceback upvalueid upvaluejoin]])
globals.jit = all(ACCESS, "arch attach flush off on os security status version version_num")
globals.jit.opt = all(ACCESS, "start")

return {
	globals = globals,
	-- What `require` returns for the modules that are built in.
	modules = {
		_G = globals._G, bit = globals.bit, coroutine = globals.coroutine, debug = globals.debug, io = globals.io,
		jit = globals.jit, ["jit.opt"] = globals.jit.opt, math = globals.math, os = globals.os,
		package = globals.package, string = globals.string, table = globals.table,
		["table.clear"] = FREE, ["table.new"] = FREE,
		ffi = all(ACCESS, [[C abi alignof arch cast cdef copy errno fill gc istype load metatype new offsetof os sizeof
			string typeinfo typeof]]),
		["jit.profile"] = all(ACCESS, "dumpstack start stop"),
		["jit.util"] = all(ACCESS, [[funcbc funcinfo funck funcuvname ircalladdr traceexitstub traceinfo traceir tracek
			tracemc tracesnap]]),
		-- The pointers that a buffer's `ref` and `reserve` return read and write any memory.
		["string.buffer"] = all(ACCESS, "decode encode new"),
	},
}
