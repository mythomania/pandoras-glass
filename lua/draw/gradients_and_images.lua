-- The contents of filled shapes: gradients and pictures, as rows of pixels.
--
--   paint.new(memory) -> paints
--   paints:rows(paint, by, where) -> source, or nil if nothing is visible; by: from device pixels to the
--     paint's coordinates; where: draw.resampled_image's Where, which must contain all requested rows
--   source:write_row(y, out, x0, x1): writes the pixels [x0, x1) of row y to out[x],
--     premultiplied 0xAARRGGBB
--   paints:plan(paint, by, where): the parameters, for callers that calculate the rows themselves
--   paints:plan_planes(paint, by, where, convert): the same for a paint of the kind "planes". convert(w, h) -> all of it as an Image
--     of w x h pixels. Its px aren't read here. Returns a scaled one or, if the picture only has to be copied, { discriminator = "placed", image, x, y }
--
-- A paint is an immutable table:
--   { discriminator = "linear", x0, y0, x1, y1, color_stops, is_repeating }: from one point to the other
--   { discriminator = "radial", x, y, rx, ry, color_stops, is_repeating }: from the center to the ellipse
--   { discriminator = "conic", x, y, angle, color_stops }: around the center, clockwise from angle, where
--     0 is up
--     color_stops: { { at, color }, ... }, at: the position from 0 to 1, never decreasing,
--       colors: 0xAARRGGBB; is_repeating: whether the gradient repeats beyond its ends
--   { discriminator = "picture", image, x, y, w, h, tiled, nine_slice_insets, nine_slice_border_widths }: draws image { px, w, h }
--     (premultiplied) in this box, and with tiled also in copies on all sides.
--     nine_slice_insets: { top, right, bottom, left }: for nine-slice scaling, the widths of the image's
--     edges in its pixels; nine_slice_border_widths, in the same order: the widths at which they're drawn.
--     Corners keep their shape, and the rest is stretched, or with tiled repeated a
--     whole number of times. Edges without pixels have no width.
--     scaling (draw.resampling): how it's resampled. Not used if tiled or
--     nine_slice_insets
--   { discriminator = "steps", of, number, x, y, w, h, seen, scaling }: a picture in steps
--     and tiles, see draw.resampled_image. The needed tiles are only determined when it's
--     drawn, so zooming doesn't require a new list
--   { discriminator = "planes", planes, next_planes, x, y, w, h, scaling }: a picture of a film as the decoder returned it (draw.planes),
--     opaque. It's converted to a picture of about the size at which it's drawn. next_planes: the one that is likely drawn in its place
--     next, if it's known, so that a painter can prepare it
--
-- Colors are interpolated premultiplied and in sRGB, as in CSS (Images 3,
-- 3.4.2).
local bit = require("bit")
local harfbuzz = require("text.harfbuzz")
local memories = require("bind.memory")
local pixel_images = require("draw.pixel_image")
local planes = require("draw.planes")
local scaled = require("draw.resampled_image")
local scalings = require("draw.resampling")

local band, bor, rshift, lshift = bit.band, bit.bor, bit.rshift, bit.lshift
local floor, ceil, min, max, sqrt, atan2, abs, pi = math.floor, math.ceil, math.min, math.max, math.sqrt, math.atan2, math.abs, math.pi

