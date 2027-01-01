-- Stream sockets in the Unix domain that can carry file descriptors (SCM_RIGHTS), and the event loop that waits for them, for other
-- descriptors and for scheduled calls.
local libc = require("c.libc")
local memories = require("bind.memory")
local processes = require("linux.processes")
local create_scheduled_calls = require("scheduled_calls")

-- More than any message contains: Linux allows 253 (unix.7, SCM_RIGHTS).
local MAX_RECEIVED_DESCRIPTORS = 256

--: local Descriptor = libc.Descriptor
-- data: "" if nothing arrived. received_descriptors: Are close-on-exec, and the receiver has to close them.
-- has_served_others: Whether handlers of other descriptors or scheduled calls ran while waiting.
--: ReceivedData = { data = String, received_descriptors = List(Descriptor), has_served_others = Boolean }
-- fd: nil after closing.
-- send(data, descriptors): Waits until all of data is sent. Attaches the descriptors to its first byte. Returns true, or nil and an error
--   message.
-- send_without_waiting(data, descriptors): Sends as much of data as there is room for. Returns the number of bytes sent, or nil and an
--   error message.
-- receive(max_bytes, timeout_ms): Waits for data, at most timeout_ms, or without a limit if it's -1. Returns nil and an error message if it
--   fails, and nil and "closed" at the end of the stream.
--: Socket = {
--:   fd = Optional(Descriptor),
--:   send = Method({ String, Optional(List(Descriptor)) }, { Optional(Boolean), Optional(String) }),
--:   send_without_waiting = Method({ memories.View, Optional(List(Descriptor)) }, { Optional(Number), Optional(String) }),
--:   receive = Method({ Number, Number }, { Optional(ReceivedData), Optional(String) }),
--:   close = Method({}, {}),
--: }
-- watch_descriptor(fd, handler, mode): Calls the handler whenever fd is ready, was hung up or failed, while receive or wait_for_events
--   waits. Replaces the previous handler. nil stops watching, which is necessary before closing fd. mode: "read" (the default), "write" or
--   "both". While a handler runs, receive doesn't call others.
-- schedule(handler, time_ms): Calls the handler once when now_ms of linux.processes reaches time_ms, while receive or wait_for_events
--   waits. Replaces an earlier time of the same handler. nil cancels the call.
-- wait_for_events(timeout_ms): Waits until at least one handler was called, at most timeout_ms, or without a limit if it's -1. Returns
--   whether any was called. Raises an error in a handler, because others can't run until that returns.
-- connect_to_…: Return a connected socket, or nil and an error message. Without "without_waiting", connecting waits while the server's
--   queue of connections is full, and the socket blocks. An abstract name has no file (unix.7, "abstract").
--: SocketEventLoop = {
--:   watch_descriptor = Function({ Descriptor, Optional(Function({}, {})), Optional(String) }, {}),
--:   schedule = Function({ Function({}, {}), Optional(Number) }, {}),
--:   wait_for_events = Function({ Number }, { Boolean }),
--:   socket_from_descriptor = Function({ Descriptor }, { Socket }),
--:   connect_to_path = Function({ String }, { Optional(Socket), Optional(String) }),
--:   connect_to_path_without_waiting = Function({ String }, { Optional(Socket), Optional(String) }),
--:   connect_to_abstract_name = Function({ String }, { Optional(Socket), Optional(String) }),
--:   connect_to_abstract_name_without_waiting = Function({ String }, { Optional(Socket), Optional(String) }),
--: }

local M = {}

