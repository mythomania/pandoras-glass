-- Display lists: drawing recorded in logical coordinates and replayed onto
-- a surface (draw.raster) at an origin and scale, clipped. A list knows the
-- bounds of everything it draws, so damage can be computed without
-- replaying it, and replaying skips what lies outside the clip.
--
-- Rectangles are x, y, w, h; colors 0xAARRGGBB.
--
-- All that a look can say (docs/screens.md, "What the window draws today") comes from
-- two of its operations: a shape filled with a paint, and a group, another list that
-- is turned, cut, let through or blended as a whole.
local blends = require("draw.blend")
local fonts = require("text.fonts")
local outlines = require("text.outline")
local images = require("text.glyphs")
local layouts = require("text.layout")
local raster = require("draw.raster")
local harfbuzz = require("text.harfbuzz")
local paints = require("draw.paint")
local shapes = require("draw.shape")

local floor, ceil, min, max, huge = math.floor, math.ceil, math.min, math.max, math.huge
local sin, cos, abs, sqrt = math.sin, math.cos, math.abs, math.sqrt

--: Layout = { size = Number, lines = List(layouts.Line), ink = Method({}, { fonts.Box }) }
--: Sized = { size = Number }
--: extends(layouts.Layout, Sized)
--: Rect = { x = Number, y = Number, w = Number, h = Number }
--: Over = { color = Number, rects = List(Rect) }
--: local Glyphs = images.M
-- What is drawn, each within x0, y0, x1, y1.
--: Fill = { kind = "fill", x0 = Number, y0 = Number, x1 = Number, y1 = Number, x = Number, y = Number, w = Number, h = Number, color = Number }
--: RoundRect = { kind = "round_rect", x0 = Number, y0 = Number, x1 = Number, y1 = Number, x = Number, y = Number, w = Number, h = Number, r = Number, fill = Optional(Number), bw = Number, border = Optional(Number) }
--: Stroke = { kind = "stroke", x0 = Number, y0 = Number, x1 = Number, y1 = Number, points = List(Number), t = Number, color = Number }
--: Text = { kind = "text", x0 = Number, y0 = Number, x1 = Number, y1 = Number, layout = Layout, x = Number, y = Number, color = Number, over = Optional(Over), halo = Optional(Halo) }
-- What is around letters, so that they can be read over anything: wide: how far it goes, in parts of their size.
--: Halo = { color = Number, wide = Number }
-- size: its layout's.
--: TextLine = { kind = "line", x0 = Number, y0 = Number, x1 = Number, y1 = Number, size = Number, line = layouts.Drawn, x = Number, y = Number, color = Number, over = Optional(Over), halo = Optional(Halo) }
--: Picture = { kind = "image", x0 = Number, y0 = Number, x1 = Number, y1 = Number, image = raster.Image, x = Number, y = Number }
--: local Affine = harfbuzz.Affine
--: Paint = OneOf(Number, paints.Paint)
--: Shape = { kind = "shape", x0 = Number, y0 = Number, x1 = Number, y1 = Number, shape = shapes.Shape, paint = Paint }
-- map: nil: as it is.
--: Group = { kind = "group", x0 = Number, y0 = Number, x1 = Number, y1 = Number, list = List(Op), alone = Boolean, map = Optional(Affine), solid = Number, blend = String, cut = Optional(shapes.Shape) }
--: Op = OneOf(Fill, RoundRect, Stroke, Text, TextLine, Picture, Shape, Group)
-- What of a group is other than its list: map: { a, b, c, d, e, f }, as CSS's matrix() has it.
--: As = { map = Optional(List(Number)), solid = Optional(Number), blend = Optional(String), cut = Optional(shapes.Shape) }

local M = {}

-- The images of glyphs as pictures.
--: extends(raster.Image, paints.Image)
local pictures = weak_map()
--: is(pictures, Map(outlines.Image, paints.Image))

local DisplayList = {}
DisplayList.__index = DisplayList

