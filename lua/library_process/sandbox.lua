-- Has the kernel refuse this process what the program didn't give it: files, sockets, programs, and system calls by which it could leave. The library
-- may have been taken over by whoever made what it reads. It uses the FFI, so only names are checked in it; nothing but child_start.lua may load it.
--
--   lock(ffi, limits) -> whether files are limited, or raises. limits: made by library_process.libraries, which knows the numbers:
--     read, write: paths, for everything below them. calls: numbers of the system calls that fail. domains: which kinds of sockets it can make
--     landlock: { create, add, restrict }: numbers of its calls. architecture: AUDIT_ARCH_*. socket: number of that call
-- Weaker than lua/linux/seccomp_filter.lua: that lists what is allowed, which nobody can for a library that isn't known, and there no memory can be
-- executed, which LuaJIT needs to call back.

-- linux/landlock.h, linux/seccomp.h, linux/filter.h
local WRITE = 0x2 + 0x10 + 0x20 + 0x40 + 0x80 + 0x100 + 0x200 + 0x400 + 0x800 + 0x1000 + 0x2000 + 0x4000
local READ = 0x4 + 0x8
local EXECUTE, IOCTL_DEV, RESOLVE_UNIX = 0x1, 0x8000, 0x10000
-- What each version of Landlock knows of: files, TCP and UDP, and scopes (abstract sockets, signals).
local VERSIONS = { { 0x1fff, 0, 0 }, { 0x3fff, 0, 0 }, { 0x7fff, 0, 0 }, { 0x7fff, 3, 0 }, { 0xffff, 3, 0 }, { 0xffff, 3, 3 } }

return function(ffi, limits)
	ffi.cdef([[
	long apart_syscall(long, ...) __asm__("syscall"); int apart_open(const char *, int, ...) __asm__("open"); int apart_close(int) __asm__("close");
	int apart_prctl(int, unsigned long, unsigned long, unsigned long, unsigned long) __asm__("prctl");
	typedef struct { uint64_t files, network, scopes; } ApartRules; typedef struct __attribute__((packed)) { uint64_t files; int32_t parent; } ApartRule;
	typedef struct { uint16_t code; uint8_t yes, no; uint32_t k; } ApartStep; typedef struct { uint16_t count; ApartStep *steps; } ApartProgram;
	typedef struct { uint64_t most, highest; } ApartLimit; int apart_setrlimit(int, const ApartLimit *) __asm__("setrlimit");
	]])
	local C = ffi.C
	local bit = require("bit")
	-- RLIMIT_CORE: what the library read isn't left in a file.
	C.apart_setrlimit(4, ffi.new("ApartLimit", 0, 0))
	-- PR_SET_NO_NEW_PRIVS
	assert(C.apart_prctl(38, 1, 0, 0, 0) == 0, "cannot give up rights")
	local function null() return ffi.cast("void *", nil) end
	local newest = tonumber(C.apart_syscall(limits.landlock.create, null(), ffi.cast("size_t", 0), ffi.cast("uint32_t", 1)))
	local is_limited, by_socket = false, false
	if newest >= 1 then
		local version = VERSIONS[math.min(newest, #VERSIONS)]
		local files = version[1]
		local rules
		-- Since some version, connecting to a socket's file is a right of its own.
		for _, more in ipairs({ RESOLVE_UNIX, 0 }) do
			rules = tonumber(C.apart_syscall(limits.landlock.create, ffi.new("ApartRules[1]", { { files + more, limits.has_network and 0 or version[2], version[3] } }), ffi.cast("size_t", 24), ffi.cast("uint32_t", 0)))
			if rules >= 0 then
				files, by_socket = files + more, more > 0
				break
			end
		end
		assert(rules >= 0, "cannot make rules for files")
		local function allow(path, rights, is_needed)
			-- O_PATH + O_CLOEXEC
			local at = C.apart_open(path, 0x200000 + 0x80000)
			if at < 0 then
				assert(not is_needed, "there's no " .. path)
				return
			end
			local rule = ffi.new("ApartRule[1]", { { bit.band(rights, files), at } })
			if C.apart_syscall(limits.landlock.add, ffi.cast("int", rules), ffi.cast("int", 1), rule, ffi.cast("uint32_t", 0)) ~= 0 then
				-- What isn't a directory doesn't take the rights for one: READ_FILE, WRITE_FILE, TRUNCATE, IOCTL_DEV, RESOLVE_UNIX.
				rule[0].files = bit.band(rights, files, 0x4 + 0x2 + 0x4000 + IOCTL_DEV + RESOLVE_UNIX)
				assert(C.apart_syscall(limits.landlock.add, ffi.cast("int", rules), ffi.cast("int", 1), rule, ffi.cast("uint32_t", 0)) == 0, "cannot allow " .. path)
			end
			C.apart_close(at)
		end
		for _, path in ipairs(limits.libraries) do allow(path, READ, false) end
		for _, path in ipairs(limits.read) do allow(path, READ, true) end
		for _, path in ipairs(limits.write) do allow(path, READ + WRITE + IOCTL_DEV, true) end
		-- A kernel without this right refuses a rule with nothing else in it. What that means is decided below.
		if by_socket then for _, path in ipairs(limits.sockets) do allow(path, RESOLVE_UNIX, true) end end
		assert(C.apart_syscall(limits.landlock.restrict, ffi.cast("int", rules), ffi.cast("uint32_t", 0)) == 0, "cannot limit files")
		C.apart_close(rules)
		is_limited = true
	end
	assert(is_limited or limits.may_be_open, "this system can't limit which files a program reaches (Landlock)")
	-- Without the right for sockets' files, whoever may use one socket may use all.
	assert(by_socket or #limits.sockets == 0 or limits.may_be_open, "this system can't limit which sockets a program reaches")

	local LOAD, EQUAL, ANSWER = 0x20, 0x15, 0x06
	local ALLOW, REFUSE, KILL = 0x7fff0000, 0x50000 + 1, 0x80000000
	local steps = {}
	local function add(code, k, yes, no) steps[#steps + 1] = { code, yes or 0, no or 0, k } end
	add(LOAD, 4)
	add(EQUAL, limits.architecture, 1, 0)
	add(ANSWER, KILL)
	add(LOAD, 0)
	for _, number in ipairs(limits.calls) do
		add(EQUAL, number, 0, 1)
		add(ANSWER, REFUSE)
	end
	-- AF_* is the first argument of socket().
	add(EQUAL, limits.socket, 0, #limits.domains * 2 + 2)
	add(LOAD, 16)
	for _, domain in ipairs(limits.domains) do
		add(EQUAL, domain, 0, 1)
		add(ANSWER, ALLOW)
	end
	add(ANSWER, REFUSE)
	add(ANSWER, ALLOW)
	local list = ffi.new("ApartStep[?]", #steps, steps)
	-- PR_SET_SECCOMP, SECCOMP_MODE_FILTER
	assert(C.apart_prctl(22, 2, ffi.cast("uintptr_t", ffi.new("ApartProgram[1]", { { #steps, list } })), 0, 0) == 0, "this system has no filters for system calls (seccomp)")
	return is_limited
end
