-- Shared memory, and pipes that are read and written without blocking.
local bit = require("bit")
local libc = require("c.libc")
local memories = require("bind.memory")

local band = bit.band
local min = math.min

--: local Descriptor = libc.Descriptor
--: local View = memories.View
-- Maps shared memory. Returns its pixels and a function that unmaps it, or nil.
--: MapSharedMemory = Function({ Descriptor, Number }, { Optional(memories.UInt32s), Optional(Function({}, {})) })
--: Pipe = { read_end = Descriptor, write_end = Descriptor }
-- Zeroed memory that another process can map from its descriptor.
-- map_pixels(): Returns nil if they can't be mapped. Changes to them are visible in the other processes immediately. They are zero after
--   free().
-- write(offset, source, source_offset, byte_count): Works without mapping. Returns whether it succeeded.
--: SharedMemory = {
--:   fd = Descriptor,
--:   size = Number,
--:   map_pixels = Method({}, { Optional(memories.UInt32s) }),
--:   write = Method({ Number, View, Number, Number }, { Boolean }),
--:   free = Method({}, {}),
--: }
-- create_shared_memory(name, size): size in bytes. The name is displayed in /proc/PID/fd. Returns nil and an error message if it fails.
-- read_file_and_close(fd, byte_count): Returns the first byte_count bytes of a file, or nil if it's shorter or can't be read. Closes fd in
--   any case. Doesn't change the file position, because another process can share it.
-- create_pipe(): Returns nil and an error message if it fails. Both ends are close-on-exec. Only the read end is non-blocking, because the
--   write end is for another process.
-- write(fd, bytes): Writes as much as fits into a non-blocking pipe or socket. Returns the number of bytes, or nil and errno.
-- write_all_and_close(fd, data, callback): Writes data to a pipe or socket and closes it. Calls back with whether everything was written.
--   If the reader closes its end, that is false, without a SIGPIPE.
-- read_all_and_close(fd, callback, max_bytes): Reads fd to its end and closes it. Calls back with the data, or with nil if reading fails or
--   there are more than max_bytes. max_bytes: nil for no limit. Returns a function that stops reading and closes fd, without calling back.
--: DescriptorFunctions = {
--:   close = Function({ Descriptor }, {}),
--:   create_shared_memory = Function({ String, Number }, { Optional(SharedMemory), Optional(String) }),
--:   read_file_and_close = Function({ Descriptor, Number }, { Optional(String) }),
--:   create_pipe = Function({}, { Optional(Pipe), Optional(String) }),
--:   write = Function({ Descriptor, View }, { Optional(Number), Optional(Number) }),
--:   write_all_and_close = Function({ Descriptor, String, Optional(Function({ Boolean }, {})) }, {}),
--:   read_all_and_close = Function({ Descriptor, Function({ Optional(String) }, {}), Optional(Number) }, { Function({}, {}) }),
--: }

local READ_CHUNK_BYTES = 65536

local M = {}

