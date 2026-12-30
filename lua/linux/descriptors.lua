-- What a window does with file descriptors: shared memory that other
-- processes see, and text passed to and from other programs through pipes,
-- without blocking.
--
--   descriptors(c, memory, watch, share) -> the functions below; c: the C library
--     (c.libc); memory: bind.memory; share: bind.core's, or nil without `map`; watch: linux.sockets' watch, by which
--     pipes go on while a socket waits.
local bit = require("bit")
local libc = require("c.libc")
local memories = require("bind.memory")

local band = bit.band
local min = math.min

--: local Descriptor = libc.Descriptor
--: local View = memories.View
--: Share = Function({ Descriptor, Number }, { Optional(memories.UInt32s), Optional(Function({}, {})) })
--: Pipe = { read = Descriptor, write = Descriptor }

local CHUNK = 65536

return function(c, memory, watch, share)
	--: is(share, Optional(Share))
	--: is(c, libc.Library)
	--: is(memory, memories.Memory)
	--: is(watch, Function({ Descriptor, Optional(Function({}, {})), Optional(String) }, {}))
	local M = {}

	function M.close(fd)
		--: is(fd, Descriptor)
		--: returns()
		c.close(fd)
	end

	-- Memory that another process can map from its fd, zeroed. `map` maps it here too, and `write` does without that.
	local SharedMemory = {}
	SharedMemory.__index = SharedMemory

	-- size: in bytes. name shows in /proc/<pid>/fd.
	function M.shared_memory(name, size)
		--: is(name, String)
		--: is(size, Number)
		local fd = c.memfd_create(name, c.MFD_CLOEXEC + c.MFD_ALLOW_SEALING)
		if not fd then return nil, "cannot create shared memory" end
		if not c.ftruncate(fd, size) then
			c.close(fd)
			return nil, "cannot size shared memory"
		end
		return setmetatable({ fd = fd, size = size, is_open = true, end_it = nil }, SharedMemory)
	end

	-- Its pixels, which show at once what is written to them; or nil. After `free`, they are zeros.
	function SharedMemory:map()
		if not share then return nil end
		local pixels, end_it = share(self.fd, self.size)
		self.end_it = end_it
		return pixels
	end

	-- Writes bytes [from, from + count) of source at byte `at`. Returns whether
	-- that worked.
	function SharedMemory:write(at, source, from, count)
		--: is(source, View)
		--: returns(Boolean)
		local sent = 0
		while sent < count do
			local n, reason = c.pwrite(self.fd, source:view(from + sent, count - sent), at + sent)
			if n then
				sent = sent + n
			elseif reason ~= c.EINTR then
				return false
			end
		end
		return true
	end

	function SharedMemory:free()
		local end_it = self.end_it
		if self.is_open then c.close(self.fd) end
		if end_it then end_it() end
		self.end_it = nil
		self.is_open = false
	end

	-- The first size bytes of the file fd, or nil; closes fd either way.
	-- Another process may have the same descriptor, so where it reads next
	-- stays as it is.
	function M.read_and_close(fd, size)
		--: is(fd, Descriptor)
		--: is(size, Number)
		--: returns(Optional(String))
		local room, parts, got = memory.Bytes(CHUNK), {}, 0
		while got < size do
			local n, reason = c.pread(fd, room:subarray(0, min(CHUNK, size - got)), got)
			if n == 0 or not n and reason ~= c.EINTR then break end
			if n then
				parts[#parts + 1] = room:text(0, n)
				got = got + n
			end
		end
		c.close(fd)
		return got == size and table.concat(parts) or nil
	end

	local function nonblocking(fd)
		--: is(fd, Descriptor)
		--: returns()
		-- O_ASYNC, O_DIRECT and O_NOATIME, the others that F_SETFL can change, are
		-- turned off with this: nothing says that they are safe to set.
		local flags = c.fcntl_F_GETFL(fd) or 0
		c.fcntl_F_SETFL(fd, band(flags, c.O_APPEND) + c.O_NONBLOCK)
	end

	-- A pipe's ends, or nil and why: both close-on-exec, the read end
	-- non-blocking (the write end is meant for the other process).
	function M.pipe()
		--: returns(Optional(Pipe), Optional(String))
		local read, write = c.pipe2(c.O_CLOEXEC)
		if not read or not write then return nil, "cannot make a pipe" end
		nonblocking(read)
		return { read = read, write = write }
	end

	-- write(2) with SIGPIPE blocked for the call, and a SIGPIPE it raised
	-- taken back, so the process's disposition (inherited by programs it
	-- starts) stays as it was.
	local pipe_set, old_mask, pending = c.new.sigset_t(1), c.new.sigset_t(1), c.new.sigset_t(1)
	c.sigemptyset(pipe_set)
	c.sigaddset(pipe_set, c.SIGPIPE)
	local at_once = c.new.timespec(1)

	local function write_quietly(fd, bytes)
		--: is(fd, Descriptor)
		--: is(bytes, View)
		c.sigprocmask(c.SIG_BLOCK, pipe_set, old_mask)
		c.sigpending(pending)
		local was_pending = c.sigismember(pending, c.SIGPIPE) == 1
		local n, reason = c.write(fd, bytes)
		if reason == c.EPIPE and not was_pending then c.sigtimedwait(pipe_set, nil, at_once) end
		c.sigprocmask(c.SIG_SETMASK, old_mask, nil)
		return n, reason
	end

	-- Writes what fits now, to a pipe or socket that doesn't block. Returns how many bytes, or nil and C's reason.
	M.write = write_quietly

	-- Whether fd may be written to: one that another process sent may not if it
	-- is a file, since that can be this process's memory (docs/c.md, "Files that lead into memory").
	-- C says so with an error.
	local function takes_writes(fd)
		--: is(fd, Descriptor)
		--: returns(Boolean)
		local worked, value = pcall(function()
			c.write(fd, memory.view(""))
			return true
		end)
		return worked and value or false
	end

	-- Writes data to fd, a pipe or a socket, and closes it; done(ok)
	-- (optional) runs after. A reader that goes away ends the write (ok false)
	-- without a SIGPIPE.
	function M.write_all(fd, data, done)
		--: is(fd, Descriptor)
		--: is(data, String)
		--: is(done, Optional(Function({ Boolean }, {})))
		--: returns()
		nonblocking(fd)
		local bytes, sent = memory.view(data), 0
		local function finish(ok)
			watch(fd, nil, nil)
			c.close(fd)
			if done then done(ok) end
		end
		if not takes_writes(fd) then return finish(false) end
		local function step()
			while sent < #data do
				local n, reason = write_quietly(fd, bytes:view(sent, #data - sent))
				if n then
					sent = sent + n
				elseif reason == c.EAGAIN then
					return watch(fd, step, "write")
				elseif reason ~= c.EINTR then
					return finish(false)
				end
			end
			finish(true)
		end
		step()
	end

	-- Reads fd to its end and closes it; done(data, or nil on a read error).
	-- most: with more bytes than that, it ends with nil; nil: any number. Returns stop(): done isn't called any more.
	function M.read_all(fd, done, most)
		--: is(fd, Descriptor); is(most, Optional(Number))
		--: is(done, Function({ Optional(String) }, {}))
		--: returns(Function({}, {}))
		nonblocking(fd)
		local parts, room, count, is_over = {}, memory.Bytes(CHUNK), 0, false
		local function close()
			if is_over then return end
			is_over = true
			watch(fd, nil, nil)
			c.close(fd)
		end
		local function finish(data)
			--: is(data, Optional(String))
			--: returns()
			close()
			done(data)
		end
		local function step()
			while true do
				local n, reason = c.read(fd, room)
				if n == 0 then return finish(table.concat(parts)) end
				if n then
					parts[#parts + 1], count = room:text(0, n), count + n
					if most and count > most then return finish(nil) end
				elseif reason == c.EAGAIN then
					return watch(fd, step, "read")
				elseif reason ~= c.EINTR then
					return finish(nil)
				end
			end
		end
		step()
		return close
	end

	return M
end
