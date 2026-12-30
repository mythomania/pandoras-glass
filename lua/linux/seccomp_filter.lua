-- Has the kernel refuse this process every system call but a few, those for what
-- it has open, and for memory, threads and time of its own; also to code that a
-- broken file has smuggled in, unless that finds a hole in the kernel. docs/media.md,
-- "What it may still do", has what was tried. Nobody who wants out has attacked it.
--
--   lock(c, architecture, limits) -> whether Landlock helps, or nil and why it
--     isn't locked. c: the C library (c.libc); architecture: "x86_64" or
--     "aarch64"
--   limits: { memory, file }: how many bytes of addresses the process can have,
--     and how long a file can become that it writes to; compiles: whether it can
--     make memory that can be executed
--
-- Afterwards, unless it `compiles`, LuaJIT can't compile, and no callback can be
-- made: both need memory that can be executed.
local bit = require("bit")
local libc = require("c.libc")
local processes = require("sandboxed_process.process")

--: local Limits = processes.SandboxLimits
-- on_true, on_false: names of places in the program, or "" for what follows
--: Step = { code = Number, k = Number, on_true = String, on_false = String }

-- What a filter runs on, `struct seccomp_data`: where the number of the call
-- is, the architecture, and the low half of each argument, from 0.
local NUMBER_AT, ARCHITECTURE_AT = 0, 4
local function argument_at(index) return 16 + 8 * index end

-- AUDIT_ARCH_* of linux/audit.h: the machine of ELF, with 64 bits, low byte first.
local ARCHITECTURES = { x86_64 = 0xC000003E, aarch64 = 0xC00000B7 }

-- The flags with which musl 1.2.6 starts a thread (src/thread/pthread_create.c:
-- 243), and nothing else: another set would be another kind of process.
-- CLONE_VM, FS, FILES, SIGHAND, THREAD, SYSVSEM, SETTLS, PARENT_SETTID,
-- CHILD_CLEARTID and DETACHED of linux/sched.h.
local THREAD = 0x100 + 0x200 + 0x400 + 0x800 + 0x10000 + 0x40000 + 0x80000 + 0x100000 + 0x200000 + 0x400000

-- linux/bpf_common.h: BPF_LD|BPF_W|BPF_ABS, BPF_JMP|BPF_JEQ|BPF_K,
-- BPF_JMP|BPF_JSET|BPF_K and BPF_RET|BPF_K.
local LOAD, IF_EQUAL, IF_ANY_BIT, ANSWER = 0x20, 0x15, 0x45, 0x06

