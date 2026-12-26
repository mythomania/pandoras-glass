-- What a shape is filled with: gradients and pictures, as rows of pixels.
--
--   paint.new(memory) -> paints
--   paints:rows(paint, by, where) -> source, or nil for nothing; by: from device pixels to the
--     coordinates that paint is in; where: draw.scaled's, within which rows are asked for
--   source:row(y, out, x0, x1): out[x] for the pixels [x0, x1) of row y,
--     premultiplied 0xAARRGGBB
--   paints:plan(paint, by, where): the same in numbers, for who calculates the rows in another way
--
-- A paint is a table that nobody changes any more:
--   { kind = "linear", x0, y0, x1, y1, stops, repeats }: from one point to the other
--   { kind = "radial", x, y, rx, ry, stops, repeats }: from the middle to the ellipse
--   { kind = "conic", x, y, angle, stops }: around the middle, clockwise from angle, which
--     is 0 upward
--     stops: { { at, color }, ... }, at from 0 to 1 along it and never falling,
--       colors 0xAARRGGBB; repeats: from the last to the first, again and again
--   { kind = "picture", image, x, y, w, h, tiled, cut, sides }: image { px, w, h }
--     (premultiplied) lies in that box, and with tiled beside it on all sides again.
--     cut: { top, right, bottom, left }, how many of the image's pixels belong to its
--     edges; sides, in the same order, how wide those are here. Corners keep
--     their form, the rest is stretched, or with tiled repeated as
--     often as it fits in whole pieces. An edge without a pixel has no width.
--     scaling (draw.scaling): how it's made larger and smaller. Not for one that is
--     tiled or cut
--   { kind = "steps", of, number, x, y, w, h, seen, scaling }: one that is there in steps
--     and tiles, as draw.scaled has it. Which of them are needed is found out when it's
--     drawn, so it needs no other list to be zoomed
--
-- Colors are mixed premultiplied and in sRGB as they are, as CSS has it (Images 3,
-- 3.4.2).
local bit = require("bit")
local harfbuzz = require("text.harfbuzz")
local memories = require("bind.memory")
local scaled = require("draw.scaled")
local scalings = require("draw.scaling")

local band, bor, rshift, lshift = bit.band, bit.bor, bit.rshift, bit.lshift
local floor, ceil, min, max, sqrt, atan2, abs, pi = math.floor, math.ceil, math.min, math.max, math.sqrt, math.atan2, math.abs, math.pi

--: local Affine = harfbuzz.Affine
--: local Pixels = memories.UInt32s
--: Image = { px = Pixels, w = Number, h = Number }
--: Stops = List({ Number, Number })
--: Linear = { kind = "linear", x0 = Number, y0 = Number, x1 = Number, y1 = Number, stops = Stops, repeats = Optional(Boolean) }
--: Radial = { kind = "radial", x = Number, y = Number, rx = Number, ry = Number, stops = Stops, repeats = Optional(Boolean) }
--: Conic = { kind = "conic", x = Number, y = Number, angle = Number, stops = Stops }
--: Picture = { kind = "picture", image = Image, x = Number, y = Number, w = Number, h = Number, tiled = Optional(Boolean), cut = Optional(List(Number)), sides = Optional(List(Number)), scaling = Optional(scalings.Scaling) }
--: local Stepped = scaled.Stepped
--: Paint = OneOf(Linear, Radial, Conic, Picture, Stepped)
--: Source = { row = Method({ Number, Pixels, Number, Number }, {}) }
-- What rows are calculated from. across, down: the pieces of both sides, see below. image: already as large as it's drawn, if
-- that's smaller
--: IsLinear = { kind = "linear", t = Table, from = Number, dx = Number, dy = Number, repeats = Boolean }
--: IsRadial = { kind = "radial", t = Table, by = Affine, repeats = Boolean }
--: IsConic = { kind = "conic", t = Table, by = Affine, angle = Number }
--: Laid = { kind = "picture", by = Affine, image = Image, across = List(Piece), down = List(Piece), again = Boolean }
--: local Scaled = scaled.Plan
--: Plan = OneOf(IsLinear, IsRadial, IsConic, Laid, Scaled)
--: local Where = scaled.Where
--: extends(Image, scaled.Image)

--: extends(scaled.Moving, Source); extends(scaled.Cells, Source)

