-- Display lists: drawing recorded in logical coordinates and replayed onto
-- a surface (draw.raster) at an origin and scale, clipped. A list knows the
-- bounds of everything it draws, so damage can be computed without
-- replaying it, and replaying skips what lies outside the clip.
--
-- Rectangles are x, y, w, h; colors 0xAARRGGBB.
local layouts = require("text.layout")
local raster = require("draw.raster")

local floor, ceil, min, max, huge = math.floor, math.ceil, math.min, math.max, math.huge

--: Face = { units = Number }
--: Ink = { Number, Number, Number, Number }
-- n glyphs: the face, glyph and position of each. ink: once known, false for
-- none.
--: Line = { x = Number, top = Number, ascent = Number, n = Number, face = List(Face), gid = List(Number), gx = List(Number), gy = List(Number), ink = Optional(OneOf(Ink, Boolean)) }
--: Layout = { size = Number, lines = List(Line), ink = Method({}, { Optional(Ink) }) }
--: Rect = { x = Number, y = Number, w = Number, h = Number }
--: Over = { color = Number, rects = List(Rect) }
-- Coverage or pixels, one of the two.
--: Image = { w = Number, h = Number, left = Number, top = Number, alpha = Optional(raster.Pixels), px = Optional(raster.Pixels) }
--: Glyphs = { get = Function({ Face, Number, Number, Number, Number }, { Image, Number }) }
-- What is drawn, each within x0, y0, x1, y1.
--: Fill = { kind = "fill", x0 = Number, y0 = Number, x1 = Number, y1 = Number, x = Number, y = Number, w = Number, h = Number, color = Number }
--: RoundRect = { kind = "round_rect", x0 = Number, y0 = Number, x1 = Number, y1 = Number, x = Number, y = Number, w = Number, h = Number, r = Number, fill = Optional(Number), bw = Number, border = Optional(Number) }
--: Stroke = { kind = "stroke", x0 = Number, y0 = Number, x1 = Number, y1 = Number, points = List(Number), t = Number, color = Number }
--: Text = { kind = "text", x0 = Number, y0 = Number, x1 = Number, y1 = Number, layout = Layout, x = Number, y = Number, color = Number, over = Optional(Over) }
--: TextLine = { kind = "line", x0 = Number, y0 = Number, x1 = Number, y1 = Number, size = Number, line = Line, x = Number, y = Number, color = Number, over = Optional(Over) }
--: Picture = { kind = "image", x0 = Number, y0 = Number, x1 = Number, y1 = Number, image = raster.Image, x = Number, y = Number }
--: Op = OneOf(Fill, RoundRect, Stroke, Text, TextLine, Picture)

local M = {}

local DisplayList = {}
DisplayList.__index = DisplayList

function M.new()
	local ops = {}
	--: is(ops, List(Op))
	return setmetatable({ ops = ops, x0 = huge, y0 = huge, x1 = -huge, y1 = -huge }, DisplayList)
end

function DisplayList:clear()
	self.ops, self.x0, self.y0, self.x1, self.y1 = {}, huge, huge, -huge, -huge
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

-- A text layout (text.layout) with its top-left at (x, y). over (or nil):
-- { color, rects = { { x, y, w, h }, ... } in the layout's coordinates, as
-- its selection_rects gives them }: where the text is drawn in that color
-- instead, as selected text is.
function DisplayList:text(layout, x, y, color, over)
	--: is(layout, Layout)
	--: is(over, Optional(Over))
	local ink = layout:ink()
	if not ink then return end
	add(self, { kind = "text", x0 = x + ink[1], y0 = y + ink[2], x1 = x + ink[3], y1 = y + ink[4],
		layout = layout, x = x, y = y, color = color, over = over })
end

-- One line of a text layout with its origin (line.x, line.top in the
-- layout) at (x, y); over as for text, its rectangles relative to (x, y).
function DisplayList:text_line(layout, line, x, y, color, over)
	--: is(layout, Layout)
	--: is(line, Line)
	--: is(over, Optional(Over))
	local ink = layouts.line_ink(line, layout.size)
	if not ink then return end
	add(self, { kind = "line", x0 = x + ink[1], y0 = y + ink[2], x1 = x + ink[3], y1 = y + ink[4],
		size = layout.size, line = line, x = x, y = y, color = color, over = over })
