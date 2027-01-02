-- Implements the platform of sandboxed_process.child on Linux. Descriptor 3 is the socket to the process that started this one, and
-- descriptor 0 the input file. The shared memory is a memory file that this process creates.
local libc = require("c.libc")
local memories = require("bind.memory")
local sandbox_child = require("sandboxed_process.child")
local sandbox_message = require("sandboxed_process.message")
local sandboxed_process = require("sandboxed_process.process")
local seccomp_filter = require("linux.seccomp_filter")
local socket_event_loops = require("linux.socket_event_loop")

--: SandboxChildSystem = { c = libc.Library, memory = memories.Memory, architecture = String }

local M = {}

-- Returns nil if the process that started this one has already ended. From then on, this process is killed when that one ends.
-- readable_file_paths: These files stay readable in the sandbox.
function M.create_child_platform(system, parent_process_id, limits, readable_file_paths, socket_event_loop)
	--: is(system, SandboxChildSystem)
	--: is(parent_process_id, Number)
	--: is(limits, sandboxed_process.SandboxLimits)
	--: is(readable_file_paths, List(String))
	--: is(socket_event_loop, socket_event_loops.SocketEventLoop)
	--: returns(Optional(sandbox_child.ChildProcessPlatform))
	local c, memory = system.c, system.memory

	assert((c.prctl_PR_SET_PDEATHSIG(c.SIGKILL)), "cannot end with the program")
	if c.getppid() ~= parent_process_id then return nil end

	local fd = assert((c.dup(3)), "there is no socket")
	local socket = socket_event_loop.socket_from_descriptor(fd)
	local shared_memory_descriptor = assert((c.memfd_create("locked", c.MFD_CLOEXEC)), "cannot create shared memory")
	-- FFmpeg duplicates descriptor 0 as well. All duplicates share one file position.
	local input_descriptor = assert((c.dup(0)), "there is no film")
	-- At the first use of a descriptor, lua/bind checks its type, for which a sandboxed process has no permission.
	c.lseek(input_descriptor, 0, c.SEEK_SET)
	local time_spec = c.new.timespec(1)

	-- From here on, the functions only use system calls that linux.seccomp_filter allows.
	local function read_at(descriptor, offset, buffer)
		--: is(descriptor, libc.Descriptor)
		--: is(offset, Number)
		--: is(buffer, memories.Bytes)
		--: returns(Optional(Number))
		while true do
			local read_bytes, errno = c.pread(descriptor, buffer, offset)
			if read_bytes then return read_bytes end
			if errno ~= c.EINTR then return nil end
		end
	end
	local readable_files = {} --: is(readable_files, List(sandbox_child.ReadableFile))
	for index, path in ipairs(readable_file_paths) do
		local descriptor = c.open(path, c.O_RDONLY + c.O_CLOEXEC)
		readable_files[index] = { size = descriptor and c.lseek(descriptor, 0, c.SEEK_END) or 0, read = function(offset, buffer) return descriptor and read_at(descriptor, offset, buffer) or nil end }
	end
	local function write_shared_memory(offset, bytes)
		--: is(offset, Number)
		--: is(bytes, memories.Bytes)
		--: returns(Boolean)
		local written_total = 0
		while written_total < bytes:size() do
			local written_bytes, errno = c.pwrite(shared_memory_descriptor, bytes:subarray(written_total, bytes:size() - written_total), offset + written_total)
			if not written_bytes and errno ~= c.EINTR then return false end
			written_total = written_total + (written_bytes or 0)
		end
		return true
	end

	return { memory = memory, input_file = { read = function(offset, buffer) return read_at(input_descriptor, offset, buffer) end, rewind = function() c.lseek(input_descriptor, 0, c.SEEK_SET) end }, readable_files = readable_files, shared_memory = { write = write_shared_memory }, now_ms = function()
		c.clock_gettime(c.CLOCK_MONOTONIC, time_spec)
		return time_spec:get_tv_sec(0) * 1000 + time_spec:get_tv_nsec(0) / 1e6
	end, create_shared_memory = function()
		local is_sent, error_message = socket:send(sandbox_message.serialize("p", {}, ""), { shared_memory_descriptor })
		if not is_sent then error(error_message or "", 0) end
	end, enter_sandbox = function() return seccomp_filter.enter_sandbox(c, system.architecture, limits) end, write_bytes = function(data)
		local bytes, written_total = memory.view(data), 0
		while written_total < #data do
			local written_bytes, errno = c.write(fd, bytes:view(written_total, #data - written_total))
			if not written_bytes and errno ~= c.EINTR then return false end
			written_total = written_total + (written_bytes or 0)
		end
		return true
	end, receive_bytes = function(byte_count)
		local parts, read_total = {}, 0
		--: is(parts, List(String))
		while read_total < byte_count do
			local buffer = memory.Bytes(byte_count - read_total)
			local read_bytes, errno = c.read(fd, buffer)
			if read_bytes == 0 or not read_bytes and errno ~= c.EINTR then return nil end
			if read_bytes then
				parts[#parts + 1] = buffer:text(0, read_bytes)
				read_total = read_total + read_bytes
			end
		end
		return table.concat(parts)
	end }
end

return M
