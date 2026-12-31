-- Drawing into a pixel surface: fills, rounded rectangles with borders,
-- strokes, glyph coverage masks, images and copies within the surface,
-- all clipped to the surface's clip rectangle; and the rows calculated by draw.shape_coverage
-- and draw.gradients_and_images.
--
-- A surface is created with raster.new. px: rows of stride pixels,
-- premultiplied 0xAARRGGBB; [x0, x1) x [y0, y1): the clip rectangle in
-- whole pixels; nearest: used by stroke: for each pixel of the current row, the squared
-- distance from its center to the nearest segment; covers,
-- colors: the row being painted; spares: surfaces of the same size
-- for drawing groups (raster.spare); level: for the content of distorted groups (raster.level); later: as in draw.resampled_image's Where. Coordinates are
-- device pixels. Colors are 0xAARRGGBB with straight (not premultiplied)
-- alpha; an alpha below 0xff blends.
local bit = require("bit")
local bends = require("draw.distortion")
local filters = require("draw.filter")
local blends = require("draw.blend")
local covers = require("draw.shape_coverage")
local paints = require("draw.gradients_and_images")
local memory = require("bind.memory")
local painters = require("draw.painter")
local scaled = require("draw.resampled_image")

local band, bor, rshift, lshift = bit.band, bit.bor, bit.rshift, bit.lshift
local floor, ceil, min, max, sqrt, abs = math.floor, math.ceil, math.min, math.max, math.sqrt, math.abs
local huge = math.huge

--: local Pixels = memory.UInt32s
--: Surface = { pixels = Pixels, width = Number, height = Number, stride = Number, x0 = Number, y0 = Number, x1 = Number, y1 = Number, nearest = memory.Doubles, covers = memory.Doubles, colors = Pixels, cover = covers.CoverageFactory, memory = memory.Memory, spares = Map(Number, Surface), level = Optional(Surface), painter = Optional(painters.Painter), deferred_render_tasks = Optional(List(scaled.DeferredRenderTask)) }

local M = {}

--: local Pass = filters.FilterPass
--: local Plan = filters.FilterPlan

-- A surface of w x h pixels that are in px, with the clip covering all of it. new: the functions of bind.memory. px can be replaced
-- by as many others.
function M.wrap_pixels(new, px, w, h)
	--: is(new, memory.Memory)
	--: is(px, Pixels)
	--: is(w, Number); is(h, Number)
	--: returns(Surface)
	local spares = {}
	--: is(spares, Map(Number, Surface))
	local s = { pixels = px, width = w, height = h, stride = w, x0 = 0, y0 = 0, x1 = w, y1 = h, nearest = new.Doubles(w),
		covers = new.Doubles(w), colors = new.UInt32s(w), cover = covers.new(new, w), memory = new, spares = spares, level = nil, painter = nil, deferred_render_tasks = nil }
	--: is(s, Surface)
	return s
end

-- The same with memory of its own.
function M.new(new, w, h)
	--: is(new, memory.Memory)
	--: returns(Surface)
	return M.wrap_pixels(new, new.UInt32s(w * h), w, h)
end

-- The Paints for each memory. Their caches of paints and images are shared by
-- all its surfaces.
local painters = weak_map()
--: is(painters, Map(memory.Memory, paints.PaintRenderer))

function M.paints(s)
	--: is(s, Surface)
	--: returns(paints.PaintRenderer)
	local p = painters[s.memory]
	if not p then
		p = paints.new(s.memory)
		painters[s.memory] = p
	end
	return p
end

-- A surface as large as s, for drawing a group with nesting depth `depth`. It still has its
-- previous content. Pixels have the same positions as in s, so that anything drawn there
-- looks exactly the same.
function M.get_group_surface(s, depth)
	--: is(s, Surface)
	--: is(depth, Number)
	--: returns(Surface)
	local spare = s.spares[depth]
	if not spare then
		spare = M.new(s.memory, s.width, s.height)
		spare.spares = s.spares
		s.spares[depth] = spare
	end
	return spare
end

