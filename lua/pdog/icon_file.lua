-- The pictures in an icon file (.ico) that lua/windows/packaged/icon.lua wrote: 32 bits a pixel. https://learn.microsoft.com/en-us/windows/win32/menurc/resources-in-ico-files
--
--   icon_file(bytes) -> the pictures without compression, the smallest first as in the file; or nil and why not. One in PNG, of 256 pixels, is left out
local trays = require("tray.tray")

local HEAD, ENTRY, BITMAP_HEAD = 6, 16, 40
local BROKEN = "it isn't an icon file with 32 bits a pixel"

return function(bytes)
	--: is(bytes, String)
	--: returns(Optional(List(trays.TrayPicture)), Optional(String))
	-- Little-endian; at: from 0.
	local function number(at, size)
		--: is(at, Number); is(size, Number)
		--: returns(Number)
		local value = 0
		for i = size, 1, -1 do value = value * 256 + (bytes:byte(at + i) or 0) end
		return value
	end
	local all, count = {}, number(4, 2) --: is(all, List(trays.TrayPicture))
	if number(0, 4) ~= 65536 or #bytes < HEAD + ENTRY * count then return nil, BROKEN end
	for i = 0, count - 1 do
		local at = number(HEAD + ENTRY * i + 12, 4)
		if bytes:sub(at + 1, at + 4) ~= "\137PNG" then
			local side, first = number(at + 4, 4), at + BITMAP_HEAD
			if number(at, 4) ~= BITMAP_HEAD or number(at + 14, 2) ~= 32 or side < 1 or side > 256 or #bytes < first + side * side * 4 then return nil, BROKEN end
			local pixels = {} --: is(pixels, List(Number))
			-- The lowest row is the first.
			for y = side - 1, 0, -1 do
				for x = 0, side - 1 do pixels[#pixels + 1] = number(first + (y * side + x) * 4, 4) end
			end
			all[#all + 1] = { picture_side = side, argb_pixels = pixels }
		end
	end
	if #all == 0 then return nil, BROKEN end
	return all, nil
end