local Paints = {}
Paints.__index = Paints

-- Gradients -----------------------------------------------------------------------------

-- at: the colors from lo to hi in equal steps, `count` a unit; first, last: what repeats, if
-- it does.
--: Table = { colors = Pixels, count = Number, lo = Number, size = Number, first = Number, last = Number }

local function pack(r, g, b, a)
	return bor(lshift(floor(a + 0.5), 24), lshift(floor(r + 0.5), 16), lshift(floor(g + 0.5), 8), floor(b + 0.5))
end

-- count: how many colors for each unit of the way.
local function colors_of(memory, stops, count)
	--: is(memory, memories.Memory)
	--: is(stops, Stops)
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
--: is_function(colors_of, { memories.Memory, Stops, Number }, { Optional(Table) })

-- long: how many device pixels a unit is long.
function Paints:table(paint, stops, long)
	--: is(paint, Paint)
	--: is(stops, Stops)
	local count = 256
	while count < 8192 and count < 4 * long do count = count * 2 end
	local known = self.tables[paint]
	if known and known.count == count then return known end
	local t = colors_of(self.memory, stops, count)
	if t then self.tables[paint] = t end
	return t
end
--: is_function(Paints.table, { Paints, Paint, Stops, Number }, { Optional(Table) })

-- Turns the places along the way that out was given room for into colors.
local function index(t, at, repeats)
	--: is(t, Table)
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

function LinearRows:row(y, out, x0, x1)
	--: is(out, Pixels)
	local t, dx, repeats = self.t, self.dx, self.repeats
	local colors, from = t.colors, self.from + self.dy * (y + 0.5) + dx * 0.5
	-- Along a row without a change, one color.
	if abs(dx) * (x1 - x0) * t.count < 1e-6 then
		out:fill(x0, x1 - x0, colors:get(index(t, from + dx * x0, repeats)))
	elseif repeats then
		for x = x0, x1 - 1 do out:set(x, colors:get(index(t, from + dx * x, true))) end
	else
		local at, step, top = (from - t.lo) * t.count, dx * t.count, t.size - 1
		for x = x0, x1 - 1 do out:set(x, colors:get(max(0, min(top, floor(at + step * x))))) end
	end
end

--: extends(LinearRows, Source)

local RadialRows = {}
RadialRows.__index = RadialRows

function RadialRows:row(y, out, x0, x1)
	--: is(out, Pixels)
	local t, by, repeats = self.t, self.by, self.repeats
	local colors = t.colors
	local u, v = by.a * 0.5 + by.c * (y + 0.5) + by.e, by.b * 0.5 + by.d * (y + 0.5) + by.f
	for x = x0, x1 - 1 do
		local p, q = u + by.a * x, v + by.b * x
		out:set(x, colors:get(index(t, sqrt(p * p + q * q), repeats)))
	end
end

--: extends(RadialRows, Source)

local ConicRows = {}
ConicRows.__index = ConicRows

function ConicRows:row(y, out, x0, x1)
	--: is(out, Pixels)
	local t, by, angle = self.t, self.by, self.angle
	local colors = t.colors
	local u, v = by.a * 0.5 + by.c * (y + 0.5) + by.e, by.b * 0.5 + by.d * (y + 0.5) + by.f
	for x = x0, x1 - 1 do
		local turn = (atan2(u + by.a * x, -(v + by.b * x)) - angle) / (2 * pi)
		out:set(x, colors:get(index(t, turn - floor(turn), false)))
	end
end

--: extends(ConicRows, Source)

-- Pictures ---------------------------------------------------------------------------------

-- A stretch of one side of the box: from p0 to p1 there, u0 to u1 of the image, `times` times.
--: Piece = { p0 = Number, p1 = Number, u0 = Number, u1 = Number, times = Number }

local function piece(p0, p1, u0, u1, times)
	local p = { p0 = p0, p1 = p1, u0 = u0, u1 = u1, times = times }
	--: is(p, Piece)
	return p
end