-- create_descriptor_functions(c, memory, watch, map_shared_memory): watch is SocketEventLoop.watch_descriptor of linux.socket_event_loop, so reading
--   and writing continues while that event loop waits. map_shared_memory is necessary only for SharedMemory.map_pixels.
function M.create_descriptor_functions(c, memory, watch, map_shared_memory)
	--: is(map_shared_memory, Optional(MapSharedMemory))
	--: is(c, libc.Library)
	--: is(memory, memories.Memory)
	--: is(watch, Function({ Descriptor, Optional(Function({}, {})), Optional(String) }, {}))
	--: returns(DescriptorFunctions)

	local function close(fd)
		--: is(fd, Descriptor)
		--: returns()
		c.close(fd)
	end

	local SharedMemoryClass = {}
	SharedMemoryClass.__index = SharedMemoryClass

	local function create_shared_memory(name, size)
		--: is(name, String)
		--: is(size, Number)
		--: returns(Optional(SharedMemory), Optional(String))
		local fd = c.memfd_create(name, c.MFD_CLOEXEC + c.MFD_ALLOW_SEALING)
		if not fd then return nil, "cannot create shared memory" end
		if not c.ftruncate(fd, size) then
			c.close(fd)
			return nil, "cannot size shared memory"
		end
		return setmetatable({ fd = fd, size = size, is_open = true, unmap = nil }, SharedMemoryClass)
	end

	function SharedMemoryClass:map_pixels()
		--: returns(Optional(memories.UInt32s))
		if not map_shared_memory then return nil end
		local pixels, unmap = map_shared_memory(self.fd, self.size)
		self.unmap = unmap
		return pixels
	end

	function SharedMemoryClass:write(offset, source, source_offset, byte_count)
		--: is(offset, Number); is(source, View); is(source_offset, Number); is(byte_count, Number)
		--: returns(Boolean)
		local written_total = 0
		while written_total < byte_count do
			local written_bytes, errno = c.pwrite(self.fd, source:view(source_offset + written_total, byte_count - written_total), offset + written_total)
			if written_bytes then
				written_total = written_total + written_bytes
			elseif errno ~= c.EINTR then
				return false
			end
		end
		return true
	end

	function SharedMemoryClass:free()
		--: returns()
		local unmap = self.unmap
		if self.is_open then c.close(self.fd) end
		if unmap then unmap() end
		self.unmap = nil
		self.is_open = false
	end

	local function read_file_and_close(fd, byte_count)
		--: is(fd, Descriptor)
		--: is(byte_count, Number)
		--: returns(Optional(String))
		local buffer, parts, read_total = memory.Bytes(READ_CHUNK_BYTES), {}, 0
		while read_total < byte_count do
			local read_bytes, errno = c.pread(fd, buffer:subarray(0, min(READ_CHUNK_BYTES, byte_count - read_total)), read_total)
			if read_bytes == 0 or not read_bytes and errno ~= c.EINTR then break end
			if read_bytes then
				parts[#parts + 1] = buffer:text(0, read_bytes)
				read_total = read_total + read_bytes
			end
		end
		c.close(fd)
		return read_total == byte_count and table.concat(parts) or nil
	end

	local function set_nonblocking(fd)
		--: is(fd, Descriptor)
		--: returns()
		-- F_SETFL also resets O_ASYNC, O_DIRECT and O_NOATIME, because they aren't known to be safe to set.
		local flags = c.fcntl_F_GETFL(fd) or 0
		c.fcntl_F_SETFL(fd, band(flags, c.O_APPEND) + c.O_NONBLOCK)
	end

	local function create_pipe()
		--: returns(Optional(Pipe), Optional(String))
		local read_end, write_end = c.pipe2(c.O_CLOEXEC)
		if not read_end or not write_end then return nil, "cannot make a pipe" end
		set_nonblocking(read_end)
		return { read_end = read_end, write_end = write_end }
	end

	-- Writes with SIGPIPE blocked and removes a SIGPIPE that this caused. This doesn't change the signal's disposition, which the programs
	-- that this process starts would inherit.
	local sigpipe_set, old_mask, pending = c.new.sigset_t(1), c.new.sigset_t(1), c.new.sigset_t(1)
	c.sigemptyset(sigpipe_set)
	c.sigaddset(sigpipe_set, c.SIGPIPE)
	local no_wait = c.new.timespec(1)

	local function write_without_sigpipe(fd, bytes)
		--: is(fd, Descriptor)
		--: is(bytes, View)
		--: returns(Optional(Number), Optional(Number))
		c.sigprocmask(c.SIG_BLOCK, sigpipe_set, old_mask)
		c.sigpending(pending)
		local was_pending = c.sigismember(pending, c.SIGPIPE) == 1
		local written_bytes, errno = c.write(fd, bytes)
		if errno == c.EPIPE and not was_pending then c.sigtimedwait(sigpipe_set, nil, no_wait) end
		c.sigprocmask(c.SIG_SETMASK, old_mask, nil)
		return written_bytes, errno
	end


	-- A descriptor from another process can be a file, and writing to one could change this process's memory (docs/c.md, "Files that lead
	-- into memory"). c.write refuses files by raising an error.
	local function is_writable(fd)
		--: is(fd, Descriptor)
		--: returns(Boolean)
		local has_succeeded, value = pcall(function()
			c.write(fd, memory.view(""))
			return true
		end)
		return has_succeeded and value or false
	end

	local function write_all_and_close(fd, data, callback)
		--: is(fd, Descriptor)
		--: is(data, String)
		--: is(callback, Optional(Function({ Boolean }, {})))
		--: returns()
		set_nonblocking(fd)
		local bytes, written_total = memory.view(data), 0
		local function finish(has_succeeded)
			watch(fd, nil, nil)
			c.close(fd)
			if callback then callback(has_succeeded) end
		end
		if not is_writable(fd) then return finish(false) end
		local function write_next_chunk()
			while written_total < #data do
				local written_bytes, errno = write_without_sigpipe(fd, bytes:view(written_total, #data - written_total))
				if written_bytes then
					written_total = written_total + written_bytes
				elseif errno == c.EAGAIN then
					return watch(fd, write_next_chunk, "write")
				elseif errno ~= c.EINTR then
					return finish(false)
				end
			end
			finish(true)
		end
		write_next_chunk()
	end

	local function read_all_and_close(fd, callback, max_bytes)
		--: is(fd, Descriptor); is(max_bytes, Optional(Number))
		--: is(callback, Function({ Optional(String) }, {}))
		--: returns(Function({}, {}))
		set_nonblocking(fd)
		local parts, buffer, read_total, is_finished = {}, memory.Bytes(READ_CHUNK_BYTES), 0, false
		local function close()
			if is_finished then return end
			is_finished = true
			watch(fd, nil, nil)
			c.close(fd)
		end
		local function finish(data)
			--: is(data, Optional(String))
			--: returns()
			close()
			callback(data)
		end
		local function read_next_chunk()
			while true do
				local read_bytes, errno = c.read(fd, buffer)
				if read_bytes == 0 then return finish(table.concat(parts)) end
				if read_bytes then
					parts[#parts + 1], read_total = buffer:text(0, read_bytes), read_total + read_bytes
					if max_bytes and read_total > max_bytes then return finish(nil) end
				elseif errno == c.EAGAIN then
					return watch(fd, read_next_chunk, "read")
				elseif errno ~= c.EINTR then
					return finish(nil)
				end
			end
		end
		read_next_chunk()
		return close
	end

	--: extends(SharedMemoryClass, SharedMemory)
	return {
		close = close,
		create_shared_memory = create_shared_memory,
		read_file_and_close = read_file_and_close,
		create_pipe = create_pipe,
		write = write_without_sigpipe,
		write_all_and_close = write_all_and_close,
		read_all_and_close = read_all_and_close,
	}
end

return M
