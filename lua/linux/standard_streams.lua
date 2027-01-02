-- The standard input and output of this process as one stream: pipes or sockets to the program that started it.
local libc = require("c.libc")
local memories = require("bind.memory")
local socket_event_loops = require("linux.socket_event_loop")
local streams = require("net.streams")

local M = {}

function M.open_standard_streams(c, memory, socket_event_loop)
	--: is(c, libc.Library); is(memory, memories.Memory); is(socket_event_loop, socket_event_loops.SocketEventLoop)
	--: returns(streams.Stream)
	-- Duplicates the descriptors, because c only returns a Descriptor for new ones.
	local input_descriptor, output_descriptor = assert((c.dup(0)), "there is no standard input"), assert((c.dup(1)), "there is no standard output")
	c.fcntl_F_SETFL(input_descriptor, c.O_NONBLOCK)
	c.fcntl_F_SETFL(output_descriptor, c.O_NONBLOCK)
	local input, write_available = require("linux.connections").create_connection_factory(c, memory, socket_event_loop)(input_descriptor), require("linux.descriptors").create_descriptor_functions(c, memory, socket_event_loop.watch_descriptor, nil).write
	local is_open = true

	local StandardStreams = {}
	StandardStreams.__index = StandardStreams
	function StandardStreams:read(max_bytes)
		--: is(max_bytes, Number)
		--: returns(Optional(String), Optional(String))
		return self.input:read(max_bytes)
	end
	function StandardStreams:write(data)
		--: is(data, String)
		--: returns(Optional(Number), Optional(String))
		if not is_open then return nil, "the connection is closed" end
		local written_bytes, errno = write_available(output_descriptor, memory.view(data))
		if written_bytes then return written_bytes end
		if errno == c.EAGAIN or errno == c.EINTR then return 0 end
		return nil, "write: " .. (errno and c.strerror(errno) or "unknown error")
	end
	function StandardStreams:watch(handler, mode)
		--: is(handler, Optional(Function({}, {}))); is(mode, Optional(String))
		--: returns()
		self.input:watch(mode ~= "write" and handler or nil, "read")
		if is_open then socket_event_loop.watch_descriptor(output_descriptor, (mode == "write" or mode == "both") and handler or nil, "write") end
	end
	function StandardStreams:close()
		--: returns()
		if not is_open then return end
		socket_event_loop.watch_descriptor(output_descriptor, nil, nil)
		is_open = false
		self.input:close()
		c.close(output_descriptor)
	end
	--: extends(StandardStreams, streams.Stream)
	return setmetatable({ input = input }, StandardStreams)
end

return M