-- create_socket_event_loop(c, memory, log): log is called with the error message of a handler that fails. That handler isn't called again.
function M.create_socket_event_loop(c, memory, log)
	--: is(c, libc.Library)
	--: is(memory, memories.Memory)
	--: is(log, Function({ String }, {}))
	--: returns(SocketEventLoop)

	local function describe_error(operation, errno)
		--: is(operation, String)
		--: is(errno, Optional(Number))
		--: returns(String)
		return operation .. ": " .. (errno and c.strerror(errno) or "unknown error")
	end

	-- The values of watch_modes are "read", "write" and "both".
	local handlers, watch_modes = {}, {}
	--: is(handlers, Map(Descriptor, Function({}, {})))
	--: is(watch_modes, Map(Descriptor, String))
	-- Created by the first watch_descriptor. epoll reports a registration number instead of the descriptor, because the kernel reuses the
	-- numbers of closed descriptors and can still report the old one.
	local epoll_descriptor, last_registration_number, registration_count = nil, 0, 0
	--: is(epoll_descriptor, Optional(Descriptor))
	local registration_numbers, descriptors_by_registration_number = {}, {}
	--: is(registration_numbers, Map(Descriptor, Number))
	--: is(descriptors_by_registration_number, Map(Number, Descriptor))
	-- Descriptors that epoll doesn't accept: ordinary files, which are always ready, and any descriptor once the user has too many
	-- registrations (epoll_ctl.2, EPERM and ENOSPC).
	local polled_descriptors = {}
	--: is(polled_descriptors, Set(Descriptor))
	local changed_event, reported_events = c.new.epoll_event(1), c.new.epoll_event(16)
	local scheduled_calls = create_scheduled_calls()
	local now_ms = processes.create_process_functions(c).now_ms
	local is_in_handler = false

	-- Returns whether epoll accepted it.
	local function register(operation, fd, registration_number, mode)
		--: is(operation, Number); is(fd, Descriptor); is(registration_number, Number); is(mode, String)
		--: returns(Boolean)
		local epoll = epoll_descriptor
		if not epoll then return false end
		changed_event:set_events(0, (mode ~= "write" and c.EPOLLIN or 0) + (mode ~= "read" and c.EPOLLOUT or 0))
		changed_event:set_data_u64(0, registration_number)
		return c.epoll_ctl(epoll, operation, fd, changed_event) ~= nil
	end

	local function start_watching(fd, mode)
		--: is(fd, Descriptor); is(mode, String)
		--: returns()
		-- poll reports closed descriptors, epoll_ctl fails for them.
		if fd:is_open() then
			epoll_descriptor = epoll_descriptor or c.epoll_create1(c.EPOLL_CLOEXEC)
			last_registration_number = last_registration_number + 1
			if register(c.EPOLL_CTL_ADD, fd, last_registration_number, mode) then
				registration_numbers[fd], descriptors_by_registration_number[last_registration_number], registration_count = last_registration_number, fd, registration_count + 1
				return
			end
		end
		polled_descriptors[fd] = true
	end

	local function stop_watching(fd)
		--: is(fd, Descriptor)
		--: returns()
		local registration_number, is_open = registration_numbers[fd], fd:is_open()
		polled_descriptors[fd] = nil
		if not registration_number then return end
		registration_numbers[fd], descriptors_by_registration_number[registration_number], registration_count = nil, nil, registration_count - 1
		local epoll = epoll_descriptor
		if epoll and is_open then c.epoll_ctl(epoll, c.EPOLL_CTL_DEL, fd, nil) end
	end

	-- epoll keeps reporting a descriptor that was closed before its registration was removed, as long as a duplicate of it is open, for
	-- example in another process (epoll.7, "Questions and answers"). Only a new epoll instance gets rid of it.
	local function recreate_epoll()
		if epoll_descriptor then c.close(epoll_descriptor) end
		epoll_descriptor, registration_count, registration_numbers, descriptors_by_registration_number, polled_descriptors = nil, 0, {}, {}, {}
		for fd in pairs(handlers) do start_watching(fd, watch_modes[fd] or "read") end
	end

	local function watch_descriptor(fd, handler, mode)
		--: is(fd, Descriptor)
		--: is(handler, Optional(Function({}, {})))
		--: is(mode, Optional(String))
		--: returns()
		local new_mode = (mode == "both" or mode == "write") and mode or "read"
		if not handler then
			stop_watching(fd)
		elseif not handlers[fd] then
			start_watching(fd, new_mode)
		elseif new_mode ~= watch_modes[fd] then
			local registration_number = registration_numbers[fd]
			if registration_number and not (fd:is_open() and register(c.EPOLL_CTL_MOD, fd, registration_number, new_mode)) then
				stop_watching(fd)
				polled_descriptors[fd] = true
			end
		end
		handlers[fd], watch_modes[fd] = handler, handler and new_mode or nil
	end


	local function call_handler(handler)
		--: is(handler, Function({}, {}))
		--: returns(Optional(LuaErrorMessage))
		is_in_handler = true
		local has_succeeded, error_message = pcall(function()
			handler()
		end)
		is_in_handler = false
		return not has_succeeded and (error_message or "a handler failed") or nil
	end

	-- Waits for epoll, descriptors_to_poll and fd. Returns the ready descriptors except fd, whether fd is ready, and the errno if waiting
	-- failed.
	local function poll_descriptors(epoll, descriptors_to_poll, fd, timeout_ms)
		--: is(epoll, Optional(Descriptor)); is(descriptors_to_poll, List(Descriptor)); is(fd, Optional(Descriptor)); is(timeout_ms, Number)
		--: returns(List(Descriptor), Boolean, Optional(Number))
		local ready_descriptors, is_ready = {}, false
		--: is(ready_descriptors, List(Descriptor))
		if fd or #descriptors_to_poll > 0 or not epoll then
			-- fd comes last, so its state is read after the others. poll ignores negative descriptors, which new entries have (poll.2).
			local poll_entries = c.new.pollfd(#descriptors_to_poll + 2)
			if epoll then
				poll_entries:set_fd(0, epoll)
				poll_entries:set_events(0, c.POLLIN)
			end
			for index, descriptor in ipairs(descriptors_to_poll) do
				poll_entries:set_fd(index, descriptor)
				poll_entries:set_events(index, (watch_modes[descriptor] ~= "write" and c.POLLIN or 0) + (watch_modes[descriptor] ~= "read" and c.POLLOUT or 0))
			end
			if fd then
				poll_entries:set_fd(#descriptors_to_poll + 1, fd)
				poll_entries:set_events(#descriptors_to_poll + 1, c.POLLIN)
			end
			-- While waiting for fd to become readable, epoll must not report that it is writable, which would end the wait.
			local registration_number, watch_mode = fd and epoll and registration_numbers[fd] or nil, fd and watch_modes[fd] or "read"
			if fd and registration_number and watch_mode ~= "read" then register(c.EPOLL_CTL_MOD, fd, registration_number, "read") end
			local ready_count, errno = c.poll(poll_entries, timeout_ms)
			if fd and registration_number and watch_mode ~= "read" then register(c.EPOLL_CTL_MOD, fd, registration_number, watch_mode) end
			if not ready_count then return ready_descriptors, false, errno end
			for index, descriptor in ipairs(descriptors_to_poll) do
				if poll_entries:get_revents(index) ~= 0 then ready_descriptors[#ready_descriptors + 1] = descriptor end
			end
			is_ready = poll_entries:get_revents(#descriptors_to_poll + 1) ~= 0
			if poll_entries:get_revents(0) == 0 then return ready_descriptors, is_ready end
			timeout_ms = 0
		end
		if not epoll then return ready_descriptors, is_ready end
		-- Has room for all descriptors, so that none has to wait for the next call.
		if reported_events:size() < registration_count then reported_events = c.new.epoll_event(2 * registration_count) end
		local event_count, errno = c.epoll_wait(epoll, reported_events, timeout_ms < 0 and -1 or timeout_ms)
		if not event_count then return ready_descriptors, is_ready, errno end
		local has_stale_registration = false
		for index = 0, event_count - 1 do
			local descriptor = descriptors_by_registration_number[reported_events:get_data_u64(index)]
			if not descriptor or not descriptor:is_open() then has_stale_registration = true elseif descriptor ~= fd then ready_descriptors[#ready_descriptors + 1] = descriptor end
		end
		if has_stale_registration then recreate_epoll() end
		return ready_descriptors, is_ready
	end

	-- Waits until fd or a watched descriptor is ready, or a scheduled call is due, and calls all handlers except that of fd. Returns
	-- whether fd is ready and whether any handler was called, or nil, false and an error message.
	local function process_events(fd, timeout_ms)
		--: is(fd, Optional(Descriptor))
		local descriptors_to_poll = {}
		--: is(descriptors_to_poll, List(Descriptor))
		if not is_in_handler then
			for descriptor in pairs(polled_descriptors) do
				if descriptor ~= fd then descriptors_to_poll[#descriptors_to_poll + 1] = descriptor end
			end
			local earliest_ms = scheduled_calls.find_earliest_time()
			if earliest_ms then
				local remaining_ms = math.max(0, math.ceil(earliest_ms - now_ms()))
				timeout_ms = timeout_ms < 0 and remaining_ms or math.min(timeout_ms, remaining_ms)
			end
		end
		local ready_descriptors, is_ready, errno = poll_descriptors(not is_in_handler and epoll_descriptor or nil, descriptors_to_poll, fd, timeout_ms)
		if errno then
			if errno == c.EINTR then return false, false end
			return nil, false, describe_error("poll", errno)
		end
		local has_served = false
		for _, descriptor in ipairs(ready_descriptors) do
			-- An earlier handler can have stopped watching this one.
			local handler = handlers[descriptor]
			if handler then
				has_served = true
				local error_message = call_handler(handler)
				if error_message then
					watch_descriptor(descriptor, nil)
					log(error_message)
				end
			end
		end
		if not is_in_handler then
			local current_ms = now_ms()
			for _, handler in ipairs(scheduled_calls.list_due_handlers(current_ms)) do
				-- An earlier handler can have canceled or postponed this one.
				local scheduled_ms = scheduled_calls.find_time(handler)
				if scheduled_ms and scheduled_ms <= current_ms then
					scheduled_calls.set_time(handler, nil)
					has_served = true
					local error_message = call_handler(handler)
					if error_message then log(error_message) end
				end
			end
		end
		return is_ready, has_served
	end

	local function wait_for_events(timeout_ms)
		--: is(timeout_ms, Number)
		--: returns(Boolean)
		if is_in_handler then error("a handler can't wait: what it would wait for runs after it") end
		local _, has_served, error_message = process_events(nil, timeout_ms)
		if error_message then error(error_message) end
		return has_served
	end

	local SocketClass = {}
	SocketClass.__index = SocketClass

	local function socket_from_descriptor(fd)
		--: is(fd, Descriptor)
		--: returns(Socket)
		return setmetatable({ fd = fd }, SocketClass)
	end

	function SocketClass:send(data, attached_descriptors)
		--: is(data, String)
		--: is(attached_descriptors, Optional(List(Descriptor)))
		--: returns(Optional(Boolean), Optional(String))
		local fd = self.fd
		if not fd then return nil, "send: the socket is closed" end
		local bytes, sent_bytes = memory.view(data), 0
		while sent_bytes < #data do
			local io_vector, message_header = c.new.iovec(1), c.new.msghdr(1)
			io_vector:set_iov_base(0, bytes:view(sent_bytes, #data - sent_bytes))
			message_header:set_msg_iov(0, io_vector)
			if attached_descriptors and #attached_descriptors > 0 and sent_bytes == 0 then
				local control = c.new.cmsghdr(#attached_descriptors)
				control:set_handles(attached_descriptors)
				message_header:set_msg_control(0, control)
			end
			local written_bytes, errno = c.sendmsg(fd, message_header, c.MSG_NOSIGNAL)
			if written_bytes then
				sent_bytes = sent_bytes + written_bytes
			elseif errno ~= c.EINTR then
				return nil, describe_error("send", errno)
			end
		end
		return true
	end

	function SocketClass:send_without_waiting(data, attached_descriptors)
		--: is(data, memories.View)
		--: is(attached_descriptors, Optional(List(Descriptor)))
		--: returns(Optional(Number), Optional(String))
		local fd = self.fd
		if not fd then return nil, "send: the socket is closed" end
		local io_vector, message_header = c.new.iovec(1), c.new.msghdr(1)
		io_vector:set_iov_base(0, data)
		message_header:set_msg_iov(0, io_vector)
		if attached_descriptors and #attached_descriptors > 0 then
			local control = c.new.cmsghdr(#attached_descriptors)
			control:set_handles(attached_descriptors)
			message_header:set_msg_control(0, control)
		end
		local written_bytes, errno = c.sendmsg(fd, message_header, c.MSG_NOSIGNAL + c.MSG_DONTWAIT)
		if written_bytes then return written_bytes end
		if errno == c.EAGAIN or errno == c.EINTR then return 0 end
		return nil, describe_error("send", errno)
	end

	function SocketClass:receive(max_bytes, timeout_ms)
		--: is(max_bytes, Number)
		--: is(timeout_ms, Number)
		--: returns(Optional(ReceivedData), Optional(String))
		local fd = self.fd
		if not fd then return nil, "recv: the socket is closed" end
		local is_ready, has_served_others, error_message = process_events(fd, timeout_ms)
		if is_ready == nil then return nil, error_message end
		local nothing_received = { data = "", received_descriptors = {}, has_served_others = has_served_others }
		--: is(nothing_received, ReceivedData)
		if not is_ready then return nothing_received end
		local buffer, io_vector, message_header = memory.Bytes(max_bytes), c.new.iovec(1), c.new.msghdr(1)
		local control = c.new.cmsghdr(MAX_RECEIVED_DESCRIPTORS)
		io_vector:set_iov_base(0, buffer)
		message_header:set_msg_iov(0, io_vector)
		message_header:set_msg_control(0, control)
		local received_bytes, errno = c.recvmsg(fd, message_header, c.MSG_DONTWAIT + c.MSG_CMSG_CLOEXEC)
		if not received_bytes then
			if errno == c.EINTR or errno == c.EAGAIN then return nothing_received end
			return nil, describe_error("recv", errno)
		end
		if received_bytes == 0 then return nil, "closed" end
		return { data = buffer:text(0, received_bytes), received_descriptors = control:get_handles(), has_served_others = has_served_others }
	end

	function SocketClass:close()
		--: returns()
		local fd = self.fd
		if not fd then return end
		watch_descriptor(fd, nil)
		c.close(fd)
		self.fd = nil
	end

	-- is_nonblocking: Also fails instead of waiting if the server's queue of connections is full. The socket stays non-blocking.
	local function connect(path_or_name, is_abstract, is_nonblocking)
		--: is(path_or_name, String)
		--: is(is_abstract, Boolean)
		--: is(is_nonblocking, Boolean)
		--: returns(Optional(Socket), Optional(String))
		-- A struct sockaddr_un: the family in two bytes, in the byte order of x86_64 and aarch64, then the path of at most 108 bytes.
		local address_path = is_abstract and "\0" .. path_or_name or path_or_name .. "\0"
		if #address_path > 108 then return nil, "socket path too long: " .. path_or_name end
		local fd, errno = c.socket(c.AF_UNIX, c.SOCK_STREAM + c.SOCK_CLOEXEC + (is_nonblocking and c.SOCK_NONBLOCK or 0), 0)
		if not fd then return nil, describe_error("socket", errno) end
		local is_connected, connect_errno = c.connect(fd, memory.view(string.char(c.AF_UNIX, 0) .. address_path))
		if not is_connected then
			c.close(fd)
			return nil, describe_error("cannot connect to " .. (is_abstract and "@" or "") .. path_or_name, connect_errno)
		end
		return socket_from_descriptor(fd)
	end

	local function connect_to_path(path)
		--: is(path, String)
		--: returns(Optional(Socket), Optional(String))
		return connect(path, false, false)
	end
	local function connect_to_path_without_waiting(path)
		--: is(path, String)
		--: returns(Optional(Socket), Optional(String))
		return connect(path, false, true)
	end
	local function connect_to_abstract_name(name)
		--: is(name, String)
		--: returns(Optional(Socket), Optional(String))
		return connect(name, true, false)
	end
	local function connect_to_abstract_name_without_waiting(name)
		--: is(name, String)
		--: returns(Optional(Socket), Optional(String))
		return connect(name, true, true)
	end

	--: extends(SocketClass, Socket)
	return {
		watch_descriptor = watch_descriptor,
		schedule = scheduled_calls.set_time,
		wait_for_events = wait_for_events,
		socket_from_descriptor = socket_from_descriptor,
		connect_to_path = connect_to_path,
		connect_to_path_without_waiting = connect_to_path_without_waiting,
		connect_to_abstract_name = connect_to_abstract_name,
		connect_to_abstract_name_without_waiting = connect_to_abstract_name_without_waiting,
	}
end

return M
