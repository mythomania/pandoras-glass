-- Draws subtitles (video.video's Lines) on the picture that they belong to.
--
--   lines_drawn.draw(list, lines, o): o: x, y, w, h: the picture's box, or the visible part of it; style(size): a text style, as in ui.elements' Person. All in logical pixels
local display_list = require("draw.display_list")
local films = require("video.video")
local layout = require("text.layout")

local M = {}

--: extends(layout.TextLayout, display_list.RecordableTextLayout)
--: Options = { x = Number, y = Number, w = Number, h = Number, style = Function({ Number }, { layout.TextStyle }) }
--: Row = { block = layout.TextLayout, line = films.Line }

-- The size of the letters: this part of the height, the minimum and the maximum. WIDEST: how much of the width a line can take. SHADE: behind the text.
local SHARE, SMALLEST, LARGEST, WIDEST = 1 / 20, 13, 44, 0.9
local TEXT, SHADE = 0xffffffff, 0xa0000000
local floor, max, min = math.floor, math.max, math.min

function M.draw(list, lines, o)
	--: is(list, display_list.DisplayList); is(lines, List(films.Line)); is(o, Options)
	--: returns()
	local size = max(SMALLEST, min(LARGEST, o.h * SHARE))
	-- At the bottom, in the middle and at the top.
	local rows = { {}, {}, {} } --: is(rows, List(List(Row)))
	for _, line in ipairs(lines) do
		-- Subtitles that are pictures say where they are.
		for _, one in ipairs(line.pictures) do
			local x, y, w, h = o.x + one.left * o.w, o.y + one.top * o.h, one.width_fraction * o.w, one.height_fraction * o.h
			list:shape({ x = x, y = y, width = w, height = h }, { discriminator = "image", image = one, x = x, y = y, width = w, height = h })
		end
		local row = rows[floor((line.place - 1) / 3) + 1]
		if line.text ~= "" and row then
			local wanted, column = o.style(size), (line.place - 1) % 3
			local block = layout.create_layout(line.text, { fonts = wanted.fonts, size = wanted.size, alignment = column == 0 and "left" or column == 1 and "center" or "right" })
			block:set_width(o.w * WIDEST)
			row[#row + 1] = { block = block, line = line }
		end
	end
	for i, row in ipairs(rows) do
		local high = 0
		for _, one in ipairs(row) do high = high + one.block.height end
		local y = o.y + (i == 1 and o.h - high - size / 2 or i == 2 and (o.h - high) / 2 or size / 2)
		for _, one in ipairs(row) do
			local block, wide, x = one.block, 0, o.x + o.w * (1 - WIDEST) / 2
			for _, each in ipairs(block.lines) do wide = max(wide, each.width) end
			local left = x + (o.w * WIDEST - wide) * ((one.line.place - 1) % 3) / 2
			list:round_rect(left - size / 3, y, wide + size * 2 / 3, block.height, size / 6, SHADE)
			local first = one.line.parts[1]
			list:text(block, x, y, first and first.color or TEXT)
			y = y + block.height
		end
	end
end

return M
