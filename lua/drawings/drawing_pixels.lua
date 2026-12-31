-- What is drawn over a picture (drawings.image_drawing), as pixels.
--
--   drawn.pixels(memory, glyphs, items, area, by, style) -> the pixels of this area of the drawing, `by` for each unit, which area counts too, premultiplied 0xAARRGGBB, transparent where nothing is drawn. style(size): of letters, as boards.window_renderer has it
local boards = require("boards.board")
local display = require("draw.list")
local drawings = require("drawings.drawing")
local layouts = require("text.layout")
local memories = require("bind.memory")
local images = require("text.glyphs")
local on_boards = require("boards.window_renderer")
local on_picture = require("drawings.image_drawing")
local painting = require("boards.item_renderer")
local raster = require("draw.raster")

local M = {}

--: local Glyphs = images.M
--: extends(Area, painting.Box)
--: Area = { x = Number, y = Number, w = Number, h = Number }

function M.render_drawing_pixels(memory, glyphs, items, area, pixels_per_unit, get_text_style)
	--: is(memory, memories.Memory); is(glyphs, Glyphs); is(items, List(boards.Item)); is(area, Area); is(pixels_per_unit, Number); is(get_text_style, Function({ Number }, { layouts.TextStyle }))
	--: returns(memories.UInt32s)
	local surface, list = raster.new(memory, area.w, area.h), display.new()
	-- By a clock that stands still, nothing takes too long to be drawn.
	on_boards.new(get_text_style, function() return 0 end).draw(list, drawings.create_board(items), area.x / pixels_per_unit, area.y / pixels_per_unit, pixels_per_unit, { x = area.x / pixels_per_unit, y = area.y / pixels_per_unit, w = area.w / pixels_per_unit, h = area.h / pixels_per_unit }, { background_color = nil, colors = on_picture.BOARD_COLORS, text_halo = nil, sources = on_picture.EMPTY_FILE_SOURCES })
	list:draw_on_surface(surface, 0, 0, 1, glyphs)
	return surface.px
end

return M
