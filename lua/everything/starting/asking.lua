-- What asking through the program (docs/asking.md) uses of the computer.
--
--   asking({ sys, directory }) -> { blank_picture, read_input }. directory: where starts hand over what they ask for (everything.asked)
--     blank_picture(): the content of a PNG file with a white picture to draw on
--     read_input(ticket): what the start with this ticket had on its standard input, or nil; it's taken from where it was handed over
local asked = require("everything.asked")

-- The pixels of a new picture.
local WIDE, HIGH = 1280, 720

return function(o)
	local sys = o.sys
	return { blank_picture = function()
		local px = sys.memory.UInt32s(WIDE * HIGH)
		px:fill(0, WIDE * HIGH, 0xffffffff)
		return require("draw.png_file")(sys.memory)({ px = px, w = WIDE, h = HIGH })
	end, read_input = function(ticket)
		local path = asked.input_path(o.directory, ticket)
		local input = sys.files.read_file(path)
		if input then sys.files.remove(path) end
		return input
	end }
end
