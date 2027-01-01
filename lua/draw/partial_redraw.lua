-- Redraws the changed parts of a surface of draw.raster.
local glyph_images = require("text.glyphs")
local display_lists = require("draw.display_list")
local raster = require("draw.raster")
local regions = require("draw.region")

local M = {}

-- surface: has the previous content.
-- list: the complete new content, not only what changed.
-- changed_rectangles: in pixels of the surface.
-- scale: pixels of the surface per logical pixel of the list.
-- is_translucent: false if the list covers the whole surface. Otherwise, the rectangles are cleared first.
function M.redraw_rectangles(surface, list, changed_rectangles, scale, glyphs, is_translucent)
	--: is(surface, raster.Surface); is(list, display_lists.DisplayList); is(changed_rectangles, List(regions.PixelBounds)); is(scale, Number)
	--: is(glyphs, glyph_images.GlyphImages); is(is_translucent, Boolean)
	--: returns()
	for _, bounds in ipairs(changed_rectangles) do
		local x0, y0, x1, y1 = bounds[1], bounds[2], bounds[3], bounds[4]
		raster.set_clip(surface, x0, y0, x1, y1)
		if is_translucent then
			local overwritten_from, overwritten_to = list:find_overwritten_rows(x0, y0, x1, y1, scale)
			raster.clear_rectangle(surface, x0, y0, x1, overwritten_from)
			raster.clear_rectangle(surface, x0, overwritten_to, x1, y1)
		end
		list:draw_on_surface(surface, 0, 0, scale, glyphs)
	end
	raster.set_clip(surface, 0, 0, surface.width, surface.height)
end

return M
