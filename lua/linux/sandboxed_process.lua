-- Starts the processes of sandboxed_process.process on Linux. Each is a new LuaJIT process that gives up its own permissions
-- (linux.sandboxed_process_child).
local file_descriptors = require("linux.file_descriptors")
local libc = require("c.libc")
local luajit_processes = require("linux.luajit_processes")
local memories = require("bind.memory")
local sandboxed_process = require("sandboxed_process.process")
local socket_event_loops = require("linux.socket_event_loop")

-- The unit of times in /proc/PID/stat: USER_HZ is 100 on all architectures (include/asm-generic/param.h).
local CLOCK_TICK_MS = 10

--: LinuxSandboxedProcessDependencies = { c = libc.Library, memory = memories.Memory, architecture = String, root = String, socket_event_loop = socket_event_loops.SocketEventLoop, read_file = Function({ String }, { Optional(String) }), now_ms = Function({}, { Number }) }
--: is_data_type(LinuxSandboxedProcessDependencies)
--: extends(LinuxSandboxedProcessDependencies, luajit_processes.LuajitProcessDependencies)

local M = {}

function M.create_sandboxed_process_starter(dependencies)
	--: is(dependencies, LinuxSandboxedProcessDependencies)
	--: returns(sandboxed_process.StartProcess)
	local c, socket_event_loop = dependencies.c, dependencies.socket_event_loop
	local started_processes = luajit_processes.create_luajit_processes(dependencies)

	local function start_process(options)
		--: is(options, sandboxed_process.SandboxedProcessOptions)
		local our_descriptor, child_descriptor, errno = c.socketpair(c.AF_UNIX, c.SOCK_STREAM + c.SOCK_CLOEXEC, 0)
		if not our_descriptor or not child_descriptor then return nil, "cannot make sockets: " .. (errno and c.strerror(errno) or "") end
		local fd = our_descriptor
		local arguments = { dependencies.root .. "/lua/sandboxed_process/child_start.lua", dependencies.root, options.module_folder_path, options.module_name,
			("%d"):format(c.getpid()), ("%d"):format(options.limits.max_memory_bytes), ("%d"):format(options.limits.max_shared_memory_bytes), options.limits.allows_jit and "1" or "0", ("%d"):format(#options.readable_file_paths) }
		for _, path in ipairs(options.readable_file_paths) do arguments[#arguments + 1] = path end
		for _, library in ipairs(options.libraries) do arguments[#arguments + 1] = library end
		-- The input file is descriptor 0, where FFmpeg's fd protocol expects it (fd_open in libavformat/file.c).
		local started_process_id, error_message = started_processes.start_luajit(arguments, options.input_file and file_descriptors.descriptor_of(options.input_file), child_descriptor, nil)
		c.close(child_descriptor)
		if not started_process_id then
			c.close(fd)
			return nil, error_message
		end
		local process_id, socket = started_process_id, socket_event_loop.socket_from_descriptor(fd)
		-- unclaimed_descriptors: Received, but not yet accepted by accept_message_attachments.
		local shared_memory_descriptor, unclaimed_descriptors = nil, {} --: is(shared_memory_descriptor, Optional(libc.Descriptor)); is(unclaimed_descriptors, List(libc.Descriptor))
		local function close_unclaimed_descriptors()
			for _, descriptor in ipairs(unclaimed_descriptors) do c.close(descriptor) end
			unclaimed_descriptors = {}
		end

		local process_handle = { set_readable_handler = function(handler) socket_event_loop.watch_descriptor(fd, handler) end, read = function(max_bytes)
			local received = socket:receive(max_bytes, 0)
			if not received then return nil end
			for _, descriptor in ipairs(received.received_descriptors) do unclaimed_descriptors[#unclaimed_descriptors + 1] = descriptor end
			return received.data
		end, write = function(bytes) socket:send(bytes) end, accept_message_attachments = function(message_kind)
			if message_kind == "p" and not shared_memory_descriptor and #unclaimed_descriptors == 1 then
				shared_memory_descriptor = table.remove(unclaimed_descriptors)
				return true
			end
			local is_valid = message_kind ~= "p" and #unclaimed_descriptors == 0 and (message_kind ~= "r" or shared_memory_descriptor ~= nil)
			close_unclaimed_descriptors()
			return is_valid
		end, get_progress = function()
			local stat = dependencies.read_file("/proc/" .. process_id .. "/stat")
			-- The command can contain spaces and parentheses. After it, utime and stime are the 12th and 13th fields (proc_pid_stat.5).
			local stat_fields = stat and stat:match("^.*%) (.*)$")
			local user_ticks, system_ticks = (stat_fields or ""):match("^" .. ("%S+ "):rep(11) .. "(%d+) (%d+)")
			local io_text = dependencies.read_file("/proc/" .. process_id .. "/io")
			local cpu_ticks = user_ticks and system_ticks and (tonumber(user_ticks) or 0) + (tonumber(system_ticks) or 0)
			return cpu_ticks and cpu_ticks * CLOCK_TICK_MS or nil, tonumber((io_text or ""):match("rchar: (%d+)") or 0) or 0
		end, read_shared_memory = function(offset, target)
			local read_total, descriptor = 0, shared_memory_descriptor
			while descriptor and read_total < target:size() do
				local read_bytes, read_errno = c.pread(descriptor, target:subarray(read_total, target:size() - read_total), offset + read_total)
				if read_bytes == 0 or not read_bytes and read_errno ~= c.EINTR then return false end
				read_total = read_total + (read_bytes or 0)
			end
			return descriptor ~= nil
		end, terminate_after = function(timeout_ms, on_exited)
			if not timeout_ms then c.kill(process_id, c.SIGKILL) end
			started_processes.wait_for_exit(process_id, timeout_ms and dependencies.now_ms() + timeout_ms or nil, on_exited)
		end, close = function()
			socket:close()
			close_unclaimed_descriptors()
			if shared_memory_descriptor then c.close(shared_memory_descriptor) end
			shared_memory_descriptor = nil
		end } --: is(process_handle, sandboxed_process.ProcessHandle)
		return process_handle, nil
	end
	--: is(start_process, sandboxed_process.StartProcess)
	return start_process
end

return M
