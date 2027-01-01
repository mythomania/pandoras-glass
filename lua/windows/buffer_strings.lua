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
	local function error_message_from_code(error_code)
		--: is(error_code, Optional(Number))
		--: returns(String)
		if not error_code then return "unknown error" end
		local buffer = memory.Bytes(1024)
		return buffer:text(0, math.min(c.win_message(math.abs(error_code), buffer), 1024))
	end
	local function read_text(write_text)
		--: is(write_text, Function({ memories.Bytes }, { Optional(Number), Optional(Number) }))
		--: returns(Optional(String), Optional(Number))
		local buffer_size = 1024
		while true do
			local buffer = memory.Bytes(buffer_size)
			local length, error_code = write_text(buffer)
			if not length then return nil, error_code end
			if length <= buffer_size then return buffer:text(0, length), nil end
			buffer_size = length
		end
	end
	-- Returns a path as win.dll writes it, or nil and the code.
	local function path_from_native_path(native_path)
		--: is(native_path, String)
		--: returns(Optional(String), Optional(Number))
		return read_text(function(buffer) return c.win_written(native_path, buffer) end)
	end
	return { error_message_from_code = error_message_from_code, read_text = read_text, path_from_native_path = path_from_native_path }
end