-- A surface of at least w x h pixels for one level of a distorted group (draw.distortion), with whatever it had before.
function M.get_level_surface(s, w, h)
	--: is(s, Surface)
	--: is(w, Number); is(h, Number)
	--: returns(Surface)
	local level = s.level
	if not level or level.width < w or level.height < h then
		-- In steps, so that it isn't made again for each size while something is dragged.
		level = M.new(s.memory, ceil(max(w, level and level.width or 0) / 256) * 256, ceil(max(h, level and level.height or 0) / 256) * 256)
		s.level = level
	end
	return level
end

-- Sets the clip to the intersection of the surface and the rectangle
-- [x0, x1) x [y0, y1) (whole pixels); returns the previous clip.
function M.set_clip(s, x0, y0, x1, y1)
	--: is(s, Surface)
	--: returns(Number, Number, Number, Number)
	local a, b, c, d = s.x0, s.y0, s.x1, s.y1
	s.x0, s.y0 = max(0, x0), max(0, y0)
	s.x1, s.y1 = min(s.width, x1), min(s.height, y1)
	return a, b, c, d
end

-- Mixes a/255 of pixel c with the rest of pixel d, both premultiplied.
local function mix(d, c, a)
	local ia = 255 - a
	local rb = band(c, 0xff00ff) * a + band(d, 0xff00ff) * ia + 0x800080
	rb = band(rshift(rb + band(rshift(rb, 8), 0xff00ff), 8), 0xff00ff)
	local ag = band(rshift(c, 8), 0xff00ff) * a + band(rshift(d, 8), 0xff00ff) * ia + 0x800080
	return bor(rb, band(ag + band(rshift(ag, 8), 0xff00ff), 0xff00ff00))
end

-- Pixel d with color c (0xRRGGBB part used) over it at coverage a
-- (0..255).
local function blend(d, c, a) return mix(d, bor(c, 0xff000000), a) end

-- Pixel d with pixel c over it, both premultiplied: c + d * (1 - its alpha).
local function over(d, c)
	local ia = 255 - rshift(c, 24)
	local rb = band(d, 0xff00ff) * ia + 0x800080
	rb = band(rshift(rb + band(rshift(rb, 8), 0xff00ff), 8), 0xff00ff)
	local ag = band(rshift(d, 8), 0xff00ff) * ia + 0x800080
	ag = band(ag + band(rshift(ag, 8), 0xff00ff), 0xff00ff00)
	return bor(band(c, 0xff00ff) + rb, band(c, 0xff00ff00) + ag)
end

local function alpha(color)
	return band(rshift(color, 24), 0xff)
end

-- Fills the rectangle with its edges rounded to whole pixels.
function M.fill_rectangle(s, x, y, w, h, color)
	--: is(s, Surface)
	--: returns()
	local x0, y0 = max(s.x0, floor(x + 0.5)), max(s.y0, floor(y + 0.5))
	local x1, y1 = min(s.x1, floor(x + w + 0.5)), min(s.y1, floor(y + h + 0.5))
	if x0 >= x1 or y0 >= y1 then return end
	local px, stride = s.pixels, s.stride
	local a = alpha(color)
	if a == 255 then
		local c = bor(color, 0xff000000)
		for yy = y0, y1 - 1 do
			local row = yy * stride
			px:fill(row + x0, x1 - x0, c)
		end
	elseif a > 0 then
		for yy = y0, y1 - 1 do
			local row = yy * stride
			for xx = row + x0, row + x1 - 1 do px:set(xx, blend(px:get(xx), color, a)) end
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
	--: is(px, Pixels)
	--: returns()
	-- Signed distance to the edge, negative inside.
	local ox, oy = max(qx, 0), max(qy, 0)
	local dist = sqrt(ox * ox + oy * oy) + min(max(qx, qy), 0) - r
	local outer = cover(dist)
	if outer <= 0 then return end
	local inner = bw > 0 and cover(dist + bw) or 1
	if fa > 0 and inner > 0 then
		local a = floor(inner * outer * fa + 0.5)
		if a > 0 then px:set(i, blend(px:get(i), fill, a)) end
	end
	if ba > 0 and inner < 1 then
		local a = floor((outer - inner * outer) * ba + 0.5)
		if a > 0 then px:set(i, blend(px:get(i), border, a)) end
	end
