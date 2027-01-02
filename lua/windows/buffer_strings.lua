-- Reads the texts that win.dll writes into buffers.
local memories = require("bind.memory")
local win = require("c.win")

-- error_message_from_code(error_code): Returns Windows' description of an error. error_code: As the functions of win.dll return it; the
--   sign doesn't matter. nil: unknown.
-- read_buffer_text(write_text): Returns the text, or nil and the error code. write_text(buffer): Writes as much as fits, and returns the
--   length of the whole text, or nil and an error code. It's called again with a larger buffer if the text didn't fit.
-- path_from_native_path(native_path): Returns the path in the form that this program uses ("/C:/..."), or nil and the error code.
--: BufferStrings = { error_message_from_code = Function({ Optional(Number) }, { String }), read_buffer_text = Function({ Function({ memories.Bytes }, { Optional(Number), Optional(Number) }) }, { Optional(String), Optional(Number) }), path_from_native_path = Function({ String }, { Optional(String), Optional(Number) }) }

return function(c, memory)
	--: is(c, win.Library)
	--: is(memory, memories.Memory)
	--: returns(BufferStrings)
	local function error_message_from_code(error_code)
		--: is(error_code, Optional(Number))
		--: returns(String)
		if not error_code then return "unknown error" end
		local buffer = memory.Bytes(1024)
		return buffer:text(0, math.min(c.win_message(math.abs(error_code), buffer), 1024))
	end
	local function read_buffer_text(write_text)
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
	local function path_from_native_path(native_path)
		--: is(native_path, String)
		--: returns(Optional(String), Optional(Number))
		return read_buffer_text(function(buffer) return c.win_written(native_path, buffer) end)
	end
	return { error_message_from_code = error_message_from_code, read_buffer_text = read_buffer_text, path_from_native_path = path_from_native_path }
end
