-- Stream sockets in the Unix domain that carry file descriptors
-- (SCM_RIGHTS), and the other descriptors served while waiting on one.
--
--   sockets(c, memory, log) -> { connect, socket, watch, wake, wait }; c: the C library
--     (c.libc); memory: bind.memory; log(message) hears of a handler that
--     failed, which is then no longer called.
local libc = require("c.libc")
local memories = require("bind.memory")
local processes = require("linux.processes")
local create_scheduled_calls = require("scheduled_calls")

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
		--: returns(String)
		return what .. ": " .. (reason and c.strerror(reason) or "unknown error")
	end

	-- modes: "read", "write" or "both"
	local watched, modes = {}, {}
	--: is(watched, Map(Descriptor, Function({}, {})))
	--: is(modes, Map(Descriptor, String))
	-- The epoll instance, from the first watch on. What it says of a descriptor is the number that it was registered with. Each
	-- registration has a new one, as the kernel gives the numbers of closed descriptors to new ones, and can still report the old.
	local instance, last, registered = nil, 0, 0
	--: is(instance, Optional(Descriptor))
	local numbers, descriptors = {}, {}
	--: is(numbers, Map(Descriptor, Number))
	--: is(descriptors, Map(Number, Descriptor))
	-- Those that epoll doesn't take: ordinary files, which are always ready, and any once the user has too many (epoll_ctl.2, EPERM and
	-- ENOSPC). Each wait polls them.
	local refused = {}
	--: is(refused, Set(Descriptor))
	local change, reported = c.new.epoll_event(1), c.new.epoll_event(16)
	local wakes = create_scheduled_calls()
	local now_ms = processes(c).now_ms
	local in_handler = false

	-- Returns whether epoll took it.
	local function register(operation, fd, number, mode)
		--: is(operation, Number); is(fd, Descriptor); is(number, Number); is(mode, String)
		--: returns(Boolean)
		local own = instance
		if not own then return false end
		change:set_events(0, (mode ~= "write" and c.EPOLLIN or 0) + (mode ~= "read" and c.EPOLLOUT or 0))
		change:set_data_u64(0, number)
		return c.epoll_ctl(own, operation, fd, change) ~= nil
	end

	local function add(fd, mode)
		--: is(fd, Descriptor); is(mode, String)
		--: returns()
		-- A closed one is for poll, which says so.
		if fd:is_open() then
			instance = instance or c.epoll_create1(c.EPOLL_CLOEXEC)
			last = last + 1
			if register(c.EPOLL_CTL_ADD, fd, last, mode) then
				numbers[fd], descriptors[last], registered = last, fd, registered + 1
				return
			end
		end
		refused[fd] = true
	end

	local function remove(fd)
		--: is(fd, Descriptor)
		--: returns()
		local number, is_open = numbers[fd], fd:is_open()
		refused[fd] = nil
		if not number then return end
		numbers[fd], descriptors[number], registered = nil, nil, registered - 1
		local own = instance
		if own and is_open then c.epoll_ctl(own, c.EPOLL_CTL_DEL, fd, nil) end
	end

	-- A descriptor that was closed before it was stopped can't be removed any more, and is reported for as long as a duplicate of it
	-- is open, such as in another process (epoll.7, "Questions and answers"). Only a new instance doesn't have it.
	local function renew()
		if instance then c.close(instance) end
		instance, registered, numbers, descriptors, refused = nil, 0, {}, {}, {}
		for fd in pairs(watched) do add(fd, modes[fd] or "read") end
	end

	-- Calls handler() whenever fd is readable (with mode "write", writable; with
	-- "both", either), has hung up or failed, while a recv or M.wait waits;
	-- handler nil stops it; do so before closing fd. A recv inside a handler serves no others.
	function M.watch(fd, handler, mode)
		--: is(fd, Descriptor)
		--: is(handler, Optional(Function({}, {})))
		--: is(mode, Optional(String))
		--: returns()
		local new = (mode == "both" or mode == "write") and mode or "read"
		if not handler then
			remove(fd)
		elseif not watched[fd] then
			add(fd, new)
		elseif new ~= modes[fd] then
			local number = numbers[fd]
			if number and not (fd:is_open() and register(c.EPOLL_CTL_MOD, fd, number, new)) then
				remove(fd)
				refused[fd] = true
			end
		end
		watched[fd], modes[fd] = handler, handler and new or nil
	end

	-- Calls handler() once, while a recv or M.wait waits, when processes.now_ms has reached
	-- time; time nil stops it. A handler has one time: a new one replaces it.
	M.schedule = wakes.set_time

	-- Returns what went wrong, or nil.
	local function serve(handler)
		--: is(handler, Function({}, {}))
		--: returns(Optional(LuaErrorMessage))
		in_handler = true
		local ok, err = pcall(function()
			handler()
		end)
		in_handler = false
		return not ok and (err or "a handler failed") or nil
	end

	-- Waits for epoll's descriptors, those of list, and fd, if there is one -> those of the first two that are ready, whether fd is, and
	-- C's reason if that failed.
	local function look(others, list, fd, timeout_ms)
		--: is(others, Optional(Descriptor)); is(list, List(Descriptor)); is(fd, Optional(Descriptor)); is(timeout_ms, Number)
		--: returns(List(Descriptor), Boolean, Optional(Number))
		local ready, is_ready = {}, false
		--: is(ready, List(Descriptor))
		if fd or #list > 0 or not others then
			-- fd is behind the others, so it's seen as ready if they are because of it. A negative one, as in a new struct, is passed over (poll.2).
			local p = c.new.pollfd(#list + 2)
			if others then
				p:set_fd(0, others)
				p:set_events(0, c.POLLIN)
			end
			for i, other in ipairs(list) do
				p:set_fd(i, other)
				p:set_events(i, (modes[other] ~= "write" and c.POLLIN or 0) + (modes[other] ~= "read" and c.POLLOUT or 0))
			end
			if fd then
				p:set_fd(#list + 1, fd)
				p:set_events(#list + 1, c.POLLIN)
			end
			-- If fd is watched as well, epoll only reports it during this when fd itself is ready. Otherwise room to write would end the wait.
			local number, mode = fd and others and numbers[fd] or nil, fd and modes[fd] or "read"
			if fd and number and mode ~= "read" then register(c.EPOLL_CTL_MOD, fd, number, "read") end
			local n, reason = c.poll(p, timeout_ms)
			if fd and number and mode ~= "read" then register(c.EPOLL_CTL_MOD, fd, number, mode) end
			if not n then return ready, false, reason end
			for i, other in ipairs(list) do
				if p:get_revents(i) ~= 0 then ready[#ready + 1] = other end
			end
			is_ready = p:get_revents(#list + 1) ~= 0
			if p:get_revents(0) == 0 then return ready, is_ready end
			timeout_ms = 0
		end
		if not others then return ready, is_ready end
		-- Room for all, so that none has to wait for another turn.
		if reported:size() < registered then reported = c.new.epoll_event(2 * registered) end
		local n, reason = c.epoll_wait(others, reported, timeout_ms < 0 and -1 or timeout_ms)
		if not n then return ready, is_ready, reason end
		local is_left_over = false
		for i = 0, n - 1 do
			local other = descriptors[reported:get_data_u64(i)]
			if not other or not other:is_open() then is_left_over = true elseif other ~= fd then ready[#ready + 1] = other end
		end
		if is_left_over then renew() end
		return ready, is_ready
	end

	-- Waits until fd, if there is one, or a watched descriptor is ready or a
	-- time of wake has come, and serves all but fd. Returns whether fd is ready
	-- and whether any were served, or nil, false and why.
	local function wait(fd, timeout_ms)
		--: is(fd, Optional(Descriptor))
		local list = {}
		--: is(list, List(Descriptor))
		if not in_handler then
			for other in pairs(refused) do
				if other ~= fd then list[#list + 1] = other end
			end
			local time = wakes.find_earliest_time()
			if time then
				local left = math.max(0, math.ceil(time - now_ms()))
				timeout_ms = timeout_ms < 0 and left or math.min(timeout_ms, left)
			end
		end
		local ready, is_ready, reason = look(not in_handler and instance or nil, list, fd, timeout_ms)
		if reason then
			if reason == c.EINTR then return false, false end
			return nil, false, message("poll", reason)
		end
		local served = false
		for _, other in ipairs(ready) do
			-- One before it may have stopped it.
			local handler = watched[other]
			if handler then
				served = true
				local err = serve(handler)
				if err then
					M.watch(other, nil)
					log(err)
				end
			end
		end
		if not in_handler then
			local now = now_ms()
			for _, handler in ipairs(wakes.list_due_handlers(now)) do
				-- One before it may have stopped it, or given it a later time.
				local time = wakes.find_time(handler)
				if time and time <= now then
					wakes.set_time(handler, nil)
					served = true
					local err = serve(handler)
					if err then log(err) end
				end
			end
		end
		return is_ready, served
	end

	-- Waits without a socket of one's own, at most timeout_ms (-1: without an
	-- end), until handlers of watch or wake have run. Returns whether any did. In
	-- a handler it's an error, as it would serve none.
	function M.wait(timeout_ms)
		--: is(timeout_ms, Number)
		--: returns(Boolean)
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
		--: returns(Socket)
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
		--: returns(Optional(Received), Optional(String))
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
