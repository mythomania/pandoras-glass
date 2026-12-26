-- Shows the shapes of a drawing (drawings.drawing), in a window or as pixels, with the same calls.
--
--   drawn.onto(list, shapes, x, y, scale, style): draws them into a display list. x, y: the point of the drawing that lies at 0, 0. scale: logical pixels per unit. style(size): of the letters of a text
--   drawn.measure(style) -> a drawing.Measure
--   drawn.pixels(memory, glyphs, shapes, area, style) -> the pixels of this area of the drawing, one for each unit, premultiplied 0xAARRGGBB, transparent where nothing is drawn
local display = require("draw.list")
local drawings = require("drawings.drawing")
local layouts = require("text.layout")
local memories = require("bind.memory")
local images = require("text.glyphs")
local raster = require("draw.raster")

local M = {}

--: extends(layouts.Layout, display.Layout)
--: local Glyphs = images.M
--: Style = Function({ Number }, { layouts.Wanted })
--: Area = { x = Number, y = Number, w = Number, h = Number }

function M.onto(list, shapes, x, y, scale, style)
	--: is(list, display.DisplayList); is(shapes, List(drawings.Shape)); is(x, Number); is(y, Number); is(scale, Number); is(style, Style)
	for _, one in ipairs(shapes) do
		if one.is == "text" then
			local at = one.points[1]
			if at and one.text ~= "" then list:text(layouts.new(one.text, style(one.size * drawings.LETTERS * scale)), (at.x - x) * scale, (at.y - y) * scale, one.stroke) end
		elseif one.is == "rectangle" or one.is == "ellipse" then
			local left, top, w, h = drawings.corners(one)
			left, top, w, h = (left - x) * scale, (top - y) * scale, w * scale, h * scale
			local across, down = w / 2, h / 2
			local corners = one.is == "ellipse" and { across, down, across, down, across, down, across, down } or nil
			if one.fill >= 2 ^ 24 then list:shape({ x = left, y = top, w = w, h = h, corners = corners }, one.fill) end
			if one.size > 0 then list:shape({ x = left, y = top, w = w, h = h, corners = corners, border = one.size * scale }, one.stroke) end
		else
			local line = drawings.flat(one)
			for i = 1, #line - 1, 2 do line[i], line[i + 1] = ((line[i] or 0) - x) * scale, ((line[i + 1] or 0) - y) * scale end
			list:stroke(line, one.size * scale, one.stroke)
		end
	end
end

function M.measure(style)
	--: is(style, Style)
	return function(text, size)
		local layout = layouts.new(text, style(size))
		return layout.width, layout.height
	end
end
--: is_function(M.measure, { Style }, { drawings.Measure })

function M.pixels(memory, glyphs, shapes, area, style)
	--: is(memory, memories.Memory); is(glyphs, Glyphs); is(shapes, List(drawings.Shape)); is(area, Area); is(style, Style)
	local surface, list = raster.new(memory, area.w, area.h), display.new()
	M.onto(list, shapes, area.x, area.y, 1, style)
	list:replay(surface, 0, 0, 1, glyphs)
	return surface.px
end
--: is_function(M.pixels, { memories.Memory, Glyphs, List(drawings.Shape), Area, Style }, { memories.UInt32s })

return M
