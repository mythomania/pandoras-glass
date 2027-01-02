-- Opens TCP connections.
--
-- Names are resolved by asking the name servers of resolv.conf directly, because getaddrinfo would block. So names that only other sources
-- of nsswitch.conf know (mDNS, NIS) are only found if the name server knows them, as systemd-resolved does. It asks over TCP, which name
-- servers have to support (RFC 7766, section 5). Some small routers don't. UDP would need datagram sockets, which data/c/claims doesn't
-- have yet.
local connections = require("linux.connections")
local dns = require("net.dns")
local libc = require("c.libc")
local memories = require("bind.memory")
local socket_event_loops = require("linux.socket_event_loop")
local streams = require("net.streams")

--: TcpClientDependencies = { c = libc.Library, memory = memories.Memory, socket_event_loop = socket_event_loops.SocketEventLoop, now_ms = Function({}, { Number }), read_file = Function({ String }, { Optional(String) }), random_bytes = Function({ Number }, { String }) }
--: is_data_type(TcpClientDependencies)
-- Gets the addresses as bytes, or nil and an error message.
--: ResolveCallback = Function({ Optional(List(String)), Optional(String) }, {})
-- create_tcp_connector(host, port, is_address_allowed): Only connects when open is called. host: A name or an IP address.
--   is_address_allowed: Gets each address of the host as 4 or 16 bytes, and returns whether connecting to it is allowed. nil: All are
--   allowed.
--: CreateTcpConnector = Function({ String, Number, Optional(Function({ String }, { Boolean })) }, { streams.Connector })

-- Happy Eyeballs (RFC 8305, section 5): The next address is tried in parallel after this time.
local NEXT_ADDRESS_DELAY_MS = 250
-- The next name server is asked after this time. resolv.conf(5) has 5 s, other resolvers less.
local NAME_SERVER_TIMEOUT_MS = 2000
local CONNECT_TIMEOUT_MS = 30000
-- The two bytes of the length before a message (RFC 1035, section 4.2.2) don't allow more.
local MAX_DNS_MESSAGE_BYTES = 65536
local DNS_PORT = 53

local M = {}

