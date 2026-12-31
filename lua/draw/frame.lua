-- Redraws the changed parts of a picture on the processor.
--
--   frame(s, list, changed, scale, glyphs, is_translucent). s: the surface
--     (draw.raster) with the previous picture; list: the complete new content,
--     in logical pixels; changed: the rectangles that changed, in device
--     pixels; is_translucent: false if the list covers all of the surface
local images = require("text.glyphs")
local lists = require("draw.list")
local raster = require("draw.raster")
local region = require("draw.region")

return function(s, list, changed, scale, glyphs, is_translucent)
	--: is(s, raster.Surface)
	--: is(list, lists.DisplayList)
	--: is(changed, List(region.PixelBounds))
	--: is(scale, Number)
	--: is(glyphs, images.M)
	--: is(is_translucent, Boolean)
	for _, r in ipairs(changed) do
		raster.clip(s, r[1], r[2], r[3], r[4])
		if is_translucent then
			local from, to = list:overwrites(r[1], r[2], r[3], r[4], scale)
			raster.clear(s, r[1], r[2], r[3], from)
			raster.clear(s, r[1], to, r[3], r[4])
		end
		list:replay(s, 0, 0, scale, glyphs)
	end
	raster.clip(s, 0, 0, s.w, s.h)
end