function M.new()
	local ops = {}
	--: is(ops, List(Op))
	return setmetatable({ ops = ops, x0 = huge, y0 = huge, x1 = -huge, y1 = -huge, blends = false }, DisplayList)
end

-- The two ends of a gradient at an angle (clockwise, 0 upward) through a box, as CSS
-- has them for linear-gradient: x0, y0, x1, y1.
function M.line(x, y, w, h, angle)
	local s, c = sin(angle), cos(angle)
	local half = (abs(w * s) + abs(h * c)) / 2
	return x + w / 2 - s * half, y + h / 2 + c * half, x + w / 2 + s * half, y + h / 2 - c * half
end

M.inset = shapes.inset

-- A group's map that turns by angle (clockwise) and scales around the point x, y.
function M.turned(x, y, angle, across, down)
	local s, c = sin(angle), cos(angle)
	local a, b, e, d = c * across, s * across, -s * down, c * down
	return { a, b, e, d, x - a * x - e * y, y - b * x - d * y }
end

function DisplayList:clear()
	self.ops, self.x0, self.y0, self.x1, self.y1, self.blends = {}, huge, huge, -huge, -huge, false
end

local function add(self, op)
	--: is(self, DisplayList)
	--: is(op, Op)
	self.ops[#self.ops + 1] = op
	self.x0, self.y0 = min(self.x0, op.x0), min(self.y0, op.y0)
	self.x1, self.y1 = max(self.x1, op.x1), max(self.y1, op.y1)
end

-- Records ---------------------------------------------------------------

function DisplayList:fill(x, y, w, h, color)
	if w <= 0 or h <= 0 then return end
	add(self, { kind = "fill", x0 = x, y0 = y, x1 = x + w, y1 = y + h, x = x, y = y, w = w, h = h, color = color })
end

-- Corner radius r; fill or border may be nil; border width bw.
function DisplayList:round_rect(x, y, w, h, r, fill, bw, border)
	--: is(fill, Optional(Number))
	--: is(bw, Optional(Number))
	--: is(border, Optional(Number))
	if w <= 0 or h <= 0 then return end
	add(self, { kind = "round_rect", x0 = x, y0 = y, x1 = x + w, y1 = y + h, x = x, y = y, w = w, h = h,
		r = r, fill = fill, bw = bw or 0, border = border })
end

-- A polyline of width t through { x1, y1, x2, y2, ... }.
function DisplayList:stroke(points, t, color)
	--: is(points, List(Number))
	local x0, y0, x1, y1 = huge, huge, -huge, -huge
	for i, v in ipairs(points) do
		if i % 2 == 1 then
			x0, x1 = min(x0, v), max(x1, v)
		else
			y0, y1 = min(y0, v), max(y1, v)
		end
	end
	if x0 > x1 then return end
	add(self, { kind = "stroke", x0 = x0 - t / 2, y0 = y0 - t / 2, x1 = x1 + t / 2, y1 = y1 + t / 2,
		points = points, t = t, color = color })
end

-- How far a halo goes at most, in logical pixels; at a small scale one is wider than it says.
local function beyond(halo, size)
	--: is(halo, Optional(Halo)); is(size, Number)
	return halo and halo.wide * size * 1.5 + 2 or 0
end
--: is_function(beyond, { Optional(Halo), Number }, { Number })

-- A text layout (text.layout) with its top-left at (x, y). over (or nil):
-- { color, rects = { { x, y, w, h }, ... } in the layout's coordinates, as
-- its selection_rects gives them }: where the text is drawn in that color
-- instead, as selected text is. halo (or nil): what is around the letters; not while they are turned or skewed.
function DisplayList:text(layout, x, y, color, over, halo)
	--: is(layout, Layout)
	--: is(over, Optional(Over))
	--: is(halo, Optional(Halo))
	local ink, more = layout:ink(), beyond(halo, layout.size)
	if ink.x0 > ink.x1 then return end
	add(self, { kind = "text", x0 = x + ink.x0 - more, y0 = y + ink.y0 - more, x1 = x + ink.x1 + more, y1 = y + ink.y1 + more,
		layout = layout, x = x, y = y, color = color, over = over, halo = halo })
end

-- One line of a text layout with its origin (line.x, line.top in the
-- layout) at (x, y); over as for text, its rectangles relative to (x, y).
function DisplayList:text_line(layout, line, x, y, color, over, halo)
	--: is(layout, Sized)
	--: is(line, layouts.Drawn)
	--: is(over, Optional(Over))
	--: is(halo, Optional(Halo))
	local ink, more = layouts.line_ink(line, layout.size), beyond(halo, layout.size)
	if ink.x0 > ink.x1 then return end
	add(self, { kind = "line", x0 = x + ink.x0 - more, y0 = y + ink.y0 - more, x1 = x + ink.x1 + more, y1 = y + ink.y1 + more,
		size = layout.size, line = line, x = x, y = y, color = color, over = over, halo = halo })
end

-- An image { px, w, h } of premultiplied pixels drawn one image pixel per
-- device pixel, top-left at (x, y); w and h are its logical size at scale.
function DisplayList:image(img, x, y, w, h)
	--: is(img, raster.Image)
	add(self, { kind = "image", x0 = x, y0 = y, x1 = x + w, y1 = y + h, image = img, x = x, y = y })
end

-- A shape (draw.shape) filled with a color or a paint (draw.paint).
function DisplayList:shape(shape, paint)
	--: is(shape, shapes.Shape)
	--: is(paint, Paint)
	local x0, y0, x1, y1 = shapes.bounds(shape)
	if x0 >= x1 or y0 >= y1 then return end
	add(self, { kind = "shape", x0 = x0, y0 = y0, x1 = x1, y1 = y1, shape = shape, paint = paint })
end

-- What list has so far, as a whole:
--   map    moved, turned, scaled or skewed: { a, b, c, d, e, f }, x to
--          a x + c y + e and y to b x + d y + f
--   cut    only what a shape covers, before map
--   solid  let through: from 0, not to be seen, to 1
--   blend  mixed with what is behind it as CSS's mix-blend-mode does: "multiply",
--          "screen", "overlay", "darken", "lighten", "color_dodge",
--          "color_burn", "hard_light", "soft_light", "difference",
--          "exclusion", "hue", "saturation", "color" or "luminosity"
-- What is blended within a group is so with what is behind it in that group only. list may be
-- replayed by itself and be in several groups.
function DisplayList:group(list, as)
	--: is(list, DisplayList)
	--: is(as, As)
	local solid, blend, cut, m = min(1, as.solid or 1), as.blend or "normal", as.cut, as.map
	if blend ~= "normal" and not blends.separable[blend] and not blends.whole[blend] then
		error(("there is no blending %q"):format(blend), 0)
	end
	local x0, y0, x1, y1 = list.x0, list.y0, list.x1, list.y1
	if cut then
		local a, b, c, d = shapes.bounds(cut)
		x0, y0, x1, y1 = max(x0, a), max(y0, b), min(x1, c), min(y1, d)
	end
	if solid <= 0 or x0 >= x1 or y0 >= y1 then return end
	local map = nil
	if m then
		local a, b, c, d, e, f = m[1], m[2], m[3], m[4], m[5], m[6]
		if not (a and b and c and d and e and f) then error("a map has six numbers", 0) end
		map = { a = a, b = b, c = c, d = d, e = e, f = f }
		--: is(map, Affine)
		x0, y0, x1, y1 = shapes.around(map, x0, y0, x1, y1)
	end
	if blend ~= "normal" then self.blends = true end
	-- A copy: what comes to list later isn't in the bounds.
	local ops = {}
	--: is(ops, List(Op))
	for i, op in ipairs(list.ops) do ops[i] = op end
	add(self, { kind = "group", x0 = x0, y0 = y0, x1 = x1, y1 = y1, list = ops, alone = list.blends, map = map, solid = solid,
		blend = blend, cut = cut })
end

-- Device pixels that what is drawn within a logical box at origin (ox, oy)
-- and scale stays within, a pixel being allowed for antialiasing and
-- rounding.
local function device_box(x0, y0, x1, y1, ox, oy, scale)
	return floor((ox + x0) * scale) - 1, floor((oy + y0) * scale) - 1,
		ceil((ox + x1) * scale) + 1, ceil((oy + y1) * scale) + 1
end

-- Device pixel bounds of everything drawn at logical origin (ox, oy) and
-- scale: x0, y0, x1, y1, or nil when nothing is.
function DisplayList:bounds(ox, oy, scale)
	if #self.ops == 0 then return nil end
	return device_box(self.x0, self.y0, self.x1, self.y1, ox, oy, scale)
end

-- Replay ----------------------------------------------------------------

local function round(v) return floor(v + 0.5) end

-- The device pixels x0, y0, x1, y1 of a logical rectangle.
local function device_rect(x, y, w, h, scale)
	return round(x * scale), round(y * scale), round((x + w) * scale), round((y + h) * scale)
end

-- The glyphs of a layout line at px pixels per em, its origin at logical
-- (x, y). far: nil, or how many device pixels around them are drawn instead of them.
local function draw_line(s, glyphs, line, px, x, y, scale, color, far)
	--: is(s, raster.Surface)
	--: is(glyphs, Glyphs)
	--: is(line, layouts.Drawn)
	--: is(far, Optional(Number))
	local ink, more = layouts.line_ink(line, px / scale), far and far * 1.5 + 2 or 0
	if (y + ink.y0) * scale - 1 - more >= s.y1 or (y + ink.y1) * scale + 1 + more <= s.y0 then return end
	local by = round((y + line.ascent) * scale)
	for _, run in ipairs(line.runs) do
		local pen, unit = run.x, px / run.face.units
		for _, g in ipairs(run.glyphs) do
			local box, shift = layouts.glyph_ink(run.face, g.gid), g.shift
			local at = (x + (shift and pen + shift.x or pen)) * scale
			-- Two pixels more than the outline for the image's own margins.
			if at + box.x0 * unit - 2 - more < s.x1 and at + box.x1 * unit + 2 + more > s.x0 then
				local m, whole = glyphs.get(run.face, g.gid, px, at, color)
				if far then m = glyphs.around(m, far) end
				local left, top = whole + m.left, by + (shift and round(shift.y * scale) or 0) - m.top
				if m.px then
					raster.image(s, m.px, m.w, m.h, left, top)
				elseif m.alpha then
					raster.mask(s, m.alpha, m.w, m.h, left, top, color)
				end
			end
			pen = pen + g.adv
		end
	end
end

-- Draws one line of a layout at (x, y), or all of them.
local function draw_lines(s, glyphs, op, x, y, scale, color, wide)
	--: is(s, raster.Surface)
	--: is(glyphs, Glyphs)
	--: is(op, OneOf(Text, TextLine))
	--: is(wide, Optional(Number))
	if op.kind == "line" then
		draw_line(s, glyphs, op.line, op.size * scale, x, y, scale, color, wide and wide * op.size * scale)
		return
	end
	local layout = op.layout
	for _, line in ipairs(layout.lines) do
		draw_line(s, glyphs, line, layout.size * scale, x + line.x, y + line.top, scale, color, wide and wide * layout.size * scale)
	end
end

-- The same, and then again in over.color clipped to each of over's rectangles, within the clip already set.
local function draw_text(s, glyphs, op, ox, oy, scale)
	--: is(s, raster.Surface)
	--: is(glyphs, Glyphs)
	--: is(op, OneOf(Text, TextLine))
	local over, halo = op.over, op.halo
	-- All of it first, as it would lie over the letters beside it.
	if halo then draw_lines(s, glyphs, op, ox, oy, scale, halo.color, halo.wide) end
	draw_lines(s, glyphs, op, ox, oy, scale, op.color)
	if not over then return end
	local a, b, c, d = s.x0, s.y0, s.x1, s.y1
	for _, r in ipairs(over.rects) do
		local x0, y0, x1, y1 = device_rect(ox + r.x, oy + r.y, r.w, r.h, scale)
		raster.clip(s, max(a, x0), max(b, y0), min(c, x1), min(d, y1))
		if s.x0 < s.x1 and s.y0 < s.y1 then draw_lines(s, glyphs, op, ox, oy, scale, over.color) end
	end
	raster.clip(s, a, b, c, d)
end

-- What is drawn at place, in list coordinates within x0, y0, x1, y1: the box in device pixels.
local function box_at(place, x0, y0, x1, y1)
	--: is(place, shapes.Place)
	local a, b, c, d = shapes.around(place.by, x0, y0, x1, y1)
	return floor(a) - 1, floor(b) - 1, ceil(c) + 1, ceil(d) + 1
end

-- Draws the glyphs of a line whose origin is at (x, y) as they are once turned: outlines anew, and
-- the pictures of colored ones bent.
local function draw_bent_line(s, glyphs, line, size, x, y, place, color)
	--: is(s, raster.Surface)
	--: is(glyphs, Glyphs)
	--: is(line, layouts.Drawn)
	--: is(place, shapes.Place)
	local by = place.by
	local k, base = sqrt(abs(by.a * by.d - by.b * by.c)), y + line.ascent
	if k == 0 then return end
	for _, run in ipairs(line.runs) do
		local face, pen, unit = run.face, x + run.x, size / run.face.units
		for _, g in ipairs(run.glyphs) do
			local box, shift = layouts.glyph_ink(face, g.gid), g.shift
			local at, down = shift and pen + shift.x or pen, shift and base + shift.y or base
			local x0, y0, x1, y1 = box_at(place, at + box.x0 * unit, down - box.y1 * unit, at + box.x1 * unit, down - box.y0 * unit)
			if x0 < s.x1 and x1 > s.x0 and y0 < s.y1 and y1 > s.y0 then
				if face.color and face.font:color_kind(g.gid) then
					local m = glyphs.get(face, g.gid, size * k, 0, color)
					if m.px and m.w > 0 and m.h > 0 then
						local image = pictures[m]
						if not image then
							local new = { px = m.px, w = m.w, h = m.h }
							--: is(new, paints.Image)
							image = new
							pictures[m] = new
						end
						local left, top, w, h = at + m.left / k, down - m.top / k, m.w / k, m.h / k
						shapes.draw(s, { x = left, y = top, w = w, h = h }, { kind = "picture", image = image, x = left, y = top, w = w, h = h }, place)
					end
				else
					local contours = face.font:outline(g.gid)
					if contours and #contours > 0 then
						local source = shapes.outline(s, contours, shapes.times(by, { a = unit, b = 0, c = 0, d = -unit, e = at, f = down }),
							box.x0, box.y0, box.x1, box.y1)
						raster.paint(s, source, s.x0, s.y0, s.x1, s.y1, color, nil)
					end
				end
			end
			pen = pen + g.adv
		end
	end
end

local draw = {}

-- Calls contents with a surface for what is seen only as far as cut covers it, `solid` of it, or blended,
-- within the device box x0, y0, x1, y1. alone: it blends within itself.
local function draw_whole(s, x0, y0, x1, y1, place, cut, solid, blend, alone, depth, contents)
	--: is(s, raster.Surface)
	--: is(place, shapes.Place)
	--: is(cut, Optional(shapes.Shape))
	--: is(alone, Boolean)
	--: is(contents, Function({ raster.Surface }, {}))
	local a, b, c, d = s.x0, s.y0, s.x1, s.y1
	x0, y0, x1, y1 = max(a, x0), max(b, y0), min(c, x1), min(d, y1)
	if x0 >= x1 or y0 >= y1 then return end
	raster.clip(s, x0, y0, x1, y1)
	local source = nil
	if cut then source = shapes.source(s, cut, place) end
	if cut and not source then
		-- Nothing is left of it.
	elseif blend == "normal" and not alone then
		if source or solid < 1 then
			local before = raster.spare(s, depth)
			raster.keep(s, before, source, solid, x0, y0, x1, y1)
			contents(s)
			raster.lessen(s, before, source, solid, x0, y0, x1, y1)
		else
			contents(s)
		end
	else
		local layer = raster.spare(s, depth)
		raster.clip(layer, x0, y0, x1, y1)
		raster.clear(layer, x0, y0, x1, y1)
		contents(layer)
		raster.compose(s, layer, blend, source, solid, x0, y0, x1, y1)
	end
	raster.clip(s, a, b, c, d)
end

local function draw_group(s, op, place, glyphs, depth)
	--: is(s, raster.Surface)
	--: is(op, Group)
	--: is(place, shapes.Place)
	--: is(glyphs, Glyphs)
	local x0, y0, x1, y1 = box_at(place, op.x0, op.y0, op.x1, op.y1)
	local inner, map = place, op.map
	if map then inner = { by = shapes.times(place.by, map), snap = nil } end
	draw_whole(s, x0, y0, x1, y1, inner, op.cut, op.solid, op.blend, op.alone, depth, function(on)
		--: is(on, raster.Surface)
		draw.ops(on, op.list, inner, glyphs, depth + 1)
	end)
end

-- What draw_op does, where it's more than an origin and a scale.
local function draw_bent(s, op, place, glyphs, depth)
	--: is(s, raster.Surface)
	--: is(op, Op)
	--: is(place, shapes.Place)
	--: is(glyphs, Glyphs)
	local by = place.by
	if op.kind == "fill" then
		shapes.draw(s, { x = op.x, y = op.y, w = op.w, h = op.h }, op.color, place)
	elseif op.kind == "round_rect" then
		local r, bw, border, fill = max(0, min(op.r, op.w / 2, op.h / 2)), op.bw, op.border, op.fill
		if not border then bw = 0 end
		if fill then
			shapes.draw(s, { x = op.x + bw, y = op.y + bw, w = op.w - 2 * bw, h = op.h - 2 * bw, round = max(0, r - bw) }, fill, place)
		end
		if border and bw > 0 then shapes.draw(s, { x = op.x, y = op.y, w = op.w, h = op.h, round = r, border = bw }, border, place) end
	elseif op.kind == "stroke" then
		local device, p = {}, op.points
		for i = 1, #p - 1, 2 do
			local x, y = p[i] or 0, p[i + 1] or 0
			device[i], device[i + 1] = by.a * x + by.c * y + by.e, by.b * x + by.d * y + by.f
		end
		-- As wide everywhere, also when it's skewed.
		raster.stroke(s, device, op.t * sqrt(abs(by.a * by.d - by.b * by.c)), op.color)
	elseif op.kind == "text" or op.kind == "line" then
		if by.b == 0 and by.c == 0 and by.a == by.d and by.a > 0 then
			-- Only larger or smaller, which it's drawn anew for as for any other scale.
			draw_text(s, glyphs, op, op.x + by.e / by.a, op.y + by.f / by.a, by.a)
			return
		end
		local function lines(on, color)
			--: is(on, raster.Surface)
			if op.kind == "line" then
				draw_bent_line(on, glyphs, op.line, op.size, op.x, op.y, place, color)
			else
				for _, line in ipairs(op.layout.lines) do
					draw_bent_line(on, glyphs, line, op.layout.size, op.x + line.x, op.y + line.top, place, color)
				end
			end
		end
		lines(s, op.color)
		local other = op.over
		if not other then return end
		for _, r in ipairs(other.rects) do
			local cut = { x = op.x + r.x, y = op.y + r.y, w = r.w, h = r.h }
			--: is(cut, shapes.Shape)
			local x0, y0, x1, y1 = box_at(place, op.x + r.x, op.y + r.y, op.x + r.x + r.w, op.y + r.y + r.h)
			draw_whole(s, x0, y0, x1, y1, place, cut, 1, "normal", false, depth, function(on) lines(on, other.color) end)
		end
	elseif op.kind == "image" then
		local w, h = op.x1 - op.x0, op.y1 - op.y0
		shapes.draw(s, { x = op.x, y = op.y, w = w, h = h }, { kind = "picture", image = op.image, x = op.x, y = op.y, w = w, h = h }, place)
	elseif op.kind == "shape" then
		shapes.draw(s, op.shape, op.paint, place)
	else
		draw_group(s, op, place, glyphs, depth)
	end
end

-- place: the same as the origin and the scale, if it is there already.
local function draw_op(s, op, place, ox, oy, scale, glyphs, depth)
	--: is(s, raster.Surface)
	--: is(op, Op)
	--: is(place, Optional(shapes.Place))
	--: is(glyphs, Glyphs)
	if op.kind == "fill" then
		local x0, y0, x1, y1 = device_rect(ox + op.x, oy + op.y, op.w, op.h, scale)
		raster.fill(s, x0, y0, x1 - x0, y1 - y0, op.color)
	elseif op.kind == "round_rect" then
		local x0, y0, x1, y1 = device_rect(ox + op.x, oy + op.y, op.w, op.h, scale)
		raster.round_rect(s, x0, y0, x1 - x0, y1 - y0, op.r * scale, op.fill, op.bw * scale, op.border)
	elseif op.kind == "stroke" then
		local device = {}
		for i, v in ipairs(op.points) do device[i] = ((i % 2 == 1 and ox or oy) + v) * scale end
		raster.stroke(s, device, op.t * scale, op.color)
	elseif op.kind == "text" or op.kind == "line" then
		draw_text(s, glyphs, op, ox + op.x, oy + op.y, scale)
	elseif op.kind == "image" then
		raster.image(s, op.image.px, op.image.w, op.image.h, round((ox + op.x) * scale), round((oy + op.y) * scale))
	elseif op.kind == "shape" then
		shapes.draw(s, op.shape, op.paint, place or shapes.place(ox, oy, scale))
	else
		draw_group(s, op, place or shapes.place(ox, oy, scale), glyphs, depth)
	end
end

local function draw_ops(s, ops, place, ox, oy, scale, glyphs, depth)
	--: is(s, raster.Surface)
	--: is(ops, List(Op))
	--: is(place, Optional(shapes.Place))
	--: is(glyphs, Glyphs)
	for _, op in ipairs(ops) do
		local x0, y0, x1, y1 = device_box(op.x0, op.y0, op.x1, op.y1, ox, oy, scale)
		if x0 < s.x1 and x1 > s.x0 and y0 < s.y1 and y1 > s.y0 then draw_op(s, op, place, ox, oy, scale, glyphs, depth) end
	end
end

-- Draws ops at place, in depth - 1 groups.
function draw.ops(s, ops, place, glyphs, depth)
	--: is(s, raster.Surface)
	--: is(ops, List(Op))
	--: is(place, shapes.Place)
	--: is(glyphs, Glyphs)
	local snap = place.snap
	if snap then return draw_ops(s, ops, place, snap.ox, snap.oy, snap.scale, glyphs, depth) end
	for _, op in ipairs(ops) do
		local x0, y0, x1, y1 = box_at(place, op.x0, op.y0, op.x1, op.y1)
		if x0 < s.x1 and x1 > s.x0 and y0 < s.y1 and y1 > s.y0 then draw_bent(s, op, place, glyphs, depth) end
	end
end

-- Draws the list onto surface s (clip already set) with its origin at
-- logical (ox, oy), scale device pixels per logical pixel. glyphs: the
-- glyph images (text.glyphs) text is drawn with.
function DisplayList:replay(s, ox, oy, scale, glyphs)
	--: is(s, raster.Surface)
	--: is(glyphs, Glyphs)
	-- Most lists have nothing that needs a place, and in a frame all are replayed.
	draw_ops(s, self.ops, nil, ox, oy, scale, glyphs, 1)
end

return M
