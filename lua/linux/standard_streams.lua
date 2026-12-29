-- The standard input and output of this process as one Stream (net.streams): pipes or sockets to the program that started it.
--
--   standard_streams(c, memory, socket) -> a Stream; c: the C library (c.libc); memory: bind.memory; socket: linux.sockets
local libc = require("c.libc")
local memories = require("bind.memory")
local sockets = require("linux.sockets")
local streams = require("net.streams")

return function(c, memory, socket)
	--: is(c, libc.Library); is(memory, memories.Memory); is(socket, sockets.M)
	-- Another number for each, as only C hands out a Descriptor.
	local from, to = assert((c.dup(0)), "there is no standard input"), assert((c.dup(1)), "there is no standard output")
	c.fcntl_F_SETFL(from, c.O_NONBLOCK)
	c.fcntl_F_SETFL(to, c.O_NONBLOCK)
	local input, write = require("linux.connections")(c, memory, socket)(from), require("linux.descriptors")(c, memory, socket.watch, nil).write
	local is_open = true

	local Standard = {}
	Standard.__index = Standard
	function Standard:read(max)
		--: is(max, Number)
		return self.input:read(max)
	end
	function Standard:write(data)
		--: is(data, String)
		if not is_open then return nil, "the connection is closed" end
		local n, reason = write(to, memory.view(data))
		if n then return n end
		if reason == c.EAGAIN or reason == c.EINTR then return 0 end
		return nil, "write: " .. (reason and c.strerror(reason) or "unknown error")
	end
	function Standard:watch(handler, mode)
		--: is(handler, Optional(Function({}, {}))); is(mode, Optional(String))
		self.input:watch(mode ~= "write" and handler or nil, "read")
		if is_open then socket.watch(to, (mode == "write" or mode == "both") and handler or nil, "write") end
	end
	function Standard:close()
		if not is_open then return end
		socket.watch(to, nil, nil)
		is_open = false
		self.input:close()
		c.close(to)
	end
	--: extends(Standard, streams.Stream)
	return setmetatable({ input = input }, Standard)
end