end

-- A rectangle with corners of radius r, antialiased, filled with fill
-- (nil: none) and with a border of width bw inside its edge in
-- border (nil or bw 0: none).
function M.draw_rounded_rectangle(s, x, y, w, h, r, fill, bw, border)
	--: is(s, Surface)
	--: is(r, Optional(Number))
	--: is(fill, Optional(Number))
	--: is(bw, Optional(Number))
	--: is(border, Optional(Number))
	--: returns()
	bw = (border and bw) or 0
	-- No color is the same as a transparent one.
	fill, border = fill or 0, border or 0
	r = max(0, min(r or 0, w / 2, h / 2))
	local x0, y0 = max(s.x0, floor(x)), max(s.y0, floor(y))
	local x1, y1 = min(s.x1, ceil(x + w)), min(s.y1, ceil(y + h))
	if x0 >= x1 or y0 >= y1 then return end
	local px, stride = s.pixels, s.stride
	local fa, ba = alpha(fill), alpha(border)
	local cx, cy, hx, hy = x + w / 2, y + h / 2, w / 2 - r, h / 2 - r
	-- Pixels with qx and qy up to lim lie inside the border and are fully
	-- covered by the fill; the others get their coverage from the distance.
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
				for i = row + sx0, row + sx1 - 1 do px:set(i, solid or blend(px:get(i), fill, fa)) end
			end
		end
		for xx = x0, min(sx0, x1) - 1 do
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

-- top, bottom: the vertical extent of the segment; first, last: its pixels in the current
-- row.
--: Segment = { ax = Number, ay = Number, bx = Number, by = Number, top = Number, bottom = Number, first = Number, last = Number }

-- An antialiased polyline of width t through points { x1, y1, x2, y2, ... }
-- with round joins and ends. A segment of length 0 is a dot.
function M.draw_polyline(s, points, t, color)
	--: is(s, Surface)
	--: is(points, List(Number))
	--: returns()
	local r = t / 2 + 0.5
	local ax, ay = points[1], points[2]
	if not (ax and ay) then return end
	-- Sorted by their tops.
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
	local px, stride, nearest = s.pixels, s.stride, s.nearest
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
			nearest:fill(x0, x1 - x0 + 1, huge)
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
					if d < nearest:get(xx) then nearest:set(xx, d) end
				end
			end
			local row = yy * stride
			for xx = x0, x1 do
				local a = floor(cover(sqrt(nearest:get(xx)) - t / 2) * ca + 0.5)
				if a > 0 then px:set(row + xx, blend(px:get(row + xx), color, a)) end
			end
		end
	end
end

-- Draws a coverage mask of w by h pixels (cov: one byte per pixel) with its top-left at
-- whole pixel (x, y).
function M.draw_mask(s, cov, w, h, x, y, color)
	--: is(s, Surface)
	--: is(cov, memory.Bytes)
	--: returns()
	local ax0, ay0 = max(s.x0, x), max(s.y0, y)
	local ax1, ay1 = min(s.x1, x + w), min(s.y1, y + h)
	if ax0 >= ax1 or ay0 >= ay1 then return end
	local px, stride = s.pixels, s.stride
	local ca = alpha(color)
	for yy = ay0, ay1 - 1 do
		local src = (yy - y) * w - x
		local dst = yy * stride
		for xx = ax0, ax1 - 1 do
			local a = cov:get(src + xx)
			if a > 0 then
				-- Leaves a unchanged if ca is 255.
				a = rshift(a * ca + 255, 8)
				px:set(dst + xx, blend(px:get(dst + xx), color, a))
			end
		end
	end
end

