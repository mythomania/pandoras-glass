-- Draws a page that is laid out into a display list, as browsers draw it.
--
--   paint.into(list, one, x, y, options). one: a Placed. options: { picture, formula, is_checked, look, bare }
--   paint.canvas(page, styling) -> the color behind all of it, and the element that has said it, which then has none of its own; 0: none
--   (CSS Backgrounds 3, 2.11.1)
local harfbuzz = require("text.harfbuzz")
local inline = require("pages.inline_formatting")
local laying = require("pages.formulas.formula_layout")
local layouts = require("text.layout")
local lists = require("draw.display_list")
local paints = require("draw.paint")
local pixel_images = require("draw.pixel_image")
local placed = require("pages.layout_boxes")
local properties = require("pages.properties")
local shapes = require("draw.shape")
local styles = require("pages.styles")
local tree = require("pages.dom_tree")

local M = {}

local floor, max, min, abs = math.floor, math.max, math.min, math.abs

--: local Style = properties.Style
--: local Edge = properties.BorderSide
--: local Element = tree.Element
--: local Placed = placed.Placed
--: local List_ = lists.DisplayList
-- from, to: bytes of a text. ink: the color of the letters there, nil: as they are.
--: Range = { from = Number, to = Number, color = Number, ink = Optional(Number) }
-- picture: the pixels of an element's picture, nil: there are none yet. look: what lies behind parts of the text with that number, such as
-- what is selected. bare: whose background is drawn already.
-- colors: other colors for the letters of parts of that text, which don't overlap and are in its order; nil: none. halo: around all
-- letters.
--: Tint = { from = Number, to = Number, color = Number }
--: Options = { picture = Function({ Element }, { Optional(pixel_images.PixelImage) }), formula = Function({ Element, Style }, { laying.Laid }), look = Function({ Number }, { List(Range) }), colors = Optional(Function({ Number }, { Optional(List(Tint)) })), halo = Optional(lists.Halo), bare = Optional(Element) }

local function alpha(color) return floor(color / 0x1000000) end

-- The color of an edge that is in the shade or in the light, as Chromium has them.
local function shaded(color, is_dark)
	--: is(color, Number); is(is_dark, Boolean)
	--: returns(Number)
	local r, g, b = floor(color / 0x10000) % 256, floor(color / 0x100) % 256, color % 256
	local solid, v = floor(color / 0x1000000) * 0x1000000, max(r, g, b) / 255
	if v == 0 then return solid + (is_dark and 0x545454 or 0xA8A8A8) end
	if not is_dark and v + 0.33 > 1 then return color end
	local k = is_dark and max(0, v - 0.33) / v or (v + 0.33) / v
	return solid + floor(r * k + 0.5) * 0x10000 + floor(g * k + 0.5) * 0x100 + floor(b * k + 0.5)
end

-- The eight radii of a box, made smaller together if they don't fit (CSS Backgrounds 3, 4.5); nil if it has none.
local function radii(style, w, h, has_left, has_right, has_top, has_bottom)
	--: is(style, Style); is(w, Number); is(h, Number); is(has_left, Boolean); is(has_right, Boolean); is(has_top, Boolean); is(has_bottom, Boolean)
	--: returns(Optional(List(Number)))
	local function corner(own, is_there)
		--: is(own, properties.CornerRadius); is(is_there, Boolean)
		--: returns(Number, Number)
		if not is_there then return 0, 0 end
		local across, down = max(0, placed.resolve_length(own.horizontal, w)), max(0, placed.resolve_length(own.vertical, h))
		if across == 0 or down == 0 then return 0, 0 end
		return across, down
	end
	local a, b = corner(style.border_top_left_radius, has_left and has_top)
	local c, d = corner(style.border_top_right_radius, has_right and has_top)
	local e, f = corner(style.border_bottom_right_radius, has_right and has_bottom)
	local g, i = corner(style.border_bottom_left_radius, has_left and has_bottom)
	if a + c + e + g == 0 then return nil end
	local k = 1
	if a + c > w then k = min(k, w / (a + c)) end
	if g + e > w then k = min(k, w / (g + e)) end
	if b + i > h then k = min(k, h / (b + i)) end
	if d + f > h then k = min(k, h / (d + f)) end
	return { a * k, b * k, c * k, d * k, e * k, f * k, g * k, i * k }
