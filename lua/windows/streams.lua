-- Non-blocking streams (net.streams) over connections and pipes.
local memories = require("bind.memory")
local net_streams = require("net.streams")
local buffer_strings = require("windows.buffer_strings")
local event_loops = require("windows.event_loop")
local win = require("c.win")

local Stream = {}
Stream.__index = Stream

function Stream:read(max_byte_count)
	--: is(max_byte_count, Number)
	--: returns(Optional(String), Optional(String))
	local win_stream = self.win_stream
	if not win_stream then return nil, "the connection is closed" end
	local buffer = self.memory.Bytes(max_byte_count)
	local byte_count, error_code = self.c.win_stream_read(win_stream, buffer)
	if byte_count == 0 and max_byte_count > 0 then return nil, "closed" end
	if byte_count then return buffer:text(0, byte_count) end
	if error_code == self.c.WIN_NOT_YET then return "" end
	return nil, "read: " .. self.error_message_from_code(error_code)
end

function Stream:write(data)
	--: is(data, String)
	--: returns(Optional(Number), Optional(String))
	local win_stream = self.win_stream
	if not win_stream then return nil, "send: the connection is closed" end
	local byte_count, error_code = self.c.win_stream_write(win_stream, self.memory.view(data))
	if byte_count then return byte_count end
	if error_code == self.c.WIN_NOT_YET then return 0 end
	return nil, "send: " .. self.error_message_from_code(error_code)
end

function Stream:watch(handler, mode)
	--: is(handler, Optional(Function({}, {})))
	--: is(mode, Optional(String))
	--: returns()
	local stop_watching, win_stream = self.stop_watching, self.win_stream
	if stop_watching then stop_watching() end
	self.stop_watching = nil
	if not handler or not win_stream then return end
	self.stop_watching = self.event_loop.watch(function()
		local readiness = self.c.win_stream_is_ready(win_stream)
		return mode == "both" and readiness > 0 or mode == "write" and readiness >= 2 or mode ~= "write" and readiness % 2 == 1
	end, handler)
end

function Stream:close()
	--: returns()
	local win_stream = self.win_stream
	self:watch(nil)
	self.win_stream = nil
	if win_stream then self.c.win_stream_close(win_stream) end
end
-- Data that Windows has already accepted is still delivered.
function Stream:drop()
	--: returns()
	self:close()
end
--: extends(Stream, net_streams.Stream)

-- Returns a function that wraps a win_stream. Closing the Stream also closes the win_stream.
return function(c, memory, event_loop)
	--: is(c, win.Library)
	--: is(memory, memories.Memory)
	--: is(event_loop, event_loops.WindowsEventLoop)
	--: returns(Function({ win.win_stream }, { Stream }))
	local error_message_from_code = buffer_strings(c, memory).error_message_from_code
	return function(win_stream)
		--: is(win_stream, win.win_stream)
		--: returns(Stream)
		local self = setmetatable({ c = c, memory = memory, event_loop = event_loop, error_message_from_code = error_message_from_code, win_stream = win_stream, stop_watching = nil }, Stream)
		--: is(self.win_stream, Optional(win.win_stream)); is(self.stop_watching, Optional(Function({}, {})))
		return self
	end
end
