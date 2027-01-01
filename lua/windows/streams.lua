-- Connections and pipes to other programs, as Streams (net.streams), of which nothing waits.
--
--   streams(c, memory, turns) -> stream(own) -> a Stream; own: a win_stream; turns: windows.event_loop
local memories = require("bind.memory")
local net_streams = require("net.streams")
local buffer_strings = require("windows.buffer_strings")
local event_loops = require("windows.event_loop")
local win = require("c.win")

return function(c, memory, event_loop)
	--: is(c, win.Library)
	--: is(memory, memories.Memory)
	--: is(event_loop, event_loops.WindowsEventLoop)
	local error_message_from_code = buffer_strings(c, memory).error_message_from_code
	local Stream = {}
	Stream.__index = Stream

	function Stream:read(max_byte_count)
		--: is(max_byte_count, Number)
		--: returns(Optional(String), Optional(String))
		local win_stream = self.win_stream
		if not win_stream then return nil, "the connection is closed" end
		local buffer = memory.Bytes(max_byte_count)
		local byte_count, error_code = c.win_stream_read(win_stream, buffer)
		if byte_count == 0 and max_byte_count > 0 then return nil, "closed" end
		if byte_count then return buffer:text(0, byte_count) end
		if error_code == c.WIN_NOT_YET then return "" end
		return nil, "read: " .. error_message_from_code(error_code)
	end

	function Stream:write(data)
		--: is(data, String)
		--: returns(Optional(Number), Optional(String))
		local win_stream = self.win_stream
		if not win_stream then return nil, "send: the connection is closed" end
		local byte_count, error_code = c.win_stream_write(win_stream, memory.view(data))
		if byte_count then return byte_count end
		if error_code == c.WIN_NOT_YET then return 0 end
		return nil, "send: " .. error_message_from_code(error_code)
	end

	function Stream:watch(handler, mode)
		--: is(handler, Optional(Function({}, {})))
		--: is(mode, Optional(String))
		--: returns()
		local stop_watching, win_stream = self.stop_watching, self.win_stream
		if stop_watching then stop_watching() end
		self.stop_watching = nil
		if not handler or not win_stream then return end
		self.stop_watching = event_loop.watch(function()
			local readiness = c.win_stream_is_ready(win_stream)
			return mode == "both" and readiness > 0 or mode == "write" and readiness >= 2 or mode ~= "write" and readiness % 2 == 1
		end, handler)
	end

	function Stream:close()
		local win_stream = self.win_stream
		self:watch(nil)
		self.win_stream = nil
		if win_stream then c.win_stream_close(win_stream) end
	end
	-- What the system has taken already still arrives.
	function Stream:drop() self:close() end
	--: extends(Stream, net_streams.Stream)

	return function(win_stream)
		--: is(win_stream, win.win_stream)
		local self = setmetatable({ win_stream = win_stream, stop_watching = nil }, Stream)
		--: is(self.win_stream, Optional(win.win_stream)); is(self.stop_watching, Optional(Function({}, {})))
		return self
	end
end
