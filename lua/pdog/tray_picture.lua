-- The program's icon in one color, for a tray: at 16 to 24 pixels nothing is left of the glass of the usual one (lua/windows/packaged/icon.lua). The same cards, each filled, with a gap around the one in front.
--
--   tray_picture(size, red, green, blue) -> coverage-weighted pixels: a List of size * size numbers 0xAARRGGBB, not multiplied by the alpha, from the top left, row by row
local shape = require("pdog.icon_shape")

local POINTS = 4 -- of a pixel, along each side, that are looked at
-- Pixels, whatever the size, so that the gap is neither lost nor wide.
local GAP = 1.25

local function is_filled(x, y, gap)
	--: is(x, Number); is(y, Number); is(gap, Number)
	--: returns(Boolean)
	for card = 1, shape.CARD_COUNT do
		local away = shape.distance(card, x, y)
		if away < 0 then return true end
		if away < gap then return false end
	end
	return false
end

return function(size, red, green, blue)
	--: is(size, Number); is(red, Number); is(green, Number); is(blue, Number)
	--: returns(List(Number))
	local out, unit = {}, 64 / size --: is(out, List(Number))
	for y = 0, size - 1 do
		for x = 0, size - 1 do
			local count = 0
			for point = 0, POINTS * POINTS - 1 do
				if is_filled((x + (point % POINTS + 0.5) / POINTS) * unit, (y + (math.floor(point / POINTS) + 0.5) / POINTS) * unit, GAP * unit) then count = count + 1 end
			end
			local alpha = math.floor(count / (POINTS * POINTS) * 255 + 0.5)
			out[#out + 1] = alpha == 0 and 0 or alpha * 2 ^ 24 + red * 65536 + green * 256 + blue
		end
	end
	return out
end
