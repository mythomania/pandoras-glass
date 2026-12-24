-- Color glyphs (COLRv0 and COLRv1 paint graphs, CBDT and sbix PNG
-- bitmaps) rendered from HarfBuzz's paint operations (text.harfbuzz's
-- Font:paint) into premultiplied pixels. Fills, gradients and images are
-- composited source-over onto the current group within the current clip;
-- groups are composited onto the one below with their mode, per the W3C
-- Compositing and Blending spec that COLRv1 refers to. Clip shapes go through
-- text.outline's coverage.
--
--   paint(memory, outline, png) -> { glyph }; memory: bind.memory;
--     outline: text.outline's functions; png: draw.png's
local bit = require("bit")
local fonts = require("text.fonts")
local harfbuzz = require("text.harfbuzz")
local images = require("draw.png")
local memories = require("bind.memory")
local outlines = require("text.outline")
local raster = require("draw.raster")

--: local Affine = harfbuzz.Affine
--: local Floats = memories.Floats
--: local Doubles = memories.Doubles
--: local Picture = raster.Image

local floor, ceil, min, max, abs, sqrt, atan2, pi =
	math.floor, math.ceil, math.min, math.max, math.abs, math.sqrt, math.atan2, math.pi
local band, rshift, lshift, bor = bit.band, bit.rshift, bit.lshift, bit.bor

-- Affine maps: x' = a x + c y + e, y' = b x + d y + f. n first, then m.
local function compose(m, n)
	--: is(m, Affine)
	--: is(n, Affine)
	return {
		a = m.a * n.a + m.c * n.b, b = m.b * n.a + m.d * n.b,
		c = m.a * n.c + m.c * n.d, d = m.b * n.c + m.d * n.d,
		e = m.a * n.e + m.c * n.f + m.e, f = m.b * n.e + m.d * n.f + m.f,
	}
end
--: is_function(compose, { Affine, Affine }, { Affine })

local function invert(m)
	--: is(m, Affine)
	local det = m.a * m.d - m.b * m.c
	if det == 0 then return nil end
	local a, b, c, d = m.d / det, -m.b / det, -m.c / det, m.a / det
	return { a = a, b = b, c = c, d = d, e = -(a * m.e + c * m.f), f = -(b * m.e + d * m.f) }
end

-- Separable blend functions B(Cb, Cs) on unpremultiplied components.
local function hard_light(cb, cs)
	if cs <= 0.5 then return cb * 2 * cs end
	local s = 2 * cs - 1
	return cb + s - cb * s
end
local separable = {
	multiply = function(cb, cs) return cb * cs end,
	screen = function(cb, cs) return cb + cs - cb * cs end,
	overlay = function(cb, cs) return hard_light(cs, cb) end,
	darken = min,
	lighten = max,
	color_dodge = function(cb, cs)
		if cb == 0 then return 0 end
		if cs >= 1 then return 1 end
		return min(1, cb / (1 - cs))
	end,
	color_burn = function(cb, cs)
		if cb >= 1 then return 1 end
		if cs <= 0 then return 0 end
		return 1 - min(1, (1 - cb) / cs)
	end,
	hard_light = hard_light,
	soft_light = function(cb, cs)
		if cs <= 0.5 then return cb - (1 - 2 * cs) * cb * (1 - cb) end
		local d = cb <= 0.25 and ((16 * cb - 12) * cb + 4) * cb or sqrt(cb)
		return cb + (2 * cs - 1) * (d - cb)
	end,
	difference = function(cb, cs) return abs(cb - cs) end,
	exclusion = function(cb, cs) return cb + cs - 2 * cb * cs end,
}
--: is(separable, Map(String, Function({ Number, Number }, { Number })))

-- Non-separable modes on unpremultiplied colors.
local function lum(r, g, b) return 0.3 * r + 0.59 * g + 0.11 * b end
local function clip_color(r, g, b)
	local l = lum(r, g, b)
	local n, x = min(r, g, b), max(r, g, b)
	if n < 0 then
		r, g, b = l + (r - l) * l / (l - n), l + (g - l) * l / (l - n), l + (b - l) * l / (l - n)
	end
	if x > 1 then
		r, g, b = l + (r - l) * (1 - l) / (x - l), l + (g - l) * (1 - l) / (x - l), l + (b - l) * (1 - l) / (x - l)
	end
	return r, g, b
