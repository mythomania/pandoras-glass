-- Stream sockets in the Unix domain that carry file descriptors
-- (SCM_RIGHTS), and the other descriptors served while waiting on one.
--
--   sockets(ffi, log) -> { connect, watch }; log(message) hears of a
--     handler that failed, which is then no longer called.
--   connect(path, abstract) -> socket, or nil and why. path is a socket
--     file, or with abstract a name in the abstract namespace. A socket has
--       fd
--       send(data, fds) -> true, or nil and why: sends all of data, with
--         the descriptors fds (a list, or nil) attached to its first byte
--       recv(max, timeout_ms) -> { data, fds, served }: what is available, at
--         most max bytes, waiting at most timeout_ms (-1: until something
--         comes). data is "" when nothing came for this socket; served is
--         true when watched descriptors were served meanwhile. The
--         descriptors received are close-on-exec and the caller's to close.
--         nil and why on an error; nil, "closed" at the end of the stream.
--       close()
--   watch(fd, handler, mode): calls handler() whenever fd is readable (with
--     mode "write", writable), has hung up or failed, while a recv waits;
--     handler nil stops it. A recv inside a handler serves no others.
local libc = require("system.libc")

local AF_UNIX, SOCK_STREAM, SOCK_CLOEXEC = 1, 1, 0x80000
local SOL_SOCKET, SCM_RIGHTS = 1, 1
local MSG_NOSIGNAL, MSG_DONTWAIT, MSG_CMSG_CLOEXEC = 0x4000, 0x40, 0x40000000
local EINTR, EAGAIN = 4, 11
local POLLIN, POLLOUT = 1, 4
-- Room for the descriptors of one recvmsg: more than any sender attaches
-- (Linux allows 253).
local CONTROL = 1040

return function(ffi, log)
	local C = libc(ffi)
	local M = {}
	local HEADER = ffi.sizeof("struct sys_cmsghdr")

	local function errmsg()
		return ffi.string(C.strerror(ffi.errno()))
	end

	local watched, events_of = {}, {}
	local in_handler = false

	function M.watch(fd, handler, mode)
		watched[fd] = handler
		events_of[fd] = handler and (mode == "write" and POLLOUT or POLLIN) or nil
	end

	-- Waits until fd or a watched descriptor is ready, and serves the
	-- watched ones. Returns whether fd is ready and whether any were served,
	-- or nil and why.
	local function wait(fd, timeout_ms)
		local list = { fd }
		if not in_handler then
			for w in pairs(watched) do
				if w ~= fd then list[#list + 1] = w end
			end
		end
		local p = ffi.new("struct sys_pollfd[?]", #list)
		for i, f in ipairs(list) do p[i - 1].fd, p[i - 1].events = f, i == 1 and POLLIN or events_of[f] end
		if C.poll(p, #list, timeout_ms) < 0 then
			if ffi.errno() == EINTR then return false, false end
			return nil, "poll: " .. errmsg()
		end
		local served = false
		for i = 2, #list do
			local handler = watched[list[i]]
			if p[i - 1].revents ~= 0 and handler then
				served = true
				in_handler = true
				local ok, err = pcall(handler)
				in_handler = false
				if not ok then
					M.watch(list[i], nil)
					log(tostring(err))
				end
			end
		end
		return p[0].revents ~= 0, served
	end

	local function send(fd, data, fds)
		local buf = ffi.cast("const uint8_t *", data)
		local sent = 0
		while sent < #data do
			local iov = ffi.new("struct sys_iovec[1]")
			iov[0].base, iov[0].len = ffi.cast("void *", buf + sent), #data - sent
			local msg = ffi.new("struct sys_msghdr")
			msg.iov, msg.iovlen = iov, 1
			local control
			if fds and #fds > 0 and sent == 0 then
				local size = HEADER + 4 * #fds
				local space = math.ceil(size / 8) * 8
				control = ffi.new("uint8_t[?]", space)
				local cm = ffi.cast("struct sys_cmsghdr *", control)
				cm.len, cm.level, cm.type = size, SOL_SOCKET, SCM_RIGHTS
				local ints = ffi.cast("int *", control + HEADER)
				for i, f in ipairs(fds) do ints[i - 1] = f end
				msg.control, msg.controllen = control, space
			end
			local n = tonumber(C.sendmsg(fd, msg, MSG_NOSIGNAL))
			if n >= 0 then
				sent = sent + n
			elseif ffi.errno() ~= EINTR then
				return nil, "send: " .. errmsg()
			end
		end
		return true
	end

	local function recv(fd, max, timeout_ms)
		local ready, served = wait(fd, timeout_ms)
		if ready == nil then return nil, served end
		if not ready then return { data = "", fds = {}, served = served } end
		local buf = ffi.new("uint8_t[?]", max)
		local iov = ffi.new("struct sys_iovec[1]")
		iov[0].base, iov[0].len = buf, max
		local control = ffi.new("uint8_t[?]", CONTROL)
		local msg = ffi.new("struct sys_msghdr")
		msg.iov, msg.iovlen = iov, 1
		msg.control, msg.controllen = control, CONTROL
		local n = tonumber(C.recvmsg(fd, msg, MSG_DONTWAIT + MSG_CMSG_CLOEXEC))
		if n < 0 then
			local e = ffi.errno()
			if e == EINTR or e == EAGAIN then return { data = "", fds = {}, served = served } end
			return nil, "recv: " .. errmsg()
		end
		if n == 0 then return nil, "closed" end
		local fds = {}
		local off = 0
		while off + HEADER <= tonumber(msg.controllen) do
			local cm = ffi.cast("struct sys_cmsghdr *", control + off)
			local len = tonumber(cm.len)
			if len < HEADER then break end
			if cm.level == SOL_SOCKET and cm.type == SCM_RIGHTS then
				local ints = ffi.cast("int *", control + off + HEADER)
				for i = 0, (len - HEADER) / 4 - 1 do fds[#fds + 1] = ints[i] end
			end
			off = off + math.ceil(len / 8) * 8
		end
		return { data = ffi.string(buf, n), fds = fds, served = served }
	end

	-- A connected descriptor as a socket.
	function M.socket(fd)
		local self = { fd = fd }
		function self.send(data, fds) return send(fd, data, fds) end
		function self.recv(max, timeout_ms) return recv(fd, max, timeout_ms) end
		function self.close()
			if not self.fd then return end
			M.watch(fd, nil)
			C.close(fd)
			self.fd = nil
		end
		return self
	end

	function M.connect(path, abstract)
		local off = abstract and 1 or 0
		if #path + off >= 108 then return nil, "socket path too long: " .. path end
		local fd = C.socket(AF_UNIX, SOCK_STREAM + SOCK_CLOEXEC, 0)
		if fd < 0 then return nil, "socket: " .. errmsg() end
		local addr = ffi.new("struct sys_sockaddr_un")
		addr.family = AF_UNIX
		ffi.copy(addr.path + off, path, #path)
		local len = 2 + off + #path + (abstract and 0 or 1)
		if C.connect(fd, addr, len) ~= 0 then
			local err = errmsg()
			C.close(fd)
			return nil, "cannot connect to " .. (abstract and "@" or "") .. path .. ": " .. err
		end
		return M.socket(fd)
	end

	return M
end
