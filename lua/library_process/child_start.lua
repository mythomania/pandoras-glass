-- What a process with a library runs: LuaJIT, started anew by library_process.libraries, with the socket to the program as descriptor 3:
--
--   child_start.lua ROOT PARENT
--
-- What it does and may do comes as the first message. It uses the FFI and calls libraries whose descriptions can be wrong, so nothing in this process is
-- safe, and what comes out of it is only read as values (library_process.protocol).
local root, parent = ...
local ffi = require("ffi")

local modules = dofile(root .. "/lua/sandbox.lua").modules(root .. "/lua/")
modules.install()
ffi.cdef('int apart_die(int, unsigned long, ...) __asm__("prctl"); int apart_parent(void) __asm__("getppid"); int apart_setenv(const char *, const char *, int) __asm__("setenv");')
-- PR_SET_PDEATHSIG, SIGKILL: it ends with the program, whatever it does then.
ffi.C.apart_die(1, 9)
if ffi.C.apart_parent() ~= tonumber(parent) then return end

local function read(path)
	local file = io.open(path, "rb")
	local bytes = file and file:read("*a")
	if file then file:close() end
	return bytes
end
local function load_here(name, ...) return assert(loadfile(root .. "/lua/library_process/" .. name .. ".lua"))(...) end
local function texts(value)
	local list = {}
	for index, one in ipairs(value and value.items or {}) do list[index] = one end
	return list
end

load_here("child_main")({ ffi = ffi, read = read, fd = 3, time = os.time, open = function(message, tools)
	local settings = message.values[1].fields
	for name, value in pairs(settings.environment.fields) do ffi.C.apart_setenv(name, value, 1) end
	-- PR_SET_NAME. The name is a local so that it's kept until the call has read it.
	local own_name = require("pdog.startup.process_names").name("library_process/" .. settings.how)
	ffi.C.apart_die(15, ffi.cast("uintptr_t", ffi.cast("const char *", own_name)))
	local lock = load_here("sandbox")
	local limits = settings.limits.fields
	local library = load_here(settings.how, ffi, collectgarbage)({ ffi = ffi, read = read, root = root, directories = texts(settings.directories), kinds = dofile(root .. "/lua/library_process/library_metadata.lua"),
		ask = tools.ask, log = tools.log, settings = settings, compile = loadstring, uncompiled = jit.off, require = _G.require,
		lock = function()
			lock(ffi, { read = texts(limits.read), write = texts(limits.write), sockets = texts(limits.sockets), libraries = texts(limits.libraries), calls = texts(limits.calls),
				domains = texts(limits.domains), landlock = limits.landlock.fields, architecture = limits.architecture, socket = limits.socket,
				has_network = limits.has_network, may_be_open = limits.may_be_open })
		end })
	library.load(settings.name, settings.version, settings.path ~= "" and settings.path or nil)
	return library
end })