-- The pieces along one side. from, long: the box's; size: the image's; first, last: what
-- is cut off at both ends, and how wide it is here; scale: how much larger the pieces
-- between are drawn, if they're repeated.
local function pieces_of(from, long, size, first, last, wide_first, wide_last, scale)
	--: is(scale, Optional(Number))
	if first <= 0 then wide_first = 0 end
	if last <= 0 then wide_last = 0 end
	local fit = min(1, long / max(wide_first + wide_last, 1e-9))
	wide_first, wide_last = wide_first * fit, wide_last * fit
	local a, b = from + wide_first, from + long - wide_last
	local times = 1
	if scale and scale > 0 and size > first + last then times = max(1, floor((b - a) / ((size - first - last) * scale) + 0.5)) end
	local out = {}
	--: is(out, List(Piece))
	if wide_first > 0 and first > 0 then out[#out + 1] = piece(from, a, 0, first, 1) end
	if b > a and size > first + last then out[#out + 1] = piece(a, b, first, size - last, times) end
	if wide_last > 0 and last > 0 then out[#out + 1] = piece(b, from + long, size - last, size, 1) end
	return out
end
--: is_function(pieces_of, { Number, Number, Number, Number, Number, Number, Number, Optional(Number) }, { List(Piece) })

-- For pieces whose pixels are smaller than the device's, how many are left of them; and where each begins then.
-- scale: device pixels in a unit of the box.
local function shrunk(pieces, scale)
	--: is(pieces, List(Piece))
	local cells, changed, at = {}, false, 0
	--: is(cells, List(Piece))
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
--: is_function(shrunk, { List(Piece), Number }, { List(Piece), Boolean, Number })

-- Each new pixel is the mean of the area it stands for.
local function resized(memory, image, across, w, down, h)
	--: is(memory, memories.Memory)
	--: is(image, Image)
	--: is(across, List(Piece))
	--: is(down, List(Piece))
	-- First along the rows, then down.
	local wide, src = memory.Floats(4 * w * image.h), image.px
	for _, c in ipairs(across) do
		local step = (c.p1 - c.p0) / (c.u1 - c.u0)
		for k = 0, c.u1 - c.u0 - 1 do
			local from, to = c.p0 + k * step, c.p0 + (k + 1) * step
			for y = 0, image.h - 1 do
				local a, r, g, b = 0, 0, 0, 0
				for x = floor(from), min(image.w, ceil(to - 1e-9)) - 1 do
					local part, p = (min(x + 1, to) - max(x, from)) / step, src:get(y * image.w + x)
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
				for y = floor(from), min(image.h, ceil(to - 1e-9)) - 1 do
					local part, o = (min(y + 1, to) - max(y, from)) / step, 4 * (y * w + x)
					r, g = r + wide:get(o) * part, g + wide:get(o + 1) * part
					b, a = b + wide:get(o + 2) * part, a + wide:get(o + 3) * part
				end
				px:set((c.u0 + k) * w + x, pack(r, g, b, a))
			end
		end
	end
	return { px = px, w = w, h = h }
end
--: is_function(resized, { memories.Memory, Image, List(Piece), Number, List(Piece), Number }, { Image })

-- How many sizes of one image are kept.
local SIZES = 6
--: Sizes = List({ String, Image })

function Paints:smaller(image, across, w, down, h)
	--: is(image, Image)
	--: is(across, List(Piece))
	--: is(down, List(Piece))
	local name = {}
	for _, list in ipairs({ across, down }) do
		for _, c in ipairs(list) do name[#name + 1] = c.p0 .. "," .. c.p1 .. "," .. c.u1 end
		name[#name + 1] = "/"
	end
	local key, sizes = table.concat(name, " "), self.sizes[image]
	if not sizes then
		local list = {}
		--: is(list, Sizes)
		sizes = list
		self.sizes[image] = list
	end
	for _, s in ipairs(sizes) do
		if s[1] == key then return s[2] end
	end
	local new = resized(self.memory, image, across, w, down, h)
	table.insert(sizes, 1, { key, new })
	sizes[SIZES + 1] = nil
	return new
end
--: is_function(Paints.smaller, { Paints, Image, List(Piece), Number, List(Piece), Number }, { Image })

-- Where along the image place p of the box lies: the two pixels it is between, and how
-- far it is from the first to the second, in 256ths. again: beyond the box it starts anew.
local function find(pieces, p, again)
	--: is(pieces, List(Piece))
	--: is(again, Boolean)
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
	-- Pieces that repeat within a frame end sharp, as browsers draw them.
	local wraps = again and #pieces == 1
	if at.times > 1 then u = u - max(0, min(at.times - 1, floor(u))) end
	u = u * size - 0.5
	-- The middle of a pixel may miss a whole number by a rounding.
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
--: is_function(find, { List(Piece), Number, Boolean }, { Number, Number, Number })

-- Between four pixels; fu, fv in 256ths.
local function mix(p, q, r, s, fu, fv)
	local d = rshift(fu * fv + 128, 8)
	local b, c = fu - d, fv - d
	local a = 256 - fu - c
	local rb = band(p, 0xff00ff) * a + band(q, 0xff00ff) * b + band(r, 0xff00ff) * c + band(s, 0xff00ff) * d + 0x800080
	local ag = band(rshift(p, 8), 0xff00ff) * a + band(rshift(q, 8), 0xff00ff) * b + band(rshift(r, 8), 0xff00ff) * c
		+ band(rshift(s, 8), 0xff00ff) * d + 0x800080
	return bor(band(rshift(rb, 8), 0xff00ff), band(ag, 0xff00ff00))
end

-- A picture whose sides lie along the device's: which columns each pixel lies between is
-- the same in every row.
local StraightRows = {}
StraightRows.__index = StraightRows

function StraightRows:row(y, out, x0, x1)
	--: is(out, Pixels)
	local by, image, left, right, part = self.by, self.image, self.left, self.right, self.part
	local px, w, base = image.px, image.w, self.x0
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

--: extends(StraightRows, Source)

local BentRows = {}
BentRows.__index = BentRows

function BentRows:row(y, out, x0, x1)
	--: is(out, Pixels)
	local by, image, across, down, again = self.by, self.image, self.across, self.down, self.again
	local px, w = image.px, image.w
	local u, v = by.a * 0.5 + by.c * (y + 0.5) + by.e, by.b * 0.5 + by.d * (y + 0.5) + by.f
	local p, q = across[1], down[1]
	if p and q and #across == 1 and #down == 1 then
		-- What find says, for the whole image.
		local du, dv, h = p.u1 / (p.p1 - p.p0), q.u1 / (q.p1 - q.p0), image.h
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

--: extends(BentRows, Source)

-- A picture as large as it's drawn, and its pieces.
function Paints:laid(p, by)
	--: is(p, Picture)
	--: is(by, Affine)
	local image, cut, sides = p.image, p.cut or {}, p.sides or {}
	local top, right, bottom, left = cut[1] or 0, cut[2] or 0, cut[3] or 0, cut[4] or 0
	local wt, wr, wb, wl = sides[1] or 0, sides[2] or 0, sides[3] or 0, sides[4] or 0
	-- Backgrounds 3, 6.2: what lies between the corners is scaled as the edge that it
	-- belongs to.
	local whole = top + right + bottom + left == 0
	local across_by = p.tiled and not whole and (top > 0 and wt / top or bottom > 0 and wb / bottom or 1) or nil
	local down_by = p.tiled and not whole and (left > 0 and wl / left or right > 0 and wr / right or 1) or nil
	local across = pieces_of(p.x, p.w, image.w, left, right, wl, wr, across_by)
	local down = pieces_of(p.y, p.h, image.h, top, bottom, wt, wb, down_by)
	-- by goes from the device to the picture, so its columns' lengths are what a pixel is wide there.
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
	local again = p.tiled and whole or false
	return { kind = "picture", by = by, image = image, across = across, down = down, again = again }
end
--: is_function(Paints.laid, { Paints, Picture, Affine }, { Optional(Laid) })

local function picture_rows(memory, laid, x0, x1)
	--: is(memory, memories.Memory)
	--: is(laid, Laid)
	local by, image, across, down, again = laid.by, laid.image, laid.across, laid.down, laid.again
	if by.b ~= 0 or by.c ~= 0 then
		return setmetatable({ by = by, image = image, across = across, down = down, again = again }, BentRows)
	end
	local n = max(1, x1 - x0)
	local lefts, rights, part, sharp = memory.Int32s(n), memory.Int32s(n), memory.Int32s(n), true
	for x = 0, n - 1 do
		local i, j, f = find(across, by.a * (x0 + x + 0.5) + by.e, again)
		lefts:set(x, i) rights:set(x, j) part:set(x, f)
		if f ~= 0 then sharp = false end
	end
	return setmetatable({ by = by, image = image, down = down, again = again, left = lefts, right = rights, part = part, sharp = sharp,
		x0 = x0 }, StraightRows)
end
--: is_function(picture_rows, { memories.Memory, Laid, Number, Number }, { Source })

-- As draw.scaled has it, or nil if it's drawn here.
local function of_scaled(p)
	--: is(p, Picture)
	if not p.scaling or p.tiled or p.cut then return nil end
	return { kind = "picture", image = p.image, x = p.x, y = p.y, w = p.w, h = p.h, scaling = p.scaling }
end
--: is_function(of_scaled, { Picture }, { Optional(scaled.Whole) })

-- A paint in numbers, for who calculates its rows; nil if nothing is to be seen of it. by, where: as for rows
function Paints:plan(p, by, where)
	--: is(p, Paint)
	--: is(by, Affine)
	--: is(where, Where)
	if p.kind == "steps" then return self.scaler:plan(p, by, where) end
	local whole = p.kind == "picture" and of_scaled(p)
	if whole then return self.scaler:plan(whole, by, where) end
	-- How much longer the device's pixels make a length there, about.
	local scale = 1 / sqrt(max(1e-12, abs(by.a * by.d - by.b * by.c)))
	if p.kind == "linear" then
		local dx, dy = p.x1 - p.x0, p.y1 - p.y0
		local long = dx * dx + dy * dy
		local t = self:table(p, p.stops, sqrt(long) * scale)
		if not t then return nil end
		-- Without a length all of it lies after the last color (Images 3, 3.4.3).
		if long == 0 then dx, dy, long = 0, 0, 1 end
		local from = p.x1 == p.x0 and p.y1 == p.y0 and 1e9 or ((by.e - p.x0) * dx + (by.f - p.y0) * dy) / long
		return { kind = "linear", t = t, from = from, dx = (by.a * dx + by.b * dy) / long, dy = (by.c * dx + by.d * dy) / long,
			repeats = p.repeats or false }
	elseif p.kind == "radial" then
		local rx, ry = max(1e-6, p.rx), max(1e-6, p.ry)
		local t = self:table(p, p.stops, max(rx, ry) * scale)
		if not t then return nil end
		return { kind = "radial", t = t, by = { a = by.a / rx, b = by.b / ry, c = by.c / rx, d = by.d / ry, e = (by.e - p.x) / rx,
			f = (by.f - p.y) / ry }, repeats = p.repeats or false }
	elseif p.kind == "conic" then
		local t = self:table(p, p.stops, 2000)
		if not t then return nil end
		return { kind = "conic", t = t, by = { a = by.a, b = by.b, c = by.c, d = by.d, e = by.e - p.x, f = by.f - p.y }, angle = p.angle }
	else
		if p.w <= 0 or p.h <= 0 or p.image.w <= 0 or p.image.h <= 0 then return nil end
		return self:laid(p, by)
	end
end
--: is_function(Paints.plan, { Paints, Paint, Affine, Where }, { Optional(Plan) })

function Paints:rows(p, by, where)
	--: is(p, Paint)
	--: is(by, Affine)
	--: is(where, Where)
	if p.kind == "steps" then return self.scaler:rows(p, by, where) end
	local whole = p.kind == "picture" and of_scaled(p)
	if whole then return self.scaler:rows(whole, by, where) end
	local plan = self:plan(p, by, where)
	if not plan or plan.kind == "scaled" then return nil end
	if plan.kind == "linear" then 
		return setmetatable({ t = plan.t, from = plan.from, dx = plan.dx, dy = plan.dy, repeats = plan.repeats }, LinearRows)
	end
	if plan.kind == "radial" then return setmetatable({ t = plan.t, by = plan.by, repeats = plan.repeats }, RadialRows) end
	if plan.kind == "conic" then return setmetatable({ t = plan.t, by = plan.by, angle = plan.angle }, ConicRows) end
	return picture_rows(self.memory, plan, where.x0, where.x1)
end
--: is_function(Paints.rows, { Paints, Paint, Affine, Where }, { Optional(Source) })

local M = {}

function M.new(memory)
	--: is(memory, memories.Memory)
	local tables, sizes = weak_map(), weak_map()
	--: is(tables, Map(Paint, Table))
	--: is(sizes, Map(Image, Sizes))
	return setmetatable({ memory = memory, tables = tables, sizes = sizes, scaler = scaled.new(memory) }, Paints)
end

return M