end

local function polygon(points)
	--: is(points, List(Number))
	--: returns(shapes.Shape)
	local contour = {}
	--: is(contour, harfbuzz.GlyphContour)
	for i = 1, #points, 2 do
		local point = { points[i] or 0, points[i + 1] or 0, 1 }
		--: is(point, harfbuzz.OutlinePoint)
		contour[#contour + 1] = point
	end
	return { path = { contour } }
end

-- What is left of a box without its edges: top, right, bottom, left.
local function inset(x, y, w, h, corners, edges)
	--: is(x, Number); is(y, Number); is(w, Number); is(h, Number); is(corners, Optional(List(Number))); is(edges, List(Number))
	--: returns(shapes.Shape)
	local top, right, bottom, left = edges[1] or 0, edges[2] or 0, edges[3] or 0, edges[4] or 0
	local own = nil
	--: is(own, Optional(List(Number)))
	if corners then
		own = {}
		local less = { left, top, right, top, right, bottom, left, bottom }
		for i, value in ipairs(corners) do own[i] = max(0, value - (less[i] or 0)) end
	end
	return { x = x + left, y = y + top, width = max(0, w - left - right), height = max(0, h - top - bottom), corners = own }
end

-- One line of a border or under text, along x or y: how it's drawn if it's not in one piece. at: across it.
local function pattern(list, how, x0, x1, at, thick, color, is_across)
	--: is(list, List_); is(how, String); is(x0, Number); is(x1, Number); is(at, Number); is(thick, Number); is(color, Number); is(is_across, Boolean)
	--: returns()
	local long = x1 - x0
	local function put(from, size)
		--: is(from, Number); is(size, Number)
		--: returns()
		if is_across then list:fill(from, at, size, thick, color) else list:fill(at, from, thick, size, color) end
	end
	if long <= 0 or thick <= 0 then return end
	-- How many there are, so that the gaps come closest to what they should be, and it ends with one (Chromium's StyledStrokeData).
	local function fitting(all, size, gap)
		--: is(all, Number); is(size, Number); is(gap, Number)
		--: returns(Number, Number)
		local few = max(1, floor((all + gap) / (size + gap)))
		local wide, narrow = few > 1 and (all - few * size) / (few - 1) or math.huge, (all - (few + 1) * size) / few
		if narrow <= 0 or abs(wide - gap) < abs(narrow - gap) then return few, wide end
		return few + 1, narrow
	end
	if how == "dotted" and thick > 2 then
		-- Round ones, the first and last at the ends.
		if long <= thick then
			list:shape({ x = is_across and x0 or at, y = is_across and at or x0, width = thick, height = thick, corner_radius = thick / 2 }, color)
			return
		end
		local count, step = fitting(long - thick, 0, 2 * thick)
		for i = 0, count - 1 do
			local from = x0 + i * step
			list:shape({ x = is_across and from or at, y = is_across and at or from, width = thick, height = thick, corner_radius = thick / 2 }, color)
		end
		return
	end
	local dash = how == "dotted" and thick or thick <= 2 and 3 * thick or 2 * thick
	local gap = how == "dotted" and thick or thick <= 2 and 2 * thick or thick
	if long <= 2 * dash then return put(x0, long) end
	local count, own = fitting(long, dash, gap)
	if count == 1 then return put(x0, long) end
	for i = 0, count - 1 do put(x0 + i * (dash + own), dash) end
end

local function edge_color(edge, style)
	--: is(edge, Edge); is(style, Style)
	--: returns(Number)
	return edge.color or style.color
end

-- Which: 1 top, 2 right, 3 bottom, 4 left.
local function side_colors(how, color, which)
	--: is(how, String); is(color, Number); is(which, Number)
	--: returns(Number, Number)
	local is_lit = which == 2 or which == 3
	if how == "inset" or how == "groove" then return shaded(color, not is_lit), shaded(color, is_lit) end
	return shaded(color, is_lit), shaded(color, not is_lit)
end

local function border(list, style, x, y, w, h, corners, has_left, has_right, has_top, has_bottom)
	--: is(list, List_); is(style, Style); is(x, Number); is(y, Number); is(w, Number); is(h, Number); is(corners, Optional(List(Number))); is(has_left, Boolean); is(has_right, Boolean); is(has_top, Boolean); is(has_bottom, Boolean)
	--: returns()
	local sides = { style.border_top, style.border_right, style.border_bottom, style.border_left }
	local there = { has_top, has_right, has_bottom, has_left }
	local widths, first, is_same = {}, nil, true
	--: is(widths, List(Number)); is(first, Optional(Edge))
	for i, side in ipairs(sides) do
		widths[i] = there[i] and placed.get_used_border_width(side) or 0
		if (widths[i] or 0) > 0 then
			if first and (edge_color(first, style) ~= edge_color(side, style) or side.style ~= first.style) then is_same = false end
			first = first or side
		end
	end
	if not first then return end
	local color = edge_color(first, style)
	if is_same and first.style == "solid" then
		if alpha(color) > 0 then list:shape({ x = x, y = y, width = w, height = h, corners = corners, border = widths }, color) end
		return
	end
	local top, right, bottom, left = widths[1] or 0, widths[2] or 0, widths[3] or 0, widths[4] or 0
	if not corners and max(top, right, bottom, left) < 1.5 then
		-- So thin that the corners can't be seen: whole pixels.
		local function line(i, own, x0, y0, wide, high)
			--: is(i, Number); is(own, Edge); is(x0, Number); is(y0, Number); is(wide, Number); is(high, Number)
			--: returns()
			local tint, how = edge_color(own, style), own.style
			if alpha(tint) == 0 or wide <= 0 or high <= 0 then return end
			if how == "dashed" or how == "dotted" then
				if i % 2 == 1 then pattern(list, how, x0, x0 + wide, y0, high, tint, true) else pattern(list, how, y0, y0 + high, x0, wide, tint, false) end
				return
			end
			if how == "groove" or how == "ridge" or how == "inset" or how == "outset" then tint = side_colors(how == "groove" and "ridge" or how == "ridge" and "groove" or how, tint, i) end
			list:fill(x0, y0, wide, high, tint)
		end
		line(4, style.border_left, x, y, left, h)
		line(2, style.border_right, x + w - right, y, right, h)
		line(1, style.border_top, x, y, w, top)
		line(3, style.border_bottom, x, y + h - bottom, w, bottom)
		return
	end
	-- What belongs to each side: up to where the corners are cut.
	local areas = {
		polygon({ x, y, x + w, y, x + w - right, y + top, x + left, y + top }), polygon({ x + w, y, x + w, y + h, x + w - right, y + h - bottom, x + w - right, y + top }),
		polygon({ x, y + h, x + left, y + h - bottom, x + w - right, y + h - bottom, x + w, y + h }), polygon({ x, y, x + left, y + top, x + left, y + h - bottom, x, y + h }),
	}
	for i, side in ipairs(sides) do
		local wide, own = widths[i] or 0, edge_color(side, style)
		local area = areas[i]
		if wide > 0 and alpha(own) > 0 and area then
			local how, part = side.style, lists.new()
			local function ring(from, to, tint)
				--: is(from, Number); is(to, Number); is(tint, Number)
				--: returns()
				-- Between two parts of its width, from outside.
				local outer = inset(x, y, w, h, corners, { top * from, right * from, bottom * from, left * from })
				part:shape({ x = outer.x, y = outer.y, width = outer.width, height = outer.height, corners = outer.corners, border = { top * (to - from), right * (to - from), bottom * (to - from), left * (to - from) } }, tint)
			end
			if how == "double" and wide >= 3 then
				ring(0, 1 / 3, own)
				ring(2 / 3, 1, own)
			elseif how == "groove" or how == "ridge" then
				local out, inner = side_colors(how, own, i)
				ring(0, 0.5, out)
				ring(0.5, 1, inner)
			elseif how == "inset" or how == "outset" then
				local tint = side_colors(how, own, i)
				ring(0, 1, tint)
			elseif how == "dashed" or how == "dotted" then
				if i % 2 == 1 then pattern(part, how, x, x + w, i == 1 and y or y + h - bottom, wide, own, true) else pattern(part, how, y, y + h, i == 4 and x or x + w - right, wide, own, false) end
			else ring(0, 1, own) end
			list:group(part, { clip_shape = (how == "dashed" or how == "dotted") and { x = x, y = y, width = w, height = h, corners = corners } or area })
		end
	end
end

-- Background, border and shadows of a box, or of a part of one.
local function decoration(list, style, x, y, w, h, has_left, has_right, has_top, has_bottom, is_bare)
	--: is(list, List_); is(style, Style); is(x, Number); is(y, Number); is(w, Number); is(h, Number); is(has_left, Boolean); is(has_right, Boolean); is(has_top, Boolean); is(has_bottom, Boolean); is(is_bare, Boolean)
	--: returns()
	local corners = radii(style, w, h, has_left, has_right, has_top, has_bottom)
	for i = #style.box_shadows, 1, -1 do
		local one = style.box_shadows[i]
		if one and not one.is_inset then
			local tint = one.color or style.color
			if alpha(tint) > 0 then
				local s = one.spread
				local own = corners
				if corners and s ~= 0 then
					own = {}
					for k, value in ipairs(corners) do own[k] = value > 0 and max(0, value + s) or 0 end
				end
				if w + 2 * s > 0 and h + 2 * s > 0 then
					list:shape({ x = x + one.x - s, y = y + one.y - s, width = w + 2 * s, height = h + 2 * s, corners = own, blur = one.blur > 0 and one.blur or nil, hole = { x = x, y = y, width = w, height = h, corners = corners } }, tint)
				end
			end
		end
	end
	if not is_bare and alpha(style.background_color) > 0 then
		if corners then list:shape({ x = x, y = y, width = w, height = h, corners = corners }, style.background_color) else list:fill(x, y, w, h, style.background_color) end
	end
	for i = #style.box_shadows, 1, -1 do
		local one = style.box_shadows[i]
		if one and one.is_inset and alpha(one.color or style.color) > 0 then
			-- Everything around the padding box is what throws it.
			local edges = { has_top and placed.get_used_border_width(style.border_top) or 0, has_right and placed.get_used_border_width(style.border_right) or 0, has_bottom and placed.get_used_border_width(style.border_bottom) or 0, has_left and placed.get_used_border_width(style.border_left) or 0 }
			local inner = inset(x, y, w, h, corners, edges)
			local light = inset(inner.x or 0, inner.y or 0, inner.width or 0, inner.height or 0, inner.corners, { one.spread, one.spread, one.spread, one.spread })
			local own = lists.new()
			own:shape({ x = inner.x, y = inner.y, width = inner.width, height = inner.height, corners = inner.corners,
				hole = { x = (light.x or 0) + one.x, y = (light.y or 0) + one.y, width = light.width, height = light.height, corners = light.corners, blur = one.blur > 0 and one.blur or nil } }, one.color or style.color)
			list:group(own, { clip_shape = inner })
		end
	end
	border(list, style, x, y, w, h, corners, has_left, has_right, has_top, has_bottom)
end

-- Text ------------------------------------------------------------------------------------------------------------------------

--: Stretch = { Number, Number }

-- Where letters go through a line below them: from, to, from, to, sorted.
local function crossings(bit, top, bottom)
	--: is(bit, inline.TextBit); is(top, Number); is(bottom, Number)
	--: returns(List(Stretch))
	local out, run = {}, bit.drawn.glyph_runs[1]
	--: is(out, List(Stretch))
	if not run then return out end
	local scale, x = bit.size / run.face.units_per_em, bit.x
	for _, glyph in ipairs(run.glyphs) do
		local box = layouts.get_glyph_ink_box(run.face, glyph.glyph_id)
		if box.y0 * scale < -top and box.y1 * scale > -bottom then
			for _, contour in ipairs(run.face.harfbuzz_font:get_outline(glyph.glyph_id) or {}) do
				local x0, x1, before = math.huge, -math.huge, contour[#contour]
				for _, point in ipairs(contour) do
					if before then
						local ax, ay, bx, by = before[1] * scale, -before[2] * scale, point[1] * scale, -point[2] * scale
						if ay > by then ax, ay, bx, by = bx, by, ax, ay end
						if by >= top and ay <= bottom then
							local from, to = by > ay and max(0, (top - ay) / (by - ay)) or 0, by > ay and min(1, (bottom - ay) / (by - ay)) or 1
							local one, other = ax + (bx - ax) * from, ax + (bx - ax) * to
							x0, x1 = min(x0, one, other), max(x1, one, other)
						end
					end
					before = point
				end
				if x0 < x1 then out[#out + 1] = { x + x0, x + x1 } end
			end
		end
		x = x + glyph.advance
	end
	table.sort(out, function(a, b)
		--: is(a, Stretch); is(b, Stretch)
		return a[1] < b[1]
	end)
	return out
end

local function text_line(list, bit, one, x, y)
	--: is(list, List_); is(bit, inline.TextBit); is(one, properties.TextDecoration); is(x, Number); is(y, Number)
	--: returns()
	local thick = max(1, one.thickness or one.font_size / 10)
	local metrics = bit.font.metrics(one.font_size)
	local at = 0
	if one.line == "underline" then at = one.offset and one.offset or max(1, math.ceil(thick / 2))
	elseif one.line == "overline" then at = -metrics.ascent - (one.offset or 0) - (one.style == "double" and thick * 2 or 0)
	else at = -metrics.ascent / 3 - thick / 2 end
	-- Whole pixels, but never none.
	thick = max(1, floor(thick))
	local pieces = {}
	--: is(pieces, List(Stretch))
	local from = bit.x
	if one.line == "underline" then
		for _, cut in ipairs(crossings(bit, at, at + thick)) do
			local wide = min(thick, 13)
			if cut[1] - wide > from then pieces[#pieces + 1] = { from, cut[1] - wide } end
			from = max(from, cut[2] + wide)
		end
	end
	if bit.x + bit.w > from then pieces[#pieces + 1] = { from, bit.x + bit.w } end
	for _, piece in ipairs(pieces) do
		local x0, x1, top = x + piece[1], x + piece[2], y + bit.y + at
		if one.style == "double" then
			list:fill(x0, top, x1 - x0, thick, one.color)
			list:fill(x0, top + thick * 2, x1 - x0, thick, one.color)
		elseif one.style == "dotted" or one.style == "dashed" then pattern(list, one.style, x0, x1, top, thick, one.color, true)
		else list:fill(x0, top, x1 - x0, thick, one.color) end
	end
end

-- Which of its code points have other colors, as draw.display_list's text_line takes them.
local function colored(bit, tints)
	--: is(bit, inline.TextBit); is(tints, List(Tint))
	--: returns(List(layouts.ColoredRange))
	local para, out = bit.para, {} --: is(out, List(layouts.ColoredRange))
	local from, to = 1, #tints + 1
	while from < to do
		local middle = floor((from + to) / 2)
		local one = tints[middle]
		if one and one.to <= bit.from then from = middle + 1 else to = middle end
	end
	local k = bit.first
	for i = from, #tints do
		local one = tints[i]
		if not one or one.from >= bit.to then break end
		while k <= bit.last and para.start + (para.offs[k] or 0) < one.from do k = k + 1 end
		local first = k
		while k <= bit.last and para.start + (para.offs[k] or 0) < one.to do k = k + 1 end
		if k > first then out[#out + 1] = { first_code_point_offset = first - bit.first, last_code_point_offset = k - 1 - bit.first, color = one.color } end
	end
	return out
end

local function letters(list, bit, x, y, color, over, colors, halo)
	--: is(list, List_); is(bit, inline.TextBit); is(x, Number); is(y, Number); is(color, Number); is(over, Optional(lists.TextColorOverride))
	--: is(colors, Optional(List(layouts.ColoredRange))); is(halo, Optional(lists.Halo))
	--: returns()
	local sized = { size = bit.size }
	--: is(sized, lists.WithFontSize)
	if bit.font.is_slanted then
		local own = lists.new()
		own:text_line(sized, bit.drawn, 0, 0, color, nil)
		if bit.font.is_thickened then own:text_line(sized, bit.drawn, bit.size / 24, 0, color, nil) end
		list:group(own, { transform = { a = 1, b = 0, c = -0.25, d = 1, e = x, f = y } })
		return
	end
	list:text_line(sized, bit.drawn, x, y, color, over, colors, halo)
	if bit.font.is_thickened then list:text_line(sized, bit.drawn, x + bit.size / 24, y, color, over, colors) end
end

local draw

local function text(list, content, x, y, options)
	--: is(list, List_); is(content, placed.LinesIn); is(x, Number); is(y, Number); is(options, Options)
	--: returns()
	local laid = content.laid
	for _, line in ipairs(laid.lines) do
		for _, box in ipairs(line.boxes) do
			if box.style.is_visible then decoration(list, box.style, x + box.x, y + box.y, box.w, box.h, box.has_left, box.has_right, true, true, false) end
		end
	end
	local ranges = content.number > 0 and options.look(content.number) or {}
	local overs = {}
	--: is(overs, List({ rects = List(inline.Rect), ink = Number }))
	for _, range in ipairs(ranges) do
		local rects = inline.get_range_rectangles(laid, range.from, range.to)
		for _, rect in ipairs(rects) do list:fill(x + rect.x, y + rect.y, rect.w, rect.h, range.color) end
		if range.ink then overs[#overs + 1] = { rects = rects, ink = range.ink } end
	end
	local tints = options.colors and content.number > 0 and options.colors(content.number) or nil
	for _, line in ipairs(laid.lines) do
		for _, bit in ipairs(line.texts) do
			local style = bit.style
			if style.is_visible then
				for i = #style.text_shadows, 1, -1 do
					local one = style.text_shadows[i]
					if one then letters(list, bit, x + bit.x + one.x, y + bit.y + one.y, one.color or style.color, nil) end
				end
				for _, one in ipairs(style.text_decorations) do if one.line ~= "line-through" then text_line(list, bit, one, x, y) end end
				local over = nil
				--: is(over, Optional(lists.TextColorOverride))
				for _, own in ipairs(overs) do
					local rects = {}
					--: is(rects, List(lists.LogicalRect))
					for _, rect in ipairs(own.rects) do
						if rect.y < bit.y + bit.size and rect.y + rect.h > bit.y - bit.size and rect.x < bit.x + bit.w and rect.x + rect.w > bit.x then rects[#rects + 1] = { x = rect.x - bit.x, y = rect.y - bit.y, width = rect.w, height = rect.h } end
					end
					if #rects > 0 then over = { color = own.ink, recolored_rects = rects } end
				end
				letters(list, bit, x + bit.x, y + bit.y, style.color, over, tints and colored(bit, tints) or nil, options.halo)
				for _, one in ipairs(style.text_decorations) do if one.line == "line-through" then text_line(list, bit, one, x, y) end end
			end
		end
		for _, bit in ipairs(line.atoms) do
			local one = content.atoms[bit]
			if one then draw(list, one, x + bit.x, y + bit.y, options) end
		end
	end
end

local function symbol(list, name, style, x, y, options)
	--: is(list, List_); is(name, String); is(style, Style); is(x, Number); is(y, Number); is(options, Options); is(options.look, Function({ Number }, { List(Range) }))
	--: returns()
	local size = properties.get_used_font_size(style)
	-- Chromium's.
	local ascent = floor(size * 0.93 + 0.5)
	local two = floor(ascent * 2 / 3)
	local wide = floor((two + 1) / 2)
	if name == "open" or name == "closed" then
		local s = size * 0.66
		local top = y - s * 0.95
		if name == "open" then list:shape(polygon({ x, top + s * 0.2, x + s, top + s * 0.2, x + s / 2, top + s * 0.9 }), style.color)
		elseif style.is_rtl then list:shape(polygon({ x + s * 0.8, top, x + s * 0.8, top + s, x + s * 0.1, top + s / 2 }), style.color)
		else list:shape(polygon({ x + s * 0.2, top, x + s * 0.9, top + s / 2, x + s * 0.2, top + s }), style.color) end
		return
	end
	local left, top = x + 1, y - ascent + floor(3 * (ascent - two) / 2)
	if name == "square" then list:fill(left, top, wide, wide, style.color)
	else list:shape({ x = left, y = top, width = wide, height = wide, corner_radius = wide / 2, border = name == "circle" and 1 or nil }, style.color) end
end

local function check(list, element, x, y, w, h)
	--: is(list, List_); is(element, Element); is(x, Number); is(y, Number); is(w, Number); is(h, Number)
	--: returns()
	local is_on, is_round = element.attributes.checked ~= nil, (element.attributes.type or ""):lower() == "radio"
	local round = is_round and w / 2 or 2
	if is_on and not is_round then
		list:shape({ x = x, y = y, width = w, height = h, corner_radius = round }, 0xFF0075FF)
		list:stroke({ x + w * 0.22, y + h * 0.52, x + w * 0.42, y + h * 0.72, x + w * 0.78, y + h * 0.3 }, w / 7, 0xFFFFFFFF)
		return
	end
	list:shape({ x = x, y = y, width = w, height = h, corner_radius = round }, 0xFFFFFFFF)
	list:shape({ x = x, y = y, width = w, height = h, corner_radius = round, border = 1 }, is_on and 0xFF0075FF or 0xFF767676)
	if is_on then list:shape({ x = x + w * 0.25, y = y + h * 0.25, width = w / 2, height = h / 2, corner_radius = w / 4 }, 0xFF0075FF) end
end

local function rules(list, own, x, y)
	--: is(list, List_); is(own, placed.Rules); is(x, Number); is(y, Number)
	--: returns()
	for _, line in ipairs(own.lines) do
		local how, left, top = line.edge.style, x + line.x, y + line.y
		local thick = line.is_across and line.h or line.w
		local function part(from, to, color)
			--: is(from, Number); is(to, Number); is(color, Number)
			--: returns()
			if line.is_across then list:fill(left, top + thick * from, line.w, thick * (to - from), color) else list:fill(left + thick * from, top, thick * (to - from), line.h, color) end
		end
		if how == "double" and thick >= 3 then
			part(0, 1 / 3, line.color)
			part(2 / 3, 1, line.color)
		elseif how == "dashed" or how == "dotted" then
			if line.is_across then pattern(list, how, left, left + line.w, top, thick, line.color, true) else pattern(list, how, top, top + line.h, left, thick, line.color, false) end
		elseif how == "groove" or how == "outset" or how == "ridge" or how == "inset" then
			local a, b = side_colors((how == "groove" or how == "outset") and "groove" or "ridge", line.color, 1)
			part(0, 0.5, a)
			part(0.5, 1, b)
		else part(0, 1, line.color) end
	end
end

local function inside(list, one, x, y, options)
	--: is(list, List_); is(one, Placed); is(x, Number); is(y, Number); is(options, Options)
	--: returns()
	local content, style = one.content, one.style
	if not content then return end
	local cx, cy = x + one.content_x, y + one.content_y
	if content.discriminator == "lines" then text(list, content, cx, cy, options)
	elseif not one.is_visible then return
	elseif content.discriminator == "symbol" then if style then symbol(list, content.name, style, cx, cy, options) end
	elseif content.discriminator == "rules" then rules(list, content, cx, cy)
	else
		if content.kind == "check" then check(list, content.element, cx, cy, one.content_w, one.content_h)
		elseif content.kind == "picture" then
			local image = options.picture(content.element)
			if image and one.content_w > 0 and one.content_h > 0 then
				local paint = { discriminator = "image", image = image, x = cx, y = cy, width = one.content_w, height = one.content_h }
				--: is(paint, paints.ImagePaint)
				local edges = style and radii(style, one.w, one.h, true, true, true, true)
				local shape = { x = cx, y = cy, width = one.content_w, height = one.content_h }
				--: is(shape, shapes.Shape)
				if edges then shape = inset(x, y, one.w, one.h, edges, { one.content_y, one.w - one.content_x - one.content_w, one.h - one.content_y - one.content_h, one.content_x }) end
				list:shape(shape, paint)
			end
		elseif content.kind == "formula" and style then
			local laid = options.formula(content.element, style)
			laid.draw(list, cx, cy + laid.ascent, style.color)
		end
	end
end

local GRAY = 0xFF808080
local lines_made = weak_map()
--: is(lines_made, Map(Style, Style))
-- The line that <hr> is, unless somebody has said a color for it, has colors that its gray doesn't lead to.
local function lit(style)
	--: is(style, Style)
	--: returns(Style)
	local known = lines_made[style]
	if known then return known end
	local own = properties.create_inherited_style(style)
	for _, name in ipairs(properties.list_property_names()) do properties.copy_value(name, own, style) end
	local function edge(side)
		--: is(side, Edge)
		--: returns(Edge)
		return { width = side.width, style = side.style, color = (side.color or style.color) == GRAY and 0xFFEEEEEE or side.color }
	end
	own.border_top, own.border_right, own.border_bottom, own.border_left = edge(style.border_top), edge(style.border_right), edge(style.border_bottom), edge(style.border_left)
	lines_made[style] = own
	return own
end

function draw(list, one, x, y, options)
	--: is(list, List_); is(one, Placed); is(x, Number); is(y, Number); is(options, Options)
	--: returns()
	x, y = x + one.x, y + one.y
	local into = one.opacity < 1 and lists.new() or list
	local style = one.style
	for _, color in ipairs(one.fills) do if alpha(color) > 0 then into:fill(x, y, one.w, one.h, color) end end
	local content = one.content
	local is_symbol = content ~= nil and content.discriminator == "symbol"
	local element = one.element
	if style and element and element.name == "hr" and style.border_top.style == "inset" and (style.border_top.color or style.color) == GRAY then style = lit(style) end
	if style and one.is_visible and not is_symbol then decoration(into, style, x, y, one.w, one.h, true, true, one.has_top, one.has_bottom, one.element ~= nil and one.element == options.bare) end
	inside(into, one, x, y, options)
	if #one.children > 0 then
		local children = one.is_cut and lists.new() or into
		for _, child in ipairs(one.children) do draw(children, child, x, y, options) end
		if one.is_cut and style then
			local edges = { placed.get_used_border_width(style.border_top), placed.get_used_border_width(style.border_right), placed.get_used_border_width(style.border_bottom), placed.get_used_border_width(style.border_left) }
			local corners = radii(style, one.w, one.h, true, true, true, true)
			into:group(children, { clip_shape = inset(x, y, one.w, one.h, corners, edges) })
		end
	end
	if into ~= list then list:group(into, { opacity = one.opacity }) end
end
M.draw = draw

function M.canvas(page, styling)
	--: is(page, tree.Page); is(styling, styles.Styling)
	--: returns(Number, Optional(Element))
	local root = page.root
	local own = styling.get_computed_style(root).style
	if alpha(own.background_color) > 0 then return own.background_color, root end
	for _, node in ipairs(root.child_nodes) do
		if node.discriminator == "element" and node.name == "body" then
			local color = styling.get_computed_style(node).style.background_color
			if alpha(color) > 0 then return color, node end
			return 0, nil
		else end
	end
	return 0, nil
end

return M