end

-- An image { px, w, h } of premultiplied pixels drawn one image pixel per
-- device pixel, top-left at (x, y); w and h are its logical size at scale.
function DisplayList:image(img, x, y, w, h)
	--: is(img, raster.Image)
	add(self, { kind = "image", x0 = x, y0 = y, x1 = x + w, y1 = y + h, image = img, x = x, y = y })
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
-- (x, y).
local function draw_line(s, glyphs, line, px, x, y, scale, color)
	--: is(s, raster.Surface)
	--: is(glyphs, Glyphs)
	--: is(line, Line)
	local ink = layouts.line_ink(line, px / scale)
	if not ink or (y + ink[2]) * scale - 1 >= s.y1 or (y + ink[4]) * scale + 1 <= s.y0 then return end
	local by = round((y + line.ascent) * scale)
	local face, gid, gx, gy = line.face, line.gid, line.gx, line.gy
	for k = 1, line.n do
		local box = layouts.glyph_ink(face[k], gid[k])
		local at = (x + gx[k]) * scale
		local unit = px / face[k].units
		-- Two pixels more than the outline for the image's own margins.
		if box and at + box[1] * unit - 2 < s.x1 and at + box[3] * unit + 2 > s.x0 then
			local m, whole = glyphs.get(face[k], gid[k], px, at, color)
			local left, top = whole + m.left, by + round(gy[k] * scale) - m.top
			local pixels, alpha = m.px, m.alpha
			if pixels then
				raster.image(s, { px = pixels, w = m.w, h = m.h }, left, top)
			elseif alpha then
				raster.mask(s, { alpha = alpha, w = m.w, h = m.h }, left, top, color)
			end
		end
	end
end

-- Calls draw(color), then draw(over.color) clipped to each of over's
-- rectangles, offset by (ox, oy), within the clip already set.
local function draw_over(s, color, over, ox, oy, scale, draw)
	--: is(s, raster.Surface)
	--: is(over, Optional(Over))
	draw(color)
	if not over then return end
	local a, b, c, d = s.x0, s.y0, s.x1, s.y1
	for _, r in ipairs(over.rects) do
		local x0, y0, x1, y1 = device_rect(ox + r.x, oy + r.y, r.w, r.h, scale)
		raster.clip(s, max(a, x0), max(b, y0), min(c, x1), min(d, y1))
		if s.x0 < s.x1 and s.y0 < s.y1 then draw(over.color) end
	end
	raster.clip(s, a, b, c, d)
end

local function draw_op(s, op, ox, oy, scale, glyphs)
	--: is(s, raster.Surface)
	--: is(op, Op)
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
	elseif op.kind == "text" then
		local layout, x, y = op.layout, ox + op.x, oy + op.y
		draw_over(s, op.color, op.over, x, y, scale, function(color)
			for _, line in ipairs(layout.lines) do
				draw_line(s, glyphs, line, layout.size * scale, x + line.x, y + line.top, scale, color)
			end
		end)
	elseif op.kind == "line" then
		local line, px, x, y = op.line, op.size * scale, ox + op.x, oy + op.y
		draw_over(s, op.color, op.over, x, y, scale, function(color)
			draw_line(s, glyphs, line, px, x, y, scale, color)
		end)
	else
		raster.image(s, op.image, round((ox + op.x) * scale), round((oy + op.y) * scale))
	end
end

-- Draws the list onto surface s (clip already set) with its origin at
-- logical (ox, oy), scale device pixels per logical pixel. glyphs: the
-- glyph images (text.glyphs) text is drawn with.
function DisplayList:replay(s, ox, oy, scale, glyphs)
	--: is(s, raster.Surface)
	--: is(glyphs, Glyphs)
	for _, op in ipairs(self.ops) do
		local x0, y0, x1, y1 = device_box(op.x0, op.y0, op.x1, op.y1, ox, oy, scale)
		if x0 < s.x1 and x1 > s.x0 and y0 < s.y1 and y1 > s.y0 then draw_op(s, op, ox, oy, scale, glyphs) end
	end
end

return M