-- An image of w by h pixels (src: premultiplied 0xAARRGGBB) with its top-left at whole pixel (x, y), composited over the
-- surface. is_opaque: none of its pixels is transparent.
function M.draw_image(s, src, w, h, x, y, is_opaque)
	--: is(s, Surface)
	--: is(src, Pixels)
	--: is(is_opaque, Optional(Boolean))
	--: returns()
	local ax0, ay0 = max(s.x0, x), max(s.y0, y)
	local ax1, ay1 = min(s.x1, x + w), min(s.y1, y + h)
	if ax0 >= ax1 or ay0 >= ay1 then return end
	local px, stride = s.pixels, s.stride
	if is_opaque then
		for yy = ay0, ay1 - 1 do px:copy(yy * stride + ax0, src, (yy - y) * w + ax0 - x, ax1 - ax0) end
		return
	end
	for yy = ay0, ay1 - 1 do
		local so = (yy - y) * w - x
		local dst = yy * stride
		for xx = ax0, ax1 - 1 do
			-- Also where it's opaque or empty: telling those apart takes longer than calculating them.
			px:set(dst + xx, over(px:get(dst + xx), src:get(so + xx)))
		end
	end
end

-- Draws the premultiplied color c over the pixel at `at`, with coverage k (0 to 255).
local function blend_at(px, offset, c, k)
	--: is(px, Pixels)
	--: returns()
	if k < 255 then c = mix(0, c, k) end
	if rshift(c, 24) == 255 then px:set(offset, c) elseif c ~= 0 then px:set(offset, over(px:get(offset), c)) end
end

-- Fills what source (draw.shape_coverage) covers within the rectangle [x0, x1) x [y0, y1) of whole pixels, with color, or with the colors of
-- rows (draw.gradients_and_images).
function M.fill_coverage(s, source, x0, y0, x1, y1, color, rows)
	--: is(s, Surface)
	--: is(source, covers.Coverage)
	--: is(rows, Optional(paints.PaintRows))
	--: returns()
	x0, y0, x1, y1 = max(s.x0, x0), max(s.y0, y0), min(s.x1, x1), min(s.y1, y1)
	local ca = alpha(color)
	if x0 >= x1 or y0 >= y1 or not rows and ca == 0 then return end
	local px, stride, out, colors = s.pixels, s.stride, s.covers, s.colors
	for y = y0, y1 - 1 do
		local a, b, m0, m1, v = source:write_row(y, out, x0, x1)
		local row = y * stride
		if a >= b then
			-- The row is empty.
		elseif rows then
			rows:write_row(y, colors, a, b)
			-- Most of a picture is copied as it is.
			local whole_from, whole_to = b, b
			if rows.is_opaque and v * 255 >= 254.5 and m1 > m0 then
				whole_from, whole_to = m0, m1
				px:copy(row + m0, colors, m0, m1 - m0)
			end
			if whole_from == b and v * 255 >= 254.5 and m1 > m0 then
				-- Without the coverage, which is the same for all of them.
				whole_from, whole_to = m0, m1
				for x = m0, m1 - 1 do px:set(row + x, over(px:get(row + x), colors:get(x))) end
			end
			for x = a, whole_from - 1 do blend_at(px, row + x, colors:get(x), floor((x >= m0 and x < m1 and v or out:get(x)) * 255 + 0.5)) end
			for x = whole_to, b - 1 do blend_at(px, row + x, colors:get(x), floor(out:get(x) * 255 + 0.5)) end
		else
			for x = a, m0 - 1 do
				local k = floor(out:get(x) * ca + 0.5)
				if k > 0 then px:set(row + x, blend(px:get(row + x), color, k)) end
			end
			local k = floor(v * ca + 0.5)
			if k == 255 then
				px:fill(row + m0, m1 - m0, bor(color, 0xff000000))
			elseif k > 0 then
				for x = row + m0, row + m1 - 1 do px:set(x, blend(px:get(x), color, k)) end
			end
			for x = m1, b - 1 do
				local e = floor(out:get(x) * ca + 0.5)
				if e > 0 then px:set(row + x, blend(px:get(row + x), color, e)) end
			end
		end
	end
end

-- Groups -----------------------------------------------------------------------

-- Makes the rectangle fully transparent.
function M.clear_rectangle(s, x0, y0, x1, y1)
	--: is(s, Surface)
	--: returns()
	x0, y0, x1, y1 = max(s.x0, x0), max(s.y0, y0), min(s.x1, x1), min(s.y1, y1)
	if x0 >= x1 then return end
	for y = y0, y1 - 1 do s.pixels:fill(y * s.stride + x0, x1 - x0, 0) end
