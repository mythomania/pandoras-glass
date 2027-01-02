-- Renders what is drawn over an image (drawings.image_drawing) as pixels.
local boards = require("boards.board")
local display_lists = require("draw.display_list")
local drawings = require("drawings.drawing")
local layouts = require("text.layout")
local memories = require("bind.memory")
local images = require("text.glyphs")
local on_boards = require("boards.window_renderer")
local on_picture = require("drawings.image_drawing")
local raster = require("draw.raster")
--: local vector_operation_interface = require("vector_operations.vector_operation_interface")

local M = {}

--: local Glyphs = images.GlyphImages
-- In pixels of the result.
--: RenderedArea = { x = Number, y = Number, width = Number, height = Number }

-- Returns the pixels of the area, premultiplied 0xAARRGGBB, transparent where nothing is drawn. pixels_per_unit: the scale of the drawing.
-- get_text_style(size): as boards.window_renderer needs it.
function M.render_drawing_pixels(memory, blend_premultiplied_pixels_source_over, glyphs, items, area, pixels_per_unit, get_text_style)
	--: is(memory, memories.Memory); is(blend_premultiplied_pixels_source_over, vector_operation_interface.PixelRowOperationFunction); is(glyphs, Glyphs); is(items, List(boards.Item)); is(area, RenderedArea)
	--: is(pixels_per_unit, Number); is(get_text_style, Function({ Number }, { layouts.TextStyle }))
	--: returns(memories.UInt32s)
	local surface, list = raster.create_surface(memory, area.width, area.height, blend_premultiplied_pixels_source_over), display_lists.new()
	-- With a clock that stands still, the renderer never stops before it has drawn everything.
	on_boards.new(get_text_style, function() return 0 end).draw(list, drawings.create_board(items), area.x / pixels_per_unit, area.y / pixels_per_unit, pixels_per_unit, { x = area.x / pixels_per_unit, y = area.y / pixels_per_unit, w = area.width / pixels_per_unit, h = area.height / pixels_per_unit }, { background_color = nil, colors = on_picture.BOARD_COLORS, text_halo = nil, sources = on_picture.EMPTY_FILE_SOURCES })
	list:draw_on_surface(surface, 0, 0, 1, glyphs)
	return surface.pixels
end

return M
