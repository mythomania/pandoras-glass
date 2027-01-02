-- Streams over sockets and pipes that never block: incoming connections of linux.listeners, outgoing ones of linux.tcp_client, and pipes to
--   other programs.
local libc = require("c.libc")
local memories = require("bind.memory")
local socket_event_loops = require("linux.socket_event_loop")
local streams = require("net.streams")

--: local Descriptor = libc.Descriptor
-- Has the exact contract of net.streams.Stream:
-- read(max_bytes): Returns what is available, "" if that is nothing. Returns nil and "closed" when the peer sends no more, although it may
--   still read. Returns nil and an error message if it fails.
-- write(data): Sends immediately, however little it is. Returns how many bytes from the start of data were accepted, which are fewer than
--   all if the peer reads more slowly. Returns nil and an error message if it fails.
-- watch(handler, mode): Calls the handler while there is something to read, which includes the end and errors. mode "write": while there is
--   room to write. "both": in either case. Replaces the previous handler. nil stops watching.
-- close(): What was written is still delivered, unless received data was left unread.
-- drop(): Closes the connection and discards what was written but not delivered.
-- fd: nil after closing.
--: SocketConnection = {
--:   fd = Optional(Descriptor),
--:   read = Method({ Number }, { Optional(String), Optional(String) }),
--:   write = Method({ String }, { Optional(Number), Optional(String) }),
--:   watch = Method({ Optional(Function({}, {})), Optional(String) }, {}),
--:   close = Method({}, {}),
--:   drop = Method({}, {}),
--: }
--: extends(SocketConnection, streams.Stream)

local M = {}

-- create_connection_factory(c, memory, socket_event_loop): Returns a function that makes a SocketConnection from a non-blocking stream
--   socket.
function M.create_connection_factory(c, memory, socket_event_loop)
	--: is(c, libc.Library)
	--: is(memory, memories.Memory)
	--: is(socket_event_loop, socket_event_loops.SocketEventLoop)
	--: returns(Function({ Descriptor }, { SocketConnection }))

	-- Shared by all connections, because a buffer for each read would create as much garbage as the data.
	local read_buffer = memory.Bytes(0)
	local function get_read_buffer(max_bytes)
		--: is(max_bytes, Number)
		--: returns(memories.Bytes)
		if read_buffer:size() < max_bytes then read_buffer = memory.Bytes(max_bytes) end
		return read_buffer:subarray(0, max_bytes)
	end

	local ConnectionClass = {}
	ConnectionClass.__index = ConnectionClass

	function ConnectionClass:read(max_bytes)
		--: is(max_bytes, Number)
		--: returns(Optional(String), Optional(String))
		local fd = self.fd
		if not fd then return nil, "the connection is closed" end
		local buffer = get_read_buffer(max_bytes)
		local read_bytes, errno = c.read(fd, buffer)
		if read_bytes == 0 and max_bytes > 0 then return nil, "closed" end
		if read_bytes then return buffer:text(0, read_bytes) end
		if errno == c.EAGAIN or errno == c.EINTR then return "" end
		return nil, "read: " .. (errno and c.strerror(errno) or "unknown error")
	end

	function ConnectionClass:write(data)
		--: is(data, String)
		--: returns(Optional(Number), Optional(String))
		return self.socket:send_without_waiting(memory.view(data))
	end

	function ConnectionClass:watch(handler, mode)
		--: is(handler, Optional(Function({}, {})))
		--: is(mode, Optional(String))
		--: returns()
		local fd = self.fd
		if fd then socket_event_loop.watch_descriptor(fd, handler, mode) end
	end

	function ConnectionClass:close()
		--: returns()
		self.socket:close()
		self.fd = nil
	end

	function ConnectionClass:drop()
		--: returns()
		local fd = self.fd
		-- Resets a TCP connection (connect(2), AF_UNSPEC). Other sockets refuse this.
		if fd then c.connect(fd, memory.view(string.char(c.AF_UNSPEC, 0) .. ("\0"):rep(14))) end
		self:close()
	end

	local function create_connection(fd)
		--: is(fd, Descriptor)
		--: returns(SocketConnection)
		local new_connection = setmetatable({ fd = fd, socket = socket_event_loop.socket_from_descriptor(fd) }, ConnectionClass)
		--: is(new_connection.fd, Optional(Descriptor))
		return new_connection
	end
	--: extends(ConnectionClass, SocketConnection)
	return create_connection
end

return M
