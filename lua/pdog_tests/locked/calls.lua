-- What fails in a process that locked itself: each system call that isn't
-- listed, and memory that can be executed.
--
--   luajit lua/pdog_tests/locked/calls.lua calls: prints what didn't fail, or "all of them"
--   luajit lua/pdog_tests/locked/calls.lua orphan: starts a locked process, prints its
--     id, and is killed
--
-- It is outside, as it calls the kernel by numbers.
local root = arg[0]:match("^(.*)lua/pdog_tests/locked/[^/]*$") .. "."
local ffi = require("ffi")
jit.off()
local modules = dofile(root .. "/lua/sandbox.lua").modules(root .. "/lua/")
modules.install()
local sys = dofile(root .. "/lua/linux.lua")({ root = root, only_c = true })
local c = sys.c

if arg[1] == "orphan" then
	local socket = require("linux.sockets").create_socket_event_loop(c, sys.memory, print)
	local now_ms = require("linux.processes").create_process_functions(c).now_ms
	local pid
	local noting = setmetatable({ posix_spawn = function(...)
		pid = c.posix_spawn(...)
		return pid
	end }, { __index = c })
	local start = require("sandboxed_process.process")({ start_process = require("linux.sandboxed_process").create_sandboxed_process_starter({ c = noting, memory = sys.memory, architecture = sys.architecture, root = root, socket_event_loop = socket,
		read_file = require("linux.files")(c, sys.memory).read_file, now_ms = now_ms }), schedule = socket.schedule, now_ms = now_ms, log = print })
	local process = assert(start({ module_folder_path = root .. "/lua/pdog_tests/", module_name = "locked/work", libraries = {},
		readable_file_paths = {}, limits = { max_memory_bytes = 2 ^ 30, max_shared_memory_bytes = 2 ^ 20 }, max_start_cpu_ms = 5000 }))
	local is_there = false
	process:send_request({ 1 }, "echo", 5000, function(answer) is_there = answer ~= nil end)
	local one = c.socketpair(c.AF_UNIX, c.SOCK_STREAM + c.SOCK_CLOEXEC, 0)
	local idle = socket.socket_from_descriptor(one)
	while not is_there and not process:find_exit_error_message() do idle:receive(1, 100) end
	io.write(process:find_exit_error_message() or pid, "\n")
	io.flush()
	c.kill(c.getpid(), c.SIGKILL)
end

ffi.cdef([[
	long syscall(long number, ...);
	void *mmap(void *start, size_t length, int prot, int flags, int fd, long offset);
	int mprotect(void *start, size_t length, int prot);
	int pthread_create(void **thread, const void *attributes, void *start, void *argument);
	int pthread_join(void *thread, void **result);
	int sched_yield(void);
]])
local READ, WRITE, EXECUTE, PRIVATE = 1, 2, 4, 0x22 -- MAP_PRIVATE | MAP_ANONYMOUS
local FAILED = ffi.cast("void *", -1)
local page = ffi.C.mmap(nil, 65536, READ + WRITE, PRIVATE, -1, 0)
assert(page ~= FAILED)

local may = {}
for name in ([[read write pread64 pwrite64 pwritev2 lseek fstat close brk munmap mremap madvise futex sched_yield sched_getaffinity
	set_robust_list gettid clock_gettime gettimeofday clock_nanosleep nanosleep getrandom rt_sigaction rt_sigprocmask
	rt_sigreturn restart_syscall exit exit_group mmap mprotect]]):gmatch("%S+") do
	may[c["SYS_" .. name]] = true
end

local helps, why = require("linux.seccomp_filter").enter_sandbox(c, sys.architecture, { max_memory_bytes = 2 ^ 30, max_shared_memory_bytes = 4096 })
if helps == nil then error(why, 0) end

local function whole(value) return ffi.new("long", value) end
-- stdio writes with writev, which isn't listed.
local function say(text) ffi.C.syscall(c.SYS_write, whole(1), ffi.cast("const char *", text .. "\n"), whole(#text + 1)) end

local wrong = {}
local function refused(what, result, reason)
	if tonumber(result) ~= -1 or ffi.errno() ~= (reason or c.EPERM) then wrong[#wrong + 1] = what end
end
local function call(number, ...)
	ffi.errno(0)
	return ffi.C.syscall(number, ...)
end
-- If this one gets through, nothing is locked, and trying the rest could do harm.
if tonumber(call(c.SYS_getppid)) ~= -1 then error("nothing is locked") end
local none = whole(-1)
-- uretprobe and uprobe, which the kernel lets through on x86_64 whatever a
-- filter says (kernel/seccomp.c of Linux 7.3.5, seccomp_uprobe_exception). They
-- end a process that no debugger prepared for them.
local PASSED = sys.architecture == "x86_64" and { [335] = true, [336] = true } or {}
for number = 0, 1023 do
	if not may[number] and not PASSED[number] then refused("call " .. number, call(number, none, none, none, none, none, none)) end
end
-- x86_64 has a second set of numbers for programs with short addresses.
if sys.architecture == "x86_64" then refused("a call of x32", call(0x40000000 + c.SYS_getppid)) end

local THREAD = 0x7d0f00
for what, flags in pairs({ ["fork"] = c.SIGCHLD, ["vfork"] = 0x4100 + c.SIGCHLD, ["a thread with files of its own"] = THREAD - 0x400,
	["a thread with a network of its own"] = THREAD + 0x40000000 }) do
	refused(what, call(c.SYS_clone, whole(flags), whole(0), whole(0), whole(0), whole(0)))
end

-- F_DUPFD, F_SETFL and F_SETOWN, among others.
local of_use = { [c.F_GETFL] = true, [c.F_SETFD] = true, [c.F_DUPFD_CLOEXEC] = true }
for operation = 0, 2048 do
	if not of_use[operation] then refused("fcntl " .. operation, call(c.SYS_fcntl, whole(1), whole(operation), whole(0))) end
end

local function map(prot) return ffi.C.mmap(nil, 4096, prot, PRIVATE, -1, 0) == FAILED and -1 or 0 end
for what, prot in pairs({ ["memory to execute"] = READ + EXECUTE, ["memory to write and execute"] = READ + WRITE + EXECUTE,
	["memory only to execute"] = EXECUTE }) do
	-- musl makes ENOMEM of it (src/mman/mmap.c).
	refused(what, map(prot), c.ENOMEM)
	refused(what .. ", changed later", ffi.C.mprotect(page, 4096, prot))
end
if map(READ + WRITE) ~= 0 or ffi.C.mprotect(page, 4096, READ) ~= 0 then wrong[#wrong + 1] = "ordinary memory doesn't work" end
if ffi.C.mmap(nil, 2 ^ 31, READ + WRITE, PRIVATE, -1, 0) ~= FAILED then wrong[#wrong + 1] = "more memory than the limit" end

local thread = ffi.new("void *[1]")
if ffi.C.pthread_create(thread, nil, ffi.cast("void *", ffi.C.sched_yield), nil) ~= 0 or ffi.C.pthread_join(thread[0], nil) ~= 0 then
	wrong[#wrong + 1] = "threads don't work"
end
say(#wrong == 0 and "all of them" or table.concat(wrong, "\n"))