end

-- Saves to the surface `before` what M.lessen needs later. The rectangle must lie within the clip.
function M.save_backdrop(s, before, source, solid, x0, y0, x1, y1)
	--: is(s, Surface)
	--: is(before, Surface)
	--: is(source, Optional(covers.Coverage))
	--: returns()
	local px, to = s.pixels, before.pixels
	for y = y0, y1 - 1 do
		local row, m0, m1 = y * s.stride, x1, x1
		if source and solid >= 1 then
			local _, _, from, till, v = source:write_row(y, s.covers, x0, x1)
			if v >= 1 and from < till then m0, m1 = from, till end
		end
		if m0 > x0 then to:copy(row + x0, px, row + x0, m0 - x0) end
		if x1 > m1 then to:copy(row + m1, px, row + m1, x1 - m1) end
	end
end

-- Applies the coverage of source and the opacity `solid` to everything that was drawn since M.keep, and restores the
-- rest. The result is the same as drawing it on a separate surface and then drawing that
-- one onto s.
function M.apply_coverage_since_backdrop(s, before, source, solid, x0, y0, x1, y1)
	--: is(s, Surface)
	--: is(before, Surface)
	--: is(source, Optional(covers.Coverage))
	--: returns()
	local px, from, out = s.pixels, before.pixels, s.covers
	for y = y0, y1 - 1 do
		local row = y * s.stride
		local a, b, m0, m1, v = x0, x1, x0, x1, 1
		if source then a, b, m0, m1, v = source:write_row(y, out, x0, x1) end
		if a >= b then a, b, m0, m1 = x1, x1, x1, x1 end
		if a > x0 then px:copy(row + x0, from, row + x0, a - x0) end
		if x1 > b then px:copy(row + b, from, row + b, x1 - b) end
		for x = a, m0 - 1 do px:set(row + x, mix(from:get(row + x), px:get(row + x), floor(out:get(x) * solid * 255 + 0.5))) end
		local k = floor(v * solid * 255 + 0.5)
		if k < 255 then
			for x = row + m0, row + m1 - 1 do px:set(x, mix(from:get(x), px:get(x), k)) end
		end
		for x = m1, b - 1 do px:set(row + x, mix(from:get(row + x), px:get(row + x), floor(out:get(x) * solid * 255 + 0.5))) end
	end
end

-- One component of the result, from the source, the backdrop and the blended color, each weighted by how much of it is visible.
local function part(only_s, s, only_b, b, both, m)
	return floor((only_s * s + only_b * b + both * max(0, min(1, m))) * 255 + 0.5)
end

-- Compositing 1, 5.1 and 9: blends the layer's pixel c, with opacity k (0 to 1), over d.
local function composed(d, c, k, separable, whole)
	--: is(separable, Optional(blends.SeparableBlendFunction))
	--: is(whole, Optional(blends.NonSeparableBlendFunction))
	--: returns(Number)
	local ac, ad = rshift(c, 24), rshift(d, 24)
	if ac == 0 or k <= 0 then return d end
	local rs, gs, bs = band(rshift(c, 16), 255) / ac, band(rshift(c, 8), 255) / ac, band(c, 255) / ac
	local rb, gb, bb = 0, 0, 0
	if ad > 0 then rb, gb, bb = band(rshift(d, 16), 255) / ad, band(rshift(d, 8), 255) / ad, band(d, 255) / ad end
	local r, g, b = rs, gs, bs
	if separable then
		r, g, b = separable(rb, rs), separable(gb, gs), separable(bb, bs)
	elseif whole then
		r, g, b = whole(rb, gb, bb, rs, gs, bs)
	end
	local as, ab = ac / 255 * k, ad / 255
	local only_s, only_b, both = as * (1 - ab), ab * (1 - as), as * ab
	return bor(lshift(floor((as + ab - as * ab) * 255 + 0.5), 24), lshift(part(only_s, rs, only_b, rb, both, r), 16),
		lshift(part(only_s, gs, only_b, gb, both, g), 8), part(only_s, bs, only_b, bb, both, b))
end

