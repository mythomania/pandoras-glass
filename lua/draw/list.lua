-- Display lists: drawing recorded in logical coordinates and replayed onto
-- a surface (draw.raster) at an origin and scale, clipped. A list knows the
-- bounds of everything it draws, so damage can be computed without
-- replaying it, and replaying skips what lies outside the clip.
--
-- Rectangles are x, y, w, h; colors 0xAARRGGBB.
local layouts = require("text.layout")
local raster = require("draw.raster")

local floor, ceil, min, max, huge = math.floor, math.ceil, math.min, math.max, math.huge

local M = {}

local List = {}
List.__index = List

function M.new()
	return setmetatable({ n = 0, x0 = huge, y0 = huge, x1 = -huge, y1 = -huge }, List)
end

function List:clear()
	for i = 1, self.n do self[i] = nil end
	self.n, self.x0, self.y0, self.x1, self.y1 = 0, huge, huge, -huge, -huge
end

-- Adds op, which draws within x0, y0, x1, y1.
local function add(self, op, x0, y0, x1, y1)
	op.x0, op.y0, op.x1, op.y1 = x0, y0, x1, y1
	self.n = self.n + 1
	self[self.n] = op
	self.x0, self.y0 = min(self.x0, x0), min(self.y0, y0)
	self.x1, self.y1 = max(self.x1, x1), max(self.y1, y1)
end

-- Records ---------------------------------------------------------------

function List:fill(x, y, w, h, color)
	if w <= 0 or h <= 0 then return end
	add(self, { "fill", x, y, w, h, color }, x, y, x + w, y + h)
end

-- Corner radius r; fill or border may be nil; border width bw.
function List:round_rect(x, y, w, h, r, fill, bw, border)
	if w <= 0 or h <= 0 then return end
	add(self, { "round_rect", x, y, w, h, r, fill, bw or 0, border }, x, y, x + w, y + h)
end

-- A polyline of width t through { x1, y1, x2, y2, ... }.
function List:stroke(points, t, color)
	local x0, y0, x1, y1 = huge, huge, -huge, -huge
	for i = 1, #points, 2 do
		x0, x1 = min(x0, points[i]), max(x1, points[i])
		y0, y1 = min(y0, points[i + 1]), max(y1, points[i + 1])
	end
	if x0 > x1 then return end
	add(self, { "stroke", points, t, color }, x0 - t / 2, y0 - t / 2, x1 + t / 2, y1 + t / 2)
end

-- A text layout (text.layout) with its top-left at (x, y). over (or nil):
-- { color, rects = { { x, y, w, h }, ... } in the layout's coordinates, as
-- its selection_rects gives them }: where the text is drawn in that color
-- instead, as selected text is.
function List:text(layout, x, y, color, over)
	local ink = layout:ink()
	if not ink then return end
	add(self, { "text", layout, x, y, color, over }, x + ink[1], y + ink[2], x + ink[3], y + ink[4])
end

-- One line of a text layout with its origin (line.x, line.top in the
-- layout) at (x, y); over as for text, its rectangles relative to (x, y).
function List:text_line(layout, line, x, y, color, over)
	local ink = layouts.line_ink(line, layout.size)
	if not ink then return end
	add(self, { "line", layout.size, line, x, y, color, over }, x + ink[1], y + ink[2], x + ink[3], y + ink[4])
end

-- An image { px, w, h } of premultiplied pixels drawn one image pixel per
-- device pixel, top-left at (x, y); w and h are its logical size at scale.
function List:image(img, x, y, w, h)
	add(self, { "image", img, x, y }, x, y, x + w, y + h)
end

-- Device pixels that what is drawn within logical box b (x0, y0, x1, y1)
-- at origin (ox, oy) and scale stays within, a pixel being allowed for
-- antialiasing and rounding.
local function device_box(b, ox, oy, scale)
	return floor((ox + b.x0) * scale) - 1, floor((oy + b.y0) * scale) - 1,
		ceil((ox + b.x1) * scale) + 1, ceil((oy + b.y1) * scale) + 1