local function lock(c, architecture, limits)
	--: is(c, libc.Library)
	--: is(architecture, String)
	--: is(limits, Limits)
	--: returns(Optional(Boolean), Optional(String))

	-- Everything these need comes from the caller: a descriptor it has open, or
	-- memory. None of them can open anything.
	local ALLOWED = {
		c.SYS_read, c.SYS_write, c.SYS_pread64, c.SYS_lseek, c.SYS_fstat, c.SYS_close,
		-- Both are pwrite (src/unistd/pwrite.c), which looks at F_GETFL in between.
		c.SYS_pwritev2, c.SYS_pwrite64,
		c.SYS_brk, c.SYS_munmap, c.SYS_mremap, c.SYS_madvise,
		c.SYS_futex, c.SYS_sched_yield, c.SYS_sched_getaffinity, c.SYS_set_robust_list, c.SYS_gettid,
		c.SYS_clock_gettime, c.SYS_gettimeofday, c.SYS_clock_nanosleep, c.SYS_nanosleep, c.SYS_getrandom,
		c.SYS_rt_sigaction, c.SYS_rt_sigprocmask, c.SYS_rt_sigreturn, c.SYS_restart_syscall,
		c.SYS_exit, c.SYS_exit_group,
	}

	local function why(what, reason)
		--: is(what, String)
		--: is(reason, Optional(Number))
		--: returns(String)
		return what .. ": " .. (reason and c.strerror(reason) or "unknown error")
	end

	local function limit(which, most)
		--: is(which, Number)
		--: is(most, Number)
		--: returns(Boolean, Optional(Number))
		local rlimit = c.new.rlimit(1)
		rlimit:set_rlim_cur(0, most)
		rlimit:set_rlim_max(0, most)
		return c.setrlimit(which, rlimit)
	end

	-- A call that isn't listed fails with EPERM, so that a library can go on
	-- without it. One of another architecture has other numbers, and ends the
	-- process.
	local function filter(own)
		--: is(own, Number)
		--: returns(libc.sock_filter)
		local steps, places = {}, {}
		--: is(steps, List(Step))
		--: is(places, Map(String, Number))
		local function add(code, k, on_true, on_false)
			--: is(on_true, Optional(String))
			--: is(on_false, Optional(String))
			--: returns()
			steps[#steps + 1] = { code = code, k = k, on_true = on_true or "", on_false = on_false or "" }
		end
		local function place(name)
			--: is(name, String)
			--: returns()
			places[name] = #steps
		end
		add(LOAD, ARCHITECTURE_AT)
		add(IF_EQUAL, own, "", "kill")
		add(LOAD, NUMBER_AT)
		for _, number in ipairs(ALLOWED) do add(IF_EQUAL, number, "allow") end
		add(IF_EQUAL, c.SYS_mmap, "memory")
		add(IF_EQUAL, c.SYS_mprotect, "memory")
		add(IF_EQUAL, c.SYS_fcntl, "descriptor")
		add(IF_EQUAL, c.SYS_clone, "", "refuse")
		add(LOAD, argument_at(0))
		add(IF_EQUAL, THREAD, "allow", "refuse")
		place("descriptor")
		add(LOAD, argument_at(1))
		add(IF_EQUAL, c.F_GETFL, "allow")
		-- FFmpeg reads from a copy of the film's descriptor (fd_dup in libavformat/file.c).
		add(IF_EQUAL, c.F_DUPFD_CLOEXEC, "allow")
		add(IF_EQUAL, c.F_SETFD, "allow", "refuse")
		-- Memory that can be executed is only made for LuaJIT's compiler: `prot` is the third argument of both.
		place("memory")
		add(LOAD, argument_at(2))
		add(IF_ANY_BIT, c.PROT_EXEC, limits.allows_jit and "allow" or "refuse", "allow")
		place("allow")
		add(ANSWER, c.SECCOMP_RET_ALLOW)
		place("refuse")
		add(ANSWER, c.SECCOMP_RET_ERRNO + c.EPERM)
		place("kill")
		add(ANSWER, c.SECCOMP_RET_KILL_PROCESS)
		local program = c.new.sock_filter(#steps)
		for i, step in ipairs(steps) do
			local function distance(name)
				--: is(name, String)
				--: returns(Number)
				local to = places[name]
				return to and to - i or 0
			end
			program:set_code(i - 1, step.code)
			program:set_k(i - 1, step.k)
			program:set_jt(i - 1, distance(step.on_true))
			program:set_jf(i - 1, distance(step.on_false))
		end
		return program
	end

	-- Whether Landlock refuses all that this kernel's version of it knows. A
	-- version refuses rights that it doesn't have, so the newest is tried first:
	-- the table under VERSIONS in landlock.7.
	local function landlock()
		local first = 2 ^ 13 - 1 -- LANDLOCK_ACCESS_FS_EXECUTE to LANDLOCK_ACCESS_FS_MAKE_SYM
		local fifth = first + c.LANDLOCK_ACCESS_FS_REFER + c.LANDLOCK_ACCESS_FS_TRUNCATE + c.LANDLOCK_ACCESS_FS_IOCTL_DEV
		local tcp = c.LANDLOCK_ACCESS_NET_BIND_TCP + c.LANDLOCK_ACCESS_NET_CONNECT_TCP
		local udp = c.LANDLOCK_ACCESS_NET_BIND_UDP + c.LANDLOCK_ACCESS_NET_CONNECT_SEND_UDP
		local scopes = c.LANDLOCK_SCOPE_ABSTRACT_UNIX_SOCKET + c.LANDLOCK_SCOPE_SIGNAL
		local versions = {
			{ fifth + c.LANDLOCK_ACCESS_FS_RESOLVE_UNIX, tcp + udp, scopes },
			{ fifth + c.LANDLOCK_ACCESS_FS_RESOLVE_UNIX, tcp, scopes },
			{ fifth, tcp, scopes },
			{ fifth, tcp, 0 },
			{ fifth - c.LANDLOCK_ACCESS_FS_IOCTL_DEV, tcp, 0 },
			{ fifth - c.LANDLOCK_ACCESS_FS_IOCTL_DEV, 0, 0 },
			{ first + c.LANDLOCK_ACCESS_FS_REFER, 0, 0 },
			{ first, 0, 0 },
		}
		for _, version in ipairs(versions) do
			local rights = c.new.landlock_ruleset_attr(1)
			rights:set_handled_access_fs(0, version[1] or 0)
			rights:set_handled_access_net(0, version[2] or 0)
			rights:set_scoped(0, version[3] or 0)
			local rules = c.syscall_SYS_landlock_create_ruleset(rights, 0)
			if rules then
				local ok = c.syscall_SYS_landlock_restrict_self(rules, 0)
				c.close(rules)
				return ok
			end
		end
		return false
	end

	local own = ARCHITECTURES[architecture]
	if not own then return nil, "nothing is known about locking on " .. architecture end
	local ok, reason = limit(c.RLIMIT_AS, limits.max_memory_bytes)
	if ok then ok, reason = limit(c.RLIMIT_FSIZE, limits.max_shared_memory_bytes) end
	-- A core dump would be a file with all of the film in it.
	if ok then ok, reason = limit(c.RLIMIT_CORE, 0) end
	if not ok then return nil, why("cannot limit what it uses", reason) end
	ok, reason = c.prctl_PR_SET_NO_NEW_PRIVS(1, 0, 0, 0)
	if not ok then return nil, why("cannot give up rights", reason) end
	local helps = landlock()
	local program = c.new.sock_fprog(1)
	program:set_filter(0, filter(own))
	ok, reason = c.prctl_PR_SET_SECCOMP(c.SECCOMP_MODE_FILTER, program)
	if not ok then return nil, why("this system has no filters for system calls (seccomp)", reason) end
	return helps
end

return lock
