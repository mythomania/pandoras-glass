-- What a window does with file descriptors: shared memory it draws in, and
-- text passed to and from other programs through pipes, without blocking.
--
--   descriptors(ffi, watch) -> { ... }; watch: system.sockets' watch, by
--     which pipes go on while a socket waits.
--   shared_memory(name, size) -> { fd, px (uint32_t *), size, free() }, or
--     nil and why: zeroed memory another process can map from fd; name
--     shows in /proc/<pid>/fd.
--   take_mapped(fd, size) -> the size bytes of the file fd, or nil; closes
--     fd either way.
--   close(fd)
--   pipe() -> { read, write }, its ends, or nil and why: both close-on-exec,
--     the read end non-blocking (the write end is meant for the other
--     process).
--   write_all(fd, data, done): writes data to fd and closes it; done(ok)
--     (optional) runs after. A reader that goes away ends the write (ok
--     false) without a SIGPIPE.
--   read_all(fd, done): reads fd to its end and closes it; done(data, or nil
--     on a read error).
local bit = require("bit")
local libc = require("system.libc")

local MFD_CLOEXEC = 1
local PROT_READ, PROT_WRITE, MAP_SHARED, MAP_PRIVATE = 1, 2, 1, 2
local O_NONBLOCK, O_CLOEXEC = 0x800, 0x80000
local F_GETFL, F_SETFL = 3, 4
local EINTR, EAGAIN, EPIPE = 4, 11, 32
local SIGPIPE, SIG_BLOCK, SIG_SETMASK = 13, 0, 2
-- Bytes of a sigset_t.
local SIGSET = 128
local CHUNK = 65536

return function(ffi, watch)
	local C = libc(ffi)
	local M = {}
	local FAILED = ffi.cast("void *", -1)

	function M.close(fd) C.close(fd) end

	function M.shared_memory(name, size)
		local fd = C.memfd_create(name, MFD_CLOEXEC)
		if fd < 0 then return nil, "cannot create shared memory" end
		if C.ftruncate(fd, size) ~= 0 then
			C.close(fd)
			return nil, "cannot size shared memory"
		end
		local mem = C.mmap(nil, size, PROT_READ + PROT_WRITE, MAP_SHARED, fd, 0)
		if mem == FAILED then
			C.close(fd)
			return nil, "cannot map shared memory"
		end
		local self = { fd = fd, px = ffi.cast("uint32_t *", mem), size = size }
		function self.free()
			if not self.px then return end
			self.px = nil
			C.munmap(mem, size)
			C.close(fd)
		end
		return self
	end

	function M.take_mapped(fd, size)
		local mem = C.mmap(nil, size, PROT_READ, MAP_PRIVATE, fd, 0)
		C.close(fd)
		if mem == FAILED then return nil end
		local s = ffi.string(mem, size)
		C.munmap(mem, size)
		return s
	end

	local function nonblocking(fd)
		C.fcntl(fd, F_SETFL, ffi.cast("int", bit.bor(C.fcntl(fd, F_GETFL), O_NONBLOCK)))
	end

	function M.pipe()
		local fds = ffi.new("int[2]")
		if C.pipe2(fds, O_CLOEXEC) ~= 0 then return nil, "cannot make a pipe" end
		nonblocking(fds[0])
		return { read = fds[0], write = fds[1] }
	end

	-- write(2) with SIGPIPE blocked for the call, and a SIGPIPE it raised
	-- taken back, so the process's disposition (inherited by programs it
	-- starts) stays as it was.
	local pipe_set = ffi.new("uint8_t[?]", SIGSET)
	C.sigemptyset(pipe_set)
	C.sigaddset(pipe_set, SIGPIPE)
	local old_mask, pending = ffi.new("uint8_t[?]", SIGSET), ffi.new("uint8_t[?]", SIGSET)
	local zero = ffi.new("struct sys_timespec")

	local function write_quietly(fd, buf, n)
		C.sigprocmask(SIG_BLOCK, pipe_set, old_mask)
		C.sigpending(pending)
		local was_pending = C.sigismember(pending, SIGPIPE) == 1
		local r = C.write(fd, buf, n)
		local err = ffi.errno()
		if r < 0 and err == EPIPE and not was_pending then C.sigtimedwait(pipe_set, nil, zero) end
		C.sigprocmask(SIG_SETMASK, old_mask, nil)
		return tonumber(r), err
	end

	function M.write_all(fd, data, done)
		nonblocking(fd)
		local buf = ffi.cast("const uint8_t *", data)
		local sent = 0
		local function finish(ok)
			watch(fd, nil)
			C.close(fd)
			if done then done(ok) end
		end
		local function step()
			while sent < #data do
				local n, err = write_quietly(fd, buf + sent, #data - sent)
				if n >= 0 then
					sent = sent + n
				elseif err == EAGAIN then
					watch(fd, step, "write")
					return
				elseif err ~= EINTR then
					return finish(false)
				end
			end
			finish(true)
		end
		step()
	end

	function M.read_all(fd, done)
		nonblocking(fd)
		local parts = {}
		local buf = ffi.new("uint8_t[?]", CHUNK)
		local function step()
			while true do
				local n = tonumber(C.read(fd, buf, CHUNK))
				local err = ffi.errno()
				if n > 0 then
					parts[#parts + 1] = ffi.string(buf, n)
				elseif n < 0 and err == EAGAIN then
					watch(fd, step)
					return
				elseif n == 0 or err ~= EINTR then
					watch(fd, nil)
					C.close(fd)
					done(n == 0 and table.concat(parts) or nil)
					return
				end
			end
		end
		step()
	end

	return M
end
