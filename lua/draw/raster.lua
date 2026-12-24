-- Drawing into a pixel surface: fills, rounded rectangles with borders,
-- strokes, glyph coverage masks, images and copies within the surface,
-- all clipped to the surface's clip rectangle.
--
-- A surface is { px, w, h, stride, x0, y0, x1, y1 }: px a uint32_t pointer
-- to rows of stride pixels, opaque 0xAARRGGBB with alpha 0xff, and
-- [x0, x1) x [y0, y1) the clip rectangle in whole pixels. Coordinates are
-- device pixels. Colors are 0xAARRGGBB with straight (not premultiplied)
-- alpha; an alpha below 0xff blends.
local bit = require("bit")

local band, bor, rshift, lshift = bit.band, bit.bor, bit.rshift, bit.lshift
local floor, ceil, min, max, sqrt, abs = math.floor, math.ceil, math.min, math.max, math.sqrt, math.abs
local huge = math.huge

--: Pixels = Map(Number, Number)
--: Surface = { px = Pixels, w = Number, h = Number, stride = Number, x0 = Number, y0 = Number, x1 = Number, y1 = Number }
--: Mask = { w = Number, h = Number, alpha = Map(Number, Number) }
--: Image = { px = Pixels, w = Number, h = Number }

local M = {}

-- A surface over px (uint32_t *) of w x h pixels, rows stride pixels
-- apart, clipped to all of it.
function M.surface(px, w, h, stride)
	--: is(px, Pixels)
	--: is(stride, Optional(Number))
	return { px = px, w = w, h = h, stride = stride or w, x0 = 0, y0 = 0, x1 = w, y1 = h }
end

-- A surface with memory of its own, from memory (system.memory).
function M.new(memory, w, h)
	--: Memory = { pixels = Function({ Number }, { Pixels }) }
	--: is(memory, Memory)
	return M.surface(memory.pixels(max(1, w * h)), w, h)
end

-- Sets the clip to the intersection of the surface and the rectangle
-- [x0, x1) x [y0, y1) (whole pixels); returns the previous clip.
function M.clip(s, x0, y0, x1, y1)
	--: is(s, Surface)
	local a, b, c, d = s.x0, s.y0, s.x1, s.y1
	s.x0, s.y0 = max(0, x0), max(0, y0)
	s.x1, s.y1 = min(s.w, x1), min(s.h, y1)
	return a, b, c, d
end

-- Pixel d with color c (0xRRGGBB part used) over it at coverage a
-- (0..255).
local function blend(d, c, a)
	local ia = 255 - a
	local rb = band(c, 0xff00ff) * a + band(d, 0xff00ff) * ia + 0x800080
	rb = band(rshift(rb + band(rshift(rb, 8), 0xff00ff), 8), 0xff00ff)
	local g = band(c, 0xff00) * a + band(d, 0xff00) * ia + 0x8000
	g = band(rshift(g + band(rshift(g, 8), 0xff00), 8), 0xff00)
	return bor(0xff000000, rb, g)
end

local function alpha(color)
	return band(rshift(color, 24), 0xff)
end

-- Fills the rectangle with its edges rounded to whole pixels.
function M.fill(s, x, y, w, h, color)
	--: is(s, Surface)
	local x0, y0 = max(s.x0, floor(x + 0.5)), max(s.y0, floor(y + 0.5))
	local x1, y1 = min(s.x1, floor(x + w + 0.5)), min(s.y1, floor(y + h + 0.5))
	if x0 >= x1 or y0 >= y1 then return end
	local px, stride = s.px, s.stride
	local a = alpha(color)
	if a == 255 then
		local c = bor(color, 0xff000000)
		for yy = y0, y1 - 1 do
			local row = yy * stride
			for xx = row + x0, row + x1 - 1 do px[xx] = c end
		end
	elseif a > 0 then
		for yy = y0, y1 - 1 do
			local row = yy * stride
			for xx = row + x0, row + x1 - 1 do px[xx] = blend(px[xx], color, a) end
		end
	end
end

-- Coverage (0..1) of a pixel whose center is at signed distance d from an
-- edge, negative inside.
local function cover(d)
	if d <= -0.5 then return 1 end
	if d >= 0.5 then return 0 end
	return 0.5 - d
end

-- One pixel of a rounded rectangle (see round_rect), at offsets qx, qy
-- from the edges of its inner rectangle.
local function edge_pixel(px, i, qx, qy, r, bw, fill, fa, border, ba)
	-- Signed distance to the edge, negative inside.
	local ox, oy = max(qx, 0), max(qy, 0)
	local dist = sqrt(ox * ox + oy * oy) + min(max(qx, qy), 0) - r
	local outer = cover(dist)
	if outer <= 0 then return end
	local inner = bw > 0 and cover(dist + bw) or 1
	if fa > 0 and inner > 0 then
		local a = floor(inner * outer * fa + 0.5)
		if a > 0 then px[i] = blend(px[i], fill, a) end
	end
	if ba > 0 and inner < 1 then
		local a = floor((outer - inner * outer) * ba + 0.5)
		if a > 0 then px[i] = blend(px[i], border, a) end
	end
