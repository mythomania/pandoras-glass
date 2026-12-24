-- The names that the bundled LuaJIT (relver 1795877850) provides, for names.lua: true, or for a library a table of
-- its names. Which of them exist inside the program is up to lua/sandbox.lua.
local function all(names)
	local fields = {}
	for name in names:gmatch("%S+") do
		fields[name] = true
	end
	return fields
end

local globals = all([[_G _VERSION arg assert collectgarbage dofile error gcinfo getfenv getmetatable ipairs load loadfile
	loadstring module newproxy next pairs pcall print rawequal rawget rawset require select setfenv setmetatable
	tonumber tostring type unpack xpcall]])
globals.string = all("byte char dump find format gmatch gsub len lower match rep reverse sub upper")
globals.table = all("concat foreach foreachi getn insert maxn move remove sort")
globals.math = all([[abs acos asin atan atan2 ceil cos cosh deg exp floor fmod frexp huge ldexp log log10 max min
	modf pi pow rad random randomseed sin sinh sqrt tan tanh]])
globals.bit = all("arshift band bnot bor bswap bxor lshift rol ror rshift tobit tohex")
globals.coroutine = all("create isyieldable resume running status wrap yield")
globals.io = all("close flush input lines open output popen read stderr stdin stdout tmpfile type write")
globals.os = all("clock date difftime execute exit getenv remove rename setlocale time tmpname")
globals.package = all("config cpath loaded loaders loadlib path preload searchpath seeall")
globals.debug = all([[debug getfenv gethook getinfo getlocal getmetatable getregistry getupvalue setfenv sethook
	setlocal setmetatable setupvalue traceback upvalueid upvaluejoin]])
globals.jit = all("arch attach flush off on os security status version version_num")
globals.jit.opt = all("start")

return {
	globals = globals,
	-- What `require` returns for the modules that are built in.
	modules = {
		_G = globals._G, bit = globals.bit, coroutine = globals.coroutine, debug = globals.debug, io = globals.io,
		jit = globals.jit, ["jit.opt"] = globals.jit.opt, math = globals.math, os = globals.os,
		package = globals.package, string = globals.string, table = globals.table,
		["table.clear"] = true, ["table.new"] = true,
		ffi = all([[C abi alignof arch cast cdef copy errno fill gc istype load metatype new offsetof os sizeof
			string typeinfo typeof]]),
		["jit.profile"] = all("dumpstack start stop"),
		["jit.util"] = all([[funcbc funcinfo funck funcuvname ircalladdr traceexitstub traceinfo traceir tracek
			tracemc tracesnap]]),
		["string.buffer"] = all("decode encode new"),
	},
}
