-- Accepts connections from other programs. On 127.0.0.1 and ::1, every user and every program of this computer can connect, including web
-- pages in a browser, so the code that answers has to authenticate its peer.
local connections = require("linux.connections")
local dns = require("net.dns")
local libc = require("c.libc")
local memories = require("bind.memory")
local processes = require("linux.processes")
local socket_event_loops = require("linux.socket_event_loop")

-- The kernel limits this as well.
local MAX_PENDING_CONNECTIONS = 128
-- Other handlers of the event loop get their turn after this many.
local MAX_ACCEPTED_IN_A_ROW = 32
-- The delay before the next attempt when the system has no more descriptors or memory.
local RETRY_MS = 100
-- How many free ports are tried until one is free for both IPv4 and IPv6.
local MAX_PORT_ATTEMPTS = 20

--: local SocketConnection = connections.SocketConnection
--: local Descriptor = libc.Descriptor
-- port: The actual port, 0 for a socket file. close(): Accepts no more connections. Existing ones stay open.
--: SocketListener = { port = Number, close = Method({}, {}) }

local M = {}

-- create_listen_function(c, memory, socket_event_loop, log): Returns listen(port, on_connection, host_or_path), which returns a
--   SocketListener, or nil and an error message. log is called with errors that don't end a listener.
-- port: 0 for any free port.
-- on_connection(connection): Called with each new SocketConnection of linux.connections.
-- host_or_path: "localhost" if nil. Otherwise an IP address of this computer, "0.0.0.0" for all of its IPv4 addresses, "::" for all
--   addresses, or the absolute path of a socket file, to which everyone with access to its folder can connect.
function M.create_listen_function(c, memory, socket_event_loop, log)
	--: is(c, libc.Library)
	--: is(memory, memories.Memory)
	--: is(socket_event_loop, socket_event_loops.SocketEventLoop)
	--: is(log, Function({ String }, {}))
	--: returns(Function({ Number, Function({ SocketConnection }, {}), Optional(String) }, { Optional(SocketListener), Optional(String) }))
	local now_ms = processes.create_process_functions(c).now_ms

	local function describe_error(operation, errno)
		--: is(operation, String)
		--: is(errno, Optional(Number))
		--: returns(String)
		return operation .. ": " .. (errno and c.strerror(errno) or "unknown error")
	end

	local create_connection = connections.create_connection_factory(c, memory, socket_event_loop)

	local IPV4_LOOPBACK, IPV6_LOOPBACK = "\127\0\0\1", ("\0"):rep(15) .. "\1"
	-- Returns a struct sockaddr_in or sockaddr_in6. The family is in the byte order of x86_64 and aarch64, port and address are in network
	--   byte order. ip_address: 4 or 16 bytes.
	local function encode_socket_address(ip_address, port)
		--: is(ip_address, String)
		--: is(port, Number)
		--: returns(String)
		local encoded_start = string.char(#ip_address == 4 and c.AF_INET or c.AF_INET6, 0, math.floor(port / 256), port % 256)
		if #ip_address == 4 then return encoded_start .. ip_address .. ("\0"):rep(8) end
		return encoded_start .. ("\0"):rep(4) .. ip_address .. ("\0"):rep(4)
	end

	-- Returns the descriptor, or nil, errno and the name of the function that failed.
	local function open_listening_socket(family, socket_address)
		--: is(family, Number)
		--: is(socket_address, String)
		local fd, errno = c.socket(family, c.SOCK_STREAM + c.SOCK_CLOEXEC + c.SOCK_NONBLOCK, 0)
		if not fd then return nil, errno, "socket" end
		-- Without this, a port can't be used for a minute after the last program that used it (socket.7).
		local is_reuse_enabled, failed_operation = c.setsockopt_SO_REUSEADDR(fd, c.SOL_SOCKET, memory.view("\1\0\0\0")), "setsockopt"
		local has_succeeded = is_reuse_enabled ~= nil
		if has_succeeded then has_succeeded, errno = c.bind(fd, memory.view(socket_address)) failed_operation = "bind" end
		if has_succeeded then has_succeeded, errno = c.listen(fd, MAX_PENDING_CONNECTIONS) failed_operation = "listen" end
		if has_succeeded then return fd end
		c.close(fd)
		return nil, errno, failed_operation
	end

	local function find_port(fd)
		--: is(fd, Descriptor)
		--: returns(Optional(Number))
		local socket_address = memory.Bytes(28)
		if not c.getsockname(fd, socket_address) then return nil end
		return socket_address:get(2) * 256 + socket_address:get(3)
	end

	-- Returns the descriptors and the port, or nil, nil and an error message.
	local function listen_on_loopback(port)
		--: is(port, Number)
		local error_message = ""
		for _ = 1, port == 0 and MAX_PORT_ATTEMPTS or 1 do
			local ipv4_descriptor, errno, failed_operation = open_listening_socket(c.AF_INET, encode_socket_address(IPV4_LOOPBACK, port))
			-- A computer can lack IPv4 or IPv6.
			local is_unsupported = errno == c.EAFNOSUPPORT or errno == c.EADDRNOTAVAIL
			if not ipv4_descriptor and not is_unsupported then return nil, nil, describe_error(failed_operation or "", errno) end
			local descriptors = {}
			--: is(descriptors, List(Descriptor))
			descriptors[1] = ipv4_descriptor
			local actual_port = ipv4_descriptor and find_port(ipv4_descriptor) or port
			local ipv6_descriptor
			ipv6_descriptor, errno, failed_operation = open_listening_socket(c.AF_INET6, encode_socket_address(IPV6_LOOPBACK, actual_port))
			descriptors[#descriptors + 1] = ipv6_descriptor
			if ipv6_descriptor or ipv4_descriptor and (errno == c.EAFNOSUPPORT or errno == c.EADDRNOTAVAIL) then
				return descriptors, ipv6_descriptor and find_port(ipv6_descriptor) or actual_port
			end
			-- If only one of them had this port, some clients would reach another program.
			if ipv4_descriptor then c.close(ipv4_descriptor) end
			error_message = describe_error(failed_operation or "", errno)
			if errno ~= c.EADDRINUSE then break end
		end
		return nil, nil, error_message
	end

	-- Returns the same as listen_on_loopback.
	local function listen_on_address(ip_address, port)
		--: is(ip_address, String)
		--: is(port, Number)
		local fd, errno, failed_operation = open_listening_socket(#ip_address == 4 and c.AF_INET or c.AF_INET6, encode_socket_address(ip_address, port))
		if not fd then return nil, nil, describe_error(failed_operation or "", errno) end
		local descriptors, actual_port = { fd }, find_port(fd) or port
		--: is(descriptors, List(Descriptor))
		-- "::" usually includes IPv4, and then the IPv4 port is in use (ipv6.7, IPV6_V6ONLY).
		if ip_address == ("\0"):rep(16) then descriptors[2] = open_listening_socket(c.AF_INET, encode_socket_address("\0\0\0\0", actual_port)) end
		return descriptors, actual_port
	end
	local function is_socket(path)
		--: is(path, String)
		--: returns(Boolean)
		local fd, status = c.open(path, c.O_PATH + c.O_NOFOLLOW + c.O_CLOEXEC), c.new.statx(1)
		if not fd then return false end
		local has_succeeded = c.statx(fd, "", c.AT_EMPTY_PATH, c.STATX_BASIC_STATS, status)
		c.close(fd)
		local mode = status:get_stx_mode(0)
		return has_succeeded ~= nil and mode - mode % 4096 == c.S_IFSOCK
	end
	local function listen_on_path(path)
		--: is(path, String)
		if #path > 107 then return nil, nil, "socket path too long: " .. path end
		local socket_address = string.char(c.AF_UNIX, 0) .. path .. "\0"
		local fd, errno, failed_operation = open_listening_socket(c.AF_UNIX, socket_address)
		if not fd and errno == c.EADDRINUSE then
			-- A killed program leaves its socket file behind. Replaces it, but not a socket on which a program listens, or another kind of
			-- file.
			local probe = c.socket(c.AF_UNIX, c.SOCK_STREAM + c.SOCK_CLOEXEC + c.SOCK_NONBLOCK, 0)
			if probe then
				local _, connect_errno = c.connect(probe, memory.view(socket_address))
				c.close(probe)
				if connect_errno == c.ECONNREFUSED and is_socket(path) and c.unlink(path) then fd, errno, failed_operation = open_listening_socket(c.AF_UNIX, socket_address) end
			end
		end
		if not fd then return nil, nil, describe_error((failed_operation or "") .. " " .. path, errno) end
		-- 0666, because a proxy usually runs as another user. The folder's permissions control access.
		local is_permitted, chmod_errno = c.chmod(path, 438)
		if not is_permitted then log(describe_error("chmod " .. path, chmod_errno)) end
		return { fd }, 0
	end
	local function open_listening_sockets(host_or_path, port)
		--: is(host_or_path, String)
		--: is(port, Number)
		--: returns(Optional(List(Descriptor)), Optional(Number), Optional(String))
		if host_or_path == "localhost" then return listen_on_loopback(port) end
		if host_or_path:sub(1, 1) == "/" then return listen_on_path(host_or_path) end
		local ip_address = dns.parse_ip_address(host_or_path)
		if not ip_address then return nil, nil, host_or_path .. " isn't an IP address, a path or “localhost”" end
		local descriptors, actual_port, error_message = listen_on_address(ip_address, port)
		return descriptors, actual_port, error_message and host_or_path .. ": " .. error_message
	end

	local ListenerClass = {}
	ListenerClass.__index = ListenerClass

	function ListenerClass:close()
		--: returns()
		local descriptors = self.descriptors
		self.descriptors = {}
		for _, fd in ipairs(descriptors) do
			socket_event_loop.watch_descriptor(fd, nil)
			c.close(fd)
		end
		if #descriptors > 0 and self.socket_path then c.unlink(self.socket_path) end
		socket_event_loop.schedule(self.resume, nil)
	end

	local function accept_connections(self, fd)
		--: is(self, ListenerClass)
		--: is(fd, Descriptor)
		--: returns()
		for _ = 1, MAX_ACCEPTED_IN_A_ROW do
			-- on_connection can have closed the listener.
			if #self.descriptors == 0 then return end
			local accepted, errno = c.accept4(fd, c.SOCK_CLOEXEC + c.SOCK_NONBLOCK)
			if accepted then
				self.has_accept_failed = false
				-- Without this, a small write can wait until the peer has acknowledged the previous one (tcp.7).
				if not self.socket_path then
					local is_nodelay_set, setsockopt_errno = c.setsockopt_TCP_NODELAY(accepted, c.IPPROTO_TCP, memory.view("\1\0\0\0"))
					if not is_nodelay_set then log(describe_error("setsockopt", setsockopt_errno)) end
				end
				local new_connection = create_connection(accepted)
				local has_succeeded, error_message = pcall(function()
					self.on_connection(new_connection)
				end)
				if not has_succeeded then
					new_connection:close()
					log(error_message)
				end
			elseif errno == c.EAGAIN then
				return
			elseif errno ~= c.EINTR and errno ~= c.ECONNABORTED then
				-- Pauses, because the handler would be called again immediately.
				if not self.has_accept_failed then log(describe_error("cannot take connections", errno)) end
				self.has_accept_failed = true
				for _, listening_descriptor in ipairs(self.descriptors) do socket_event_loop.watch_descriptor(listening_descriptor, nil) end
				return socket_event_loop.schedule(self.resume, now_ms() + RETRY_MS)
			end
		end
	end

	local function listen(port, on_connection, host_or_path)
		--: is(host_or_path, Optional(String))
		--: is(port, Number)
		--: is(on_connection, Function({ SocketConnection }, {}))
		--: returns(Optional(SocketListener), Optional(String))
		assert(port >= 0 and port <= 65535 and port % 1 == 0, "a port is a whole number up to 65535")
		local descriptors, actual_port, error_message = open_listening_sockets(host_or_path or "localhost", port)
		if not descriptors or not actual_port then return nil, error_message end
		-- has_accept_failed: The last attempt to accept failed. resume: Watches the sockets again.
		local listener = setmetatable({ socket_path = host_or_path and host_or_path:sub(1, 1) == "/" and host_or_path or nil, port = actual_port, descriptors = descriptors, on_connection = on_connection, has_accept_failed = false, resume = function() end }, ListenerClass)
		function listener.resume()
			for _, fd in ipairs(listener.descriptors) do
				socket_event_loop.watch_descriptor(fd, function() accept_connections(listener, fd) end)
			end
		end
		listener.resume()
		return listener
	end
	--: extends(ListenerClass, SocketListener)
	return listen
end

return M