-- Draws the rectangle of layer onto s where source covers it, with opacity `solid`. mode: a name from draw.blend,
-- or "normal".
function M.composite_layer(s, layer, mode, source, solid, x0, y0, x1, y1)
	--: is(s, Surface)
	--: is(layer, Surface)
	--: is(mode, String)
	--: is(source, Optional(covers.Coverage))
	--: returns()
	local px, from, out = s.pixels, layer.pixels, s.covers
	local separable, whole = blends.separable_functions_by_mode[mode], blends.non_separable_functions_by_mode[mode]
	local normal = not separable and not whole
	for y = y0, y1 - 1 do
		local row = y * s.stride
		local a, b, m0, m1, v = x0, x1, x0, x1, 1
		if source then a, b, m0, m1, v = source:write_row(y, out, x0, x1) end
		for x = a, b - 1 do
			local c = from:get(row + x)
			if c ~= 0 then
				local k = (x >= m0 and x < m1 and v or out:get(x)) * solid
				if normal then
					local e = floor(k * 255 + 0.5)
					px:set(row + x, over(px:get(row + x), e < 255 and mix(0, c, e) or c))
				else
					px:set(row + x, composed(px:get(row + x), c, k, separable, whole))
				end
			end
		end
	end
end

-- Draws the cells of a distorted group that use its index-th level, which is drawn on `from`. size: 1, or 2 for one result for two by two pixels
function M.draw_distorted_level(s, from, bend, index, size)
	--: is(s, Surface); is(from, Surface); is(bend, bends.Distortion); is(index, Number); is(size, Number)
	--: returns()
	local level = bend.levels[index]
	if not level then return end
	local px, own, stride, width, cell = s.pixels, from.pixels, s.stride, from.stride, bend.cell_size
	local us, vs, which, across = bend.corner_us, bend.corner_vs, bend.level_index_by_cell, bend.column_count
	local by, left, top, w, h = level.scale, level.x + 0.5, level.y + 0.5, level.width, level.height
	-- It begins at the same pixels whatever the clip is.
	local x0, x1, y1 = max(level.left, s.x0 - s.x0 % size), min(level.right, s.x1), min(level.bottom, s.y1)
	for y = max(level.top, s.y0 - s.y0 % size), y1 - 1, size do
		local down = (y + size / 2 - bend.y) / cell
		local j = floor(down)
		local t = down - j
		for x = x0, x1 - 1, size do
			local right = (x + size / 2 - bend.x) / cell
			local i = floor(right)
			if which[j * across + i + 1] == index then
				local r, p = right - i, j * (across + 1) + i + 1
				local q = p + across + 1
				local a, b, c, d = us[p] or 0, us[p + 1] or 0, us[q] or 0, us[q + 1] or 0
				local u = a + (b - a) * r
				u = (u + (c + (d - c) * r - u) * t) * by - left
				a, b, c, d = vs[p] or 0, vs[p + 1] or 0, vs[q] or 0, vs[q + 1] or 0
				local v = a + (b - a) * r
				v = (v + (c + (d - c) * r - v) * t) * by - top
				-- In 256ths, so that what isn't distorted stays as sharp as it was.
				u, v = floor(u * 256 + 0.5), floor(v * 256 + 0.5)
				local iu, iv = rshift(u, 8), rshift(v, 8)
				-- Beside the level there is nothing, and its margin is empty as well.
				if u >= 0 and v >= 0 and iu + 1 < w and iv + 1 < h then
					local offset, k, l = iv * width + iu, band(u, 255), band(v, 255)
					local c0, c1, c2, c3 = own:get(offset), own:get(offset + 1), own:get(offset + width), own:get(offset + width + 1)
					local rb0 = band(rshift(band(c0, 0xff00ff) * (256 - k) + band(c1, 0xff00ff) * k, 8), 0xff00ff)
					local rb1 = band(rshift(band(c2, 0xff00ff) * (256 - k) + band(c3, 0xff00ff) * k, 8), 0xff00ff)
					local ag0 = band(rshift(band(rshift(c0, 8), 0xff00ff) * (256 - k) + band(rshift(c1, 8), 0xff00ff) * k, 8), 0xff00ff)
					local ag1 = band(rshift(band(rshift(c2, 8), 0xff00ff) * (256 - k) + band(rshift(c3, 8), 0xff00ff) * k, 8), 0xff00ff)
					local new = bor(band(rshift(rb0 * (256 - l) + rb1 * l, 8), 0xff00ff), band(ag0 * (256 - l) + ag1 * l, 0xff00ff00))
					if new ~= 0 then
						if size == 1 then px:set(y * stride + x, over(px:get(y * stride + x), new))
						else
							for yy = max(y, s.y0), min(y + size, y1) - 1 do
								for xx = max(x, s.x0), min(x + size, x1) - 1 do px:set(yy * stride + xx, over(px:get(yy * stride + xx), new)) end
							end
						end
					end
				end
			end
		end
	end
