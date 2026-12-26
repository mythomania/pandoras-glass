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
		if not code then return "no reason given" end
		local room = memory.Bytes(1024)
		return room:text(0, math.min(c.win_message(math.abs(code), room), 1024))
	end
	--: is_function(why, { Optional(Number) }, { String })
	local function take(write)
		--: is(write, Function({ memories.Bytes }, { Optional(Number), Optional(Number) }))
		local size = 1024
		while true do
			local room = memory.Bytes(size)
			local length, code = write(room)
			if not length then return nil, code end
			if length <= size then return room:text(0, length), nil end
			size = length
		end
	end
	--: is_function(take, { Function({ memories.Bytes }, { Optional(Number), Optional(Number) }) }, { Optional(String), Optional(Number) })
	return { why = why, take = take }
end