end
local function set_lum(r, g, b, l)
	local d = l - lum(r, g, b)
	return clip_color(r + d, g + d, b + d)
end
local function sat(r, g, b) return max(r, g, b) - min(r, g, b) end
-- The components spread so that the highest is s and the lowest 0.
local function set_sat(r, g, b, s)
	local lowest, highest = min(r, g, b), max(r, g, b)
	if highest <= lowest then return 0, 0, 0 end
	local function spread(v) return v >= highest and s or (v - lowest) * s / (highest - lowest) end
	return spread(r), spread(g), spread(b)
end
local hsl = {
	hsl_hue = function(br, bg, bb, sr, sg, sb)
		local r, g, b = set_sat(sr, sg, sb, sat(br, bg, bb))
		return set_lum(r, g, b, lum(br, bg, bb))
	end,
	hsl_saturation = function(br, bg, bb, sr, sg, sb)
		local r, g, b = set_sat(br, bg, bb, sat(sr, sg, sb))
		return set_lum(r, g, b, lum(br, bg, bb))
	end,
	hsl_color = function(br, bg, bb, sr, sg, sb) return set_lum(sr, sg, sb, lum(br, bg, bb)) end,
	hsl_luminosity = function(br, bg, bb, sr, sg, sb) return set_lum(br, bg, bb, lum(sr, sg, sb)) end,
}

--: is(hsl, Map(String, Function({ Number, Number, Number, Number, Number, Number }, { Number, Number, Number })))

-- Porter-Duff operators: the source and backdrop factors Fa, Fb from the
-- source and backdrop alphas.
local porter_duff = {
	clear = function() return 0, 0 end,
	src = function() return 1, 0 end,
	dest = function() return 0, 1 end,
	src_over = function(as) return 1, 1 - as end,
	dest_over = function(_, ab) return 1 - ab, 1 end,
	src_in = function(_, ab) return ab, 0 end,
	dest_in = function(as) return 0, as end,
	src_out = function(_, ab) return 1 - ab, 0 end,
	dest_out = function(as) return 0, 1 - as end,
	src_atop = function(as, ab) return ab, 1 - as end,
	dest_atop = function(as, ab) return 1 - ab, as end,
	xor = function(as, ab) return 1 - ab, 1 - as end,
	plus = function() return 1, 1 end,
}

--: is(porter_duff, Map(String, Function({ Number, Number }, { Number, Number })))

-- Composites layer src onto dst (n pixels) with a Porter-Duff operator.
local function composite(dst, src, n, factors)
	--: is(dst, Floats)
	--: is(src, Floats)
	for o = 0, 4 * n - 4, 4 do
		local fa, fb = factors(src:get(o + 3), dst:get(o + 3))
		for i = o, o + 3 do dst:set(i, min(1, src:get(i) * fa + dst:get(i) * fb)) end
	end
end

-- And with a blend function, of the backdrop's color and the source's.
local function composite_blended(dst, src, n, blend)
	--: is(dst, Floats)
	--: is(src, Floats)
	for o = 0, 4 * n - 4, 4 do
		local sr, sg, sb, sa = src:get(o), src:get(o + 1), src:get(o + 2), src:get(o + 3)
		if sa > 0 then
			local br, bg, bb, ba = dst:get(o), dst:get(o + 1), dst:get(o + 2), dst:get(o + 3)
			-- co = cs (1 - ab) + cb (1 - as) + as ab B(Cb, Cs)
			local vr, vg, vb = 0, 0, 0
			if ba > 0 then vr, vg, vb = br / ba, bg / ba, bb / ba end
			local r, g, b = blend(vr, vg, vb, sr / sa, sg / sa, sb / sa)
			local k = sa * ba
			dst:set(o, sr * (1 - ba) + br * (1 - sa) + k * r)
			dst:set(o + 1, sg * (1 - ba) + bg * (1 - sa) + k * g)
			dst:set(o + 2, sb * (1 - ba) + bb * (1 - sa) + k * b)
			dst:set(o + 3, sa + ba - k)
		end
	end