--: local Affine = harfbuzz.Affine
--: local Pixels = memories.UInt32s
--: ColorStops = List({ Number, Number })
--: LinearGradient = { discriminator = "linear", x0 = Number, y0 = Number, x1 = Number, y1 = Number, color_stops = ColorStops, is_repeating = Optional(Boolean) }
--: RadialGradient = { discriminator = "radial", x = Number, y = Number, rx = Number, ry = Number, color_stops = ColorStops, is_repeating = Optional(Boolean) }
--: ConicGradient = { discriminator = "conic", x = Number, y = Number, angle = Number, color_stops = ColorStops }
--: ImagePaint = { discriminator = "picture", image = pixel_images.PixelImage, x = Number, y = Number, width = Number, height = Number, is_tiled = Optional(Boolean), nine_slice_insets = Optional(List(Number)), nine_slice_border_widths = Optional(List(Number)), scaling = Optional(scalings.Scaling) }
--: local Stepped = scaled.ImagePyramidPaint
--: VideoFramePaint = { discriminator = "planes", planes = planes.VideoFramePlanes, next_planes = Optional(planes.VideoFramePlanes), x = Number, y = Number, width = Number, height = Number, scaling = Optional(scalings.Scaling) }
--: Paint = OneOf(LinearGradient, RadialGradient, ConicGradient, ImagePaint, Stepped, VideoFramePaint)
-- is_opaque: whether all pixels of the last row are opaque; nil: unknown.
--: PaintRows = { is_opaque = Optional(Boolean), write_row = Method({ Number, Pixels, Number, Number }, {}) }
-- The parameters of rows. across, down: the pieces in both directions, see below. image: already reduced to the size at which
-- it's drawn, if that is smaller
--: LinearGradientPlan = { discriminator = "linear", t = GradientColorTable, from = Number, dx = Number, dy = Number, repeats = Boolean }
--: RadialGradientPlan = { discriminator = "radial", t = GradientColorTable, by = Affine, repeats = Boolean }
--: ConicGradientPlan = { discriminator = "conic", t = GradientColorTable, by = Affine, angle = Number }
--: ImagePlan = { discriminator = "picture", by = Affine, image = pixel_images.PixelImage, across = List(ImageSection), down = List(ImageSection), again = Boolean }
--: local Scaled = scaled.ScaledImagePlan
--: PaintPlan = OneOf(LinearGradientPlan, RadialGradientPlan, ConicGradientPlan, ImagePlan, Scaled)
--: local Where = scaled.PaintRegion

--: extends(scaled.UncachedRows, PaintRows); extends(scaled.CachedRows, PaintRows)

local PaintRenderer = {}
PaintRenderer.__index = PaintRenderer

-- Gradients -----------------------------------------------------------------------------

-- colors: from lo to hi in equal steps, `count` per unit; first, last: the part that repeats, if
-- it does.
--: GradientColorTable = { colors = Pixels, count = Number, lo = Number, size = Number, first = Number, last = Number }

local function pack(r, g, b, a)
	return bor(lshift(floor(a + 0.5), 24), lshift(floor(r + 0.5), 16), lshift(floor(g + 0.5), 8), floor(b + 0.5))
end

