-- A picture turned clockwise by quarter turns, as films from phones are stored sideways.
--
--   turned(room, image, degrees) -> a new image. degrees: 90, 180 or 270. room(count): the memory for it
local memories = require("bind.memory")
local raster = require("draw.raster")

local min = math.min
-- In squares of this side, as rows of one picture are columns of the other: 1920x1080 takes 9 ms.
local SIDE = 32

local function turned(room, image, degrees)
	--: is(room, Function({ Number }, { memories.UInt32s })); is(image, raster.Image); is(degrees, Number)
	local px, w, h, out = image.px, image.w, image.h, room(image.w * image.h)
	-- Where the first pixel goes, and how far apart those are that were next to each other in a row and in a column.
	local first, across, down = h - 1, h, -1
	if degrees == 180 then first, across, down = w * h - 1, -1, -w elseif degrees == 270 then first, across, down = (w - 1) * h, -h, 1 end
	for y0 = 0, h - 1, SIDE do
		for x0 = 0, w - 1, SIDE do
			for y = y0, min(h, y0 + SIDE) - 1 do
				local from, to = y * w, first + y * down
				for x = x0, min(w, x0 + SIDE) - 1 do out:set(to + x * across, px:get(from + x)) end
			end
		end
	end
	if degrees == 180 then return { px = out, w = w, h = h } end
	return { px = out, w = h, h = w }
end
--: is_function(turned, { Function({ Number }, { memories.UInt32s }), raster.Image, Number }, { raster.Image })

return turned