end

-- A rectangle with corners of radius r, antialiased, filled with fill
-- (nil: none) and with a border of width bw inside its edge in
-- border (nil or bw 0: none).
function M.round_rect(s, x, y, w, h, r, fill, bw, border)
	--: is(s, Surface)
	--: is(r, Optional(Number))
	--: is(fill, Optional(Number))
	--: is(bw, Optional(Number))
	--: is(border, Optional(Number))
	bw = (border and bw) or 0
	-- None is the same as one that nothing is seen of.
	fill, border = fill or 0, border or 0
	r = max(0, min(r or 0, w / 2, h / 2))
	local x0, y0 = max(s.x0, floor(x)), max(s.y0, floor(y))
	local x1, y1 = min(s.x1, ceil(x + w)), min(s.y1, ceil(y + h))
	if x0 >= x1 or y0 >= y1 then return end
	local px, stride = s.px, s.stride
	local fa, ba = alpha(fill), alpha(border)
	local cx, cy, hx, hy = x + w / 2, y + h / 2, w / 2 - r, h / 2 - r
	-- Pixels with qx and qy at most lim lie inside the border, wholly
	-- covered by the fill; the rest take their coverage from the distance.
	local lim = min(0, r - bw - 0.5)
	local solid = fa == 255 and bor(fill, 0xff000000)
	for yy = y0, y1 - 1 do
		local row = yy * stride
		local qy = abs(yy + 0.5 - cy) - hy
		local sx0, sx1 = x1, x1
		if qy <= lim then
			sx0 = max(x0, ceil(cx - hx - lim - 0.5))
			sx1 = max(sx0, min(x1, floor(cx + hx + lim - 0.5) + 1))
			if fa > 0 then
				for i = row + sx0, row + sx1 - 1 do px[i] = solid or blend(px[i], fill, fa) end
			end
		end
		for xx = x0, x1 - 1 do
			if xx >= sx0 and xx < sx1 then break end
			edge_pixel(px, row + xx, abs(xx + 0.5 - cx) - hx, qy, r, bw, fill, fa, border, ba)
		end
		for xx = sx1, x1 - 1 do
			edge_pixel(px, row + xx, abs(xx + 0.5 - cx) - hx, qy, r, bw, fill, fa, border, ba)
		end
	end
end

-- The x range of the points at height y within r of segment
-- (ax, ay)-(bx, by), empty (low > high) when there are none.
local function reach(ax, ay, bx, by, r, y)
	local lo, hi = huge, -huge
	local da, db = y - ay, y - by
	if abs(da) <= r then
		local e = sqrt(r * r - da * da)
		lo, hi = ax - e, ax + e
	end
	if abs(db) <= r then
		local e = sqrt(r * r - db * db)
		lo, hi = min(lo, bx - e), max(hi, bx + e)
	end
	-- The two edges parallel to the segment, r to either side.
	local dx, dy = bx - ax, by - ay
	local len = sqrt(dx * dx + dy * dy)
	if len > 0 and dy ~= 0 then
		for side = -r, r, 2 * r do
			local u = (da - side * dx / len) / dy
			if u >= 0 and u <= 1 then
				local x = ax - side * dy / len + u * dx
				lo, hi = min(lo, x), max(hi, x)
			end
		end
	end
	return lo, hi
end

-- Squared distances from a row's pixel centers to the nearest segment.
local nearest = {}

-- top, bottom: of what it covers; first, last: the pixels of the row being
-- drawn.
--: Segment = { ax = Number, ay = Number, bx = Number, by = Number, top = Number, bottom = Number, first = Number, last = Number }