end

-- Filters (draw.filter) -----------------------------------------------------------------------------------------------

-- A row of a pass: into `out`, from its pixel `to` on, for pixels x0 to x1 of row y of the pass's grid. from: what the pass before made, `before`.
local function pass_row(out, to, from, before, pass, y, x0, x1)
	--: is(out, Pixels); is(to, Number); is(from, Surface); is(before, filters.FilterImageArea); is(pass, Pass); is(y, Number); is(x0, Number); is(x1, Number)
	--: returns()
	local px, stride, taps, by, edge = from.pixels, from.stride, pass.samples, pass.source_pixels_per_pixel, pass.sampling_bounds
	-- The first and last pixel that a sample may take, from the corner of `from`.
	local left, top = max(0, floor(edge.x0) - before.x), max(0, floor(edge.y0) - before.y)
	local right, bottom = max(left, min(before.width, ceil(edge.x1) - before.x) - 1), max(top, min(before.height, ceil(edge.y1) - before.y) - 1)
	local is_whole = by == 1
	for i = 1, #taps, 3 do is_whole = is_whole and (taps[i] or 0) % 1 == 0 and (taps[i + 1] or 0) % 1 == 0 end
	for x = x0, x1 - 1 do
		local a, r, g, b = 0, 0, 0, 0
		if is_whole then
			local u, v = x - before.x, y - before.y
			for i = 1, #taps, 3 do
				local k = taps[i + 2] or 0
				local c = px:get(max(top, min(bottom, v + (taps[i + 1] or 0))) * stride + max(left, min(right, u + (taps[i] or 0))))
				a, r, g, b = a + rshift(c, 24) * k, r + band(rshift(c, 16), 255) * k, g + band(rshift(c, 8), 255) * k, b + band(c, 255) * k
			end
		else
			local u, v = (x + 0.5) * by - before.x - 0.5, (y + 0.5) * by - before.y - 0.5
			for i = 1, #taps, 3 do
				local uu, vv, k = max(left, min(right, u + (taps[i] or 0))), max(top, min(bottom, v + (taps[i + 1] or 0))), taps[i + 2] or 0
				local iu, iv = floor(uu), floor(vv)
				local s, t, offset = uu - iu, vv - iv, iv * stride + iu
				local next_, below = iu < right and 1 or 0, iv < bottom and stride or 0
				local c0, c1, c2, c3 = px:get(offset), px:get(offset + next_), px:get(offset + below), px:get(offset + below + next_)
				local k0, k1, k2, k3 = (1 - s) * (1 - t) * k, s * (1 - t) * k, (1 - s) * t * k, s * t * k
				a = a + rshift(c0, 24) * k0 + rshift(c1, 24) * k1 + rshift(c2, 24) * k2 + rshift(c3, 24) * k3
				r = r + band(rshift(c0, 16), 255) * k0 + band(rshift(c1, 16), 255) * k1 + band(rshift(c2, 16), 255) * k2 + band(rshift(c3, 16), 255) * k3
				g = g + band(rshift(c0, 8), 255) * k0 + band(rshift(c1, 8), 255) * k1 + band(rshift(c2, 8), 255) * k2 + band(rshift(c3, 8), 255) * k3
				b = b + band(c0, 255) * k0 + band(c1, 255) * k1 + band(c2, 255) * k2 + band(c3, 255) * k3
			end
		end
		out:set(to + x - x0, bor(lshift(floor(a + 0.5), 24), lshift(floor(r + 0.5), 16), lshift(floor(g + 0.5), 8), floor(b + 0.5)))
	end
