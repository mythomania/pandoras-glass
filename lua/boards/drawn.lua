-- Draws a board (boards.board) in a window. page/boards/drawn.js is the one for pages. What is drawn is up to boards.painting.
--
--   drawn.new(font) -> Drawn. font(size) -> the letters of that size, as text.layout wants them
--     draw(list, board, x, y, scale, area, look): the part of the board in this area. x, y: the point of the board that lies at 0, 0. scale: logical pixels per unit. area: in units of the board
--       What an item looks like is kept as long as the item is, so moving the view or one item draws only what is new
local boards = require("boards.board")
local display = require("draw.list")
local harfbuzz = require("text.harfbuzz")
local layouts = require("text.layout")
local painting = require("boards.painting")
local paints = require("draw.paint")
local shapes = require("draw.shape")

local M = {}

--: extends(layouts.Layout, display.Layout)
--: local Item = boards.Item
--: local Box = painting.Box
-- halo: around letters, where what is behind them isn't known. sources, colors, halo: the same ones as long as nothing about them has changed.
--: Look = { colors = painting.Colors, halo = Optional(display.Halo), sources = painting.Sources }
--: Kept = { list = display.DisplayList, is_far = Boolean, colors = painting.Colors, halo = Optional(display.Halo), there = Optional(painting.There), image = Optional(paints.Image), why = String }
--: Drawn = { draw = Function({ display.DisplayList, boards.Board, Number, Number, Number, Box, Look }, {}) }

local function shape_of(kind, box, round, border)
	--: is(kind, String); is(box, Box); is(round, Number); is(border, Optional(Number))
	local across, down = box.w / 2, box.h / 2
	return { x = box.x, y = box.y, w = box.w, h = box.h, round = kind ~= "ellipse" and round or nil, corners = kind == "ellipse" and { across, down, across, down, across, down, across, down } or nil, border = border }
end
--: is_function(shape_of, { String, Box, Number, Optional(Number) }, { shapes.Shape })

function M.new(font)
	--: is(font, Function({ Number }, { layouts.Wanted }))
	local known = weak_map() --: is(known, Map(Item, Kept))
	local function laid(words, width)
		--: is(words, painting.Words); is(width, Number)
		local style = font(words.size)
		local layout = layouts.new(words.text, { fonts = style.fonts, size = words.size, align = words.align })
		if words.is_wrapped then layout:set_width(width) end
		return layout
	end
	--: is_function(laid, { painting.Words, Number }, { layouts.Layout })
	local function pen_on(list, halo)
		--: is(list, display.DisplayList); is(halo, Optional(display.Halo))
		return { shape = function(kind, box, round, color) list:shape(shape_of(kind, box, round, nil), color) end,
			border = function(kind, box, round, wide, color) list:shape(shape_of(kind, box, round, wide), color) end,
			polygon = function(points, color)
				local contour = {} --: is(contour, harfbuzz.Contour)
				for i = 1, #points - 1, 2 do
					local point = { points[i] or 0, points[i + 1] or 0, 1 } --: is(point, harfbuzz.Point)
					contour[#contour + 1] = point
				end
				list:shape({ path = { contour } }, color)
			end, stroke = function(points, wide, color) list:stroke(points, wide, color) end,
			measure = function(words, width)
				local layout = laid(words, width)
				return layout.width, layout.height
			end, words = function(words, box, color)
				local layout = laid(words, box.w)
				if not words.is_wrapped then layout:set_width(nil, math.max(box.w, layout.width)) end
				-- What is wider than its box goes on evenly on both sides, if it's in its middle.
				local x = words.align == "center" and not words.is_wrapped and box.x + math.min(0, box.w - layout.width) / 2 or box.x
				local y = words.is_middle and box.y + (box.h - layout.height) / 2 or box.y
				if not words.is_cut or layout.height <= box.h and layout.width <= box.w then return list:text(layout, x, y, color, nil, words.is_bare and halo or nil) end
				local inside = display.new()
				inside:text(layout, x, math.max(y, box.y), color, nil, words.is_bare and halo or nil)
				list:group(inside, { within = { x = box.x, y = box.y, w = box.w, h = box.h } })
			end, picture = function(image, box, part, is_across, is_down)
				local own, w, h = display.new(), box.w / part.w, box.h / part.h
				own:shape({ x = box.x, y = box.y, w = box.w, h = box.h }, { kind = "picture", image = image, x = box.x - part.x * w, y = box.y - part.y * h, w = w, h = h })
				if not is_across and not is_down then return list:group(own, {}) end
				list:group(own, { map = { is_across and -1 or 1, 0, 0, is_down and -1 or 1, is_across and 2 * box.x + box.w or 0, is_down and 2 * box.y + box.h or 0 } })
			end }
	end
	--: is_function(pen_on, { display.DisplayList, Optional(display.Halo) }, { painting.Pen })

	return { draw = function(list, board, x, y, scale, area, look)
		local all = display.new()
		for _, item in ipairs(painting.visible(board, area, scale)) do
			local there, image, why = painting.needs(item, look.sources)
			local is_far, before = painting.is_far(item, scale), known[item]
			if not before or before.is_far ~= is_far or before.colors ~= look.colors or before.halo ~= look.halo or before.there ~= there or before.image ~= image or before.why ~= why then
				before = { list = display.new(), is_far = is_far, colors = look.colors, halo = look.halo, there = there, image = image, why = why } --: is(before, Kept)
				known[item] = before
				painting.item(pen_on(before.list, look.halo), item, look.colors, look.sources, is_far)
			end
			local place, opacity = item.place, item.look.opacity
			-- Lines have their points where they are.
			if place.turned_radians == 0 and not opacity then all:group(before.list, {}) else
				all:group(before.list, { map = display.turned(place.x + place.width / 2, place.y + place.height / 2, place.turned_radians, 1, 1), solid = opacity })
			end
		end
		list:group(all, { map = { scale, 0, 0, scale, -x * scale, -y * scale } })
	end }
end
--: is_function(M.new, { Function({ Number }, { layouts.Wanted }) }, { Drawn })

return M
