-- Connections and pipes to other programs, as Streams (net.streams), of which nothing waits.
--
--   streams(c, memory, turns) -> stream(own) -> a Stream; own: a win_stream; turns: windows.turns
local memories = require("bind.memory")
local net_streams = require("net.streams")
local texts = require("windows.texts")
local turns_of = require("windows.turns")
local win = require("c.win")

return function(c, memory, turns)
	--: is(c, win.Library)
	--: is(memory, memories.Memory)
	--: is(turns, turns_of.M)
	local why = texts(c, memory).why
	local Stream = {}
	Stream.__index = Stream

	function Stream:read(max)
		--: is(max, Number)
		local own = self.own
		if not own then return nil, "the connection is closed" end
		local room = memory.Bytes(max)
		local n, code = c.win_stream_read(own, room)
		if n == 0 and max > 0 then return nil, "closed" end
		if n then return room:text(0, n) end
		if code == c.WIN_NOT_YET then return "" end
		return nil, "read: " .. why(code)
	end
	--: is_function(Stream.read, { Stream, Number }, { Optional(String), Optional(String) })

	function Stream:write(data)
		--: is(data, String)
		local own = self.own
		if not own then return nil, "send: the connection is closed" end
		local n, code = c.win_stream_write(own, memory.view(data))
		if n then return n end
		if code == c.WIN_NOT_YET then return 0 end
		return nil, "send: " .. why(code)
	end
	--: is_function(Stream.write, { Stream, String }, { Optional(Number), Optional(String) })

	function Stream:watch(handler, mode)
		--: is(handler, Optional(Function({}, {})))
		--: is(mode, Optional(String))
		local stop, own = self.stop, self.own
		if stop then stop() end
		self.stop = nil
		if not handler or not own then return end
		self.stop = turns.watch(function()
			local ready = c.win_stream_is_ready(own)
			return mode == "both" and ready > 0 or mode == "write" and ready >= 2 or mode ~= "write" and ready % 2 == 1
		end, handler)
	end

	function Stream:close()
		local own = self.own
		self:watch(nil)
		self.own = nil
		if own then c.win_stream_close(own) end
	end
	-- What the system has taken already still arrives.
	function Stream:drop() self:close() end
	--: extends(Stream, net_streams.Stream)

	return function(own)
		--: is(own, win.win_stream)
		local self = setmetatable({ own = own, stop = nil }, Stream)
		--: is(self.own, Optional(win.win_stream)); is(self.stop, Optional(Function({}, {})))
		return self
	end
end