end

-- Draws a pass into a surface, beginning at its first pixel.
function M.draw_filter_pass(s, from, before, pass)
	--: is(s, Surface); is(from, Surface); is(before, filters.FilterImageArea); is(pass, Pass)
	--: returns()
	local to = pass.output_area
	for y = 0, to.height - 1 do pass_row(s.pixels, y * s.stride, from, before, pass, to.y + y, to.x, to.x + to.width) end
end

-- The same for one channel, from 0 to 1, not premultiplied.
local function clamped(v) return max(0, min(1, v)) end

-- Of the noise at a pixel, from -0.5 to 0.5. The shader calculates the same.
local function noise_at(x, y)
	local seed = (x * 1619 + y * 31337) % 65536
	return floor((seed * seed * 15731 + seed * 789221 + 1376312589) % 2 ^ 32 / 65536) % 256 / 255 - 0.5
end

-- Draws the last pass over what is there, and changes its colors before that.
function M.draw_last_filter_pass(s, from, before, pass, plan, x0, y0, x1, y1)
	--: is(s, Surface); is(from, Surface); is(before, filters.FilterImageArea); is(pass, Pass); is(plan, Plan)
	--: is(x0, Number); is(y0, Number); is(x1, Number); is(y1, Number)
	--: returns()
	local px, row, color, noise = s.pixels, s.colors, plan.color, plan.noise
	for y = max(y0, s.y0), min(y1, s.y1) - 1 do
		local a, b = max(x0, s.x0), min(x1, s.x1)
		pass_row(row, a, from, before, pass, y, a, b)
		for x = a, b - 1 do
			local c = row:get(x)
			local alpha = rshift(c, 24)
			if alpha > 0 and (color or noise) then
				local red, green, blue = band(rshift(c, 16), 255) / alpha, band(rshift(c, 8), 255) / alpha, band(c, 255) / alpha
				if color then
					-- In the order and with the clamping of CSS's filter functions.
					local bright, strong = color.brightness, color.contrast
					red, green, blue = clamped((clamped(red * bright) - 0.5) * strong + 0.5), clamped((clamped(green * bright) - 0.5) * strong + 0.5), clamped((clamped(blue * bright) - 0.5) * strong + 0.5)
					local gray, full = 0.2126 * red + 0.7152 * green + 0.0722 * blue, color.saturation
					red, green, blue = clamped(gray + (red - gray) * full), clamped(gray + (green - gray) * full), clamped(gray + (blue - gray) * full)
				end
				if noise then
					local by = noise_at(x - plan.noise_origin_x, y - plan.noise_origin_y) * noise.peak_to_peak_amplitude
					red, green, blue = clamped(red + by), clamped(green + by), clamped(blue + by)
				end
				c = bor(lshift(alpha, 24), lshift(floor(red * alpha + 0.5), 16), lshift(floor(green * alpha + 0.5), 8), floor(blue * alpha + 0.5))
			end
			if alpha > 0 then px:set(y * s.stride + x, over(px:get(y * s.stride + x), c)) end
		end
	end
end

-- Moves the pixels of rectangle (x, y, w, h) (whole pixels, within the
-- surface) by (dx, dy), ignoring the clip. Pixels that are moved outside of it are
-- dropped, and uncovered ones keep their old values.
function M.copy(s, x, y, w, h, dx, dy)
	--: is(s, Surface)
	--: returns()
	local sx0, sy0 = max(x, x - dx), max(y, y - dy)
	local sx1, sy1 = min(x + w, x + w - dx), min(y + h, y + h - dy)
	if sx0 >= sx1 or sy0 >= sy1 then return end
	local px, stride = s.pixels, s.stride
	local first, last, step = sy0, sy1 - 1, 1
	if dy > 0 then first, last, step = sy1 - 1, sy0, -1 end
	for yy = first, last, step do
		local from, to = yy * stride, (yy + dy) * stride + dx
		px:copy(to + sx0, px, from + sx0, sx1 - sx0)
	end
end

return M
