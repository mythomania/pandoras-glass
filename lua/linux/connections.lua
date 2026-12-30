-- A connection that a program reads and writes without ever waiting: what linux.listeners takes and linux.tcp_client makes, and
-- also a pipe to another program.
--
--   connections(c, memory, sockets) -> connection(fd) -> a Connection; fd: a stream socket that doesn't block
--   Connection, of which nothing waits:
--     read(max) -> a String of at most max bytes, "" if nothing is there now;
--       nil and "closed" once the other side sends no more, which may still
--       read; nil and why after an error
--     write(data) -> how many bytes of it were taken, from the front, which is
--       fewer than all if the other side doesn't read as fast; nil and why.
--       It's sent at once, however small it is
--     watch(handler, mode): calls handler() while there is something to read,
--       which the end and errors are too; mode "write": while there is room to
--       write; "both": either. It replaces the one before; nil stops it
--     close(): what was written still arrives, unless something is there that
--       wasn't read
--     drop(): closes it, and drops what was written and hasn't been delivered yet
local libc = require("c.libc")
local memories = require("bind.memory")
local sockets = require("linux.sockets")

--: local Descriptor = libc.Descriptor
return function(c, memory, socket)
	--: is(c, libc.Library)
	--: is(memory, memories.Memory)
	--: is(socket, sockets.M)

	-- Without `c` in it, as programs get it.
	-- What is read goes through here, for all connections: a new one for each piece would be as much garbage as what is read.
	local shared = memory.Bytes(0)
	local function room_for(max)
		--: is(max, Number)
		if shared:size() < max then shared = memory.Bytes(max) end
		return shared:subarray(0, max)
	end

	local Connection = {}
	Connection.__index = Connection

	function Connection:read(max)
		--: is(max, Number)
		local fd = self.fd
		if not fd then return nil, "the connection is closed" end
		local room = room_for(max)
		local n, reason = c.read(fd, room)
		if n == 0 and max > 0 then return nil, "closed" end
		if n then return room:text(0, n) end
		if reason == c.EAGAIN or reason == c.EINTR then return "" end
		return nil, "read: " .. (reason and c.strerror(reason) or "unknown error")
	end

	function Connection:write(data)
		--: is(data, String)
		return self.socket:offer(memory.view(data))
	end

	function Connection:watch(handler, mode)
		--: is(handler, Optional(Function({}, {})))
		--: is(mode, Optional(String))
		local fd = self.fd
		if fd then socket.watch(fd, handler, mode) end
	end

	function Connection:close()
		self.socket:close()
		self.fd = nil
	end

	function Connection:drop()
		local fd = self.fd
		-- This resets a TCP connection at once (connect(2), AF_UNSPEC). Others refuse it.
		if fd then c.connect(fd, memory.view(string.char(c.AF_UNSPEC, 0) .. ("\0"):rep(14))) end
		self:close()
	end

	local function connection(fd)
		--: is(fd, Descriptor)
		local self = setmetatable({ fd = fd, socket = socket.socket(fd) }, Connection)
		--: is(self.fd, Optional(Descriptor))
		return self
	end
	return connection
end
