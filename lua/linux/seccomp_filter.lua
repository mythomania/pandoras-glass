-- Limits this process to system calls for operation it has already opened, and for its own memory, threads and time. This also applies to code
-- that a malicious file injects, unless it uses a vulnerability of the kernel. docs/media.md, "What it may still do", says operation was tested.
-- It hasn't been attacked by anybody who wants to get out.
local bit = require("bit")
local libc = require("c.libc")
local processes = require("sandboxed_process.process")

--: local SandboxLimits = processes.SandboxLimits
-- operand: k of struct sock_filter. target_if_true, target_if_false: names of labels, or "" for the next instruction.
--: FilterInstruction = { code = Number, operand = Number, target_if_true = String, target_if_false = String }

-- Offsets in struct seccomp_data, which the filter reads: the system call number, the architecture, and the low half of each argument, with
--   indexes from 0.
local SYSTEM_CALL_NUMBER_OFFSET, ARCHITECTURE_OFFSET = 0, 4
local function argument_offset(index) return 16 + 8 * index end

-- AUDIT_ARCH_* of linux/audit.h: the machine type of ELF, 64 bits, little endian.
local AUDIT_ARCHITECTURES = { x86_64 = 0xC000003E, aarch64 = 0xC00000B7 }

-- The flags with which musl 1.2.6 starts a thread (src/thread/pthread_create.c:243). Any other combination could start a process. CLONE_VM,
-- FS, FILES, SIGHAND, THREAD, SYSVSEM, SETTLS, PARENT_SETTID, CHILD_CLEARTID and DETACHED of linux/sched.h.
local THREAD_CLONE_FLAGS = 0x100 + 0x200 + 0x400 + 0x800 + 0x10000 + 0x40000 + 0x80000 + 0x100000 + 0x200000 + 0x400000

-- linux/bpf_common.h: BPF_LD|BPF_W|BPF_ABS, BPF_JMP|BPF_JEQ|BPF_K, BPF_JMP|BPF_JSET|BPF_K and BPF_RET|BPF_K.
local LOAD, JUMP_IF_EQUAL, JUMP_IF_ANY_BIT, RETURN = 0x20, 0x15, 0x45, 0x06

local M = {}

