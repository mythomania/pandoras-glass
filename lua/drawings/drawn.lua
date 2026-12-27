-- What is drawn over a picture (drawings.on_picture), as pixels.
--
--   drawn.pixels(memory, glyphs, items, area, style) -> the pixels of this area of the drawing, one for each unit, premultiplied 0xAARRGGBB, transparent where nothing is drawn. style(size): of letters, as boards.drawn has it
local boards = require("boards.board")
local display = require("draw.list")
local drawings = require("drawings.drawing")
local layouts = require("text.layout")
local memories = require("bind.memory")
local images = require("text.glyphs")
local on_boards = require("boards.drawn")
local on_picture = require("drawings.on_picture")
local painting = require("boards.painting")
local raster = require("draw.raster")

local M = {}

--: local Glyphs = images.M
--: extends(Area, painting.Box)
--: Area = { x = Number, y = Number, w = Number, h = Number }

function M.pixels(memory, glyphs, items, area, style)
	--: is(memory, memories.Memory); is(glyphs, Glyphs); is(items, List(boards.Item)); is(area, Area); is(style, Function({ Number }, { layouts.Wanted }))
	local surface, list = raster.new(memory, area.w, area.h), display.new()
	-- By a clock that stands still, nothing takes too long to be drawn.
	on_boards.new(style, function() return 0 end).draw(list, drawings.board(items), area.x, area.y, 1, area, { back = nil, colors = on_picture.COLORS, halo = nil, sources = on_picture.SOURCES })
	list:replay(surface, 0, 0, 1, glyphs)
	return surface.px
end
--: is_function(M.pixels, { memories.Memory, Glyphs, List(boards.Item), Area, Function({ Number }, { layouts.Wanted }) }, { memories.UInt32s })

return M