end

-- Device pixel bounds of everything drawn at logical origin (ox, oy) and
-- scale: x0, y0, x1, y1, or nil when nothing is.
function List:bounds(ox, oy, scale)
	if self.n == 0 then return nil end
	return device_box(self, ox, oy, scale)
end

-- Replay ----------------------------------------------------------------

local function round(v) return floor(v + 0.5) end

-- The glyphs of a layout line at px pixels per em, its origin at logical
-- (x, y).
local function draw_line(s, glyphs, line, px, x, y, scale, color)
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
			if m.w > 0 then
				local gx0, gy0 = whole + m.left, by + round(gy[k] * scale) - m.top
				if m.px then
					raster.image(s, m, gx0, gy0)
				else
					raster.mask(s, m, gx0, gy0, color)
				end
			end
		end
	end
end

-- Calls draw(over.color) clipped to each of over's rectangles, offset by
-- (ox, oy), within the clip already set.
local function draw_over(s, over, ox, oy, scale, draw)
	if not over then return end
	local a, b, c, d = s.x0, s.y0, s.x1, s.y1
	for _, r in ipairs(over.rects) do
		raster.clip(s, max(a, round((ox + r.x) * scale)), max(b, round((oy + r.y) * scale)),
			min(c, round((ox + r.x + r.w) * scale)), min(d, round((oy + r.y + r.h) * scale)))
		if s.x0 < s.x1 and s.y0 < s.y1 then draw(over.color) end
	end
	raster.clip(s, a, b, c, d)
end

local function draw_op(s, op, ox, oy, scale, glyphs)
	local kind = op[1]
	if kind == "fill" or kind == "round_rect" then
		local x0, y0 = round((ox + op[2]) * scale), round((oy + op[3]) * scale)
		local x1, y1 = round((ox + op[2] + op[4]) * scale), round((oy + op[3] + op[5]) * scale)
		if kind == "fill" then
			raster.fill(s, x0, y0, x1 - x0, y1 - y0, op[6])
		else
			raster.round_rect(s, x0, y0, x1 - x0, y1 - y0, op[6] * scale, op[7], op[8] * scale, op[9])
		end
	elseif kind == "stroke" then
		local pts, dev = op[2], {}
		for k = 1, #pts, 2 do
			dev[k], dev[k + 1] = (ox + pts[k]) * scale, (oy + pts[k + 1]) * scale
		end
		raster.stroke(s, dev, op[3] * scale, op[4])
	elseif kind == "text" then
		local layout, tx, ty = op[2], ox + op[3], oy + op[4]
		local function draw(color)
			for _, line in ipairs(layout.lines) do
				draw_line(s, glyphs, line, layout.size * scale, tx + line.x, ty + line.top, scale, color)
			end
		end
		draw(op[5])
		draw_over(s, op[6], tx, ty, scale, draw)
	elseif kind == "line" then
		local lx, ly = ox + op[4], oy + op[5]
		local function draw(color) draw_line(s, glyphs, op[3], op[2] * scale, lx, ly, scale, color) end
		draw(op[6])
		draw_over(s, op[7], lx, ly, scale, draw)
	elseif kind == "image" then
		raster.image(s, op[2], round((ox + op[3]) * scale), round((oy + op[4]) * scale))
	end
end

-- Draws the list onto surface s (clip already set) with its origin at
-- logical (ox, oy), scale device pixels per logical pixel. glyphs: the
-- glyph images (text.glyphs) text is drawn with.
function List:replay(s, ox, oy, scale, glyphs)
	for i = 1, self.n do
		local x0, y0, x1, y1 = device_box(self[i], ox, oy, scale)
		if x0 < s.x1 and x1 > s.x0 and y0 < s.y1 and y1 > s.y0 then draw_op(s, self[i], ox, oy, scale, glyphs) end
	end
end

return M