-- An antialiased polyline of width t through points { x1, y1, x2, y2, ... }
-- with round joins and ends. One of no length is a dot.
function M.stroke(s, points, t, color)
	--: is(s, Surface)
	--: is(points, List(Number))
	local r = t / 2 + 0.5
	local ax, ay = points[1], points[2]
	if not (ax and ay) then return end
	-- By their tops.
	local segs = {}
	--: is(segs, List(Segment))
	local top, bottom = huge, -huge
	for i = 3, max(3, #points), 2 do
		local bx, by = points[i] or ax, points[i + 1] or ay
		local seg = { ax = ax, ay = ay, bx = bx, by = by, top = min(ay, by) - r, bottom = max(ay, by) + r,
			first = 0, last = 0 }
		--: is(seg, Segment)
		segs[#segs + 1] = seg
		top, bottom = min(top, seg.top), max(bottom, seg.bottom)
		ax, ay = bx, by
	end
	table.sort(segs, function(a, b) return a.top < b.top end)
	local px, stride = s.px, s.stride
	local ca = alpha(color)
	local active, count = {}, 0 -- the first count segments were active
	for yy = max(s.y0, floor(top)), min(s.y1, ceil(bottom)) - 1 do
		local fy = yy + 0.5
		local seg = segs[count + 1]
		while seg and seg.top <= fy do
			active[#active + 1] = seg
			count = count + 1
			seg = segs[count + 1]
		end
		local ended = false
		local x0, x1 = huge, -huge
		for _, g in ipairs(active) do
			if g.bottom < fy then
				ended = true
			else
				local lo, hi = reach(g.ax, g.ay, g.bx, g.by, r, fy)
				g.first, g.last = max(s.x0, ceil(lo - 0.5)), min(s.x1 - 1, floor(hi - 0.5))
				if g.first <= g.last then x0, x1 = min(x0, g.first), max(x1, g.last) end
			end
		end
		if ended then
			local rest = {}
			for _, g in ipairs(active) do
				if g.bottom >= fy then rest[#rest + 1] = g end
			end
			active = rest
		end
		if x0 <= x1 then
			for xx = x0, x1 do nearest[xx] = huge end
			for _, g in ipairs(active) do
				local gx, gy = g.ax, g.ay
				local dx, dy = g.bx - gx, g.by - gy
				local len2 = dx * dx + dy * dy
				local inv = len2 > 0 and 1 / len2 or 0
				for xx = g.first, g.last do
					local fx = xx + 0.5
					local u = max(0, min(1, ((fx - gx) * dx + (fy - gy) * dy) * inv))
					local ex, ey = gx + u * dx - fx, gy + u * dy - fy
					local d = ex * ex + ey * ey
					if d < nearest[xx] then nearest[xx] = d end
				end
			end
			local row = yy * stride
			for xx = x0, x1 do
				local a = floor(cover(sqrt(nearest[xx]) - t / 2) * ca + 0.5)
				if a > 0 then px[row + xx] = blend(px[row + xx], color, a) end
			end
		end
	end
end

-- A coverage mask { w, h, alpha (uint8 per pixel) } with its top-left at
-- whole pixel (x, y).
function M.mask(s, m, x, y, color)
	--: is(s, Surface)
	--: is(m, Mask)
	local mw = m.w
	local ax0, ay0 = max(s.x0, x), max(s.y0, y)
	local ax1, ay1 = min(s.x1, x + mw), min(s.y1, y + m.h)
	if ax0 >= ax1 or ay0 >= ay1 then return end
	local px, stride, cov = s.px, s.stride, m.alpha
	local ca = alpha(color)
	for yy = ay0, ay1 - 1 do
		local src = (yy - y) * mw - x
		local dst = yy * stride
		for xx = ax0, ax1 - 1 do
			local a = cov[src + xx]
			if a > 0 then
				if ca < 255 then a = rshift(a * ca + 255, 8) end
				px[dst + xx] = blend(px[dst + xx], color, a)
			end
		end
	end
end

-- An image { px (uint32_t premultiplied 0xAARRGGBB), w, h } with its
-- top-left at whole pixel (x, y), composited over the surface.
function M.image(s, img, x, y)
	--: is(s, Surface)
	--: is(img, Image)
	local iw = img.w
	local ax0, ay0 = max(s.x0, x), max(s.y0, y)
	local ax1, ay1 = min(s.x1, x + iw), min(s.y1, y + img.h)
	if ax0 >= ax1 or ay0 >= ay1 then return end
	local px, stride, src = s.px, s.stride, img.px
	for yy = ay0, ay1 - 1 do
		local so = (yy - y) * iw - x
		local dst = yy * stride
		for xx = ax0, ax1 - 1 do
			local c = src[so + xx]
			local a = rshift(c, 24)
			if a == 255 then
				px[dst + xx] = c
			elseif a > 0 then
				-- Premultiplied over: c + d * (1 - a).
				local d = px[dst + xx]
				local ia = 255 - a
				local rb = band(d, 0xff00ff) * ia + 0x800080
				rb = band(rshift(rb + band(rshift(rb, 8), 0xff00ff), 8), 0xff00ff)
				local g = band(d, 0xff00) * ia + 0x8000
				g = band(rshift(g + band(rshift(g, 8), 0xff00), 8), 0xff00)
				px[dst + xx] = bor(0xff000000, band(c, 0xffffff) + rb + g)
			end
		end
	end
end

-- Moves the pixels of rectangle (x, y, w, h) (whole pixels, within the
-- surface) by (dx, dy), ignoring the clip; pixels moved outside it are
-- dropped and those it uncovers keep their old values.
function M.copy(s, x, y, w, h, dx, dy)
	--: is(s, Surface)
	local sx0, sy0 = max(x, x - dx), max(y, y - dy)
	local sx1, sy1 = min(x + w, x + w - dx), min(y + h, y + h - dy)
	if sx0 >= sx1 or sy0 >= sy1 then return end
	local px, stride = s.px, s.stride
	local first, last, step = sy0, sy1 - 1, 1
	if dy > 0 then first, last, step = sy1 - 1, sy0, -1 end
	for yy = first, last, step do
		local from, to = yy * stride, (yy + dy) * stride + dx
		if dy == 0 and dx > 0 then
			for xx = sx1 - 1, sx0, -1 do px[to + xx] = px[from + xx] end
		else
			for xx = sx0, sx1 - 1 do px[to + xx] = px[from + xx] end
		end
	end
end

return M
