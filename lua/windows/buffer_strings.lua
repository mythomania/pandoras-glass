-- What win.dll writes into a room, as texts.
--
--   texts(c, memory) -> { why, take }
--   why(code) -> what went wrong, in words. code: as the functions give it, or nil
--   take(write) -> all of it, or nil and the code. write(room) -> how long it is, also if it didn't fit, or nil and a code
local memories = require("bind.memory")
local win = require("c.win")

return function(c, memory)
	--: is(c, win.Library)
	--: is(memory, memories.Memory)
	local function why(code)
		--: is(code, Optional(Number))
		--: returns(String)
		if not code then return "unknown error" end
		local room = memory.Bytes(1024)
		return room:text(0, math.min(c.win_message(math.abs(code), room), 1024))
	end
	local function take(write)
		--: is(write, Function({ memories.Bytes }, { Optional(Number), Optional(Number) }))
		--: returns(Optional(String), Optional(Number))
		local size = 1024
		while true do
			local room = memory.Bytes(size)
			local length, code = write(room)
			if not length then return nil, code end
			if length <= size then return room:text(0, length), nil end
			size = length
		end
	end
	-- Returns a path as win.dll writes it, or nil and the code.
	local function written_path(path)
		--: is(path, String)
		--: returns(Optional(String), Optional(Number))
		return take(function(room) return c.win_written(path, room) end)
	end
	return { why = why, take = take, written_path = written_path }
end