-- Returns whether Landlock helps, or nil and an error message if the process isn't limited. Can't be undone. Without allows_jit, LuaJIT can
-- neither compile nor create callbacks afterwards, because both need executable memory.
function M.enter_sandbox(c, architecture, limits)
	--: is(c, libc.Library)
	--: is(architecture, String)
	--: is(limits, SandboxLimits)
	--: returns(Optional(Boolean), Optional(String))

	-- These only use what the caller passes: an open descriptor or memory. None of them can open anything.
	local ALLOWED = {
		c.SYS_read, c.SYS_write, c.SYS_pread64, c.SYS_lseek, c.SYS_fstat, c.SYS_close,
		-- musl's pwrite uses both, with F_GETFL in between (src/unistd/pwrite.c).
		c.SYS_pwritev2, c.SYS_pwrite64,
		c.SYS_brk, c.SYS_munmap, c.SYS_mremap, c.SYS_madvise,
		c.SYS_futex, c.SYS_sched_yield, c.SYS_sched_getaffinity, c.SYS_set_robust_list, c.SYS_gettid,
		c.SYS_clock_gettime, c.SYS_gettimeofday, c.SYS_clock_nanosleep, c.SYS_nanosleep, c.SYS_getrandom,
		c.SYS_rt_sigaction, c.SYS_rt_sigprocmask, c.SYS_rt_sigreturn, c.SYS_restart_syscall,
		c.SYS_exit, c.SYS_exit_group,
	}

	local function describe_error(operation, errno)
		--: is(operation, String)
		--: is(errno, Optional(Number))
		--: returns(String)
		return operation .. ": " .. (errno and c.strerror(errno) or "unknown error")
	end

	local function set_resource_limit(resource, max_value)
		--: is(resource, Number)
		--: is(max_value, Number)
		--: returns(Boolean, Optional(Number))
		local rlimit = c.new.rlimit(1)
		rlimit:set_rlim_cur(0, max_value)
		rlimit:set_rlim_max(0, max_value)
		return c.setrlimit(resource, rlimit)
	end

	-- A system call that isn't allowed fails with EPERM, so a library can continue without it. System calls of another architecture have
	-- other numbers, so they kill the process.
	local function create_filter(audit_architecture)
		--: is(audit_architecture, Number)
		--: returns(libc.sock_filter)
		local instructions, label_positions = {}, {}
		--: is(instructions, List(FilterInstruction))
		--: is(label_positions, Map(String, Number))
		local function add_instruction(code, operand, target_if_true, target_if_false)
			--: is(target_if_true, Optional(String))
			--: is(target_if_false, Optional(String))
			--: returns()
			instructions[#instructions + 1] = { code = code, operand = operand, target_if_true = target_if_true or "", target_if_false = target_if_false or "" }
		end
		local function add_label(name)
			--: is(name, String)
			--: returns()
			label_positions[name] = #instructions
		end
		add_instruction(LOAD, ARCHITECTURE_OFFSET)
		add_instruction(JUMP_IF_EQUAL, audit_architecture, "", "kill")
		add_instruction(LOAD, SYSTEM_CALL_NUMBER_OFFSET)
		for _, number in ipairs(ALLOWED) do add_instruction(JUMP_IF_EQUAL, number, "allow") end
		add_instruction(JUMP_IF_EQUAL, c.SYS_mmap, "memory")
		add_instruction(JUMP_IF_EQUAL, c.SYS_mprotect, "memory")
		add_instruction(JUMP_IF_EQUAL, c.SYS_fcntl, "descriptor")
		add_instruction(JUMP_IF_EQUAL, c.SYS_clone, "", "refuse")
		add_instruction(LOAD, argument_offset(0))
		add_instruction(JUMP_IF_EQUAL, THREAD_CLONE_FLAGS, "allow", "refuse")
		add_label("descriptor")
		add_instruction(LOAD, argument_offset(1))
		add_instruction(JUMP_IF_EQUAL, c.F_GETFL, "allow")
		-- FFmpeg reads from a duplicate of the input descriptor (fd_dup in libavformat/file.c).
		add_instruction(JUMP_IF_EQUAL, c.F_DUPFD_CLOEXEC, "allow")
		add_instruction(JUMP_IF_EQUAL, c.F_SETFD, "allow", "refuse")
		-- Executable memory is only for LuaJIT's compiler. `prot` is the third argument of both calls.
		add_label("memory")
		add_instruction(LOAD, argument_offset(2))
		add_instruction(JUMP_IF_ANY_BIT, c.PROT_EXEC, limits.allows_jit and "allow" or "refuse", "allow")
		add_label("allow")
		add_instruction(RETURN, c.SECCOMP_RET_ALLOW)
		add_label("refuse")
		add_instruction(RETURN, c.SECCOMP_RET_ERRNO + c.EPERM)
		add_label("kill")
		add_instruction(RETURN, c.SECCOMP_RET_KILL_PROCESS)
		local program = c.new.sock_filter(#instructions)
		for index, instruction in ipairs(instructions) do
			local function find_jump_distance(name)
				--: is(name, String)
				--: returns(Number)
				local target_position = label_positions[name]
				return target_position and target_position - index or 0
			end
			program:set_code(index - 1, instruction.code)
			program:set_k(index - 1, instruction.operand)
			program:set_jt(index - 1, find_jump_distance(instruction.target_if_true))
			program:set_jf(index - 1, find_jump_distance(instruction.target_if_false))
		end
		return program
	end

	-- Returns whether Landlock denies everything that this kernel's version of it can deny. The kernel refuses access rights that it
	-- doesn't know, so the newest version is tried first (landlock.7, the table in "VERSIONS").
	local function restrict_with_landlock()
		local version_1_rights = 2 ^ 13 - 1 -- LANDLOCK_ACCESS_FS_EXECUTE to LANDLOCK_ACCESS_FS_MAKE_SYM
		local version_5_rights = version_1_rights + c.LANDLOCK_ACCESS_FS_REFER + c.LANDLOCK_ACCESS_FS_TRUNCATE + c.LANDLOCK_ACCESS_FS_IOCTL_DEV
		local tcp_rights = c.LANDLOCK_ACCESS_NET_BIND_TCP + c.LANDLOCK_ACCESS_NET_CONNECT_TCP
		local udp_rights = c.LANDLOCK_ACCESS_NET_BIND_UDP + c.LANDLOCK_ACCESS_NET_CONNECT_SEND_UDP
		local scopes = c.LANDLOCK_SCOPE_ABSTRACT_UNIX_SOCKET + c.LANDLOCK_SCOPE_SIGNAL
		local versions = {
			{ version_5_rights + c.LANDLOCK_ACCESS_FS_RESOLVE_UNIX, tcp_rights + udp_rights, scopes },
			{ version_5_rights + c.LANDLOCK_ACCESS_FS_RESOLVE_UNIX, tcp_rights, scopes },
			{ version_5_rights, tcp_rights, scopes },
			{ version_5_rights, tcp_rights, 0 },
			{ version_5_rights - c.LANDLOCK_ACCESS_FS_IOCTL_DEV, tcp_rights, 0 },
			{ version_5_rights - c.LANDLOCK_ACCESS_FS_IOCTL_DEV, 0, 0 },
			{ version_1_rights + c.LANDLOCK_ACCESS_FS_REFER, 0, 0 },
			{ version_1_rights, 0, 0 },
		}
		for _, version in ipairs(versions) do
			local ruleset_attributes = c.new.landlock_ruleset_attr(1)
			ruleset_attributes:set_handled_access_fs(0, version[1] or 0)
			ruleset_attributes:set_handled_access_net(0, version[2] or 0)
			ruleset_attributes:set_scoped(0, version[3] or 0)
			local ruleset_descriptor = c.syscall_SYS_landlock_create_ruleset(ruleset_attributes, 0)
			if ruleset_descriptor then
				local has_succeeded = c.syscall_SYS_landlock_restrict_self(ruleset_descriptor, 0)
				c.close(ruleset_descriptor)
				return has_succeeded
			end
		end
		return false
	end

	local audit_architecture = AUDIT_ARCHITECTURES[architecture]
	if not audit_architecture then return nil, "nothing is known about locking on " .. architecture end
	local has_succeeded, errno = set_resource_limit(c.RLIMIT_AS, limits.max_memory_bytes)
	if has_succeeded then has_succeeded, errno = set_resource_limit(c.RLIMIT_FSIZE, limits.max_shared_memory_bytes) end
	-- A core dump would write the content of the input file to the disk.
	if has_succeeded then has_succeeded, errno = set_resource_limit(c.RLIMIT_CORE, 0) end
	if not has_succeeded then return nil, describe_error("cannot limit what it uses", errno) end
	has_succeeded, errno = c.prctl_PR_SET_NO_NEW_PRIVS(1, 0, 0, 0)
	if not has_succeeded then return nil, describe_error("cannot give up rights", errno) end
	local does_landlock_help = restrict_with_landlock()
	local program = c.new.sock_fprog(1)
	program:set_filter(0, create_filter(audit_architecture))
	has_succeeded, errno = c.prctl_PR_SET_SECCOMP(c.SECCOMP_MODE_FILTER, program)
	if not has_succeeded then return nil, describe_error("this system has no filters for system calls (seccomp)", errno) end
	return does_landlock_help
end

return M