-- count: the number of colors per unit.
local function colors_of(memory, stops, count)
	--: is(memory, memories.Memory)
	--: is(stops, ColorStops)
	--: is(count, Number)
	--: returns(Optional(GradientColorTable))
	local parts = {}
	--: is(parts, List({ Number, Number, Number, Number, Number }))
	for i, s in ipairs(stops) do
		local c = s[2]
		local a = rshift(c, 24)
		parts[i] = { s[1], band(rshift(c, 16), 255) * a / 255, band(rshift(c, 8), 255) * a / 255, band(c, 255) * a / 255, a }
	end
	local first, last = parts[1], parts[#parts]
	if not first or not last then return nil end
	local lo, hi = min(0, first[1]), max(1, last[1])
	local size = ceil((hi - lo) * count)
	local colors = memory.UInt32s(size)
	local i, from, to = 1, first, first
	for k = 0, size - 1 do
		local t = lo + (k + 0.5) / count
		while to and t >= to[1] do
			i, from = i + 1, to
			to = parts[i] or nil
		end
		if to and from ~= to and i > 1 then
			local f = (t - from[1]) / (to[1] - from[1])
			colors:set(k, pack(from[2] + (to[2] - from[2]) * f, from[3] + (to[3] - from[3]) * f, from[4] + (to[4] - from[4]) * f,
				from[5] + (to[5] - from[5]) * f))
		else
			colors:set(k, pack(from[2], from[3], from[4], from[5]))
		end
	end
	return { colors = colors, count = count, lo = lo, size = size, first = first[1], last = last[1] }
end

-- long: the length of a unit in device pixels.
function PaintRenderer:table(paint, stops, long)
	--: is(paint, Paint)
	--: is(stops, ColorStops)
	--: is(long, Number)
	--: returns(Optional(GradientColorTable))
	local count = 256
	while count < 8192 and count < 4 * long do count = count * 2 end
	local known = self.tables[paint]
	if known and known.count == count then return known end
	local t = colors_of(self.memory, stops, count)
	if t then self.tables[paint] = t end
	return t
end

-- Converts a position in the gradient to an index in t.colors.
local function index(t, at, repeats)
	--: is(t, GradientColorTable)
	--: returns(Number)
	if repeats then
		local span = t.last - t.first
		if span <= 0 then return t.size - 1 end
		local u = (at - t.first) / span
		at = t.first + (u - floor(u)) * span
	end
	return max(0, min(t.size - 1, floor((at - t.lo) * t.count)))
end

local LinearRows = {}
LinearRows.__index = LinearRows

function LinearRows:write_row(y, out, x0, x1)
	--: is(y, Number); is(out, Pixels); is(x0, Number); is(x1, Number)
	--: returns()
	local t, dx, repeats = self.t, self.dx, self.repeats
	local colors, from = t.colors, self.from + self.dy * (y + 0.5) + dx * 0.5
	-- The color doesn't change along the row.
	if abs(dx) * (x1 - x0) * t.count < 1e-6 then
		out:fill(x0, x1 - x0, colors:get(index(t, from + dx * x0, repeats)))
	elseif repeats then
		for x = x0, x1 - 1 do out:set(x, colors:get(index(t, from + dx * x, true))) end
	else
		local at, step, top = (from - t.lo) * t.count, dx * t.count, t.size - 1
		for x = x0, x1 - 1 do out:set(x, colors:get(max(0, min(top, floor(at + step * x))))) end
	end
end

--: extends(LinearRows, PaintRows)

local RadialRows = {}
RadialRows.__index = RadialRows

function RadialRows:write_row(y, out, x0, x1)
	--: is(y, Number); is(out, Pixels); is(x0, Number); is(x1, Number)
	--: returns()
	local t, by, repeats = self.t, self.by, self.repeats
	local colors = t.colors
	local u, v = by.a * 0.5 + by.c * (y + 0.5) + by.e, by.b * 0.5 + by.d * (y + 0.5) + by.f
	for x = x0, x1 - 1 do
		local p, q = u + by.a * x, v + by.b * x
		out:set(x, colors:get(index(t, sqrt(p * p + q * q), repeats)))
	end
end

--: extends(RadialRows, PaintRows)

local ConicRows = {}
ConicRows.__index = ConicRows

function ConicRows:write_row(y, out, x0, x1)
	--: is(y, Number); is(out, Pixels); is(x0, Number); is(x1, Number)
	--: returns()
	local t, by, angle = self.t, self.by, self.angle
	local colors = t.colors
	local u, v = by.a * 0.5 + by.c * (y + 0.5) + by.e, by.b * 0.5 + by.d * (y + 0.5) + by.f
	for x = x0, x1 - 1 do
		local turn = (atan2(u + by.a * x, -(v + by.b * x)) - angle) / (2 * pi)
		out:set(x, colors:get(index(t, turn - floor(turn), false)))
	end
end

--: extends(ConicRows, PaintRows)

-- Pictures ---------------------------------------------------------------------------------

-- A section in one direction: p0 to p1 of the box show u0 to u1 of the image, repeated `times` times.
--: ImageSection = { p0 = Number, p1 = Number, u0 = Number, u1 = Number, times = Number }

local function piece(p0, p1, u0, u1, times)
	local p = { p0 = p0, p1 = p1, u0 = u0, u1 = u1, times = times }
	--: is(p, ImageSection)
	return p
end

-- The sections in one direction. from, long: position and length of the box; size: of the image; first, last: the widths of
-- the cut-off ends in the image, wide_first, wide_last: in the box; scale: how much the middle is enlarged
-- if it's repeated.
local function pieces_of(from, long, size, first, last, wide_first, wide_last, scale)
	--: is(scale, Optional(Number))
	--: is(from, Number); is(long, Number); is(size, Number); is(first, Number); is(last, Number); is(wide_first, Number)
	--: is(wide_last, Number)
	--: returns(List(ImageSection))
	if first <= 0 then wide_first = 0 end
	if last <= 0 then wide_last = 0 end
	local fit = min(1, long / max(wide_first + wide_last, 1e-9))
	wide_first, wide_last = wide_first * fit, wide_last * fit
	local a, b = from + wide_first, from + long - wide_last
	local times = 1
	if scale and scale > 0 and size > first + last then times = max(1, floor((b - a) / ((size - first - last) * scale) + 0.5)) end
	local out = {}
	--: is(out, List(ImageSection))
	if wide_first > 0 and first > 0 then out[#out + 1] = piece(from, a, 0, first, 1) end
	if b > a and size > first + last then out[#out + 1] = piece(a, b, first, size - last, times) end
	if wide_last > 0 and last > 0 then out[#out + 1] = piece(b, from + long, size - last, size, 1) end
	return out
end

-- For sections with more pixels than the device: the reduced number of pixels, and the new position of each section.
-- scale: device pixels per unit of the box.
local function shrunk(pieces, scale)
	--: is(pieces, List(ImageSection))
	--: is(scale, Number)
	--: returns(List(ImageSection), Boolean, Number)
	local cells, changed, at = {}, false, 0
	--: is(cells, List(ImageSection))
	for i, p in ipairs(pieces) do
		local had = p.u1 - p.u0
		local wanted = max(1, ceil((p.p1 - p.p0) / p.times * scale - 1e-6))
		local n = min(had, wanted)
		if n < had then changed = true end
		cells[i] = piece(p.u0, p.u1, at, at + n, 1)
		at = at + n
	end
	return cells, changed, at
end

-- Each new pixel is the mean of the area it covers.
local function resized(memory, image, across, w, down, h)
	--: is(memory, memories.Memory)
	--: is(image, pixel_images.PixelImage)
	--: is(across, List(ImageSection))
	--: is(down, List(ImageSection))
	--: is(w, Number); is(h, Number)
	--: returns(pixel_images.PixelImage)
	-- First horizontally, then vertically.
	local wide, src = memory.Floats(4 * w * image.height), image.pixels
	for _, c in ipairs(across) do
		local step = (c.p1 - c.p0) / (c.u1 - c.u0)
		for k = 0, c.u1 - c.u0 - 1 do
			local from, to = c.p0 + k * step, c.p0 + (k + 1) * step
			for y = 0, image.height - 1 do
				local a, r, g, b = 0, 0, 0, 0
				for x = floor(from), min(image.width, ceil(to - 1e-9)) - 1 do
					local part, p = (min(x + 1, to) - max(x, from)) / step, src:get(y * image.width + x)
					a, r = a + rshift(p, 24) * part, r + band(rshift(p, 16), 255) * part
					g, b = g + band(rshift(p, 8), 255) * part, b + band(p, 255) * part
				end
				local o = 4 * (y * w + c.u0 + k)
				wide:set(o, r) wide:set(o + 1, g) wide:set(o + 2, b) wide:set(o + 3, a)
			end
		end
	end
	local px = memory.UInt32s(w * h)
	for _, c in ipairs(down) do
		local step = (c.p1 - c.p0) / (c.u1 - c.u0)
		for k = 0, c.u1 - c.u0 - 1 do
			local from, to = c.p0 + k * step, c.p0 + (k + 1) * step
			for x = 0, w - 1 do
				local a, r, g, b = 0, 0, 0, 0
				for y = floor(from), min(image.height, ceil(to - 1e-9)) - 1 do
					local part, o = (min(y + 1, to) - max(y, from)) / step, 4 * (y * w + x)
					r, g = r + wide:get(o) * part, g + wide:get(o + 1) * part
					b, a = b + wide:get(o + 2) * part, a + wide:get(o + 3) * part
				end
				px:set((c.u0 + k) * w + x, pack(r, g, b, a))
			end
		end
	end
	return { pixels = px, width = w, height = h }
end

-- The number of sizes that are cached per image.
local SIZES = 6
--: CachedImageSizes = List({ String, pixel_images.PixelImage })

function PaintRenderer:smaller(image, across, w, down, h)
	--: is(image, pixel_images.PixelImage)
	--: is(across, List(ImageSection))
	--: is(down, List(ImageSection))
	--: is(w, Number); is(h, Number)
	--: returns(pixel_images.PixelImage)
	local name = {}
	for _, list in ipairs({ across, down }) do
		for _, c in ipairs(list) do name[#name + 1] = c.p0 .. "," .. c.p1 .. "," .. c.u1 end
		name[#name + 1] = "/"
	end
	local key, sizes = table.concat(name, " "), self.sizes[image] or {}
	--: is(sizes, CachedImageSizes)
	for _, s in ipairs(sizes) do
		if s[1] == key then return s[2] end
	end
	local new = resized(self.memory, image, across, w, down, h)
	table.insert(sizes, 1, { key, new })
	sizes[SIZES + 1] = nil
	self.sizes[image] = sizes
	return new
end

-- Converts position p in the box to the image: the two pixels it lies between, and the
-- distance from the first one, in 256ths. again: whether the image repeats outside of the box.
local function find(pieces, p, again)
	--: is(pieces, List(ImageSection))
	--: is(again, Boolean)
	--: is(p, Number)
	--: returns(Number, Number, Number)
	local first, last = pieces[1], pieces[#pieces]
	if not first or not last then return 0, 0, 0 end
	if again then
		local long = last.p1 - first.p0
		p = p - floor((p - first.p0) / long) * long
	end
	local at = first
	for _, c in ipairs(pieces) do
		if p >= c.p0 then at = c end
	end
	local size = at.u1 - at.u0
	local u = (p - at.p0) / (at.p1 - at.p0) * at.times
	-- Sections that repeat within a frame have sharp ends, as in browsers.
	local wraps = again and #pieces == 1
	if at.times > 1 then u = u - max(0, min(at.times - 1, floor(u))) end
	u = u * size - 0.5
	-- Because of rounding, the center of a pixel may not be exactly a whole number.
	local near = floor(u + 0.5)
	if abs(u - near) < 1e-6 then u = near end
	local i = floor(u)
	local f, j = floor((u - i) * 256 + 0.5), i + 1
	if wraps then
		i, j = i % size, j % size
	else
		i, j = max(0, min(size - 1, i)), max(0, min(size - 1, j))
	end
	return at.u0 + i, at.u0 + j, f
end

-- Interpolates between four pixels; fu, fv in 256ths.
local function mix(p, q, r, s, fu, fv)
	local d = rshift(fu * fv + 128, 8)
	local b, c = fu - d, fv - d
	local a = 256 - fu - c
	local rb = band(p, 0xff00ff) * a + band(q, 0xff00ff) * b + band(r, 0xff00ff) * c + band(s, 0xff00ff) * d + 0x800080
	local ag = band(rshift(p, 8), 0xff00ff) * a + band(rshift(q, 8), 0xff00ff) * b + band(rshift(r, 8), 0xff00ff) * c
		+ band(rshift(s, 8), 0xff00ff) * d + 0x800080
	return bor(band(rshift(rb, 8), 0xff00ff), band(ag, 0xff00ff00))
end

-- A picture that is parallel to the device's axes. The source columns of each pixel are
-- the same in every row.
local AxisAlignedImageRows = {}
AxisAlignedImageRows.__index = AxisAlignedImageRows

function AxisAlignedImageRows:write_row(y, out, x0, x1)
	--: is(y, Number); is(out, Pixels); is(x0, Number); is(x1, Number)
	--: returns()
	local by, image, left, right, part = self.by, self.image, self.left, self.right, self.part
	local px, w, base = image.pixels, image.width, self.x0
	local i, j, fv = find(self.down, by.d * (y + 0.5) + by.f, self.again)
	local o, q = i * w, j * w
	if fv == 0 and self.sharp then
		for x = x0, x1 - 1 do out:set(x, px:get(o + left:get(x - base))) end
	else
		for x = x0, x1 - 1 do
			local a, b = left:get(x - base), right:get(x - base)
			out:set(x, mix(px:get(o + a), px:get(o + b), px:get(q + a), px:get(q + b), part:get(x - base), fv))
		end
	end
end

--: extends(AxisAlignedImageRows, PaintRows)

local TransformedImageRows = {}
TransformedImageRows.__index = TransformedImageRows

function TransformedImageRows:write_row(y, out, x0, x1)
	--: is(y, Number); is(out, Pixels); is(x0, Number); is(x1, Number)
	--: returns()
	local by, image, across, down, again = self.by, self.image, self.across, self.down, self.again
	local px, w = image.pixels, image.width
	local u, v = by.a * 0.5 + by.c * (y + 0.5) + by.e, by.b * 0.5 + by.d * (y + 0.5) + by.f
	local p, q = across[1], down[1]
	if p and q and #across == 1 and #down == 1 then
		-- The same as find, for the whole image.
		local du, dv, h = p.u1 / (p.p1 - p.p0), q.u1 / (q.p1 - q.p0), image.height
		u, v = (u - p.p0) * du - 0.5, (v - q.p0) * dv - 0.5
		du, dv = by.a * du, by.b * dv
		for x = x0, x1 - 1 do
			local s, t = u + du * x, v + dv * x
			local a, i = floor(s), floor(t)
			local fu, fv = floor((s - a) * 256 + 0.5), floor((t - i) * 256 + 0.5)
			local b, j = a + 1, i + 1
			if again then
				a, b, i, j = a % w, b % w, i % h, j % h
			else
				a, b, i, j = max(0, min(w - 1, a)), max(0, min(w - 1, b)), max(0, min(h - 1, i)), max(0, min(h - 1, j))
			end
			out:set(x, mix(px:get(i * w + a), px:get(i * w + b), px:get(j * w + a), px:get(j * w + b), fu, fv))
		end
		return
	end
	for x = x0, x1 - 1 do
		local a, b, fu = find(across, u + by.a * x, again)
		local i, j, fv = find(down, v + by.b * x, again)
		out:set(x, mix(px:get(i * w + a), px:get(i * w + b), px:get(j * w + a), px:get(j * w + b), fu, fv))
	end
end

--: extends(TransformedImageRows, PaintRows)

-- The picture, reduced to the size at which it's drawn if that is smaller, and its sections.
function PaintRenderer:laid(p, by)
	--: is(p, ImagePaint)
	--: is(by, Affine)
	--: returns(Optional(ImagePlan))
	local image, cut, sides = p.image, p.nine_slice_insets or {}, p.nine_slice_border_widths or {}
	local top, right, bottom, left = cut[1] or 0, cut[2] or 0, cut[3] or 0, cut[4] or 0
	local wt, wr, wb, wl = sides[1] or 0, sides[2] or 0, sides[3] or 0, sides[4] or 0
	-- Backgrounds 3, 6.2: the part between the corners is scaled like the edge that it
	-- belongs to.
	local whole = top + right + bottom + left == 0
	local across_by = p.is_tiled and not whole and (top > 0 and wt / top or bottom > 0 and wb / bottom or 1) or nil
	local down_by = p.is_tiled and not whole and (left > 0 and wl / left or right > 0 and wr / right or 1) or nil
	local across = pieces_of(p.x, p.width, image.width, left, right, wl, wr, across_by)
	local down = pieces_of(p.y, p.height, image.height, top, bottom, wt, wb, down_by)
	-- by maps from the device to the picture, so the lengths of its columns are the size of a device pixel.
	local det = abs(by.a * by.d - by.b * by.c)
	local cells, fewer, w = shrunk(across, sqrt(by.c * by.c + by.d * by.d) / det)
	local rows, lower, h = shrunk(down, sqrt(by.a * by.a + by.b * by.b) / det)
	if w == 0 or h == 0 then return nil end
	if fewer or lower then
		image = self:smaller(image, cells, w, rows, h)
		for i, c in ipairs(cells) do
			local a = across[i]
			if a then across[i] = piece(a.p0, a.p1, c.u0, c.u1, a.times) end
		end
		for i, c in ipairs(rows) do
			local a = down[i]
			if a then down[i] = piece(a.p0, a.p1, c.u0, c.u1, a.times) end
		end
	end
	local again = p.is_tiled and whole or false
	return { discriminator = "picture", by = by, image = image, across = across, down = down, again = again }
end

local function picture_rows(memory, laid, x0, x1)
	--: is(memory, memories.Memory)
	--: is(laid, ImagePlan)
	--: is(x0, Number); is(x1, Number)
	--: returns(PaintRows)
	local by, image, across, down, again = laid.by, laid.image, laid.across, laid.down, laid.again
	if by.b ~= 0 or by.c ~= 0 then
		return setmetatable({ by = by, image = image, across = across, down = down, again = again }, TransformedImageRows)
	end
	local n = max(1, x1 - x0)
	local lefts, rights, part, sharp = memory.Int32s(n), memory.Int32s(n), memory.Int32s(n), true
	for x = 0, n - 1 do
		local i, j, f = find(across, by.a * (x0 + x + 0.5) + by.e, again)
		lefts:set(x, i) rights:set(x, j) part:set(x, f)
		if f ~= 0 then sharp = false end
	end
	return setmetatable({ by = by, image = image, down = down, again = again, left = lefts, right = rights, part = part, sharp = sharp,
		x0 = x0 }, AxisAlignedImageRows)
end

-- The paint in the form of draw.resampled_image, or nil if this file draws it.
local function of_scaled(p)
	--: is(p, ImagePaint)
	--: returns(Optional(scaled.ScaledImagePaint))
	if not p.scaling or p.is_tiled or p.nine_slice_insets then return nil end
	return { discriminator = "picture", image = p.image, x = p.x, y = p.y, width = p.width, height = p.height, scaling = p.scaling }
end

-- The converted picture has the size at which it's drawn. x, y: its place, in device pixels
--: UnscaledImagePlan = { discriminator = "placed", image = pixel_images.PixelImage, x = Number, y = Number }
-- The paint with the converted picture, and if that has the size at which it's drawn, its place in device pixels.
--: ConvertVideoFrame = Function({ Number, Number }, { pixel_images.PixelImage })
local function of_planes(p, by, where, convert)
	--: is(p, VideoFramePaint); is(by, Affine); is(where, Where); is(convert, ConvertVideoFrame)
	--: returns(Optional(scaled.ScaledImagePaint), Optional(Number), Optional(Number))
	if p.width <= 0 or p.height <= 0 then return nil end
	local scaling, is_across = p.scaling or scalings.linear, p.planes.clockwise_quarter_turns % 2 == 1
	local width, height = is_across and p.planes.height or p.planes.width, is_across and p.planes.width or p.planes.height
	-- Pixels of the film per screen pixel.
	local across, down = sqrt(by.a * by.a + by.c * by.c) * width / p.width, sqrt(by.b * by.b + by.d * by.d) * height / p.height
	local w, h, left, top = 0, 0, nil, 0 --: is(left, Optional(Number))
	w, h = planes.calculate_converted_size(p.planes, min(across, down) / 2 ^ scaling.source_oversampling_log2)
	-- As large as on the screen at once, if the conversion averages as this scaling does. Not while the size changes all the time.
	if scaling == scalings.linear and not where.is_content_resizing_or_rotating and by.a > 0 and by.d > 0 and by.b == 0 and by.c == 0 and min(across, down) >= 1 and max(across, down) <= planes.MAX_AVERAGED_PIXELS then
		local x, y, own_w, own_h = (p.x - by.e) / by.a, (p.y - by.f) / by.d, p.width / by.a, p.height / by.d
		local is_whole = true
		for _, v in ipairs({ x, y, own_w, own_h }) do is_whole = is_whole and abs(v - floor(v + 0.5)) < 1e-6 end
		if is_whole then w, h, left, top = floor(own_w + 0.5), floor(own_h + 0.5), floor(x + 0.5), floor(y + 0.5) end
	end
	return { discriminator = "picture", image = convert(w, h), x = p.x, y = p.y, width = p.width, height = p.height, scaling = scaling, has_unreadable_pixels = true }, left, top
end

function PaintRenderer:plan_planes(p, by, where, convert)
	--: is(p, VideoFramePaint); is(by, Affine); is(where, Where)
	--: is(convert, ConvertVideoFrame)
	--: returns(Optional(OneOf(Scaled, UnscaledImagePlan)))
	local whole, x, y = of_planes(p, by, where, convert)
	if whole and x and y then return { discriminator = "placed", image = whole.image, x = x, y = y } end
	return whole and self.scaler:plan(whole, by, where) or nil
end

-- Converted by the processor.
function PaintRenderer:converted(p, by, where)
	--: is(p, VideoFramePaint); is(by, Affine); is(where, Where)
	--: returns(Optional(scaled.ScaledImagePaint))
	local whole = of_planes(p, by, where, function(w, h)
		local known = self.films[p.planes]
		if known and known.width == w and known.height == h then return known end
		local image = planes.convert_to_image(self.memory, p.planes, w, h)
		self.films[p.planes] = image
		return image
	end)
	return whole
end

-- The parameters of a paint, for callers that calculate its rows themselves; nil if nothing is visible. by, where: as in rows
function PaintRenderer:plan(p, by, where)
	--: is(p, Paint)
	--: is(by, Affine)
	--: is(where, Where)
	--: returns(Optional(PaintPlan))
	if p.discriminator == "steps" then return self.scaler:plan(p, by, where) end
	if p.discriminator == "planes" then
		local film = self:converted(p, by, where)
		return film and self.scaler:plan(film, by, where) or nil
	end
	local whole = p.discriminator == "picture" and of_scaled(p)
	if whole then return self.scaler:plan(whole, by, where) end
	-- The approximate scale from the paint's units to device pixels.
	local scale = 1 / sqrt(max(1e-12, abs(by.a * by.d - by.b * by.c)))
	if p.discriminator == "linear" then
		local dx, dy = p.x1 - p.x0, p.y1 - p.y0
		local long = dx * dx + dy * dy
		local t = self:table(p, p.color_stops, sqrt(long) * scale)
		if not t then return nil end
		-- If the length is 0, everything has the last color (Images 3, 3.4.3).
		if long == 0 then dx, dy, long = 0, 0, 1 end
		local from = p.x1 == p.x0 and p.y1 == p.y0 and 1e9 or ((by.e - p.x0) * dx + (by.f - p.y0) * dy) / long
		return { discriminator = "linear", t = t, from = from, dx = (by.a * dx + by.b * dy) / long, dy = (by.c * dx + by.d * dy) / long,
			repeats = p.is_repeating or false }
	elseif p.discriminator == "radial" then
		local rx, ry = max(1e-6, p.rx), max(1e-6, p.ry)
		local t = self:table(p, p.color_stops, max(rx, ry) * scale)
		if not t then return nil end
		return { discriminator = "radial", t = t, by = { a = by.a / rx, b = by.b / ry, c = by.c / rx, d = by.d / ry, e = (by.e - p.x) / rx,
			f = (by.f - p.y) / ry }, repeats = p.is_repeating or false }
	elseif p.discriminator == "conic" then
		local t = self:table(p, p.color_stops, 2000)
		if not t then return nil end
		return { discriminator = "conic", t = t, by = { a = by.a, b = by.b, c = by.c, d = by.d, e = by.e - p.x, f = by.f - p.y }, angle = p.angle }
	else
		if p.width <= 0 or p.height <= 0 or p.image.width <= 0 or p.image.height <= 0 then return nil end
		return self:laid(p, by)
	end
end

function PaintRenderer:rows(p, by, where)
	--: is(p, Paint)
	--: is(by, Affine)
	--: is(where, Where)
	--: returns(Optional(PaintRows))
	if p.discriminator == "steps" then return self.scaler:rows(p, by, where) end
	if p.discriminator == "planes" then
		local film = self:converted(p, by, where)
		return film and self.scaler:rows(film, by, where) or nil
	end
	local whole = p.discriminator == "picture" and of_scaled(p)
	if whole then return self.scaler:rows(whole, by, where) end
	local plan = self:plan(p, by, where)
	if not plan or plan.discriminator == "scaled" then return nil end
	if plan.discriminator == "linear" then 
		return setmetatable({ t = plan.t, from = plan.from, dx = plan.dx, dy = plan.dy, repeats = plan.repeats }, LinearRows)
	end
	if plan.discriminator == "radial" then return setmetatable({ t = plan.t, by = plan.by, repeats = plan.repeats }, RadialRows) end
	if plan.discriminator == "conic" then return setmetatable({ t = plan.t, by = plan.by, angle = plan.angle }, ConicRows) end
	return picture_rows(self.memory, plan, where.x0, where.x1)
end

local M = {}

function M.new(memory)
	--: is(memory, memories.Memory)
	--: returns(PaintRenderer)
	local tables, sizes = weak_map(), weak_map()
	--: is(tables, Map(Paint, GradientColorTable))
	--: is(sizes, Map(pixel_images.PixelImage, CachedImageSizes))
	local films = weak_map() --: is(films, Map(planes.VideoFramePlanes, pixel_images.PixelImage))
	return setmetatable({ memory = memory, films = films, tables = tables, sizes = sizes, scaler = scaled.new(memory) }, PaintRenderer)
end

return M
