-- Stream sockets in the Unix domain that carry file descriptors
-- (SCM_RIGHTS), and the other descriptors served while waiting on one.
--
--   sockets(c, memory, log) -> { connect, socket, watch, wake, wait }; c: the C library
--     (c.libc); memory: bind.memory; log(message) hears of a handler that
--     failed, which is then no longer called.
local libc = require("c.libc")
local memories = require("bind.memory")
local processes = require("linux.processes")

-- Room for the descriptors of one recvmsg: more than any sender attaches
-- (Linux allows 253).
local MOST_DESCRIPTORS = 256

--: local Descriptor = libc.Descriptor
-- served: whether watched descriptors or wake's handlers were served meanwhile.
--: Received = { data = String, fds = List(Descriptor), served = Boolean }

return function(c, memory, log)
	--: is(c, libc.Library)
	--: is(memory, memories.Memory)
	--: is(log, Function({ String }, {}))
	local M = {}

	-- reason: what C put in errno, or nil if it gave none.
	local function message(what, reason)
		--: is(what, String)
		--: is(reason, Optional(Number))
		return what .. ": " .. (reason and c.strerror(reason) or "no reason given")
	end

	local watched, events_of = {}, {}
	--: is(watched, Map(Descriptor, Function({}, {})))
	--: is(events_of, Map(Descriptor, Number))
	local wakes = {}
	--: is(wakes, Map(Function({}, {}), Number))
	local now_ms = processes(c).now_ms
	local in_handler = false

	-- Calls handler() whenever fd is readable (with mode "write", writable; with
	-- "both", either), has hung up or failed, while a recv or M.wait waits;
	-- handler nil stops it. A recv inside a handler serves no others.
	function M.watch(fd, handler, mode)
		--: is(fd, Descriptor)
		--: is(handler, Optional(Function({}, {})))
		--: is(mode, Optional(String))
		watched[fd] = handler
		events_of[fd] = handler and (mode == "both" and c.POLLIN + c.POLLOUT or mode == "write" and c.POLLOUT or c.POLLIN) or nil
	end

	-- Calls handler() once, while a recv or M.wait waits, when processes.now_ms has reached
	-- time; time nil stops it. A handler has one time: a new one replaces it.
	function M.wake(handler, time)
		--: is(handler, Function({}, {}))
		--: is(time, Optional(Number))
		wakes[handler] = time
	end

	-- Returns what went wrong, or nil.
	local function serve(handler)
		--: is(handler, Function({}, {}))
		in_handler = true
		local ok, err = attempt(function()
			handler()
			return true
		end)
		in_handler = false
		return not ok and (err or "a handler failed") or nil
	end

	-- Waits until fd, if there is one, or a watched descriptor is ready or a
	-- time of wake has come, and serves all but fd. Returns whether fd is ready
	-- and whether any were served, or nil, false and why.
	local function wait(fd, timeout_ms)
		--: is(fd, Optional(Descriptor))
		local list = {}
		--: is(list, List(Descriptor))
		if not in_handler then
			for other in pairs(watched) do
				if other ~= fd then list[#list + 1] = other end
			end
			for _, time in pairs(wakes) do
				local left = math.max(0, math.ceil(time - now_ms()))
				timeout_ms = timeout_ms < 0 and left or math.min(timeout_ms, left)
			end
		end
		-- fd is behind the others. A negative one, as in a new struct, is passed over (poll.2).
		local p = c.new.pollfd(#list + 1)
		if fd then
			p:set_fd(#list, fd)
			p:set_events(#list, c.POLLIN)
		end
		for i, other in ipairs(list) do
			p:set_fd(i - 1, other)
			p:set_events(i - 1, events_of[other] or 0)
		end
		local n, reason = c.poll(p, timeout_ms)
		if not n then
			if reason == c.EINTR then return false, false end
			return nil, false, message("poll", reason)
		end
		local served = false
		for i, other in ipairs(list) do
			local handler = watched[other]
			if p:get_revents(i - 1) ~= 0 and handler then
				served = true
				local err = serve(handler)
				if err then
					M.watch(other, nil)
					log(err)
				end
			end
		end
		if not in_handler then
			local due, now = {}, now_ms()
			--: is(due, List(Function({}, {})))
			for handler, time in pairs(wakes) do
				if time <= now then due[#due + 1] = handler end
			end
			for _, handler in ipairs(due) do
				-- One before it may have stopped it.
				if wakes[handler] then
					wakes[handler] = nil
					served = true
					local err = serve(handler)
					if err then log(err) end
				end
			end
		end
		return p:get_revents(#list) ~= 0, served
	end

	-- Waits without a socket of one's own, at most timeout_ms (-1: without an
	-- end), until handlers of watch or wake have run. Returns whether any did. In
	-- a handler it's an error, as it would serve none.
	function M.wait(timeout_ms)
		--: is(timeout_ms, Number)
		if in_handler then error("a handler can't wait: what it would wait for runs after it") end
		local _, served, why = wait(nil, timeout_ms)
		if why then error(why) end
		return served
	end

	local Socket = {}
	Socket.__index = Socket

	-- A connected descriptor as a socket. fd is nil once it's closed.
	function M.socket(fd)
		--: is(fd, Descriptor)
		return setmetatable({ fd = fd }, Socket)
	end

	-- Sends all of data, with the descriptors fds (a list, or nil) attached to
	-- its first byte. Returns true, or nil and why.
	function Socket:send(data, fds)
		--: is(data, String)
		--: is(fds, Optional(List(Descriptor)))
		local fd = self.fd
		if not fd then return nil, "send: the socket is closed" end
		local bytes, sent = memory.view(data), 0
		while sent < #data do
			local iov, msg = c.new.iovec(1), c.new.msghdr(1)
			iov:set_iov_base(0, bytes:view(sent, #data - sent))
			msg:set_msg_iov(0, iov)
			if fds and #fds > 0 and sent == 0 then
				local control = c.new.cmsghdr(#fds)
				control:set_handles(fds)
				msg:set_msg_control(0, control)
			end
			local n, reason = c.sendmsg(fd, msg, c.MSG_NOSIGNAL)
			if n then
				sent = sent + n
			elseif reason ~= c.EINTR then
				return nil, message("send", reason)
			end
		end
		return true
	end

	-- Sends as much of data as there's room for, without waiting, with the
	-- descriptors fds (a list, or nil) attached to its first byte. Returns how
	-- many bytes, or nil and why.
	function Socket:offer(data, fds)
		--: is(data, memories.View)
		--: is(fds, Optional(List(Descriptor)))
		local fd = self.fd
		if not fd then return nil, "send: the socket is closed" end
		local iov, msg = c.new.iovec(1), c.new.msghdr(1)
		iov:set_iov_base(0, data)
		msg:set_msg_iov(0, iov)
		if fds and #fds > 0 then
			local control = c.new.cmsghdr(#fds)
			control:set_handles(fds)
			msg:set_msg_control(0, control)
		end
		local n, reason = c.sendmsg(fd, msg, c.MSG_NOSIGNAL + c.MSG_DONTWAIT)
		if n then return n end
		if reason == c.EAGAIN or reason == c.EINTR then return 0 end
		return nil, message("send", reason)
	end

	-- What is available, at most max bytes, waiting at most timeout_ms (-1:
	-- until something comes). data is "" when nothing came for this socket.
	-- The descriptors received are close-on-exec and the caller's to close.
	-- nil and why on an error; nil, "closed" at the end of the stream.
	function Socket:recv(max, timeout_ms)
		--: is(max, Number)
		--: is(timeout_ms, Number)
		local fd = self.fd
		if not fd then return nil, "recv: the socket is closed" end
		local ready, served, why = wait(fd, timeout_ms)
		if ready == nil then return nil, why end
		local none = { data = "", fds = {}, served = served }
		--: is(none, Received)
		if not ready then return none end
		local buf, iov, msg = memory.Bytes(max), c.new.iovec(1), c.new.msghdr(1)
		local control = c.new.cmsghdr(MOST_DESCRIPTORS)
		iov:set_iov_base(0, buf)
		msg:set_msg_iov(0, iov)
		msg:set_msg_control(0, control)
		local n, reason = c.recvmsg(fd, msg, c.MSG_DONTWAIT + c.MSG_CMSG_CLOEXEC)
		if not n then
			if reason == c.EINTR or reason == c.EAGAIN then return none end
			return nil, message("recv", reason)
		end
		if n == 0 then return nil, "closed" end
		return { data = buf:text(0, n), fds = control:get_handles(), served = served }
	end
	--: is_function(Socket.recv, { Socket, Number, Number }, { Optional(Received), Optional(String) })

	function Socket:close()
		local fd = self.fd
		if not fd then return end
		M.watch(fd, nil)
		c.close(fd)
		self.fd = nil
	end

	-- A socket connected to path, a socket file, or with abstract a name in the
	-- abstract namespace. nil and why when that fails. With at_once, it also
	-- fails instead of waiting for a server that takes no more connections, and
	-- the socket doesn't block afterwards.
	function M.connect(path, abstract, at_once)
		--: is(path, String)
		--: is(abstract, Optional(Boolean))
		--: is(at_once, Optional(Boolean))
		-- A struct sockaddr_un: the family in two bytes, which are in this order
		-- on x86_64 and aarch64, then the path, which has room for 108 bytes.
		local name = abstract and "\0" .. path or path .. "\0"
		if #name > 108 then return nil, "socket path too long: " .. path end
		local fd, reason = c.socket(c.AF_UNIX, c.SOCK_STREAM + c.SOCK_CLOEXEC + (at_once and c.SOCK_NONBLOCK or 0), 0)
		if not fd then return nil, message("socket", reason) end
		local ok, why = c.connect(fd, memory.view(string.char(c.AF_UNIX, 0) .. name))
		if not ok then
			c.close(fd)
			return nil, message("cannot connect to " .. (abstract and "@" or "") .. path, why)
		end
		return M.socket(fd)
	end

	return M
end