end

local function composite_as(dst, src, n, mode)
	--: is(mode, String)
	local factors, one, blend = porter_duff[mode], separable[mode], hsl[mode]
	if factors then return composite(dst, src, n, factors) end
	if one then
		blend = function(vr, vg, vb, ur, ug, ub) return one(vr, ur), one(vg, ug), one(vb, ub) end
	end
	if not blend then error("no way to composite is called " .. mode) end
	composite_blended(dst, src, n, blend)
end

-- A color line: from the first offset to the last, and its colors between
-- them, `count` times offset, r, g, b, a; premultiplied, 0 to 1.
--: Line = { count = Number, first = Number, last = Number, at = Doubles, extend = String }
--: ForeGround = { r = Number, g = Number, b = Number, a = Number }

local function resolve_stops(memory, stops, fg)
	--: is(memory, memories.Memory)
	--: is(stops, harfbuzz.Stops)
	--: is(fg, ForeGround)
	local out = {}
	for i, s in ipairs(stops.list) do
		local c = s.color
		local r, g, b, a = c.r, c.g, c.b, c.a / 255
		if c.fg then
			r, g, b = fg.r, fg.g, fg.b
			a = a * fg.a
		end
		out[i] = { offset = s.offset, r = r / 255 * a, g = g / 255 * a, b = b / 255 * a, a = a }
	end
	table.sort(out, function(p, q) return p.offset < q.offset end)
	local at = memory.Doubles(5 * #out)
	local first, last = 0, 0
	for i, s in ipairs(out) do
		local o = 5 * (i - 1)
		at:set(o, s.offset)
		at:set(o + 1, s.r)
		at:set(o + 2, s.g)
		at:set(o + 3, s.b)
		at:set(o + 4, s.a)
		if i == 1 then first = s.offset end
		last = s.offset
	end
	return { count = #out, first = first, last = last, at = at, extend = stops.extend }
end
--: is_function(resolve_stops, { memories.Memory, harfbuzz.Stops, ForeGround }, { Line })

local function extend_t(t, t0, t1, mode)
	if mode == "pad" or t1 <= t0 then return t end
	local span = t1 - t0
	local u = (t - t0) / span
	if mode == "repeat" then
		return t0 + (u - floor(u)) * span
	end
	local k = u % 2
	if k > 1 then k = 2 - k end
	return t0 + k * span
end

-- The color of a line at t.
local function stop_color(line, t)
	--: is(line, Line)
	local at, last = line.at, 5 * (line.count - 1)
	if last < 0 then return 0, 0, 0, 0 end
	t = extend_t(t, line.first, line.last, line.extend)
	if t <= line.first then return at:get(1), at:get(2), at:get(3), at:get(4) end
	if t >= line.last then return at:get(last + 1), at:get(last + 2), at:get(last + 3), at:get(last + 4) end
	local o = 5
	while t > at:get(o) do o = o + 5 end
	local below, above = at:get(o - 5), at:get(o)
	local f = above > below and (t - below) / (above - below) or 1
	local r, g, b, a = at:get(o - 4), at:get(o - 3), at:get(o - 2), at:get(o - 1)
	return r + (at:get(o + 1) - r) * f, g + (at:get(o + 2) - g) * f, b + (at:get(o + 3) - b) * f, a + (at:get(o + 4) - a) * f
end

-- Bilinear sample of level img at (u, v) in its pixels (centers at +0.5),
-- transparent outside: premultiplied r, g, b, a in 0..1.
local function sample(img, u, v)
	--: is(img, Picture)
	u, v = u - 0.5, v - 0.5
	local x0, y0 = floor(u), floor(v)
	local fx, fy = u - x0, v - y0
	local r, g, b, a = 0, 0, 0, 0
	for dy = 0, 1 do
		for dx = 0, 1 do
			local x, y = x0 + dx, y0 + dy
			if x >= 0 and y >= 0 and x < img.w and y < img.h then
				local wgt = (dx == 1 and fx or 1 - fx) * (dy == 1 and fy or 1 - fy)
				local c = img.px:get(y * img.w + x)
				a = a + rshift(c, 24) * wgt
				r = r + band(rshift(c, 16), 255) * wgt
				g = g + band(rshift(c, 8), 255) * wgt
				b = b + band(c, 255) * wgt
			end
		end
	end
	return r / 255, g / 255, b / 255, a / 255
end

return function(memory, outline, png)
	--: is(memory, memories.Memory)
	--: is(outline, outlines.M)
	--: is(png, images.M)
	local M = {}

	-- A layer: premultiplied r, g, b, a (0..1) per pixel.
	local function layer(n)
		return memory.Floats(n * 4)
	end

	-- An image at half its size, box-filtered.
	local function half(img)
		--: is(img, Picture)
		local w, h = max(1, floor(img.w / 2)), max(1, floor(img.h / 2))
		local px = memory.UInt32s(w * h)
		for y = 0, h - 1 do
			local above, below = y * 2 * img.w, min(img.h - 1, y * 2 + 1) * img.w
			for x = 0, w - 1 do
				local left, right = x * 2, min(img.w - 1, x * 2 + 1)
				local r, g, b, a = 0, 0, 0, 0
				for i = 0, 3 do
					local c = img.px:get((i < 2 and above or below) + (i % 2 == 0 and left or right))
					a = a + rshift(c, 24)
					r = r + band(rshift(c, 16), 255)
					g = g + band(rshift(c, 8), 255)
					b = b + band(c, 255)
				end
				px:set(y * w + x, bor(lshift(floor(a / 4 + 0.5), 24), lshift(floor(r / 4 + 0.5), 16),
					lshift(floor(g / 4 + 0.5), 8), floor(b / 4 + 0.5)))
			end
		end
		return { w = w, h = h, px = px }
	end
	--: is_function(half, { Picture }, { Picture })

	local function decode_image(image)
		--: is(image, harfbuzz.Picture)
		local w, h = image.w, image.h
		if image.format == "png " then
			return (png.decode(image.data))
		end
		if image.format == "BGRA" and w > 0 and h > 0 and #image.data >= w * h * 4 then
			-- Premultiplied BGRA rows, top to bottom: 0xAARRGGBB in little-endian
			-- memory.
			return { w = w, h = h, px = memory.words(image.data:sub(1, w * h * 4)) }
		end
		return nil
	end
	--: is_function(decode_image, { harfbuzz.Picture }, { Optional(Picture) })

	-- The canvas of one glyph, and what the operations change.
	-- clip: what is drawn of each pixel. dst: the group drawn into.
	--: Transform = { by = Affine, below = Optional(Transform) }
	--: Clip = { cover = Floats, below = Optional(Clip) }
	--: Group = { px = Floats, below = Optional(Group) }
	local Canvas = {}
	Canvas.__index = Canvas

	function Canvas:push_clip(contours)
		--: is(contours, List(harfbuzz.Contour))
		local cover, clip = outline.coverage(contours, self.w, self.h, self.transform.by), self.clip
		--: is(clip, Clip)
		for i = 0, self.w * self.h - 1 do cover:set(i, cover:get(i) * clip.cover:get(i)) end
		self.clip = { cover = cover, below = clip }
	end

	-- Composites, source-over, color(x, y) (font coordinates of the pixel
	-- center under the current transform) masked by the clip.
	function Canvas:fill(color)
		--: is(color, Function({ Number, Number }, { Number, Number, Number, Number }))
		local by = invert(self.transform.by)
		if not by then return end
		local cover, dst = self.clip.cover, self.group.px
		for y = 0, self.h - 1 do
			for x = 0, self.w - 1 do
				local i = y * self.w + x
				local c = cover:get(i)
				if c > 0 then
					local cx, cy = x + 0.5, y + 0.5
					local r, g, b, a = color(by.a * cx + by.c * cy + by.e, by.b * cx + by.d * cy + by.f)
					if a > 0 then
						r, g, b, a = r * c, g * c, b * c, a * c
						local o, ia = i * 4, 1 - a
						dst:set(o, r + dst:get(o) * ia)
						dst:set(o + 1, g + dst:get(o + 1) * ia)
						dst:set(o + 2, b + dst:get(o + 2) * ia)
						dst:set(o + 3, a + dst:get(o + 3) * ia)
					end
				end
			end
		end
	end

	function Canvas:linear(op, line)
		--: is(op, harfbuzz.Linear)
		--: is(line, Line)
		-- p1 moved along p0p2 until p0p1 is perpendicular to it
		-- (COLRv1 PaintLinearGradient).
		local x0, y0 = op.x0, op.y0
		local qx, qy = op.x2 - x0, op.y2 - y0
		local q1x, q1y = op.x1 - x0, op.y1 - y0
		local qq = qx * qx + qy * qy
		local k = qq > 0 and (q1x * qx + q1y * qy) / qq or 0
		local dx, dy = q1x - k * qx, q1y - k * qy
		local dd = dx * dx + dy * dy
		if dd > 0 then
			self:fill(function(x, y) return stop_color(line, ((x - x0) * dx + (y - y0) * dy) / dd) end)
		end
	end

	function Canvas:radial(op, line)
		--: is(op, harfbuzz.Radial)
		--: is(line, Line)
		local x0, y0, r0 = op.x0, op.y0, op.r0
		local cdx, cdy, dr = op.x1 - x0, op.y1 - y0, op.r1 - r0
		local a = cdx * cdx + cdy * cdy - dr * dr
		self:fill(function(x, y)
			-- The largest t with r(t) >= 0 whose circle passes
			-- through the point (two-point conical gradient).
			local pdx, pdy = x - x0, y - y0
			local b = pdx * cdx + pdy * cdy + r0 * dr
			local c = pdx * pdx + pdy * pdy - r0 * r0
			local t
			if abs(a) < 1e-9 then
				if b == 0 then return 0, 0, 0, 0 end
				t = c / (2 * b)
				if r0 + t * dr < 0 then return 0, 0, 0, 0 end
			else
				local disc = b * b - a * c
				if disc < 0 then return 0, 0, 0, 0 end
				local sq = sqrt(disc)
				local t1, t2 = (b + sq) / a, (b - sq) / a
				if t1 < t2 then t1, t2 = t2, t1 end
				if r0 + t1 * dr >= 0 then
					t = t1
				elseif r0 + t2 * dr >= 0 then
					t = t2
				else
					return 0, 0, 0, 0
				end
			end
			return stop_color(line, t)
		end)
	end

	function Canvas:sweep(op, line)
		--: is(op, harfbuzz.Sweep)
		--: is(line, Line)
		local cx, cy, start, finish = op.x, op.y, op.start, op.finish
		if finish == start then return end
		self:fill(function(x, y)
			local angle = atan2(y - cy, x - cx)
			if angle < 0 then angle = angle + 2 * pi end
			return stop_color(line, (angle - start) / (finish - start))
		end)
	end

	function Canvas:image(op)
		--: is(op, harfbuzz.Picture)
		local ext = op.extents
		if not ext or ext.width == 0 or ext.height == 0 then return end
		local whole = decode_image(op)
		if not whole then return end
		local img = whole
		local by = self.transform.by
		-- Image pixels per canvas pixel along x. A halving within a factor of
		-- two of the canvas is read.
		local scale = img.w / (abs(ext.width) * sqrt(by.a * by.a + by.b * by.b))
		while scale >= 2 and (img.w > 1 or img.h > 1) do
			img = half(img)
			scale = scale / 2
		end
		local xb, yb, ew, eh = ext.x_bearing, ext.y_bearing, ext.width, ext.height
		self:fill(function(x, y) return sample(img, (x - xb) / ew * img.w, (y - yb) / eh * img.h) end)
	end

	function Canvas:paint(op)
		--: is(op, harfbuzz.Paint)
		if op.kind == "push_transform" then
			self.transform = { by = compose(self.transform.by, op.by), below = self.transform }
		elseif op.kind == "pop_transform" then
			self.transform = self.transform.below or self.transform
		elseif op.kind == "push_clip_glyph" then
			self:push_clip(self.font:outline(op.gid) or {})
		elseif op.kind == "push_clip_box" then
			self:push_clip({ { { op.x0, op.y0, 1 }, { op.x1, op.y0, 1 }, { op.x1, op.y1, 1 }, { op.x0, op.y1, 1 } } })
		elseif op.kind == "pop_clip" then
			self.clip = self.clip.below or self.clip
		elseif op.kind == "color" then
			local c, fg = op.color, self.fg
			local r, g, b, a = c.r, c.g, c.b, c.a / 255
			if c.fg then
				self.used_fg = true
				r, g, b, a = fg.r, fg.g, fg.b, a * fg.a
			end
			r, g, b = r / 255 * a, g / 255 * a, b / 255 * a
			self:fill(function() return r, g, b, a end)
		elseif op.kind == "linear" then
			self:linear(op, self:line(op.stops))
		elseif op.kind == "radial" then
			self:radial(op, self:line(op.stops))
		elseif op.kind == "sweep" then
			self:sweep(op, self:line(op.stops))
		elseif op.kind == "image" then
			self:image(op)
		elseif op.kind == "push_group" then
			self.group = { px = layer(self.w * self.h), below = self.group }
		elseif op.kind == "pop_group" then
			local below = self.group.below
			if below then
				composite_as(below.px, self.group.px, self.w * self.h, op.mode)
				self.group = below
			end
		end
	end

	function Canvas:line(stops)
		--: is(stops, harfbuzz.Stops)
		for _, stop in ipairs(stops.list) do
			if stop.color.fg then self.used_fg = true end
		end
		return resolve_stops(memory, stops, self.fg)
	end

	-- A premultiplied component of a pixel with alpha a, as a byte.
	local function byte(v, a) return floor(min(a, max(0, v)) * 255 + 0.5) end

	-- The color glyph gid of face at px pixels per em, its origin dx pixels
	-- right of a whole pixel, with fg (0xAARRGGBB) the text color: an Image
	-- (text.outline) with px. nil when the glyph has no color data that can be
	-- painted.
	function M.glyph(face, gid, px, dx, fg)
		--: is(face, fonts.Face)
		local ops = face.font:paint(gid, 0)
		if not ops or #ops == 0 then return nil end
		local s = px / face.units
		local e = face.font:glyph_extents(gid)
		if not e or e.width == 0 or e.height == 0 then return { w = 0, h = 0, left = 0, top = 0 } end
		local left = floor(e.x_bearing * s + dx) - 1
		local top = ceil(e.y_bearing * s) + 1
		local w = ceil((e.x_bearing + e.width) * s + dx) + 1 - left
		local h = top - floor((e.y_bearing + e.height) * s) + 1
		local n = w * h
		local cover = memory.Floats(n)
		cover:fill(0, n, 1)
		local everything = { cover = cover, below = nil }
		--: is(everything, Clip)
		-- Font units (y up) to the canvas (pixels, y down).
		local base = { a = s, b = 0, c = 0, d = -s, e = dx - left, f = top }
		--: is(base, Affine)
		local text_color = { r = band(rshift(fg, 16), 255), g = band(rshift(fg, 8), 255), b = band(fg, 255), a = rshift(fg, 24) / 255 }
		--: is(text_color, ForeGround)
		local canvas = setmetatable({ w = w, h = h, font = face.font, transform = { by = base, below = nil },
			clip = everything, group = { px = layer(n), below = nil }, used_fg = false, fg = text_color }, Canvas)
		for _, op in ipairs(ops) do canvas:paint(op) end
		local dst, out = canvas.group.px, memory.UInt32s(n)
		for i = 0, n - 1 do
			local o = i * 4
			local a = min(1, max(0, dst:get(o + 3)))
			out:set(i, bor(lshift(floor(a * 255 + 0.5), 24), lshift(byte(dst:get(o), a), 16),
				lshift(byte(dst:get(o + 1), a), 8), byte(dst:get(o + 2), a)))
		end
		return { w = w, h = h, left = left, top = top, px = out, fg = canvas.used_fg }
	end
	--: is_function(M.glyph, { fonts.Face, Number, Number, Number, Number }, { Optional(outlines.Image) })

	return M
end