function M.create_tcp_client(dependencies)
	--: is(dependencies, TcpClientDependencies)
	--: returns(CreateTcpConnector)
	local c, socket_event_loop, memory, now_ms = dependencies.c, dependencies.socket_event_loop, dependencies.memory, dependencies.now_ms
	local create_connection = connections.create_connection_factory(c, memory, socket_event_loop)

	local function describe_errno(errno)
		--: is(errno, Optional(Number))
		--: returns(String)
		return errno and c.strerror(errno) or "unknown error"
	end

	-- Returns a struct sockaddr_in or sockaddr_in6. The family is in the byte order of x86_64 and aarch64.
	local function create_socket_address(address, port)
		--: is(address, String)
		--: is(port, Number)
		--: returns(memories.View)
		local port_bytes = string.char(math.floor(port / 256), port % 256)
		if #address == 4 then return memory.view(string.char(c.AF_INET, 0) .. port_bytes .. address .. ("\0"):rep(8)) end
		return memory.view(string.char(c.AF_INET6, 0) .. port_bytes .. ("\0"):rep(4) .. address .. ("\0"):rep(4))
	end

	-- Calls back immediately or later. Returns a function that cancels it.
	local function resolve_host(host, callback)
		--: is(host, String)
		--: is(callback, ResolveCallback)
		--: returns(Function({}, {}))
		local literal_address = dns.parse_ip_address(host)
		if literal_address then
			callback({ literal_address })
			return function() end
		end
		local local_addresses = dns.find_addresses_in_hosts_file(dependencies.read_file("/etc/hosts") or "", host)
		-- Name servers must not be asked for localhost (RFC 6761, section 6.3).
		if #local_addresses == 0 and (host == "localhost" or host:find("%.localhost$")) then local_addresses = { "\127\0\0\1", ("\0"):rep(15) .. "\1" } end
		if #local_addresses > 0 then
			callback(local_addresses)
			return function() end
		end
		local name_servers = dns.list_name_servers(dependencies.read_file("/etc/resolv.conf") or "")
		if #name_servers == 0 then name_servers = { "\127\0\0\1" } end
		local opened_connections = {}
		--: is(opened_connections, List(connections.SocketConnection))
		local name_server_index, is_finished, pending_query_count, found_addresses, last_error = 0, false, 2, {}, nil
		--: is(found_addresses, List(String))
		--: is(last_error, Optional(String))
		local function ask_next_name_server() end
		local function finish(error_message)
			--: is(error_message, Optional(String))
			--: returns()
			if is_finished then return end
			is_finished = true
			socket_event_loop.schedule(ask_next_name_server, nil)
			for _, connection in ipairs(opened_connections) do connection:close() end
			if #found_addresses > 0 then callback(found_addresses) else callback(nil, error_message) end
		end
		local function send_query(name_server, record_type)
			--: is(name_server, String)
			--: is(record_type, OneOf("A", "AAAA"))
			--: returns()
			local fd = c.socket(#name_server == 4 and c.AF_INET or c.AF_INET6, c.SOCK_STREAM + c.SOCK_CLOEXEC + c.SOCK_NONBLOCK, 0)
			if not fd then return end
			local connection = create_connection(fd)
			opened_connections[#opened_connections + 1] = connection
			local random_high, random_low = dependencies.random_bytes(2):byte(1, 2)
			local query_id = (random_high or 0) * 256 + (random_low or 0)
			local query = dns.create_query(query_id, host, record_type)
			local received_bytes = ""
			local function read_response()
				local chunk, read_error = connection:read(MAX_DNS_MESSAGE_BYTES)
				if read_error then
					last_error = "the name server: " .. read_error
					connection:close()
					pending_query_count = pending_query_count - 1
					-- If both queries have failed, the next name server is asked before the timeout.
					if pending_query_count == 0 then ask_next_name_server() end
					return
				end
				received_bytes = received_bytes .. (chunk or "")
				local length_high, length_low = received_bytes:byte(1, 2)
				local message_length = (length_high or 0) * 256 + (length_low or 0)
				if #received_bytes < 2 or #received_bytes < message_length + 2 then return end
				local addresses, response_error = dns.parse_response(received_bytes:sub(3, message_length + 2), query_id)
				if not addresses and not response_error then return end
				last_error = response_error or last_error
				for _, address in ipairs(addresses or {}) do found_addresses[#found_addresses + 1] = address end
				connection:close()
				pending_query_count = pending_query_count - 1
				if pending_query_count == 0 then finish(last_error or "the host has no address") end
			end
			local socket_address = create_socket_address(name_server, DNS_PORT)
			local function continue_connecting()
				local is_connected, errno = c.connect(fd, socket_address)
				if errno == c.EINPROGRESS or errno == c.EALREADY or errno == c.EINTR then return connection:watch(continue_connecting, "write") end
				if is_connected or errno == c.EISCONN then connection:write(string.char(math.floor(#query / 256), #query % 256) .. query) end
				-- If it failed, read returns the error.
				connection:watch(read_response)
			end
			continue_connecting()
		end
		function ask_next_name_server()
			-- One of the two queries may already have a response.
			if #found_addresses > 0 then return finish() end
			name_server_index = name_server_index + 1
			local name_server = name_servers[name_server_index]
			if not name_server then return finish(last_error or "no DNS server responds") end
			pending_query_count = 2
			send_query(name_server, "A")
			send_query(name_server, "AAAA")
			socket_event_loop.schedule(ask_next_name_server, now_ms() + NAME_SERVER_TIMEOUT_MS)
		end
		-- dns.create_query raises an error for a host that can't be a name.
		local has_succeeded, query_error = pcall(function() ask_next_name_server() end)
		if not has_succeeded then finish(query_error) end
		return function()
			callback = function() end
			finish()
		end
	end

	local function open_connection(host, port, is_address_allowed, callback)
		--: is(host, String)
		--: is(port, Number)
		--: is(is_address_allowed, Optional(Function({ String }, { Boolean })))
		--: is(callback, streams.StreamCallback)
		--: returns(Function({}, {}))
		local opened_connections, is_finished, address_index, pending_connection_count, addresses = {}, false, 0, 0, {}
		--: is(opened_connections, List(connections.SocketConnection))
		--: is(addresses, List(String))
		local last_error = "no address"
		local function try_next_address() end
		local function time_out() end
		local function finish(connected_connection, error_message)
			--: is(connected_connection, Optional(connections.SocketConnection))
			--: is(error_message, Optional(String))
			--: returns()
			if is_finished then return end
			is_finished = true
			socket_event_loop.schedule(try_next_address, nil)
			socket_event_loop.schedule(time_out, nil)
			for _, connection in ipairs(opened_connections) do
				if connection ~= connected_connection then connection:close() end
			end
			if connected_connection then connected_connection:watch(nil) end
			callback(connected_connection, error_message)
		end
		function time_out() finish(nil, "no response within " .. CONNECT_TIMEOUT_MS / 1000 .. " s") end
		local function handle_connect_error(error_message)
			--: is(error_message, String)
			--: returns()
			last_error = error_message
			if address_index < #addresses then try_next_address() elseif pending_connection_count == 0 then finish(nil, last_error) end
		end
		function try_next_address()
			address_index = address_index + 1
			local address = addresses[address_index]
			if is_finished or not address then return end
			if address_index < #addresses then socket_event_loop.schedule(try_next_address, now_ms() + NEXT_ADDRESS_DELAY_MS) end
			local fd, socket_errno = c.socket(#address == 4 and c.AF_INET or c.AF_INET6, c.SOCK_STREAM + c.SOCK_CLOEXEC + c.SOCK_NONBLOCK, 0)
			if not fd then return handle_connect_error("socket: " .. describe_errno(socket_errno)) end
			local connection, socket_address = create_connection(fd), create_socket_address(address, port)
			opened_connections[#opened_connections + 1] = connection
			pending_connection_count = pending_connection_count + 1
			local function continue_connecting()
				-- Called again, connect returns the result of the first call (Linux and the BSDs).
				local is_connected, errno = c.connect(fd, socket_address)
				if is_connected or errno == c.EISCONN then
					c.setsockopt_TCP_NODELAY(fd, c.IPPROTO_TCP, memory.view("\1\0\0\0"))
					return finish(connection)
				end
				if errno == c.EINPROGRESS or errno == c.EALREADY or errno == c.EINTR then return connection:watch(continue_connecting, "write") end
				connection:close()
				pending_connection_count = pending_connection_count - 1
				handle_connect_error(describe_errno(errno))
			end
			continue_connecting()
		end
		socket_event_loop.schedule(time_out, now_ms() + CONNECT_TIMEOUT_MS)
		local cancel_resolving = function() end
		-- Scheduled, so that callback is never called before this function has returned.
		local function start_resolving()
			cancel_resolving = resolve_host(host, function(resolved_addresses, resolve_error)
				if not resolved_addresses then return finish(nil, resolve_error or "no address") end
				if is_address_allowed then
					for _, address in ipairs(resolved_addresses) do if is_address_allowed(address) then addresses[#addresses + 1] = address end end
					if #addresses == 0 then return finish(nil, "it's an address on this computer or the local network") end
				else addresses = resolved_addresses end
				try_next_address()
			end)
		end
		socket_event_loop.schedule(start_resolving, now_ms())
		return function()
			callback = function() end
			socket_event_loop.schedule(start_resolving, nil)
			cancel_resolving()
			finish(nil)
		end
	end

	return function(host, port, is_address_allowed)
		assert(port > 0 and port <= 65535 and port % 1 == 0, "a port is a whole number up to 65535")
		return { name = host .. ":" .. port, open = function(callback) return open_connection(host, port, is_address_allowed, callback) end }
	end
end

return M
