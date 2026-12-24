-- Glyph outlines to anti-aliased coverage: the exact area each pixel
-- covers, accumulated per line segment as in font-rs (Raph Levien),
-- without oversampling, after vertical hinting for text. Outlines come
-- from text.harfbuzz's Font:outline, glyf, CFF and CFF2 alike.
--
--   outline(memory) -> { coverage, mask }; memory: bind.memory
local fonts = require("text.fonts")
local harfbuzz = require("text.harfbuzz")
local memories = require("bind.memory")

local floor, ceil, min, max, abs, sqrt = math.floor, math.ceil, math.min, math.max, math.abs, math.sqrt

--: local Contour = harfbuzz.Contour
--: local Affine = harfbuzz.Affine
--: local Floats = memories.Floats
--: local Doubles = memories.Doubles
-- An image of a glyph: its top-left corner in whole pixels from the whole
-- pixel on the baseline where the glyph is, and either alpha, its coverage, to
-- be drawn in the text color, or px, premultiplied 0xAARRGGBB, to be drawn as
-- it is; neither if it is empty. fg: whether some of px was drawn in the text
-- color.
--: Image = { w = Number, h = Number, left = Number, top = Number, alpha = Optional(memories.Bytes), px = Optional(memories.UInt32s), fg = Optional(Boolean) }
-- An outline: `at` has x, y and kind (as Font:outline's) of each point, and
-- each contour is `size` points of it, from point `from`.
--: Ring = { from = Number, size = Number }
--: Shape = { at = Doubles, rings = List(Ring) }

-- The points that keep(kind) wants; contours without any are left out.
local function shape_of(memory, contours, keep)
	--: is(memory, memories.Memory)
	--: is(contours, List(Contour))
	--: is(keep, Function({ Number }, { Boolean }))
	local most = 0
	for _, contour in ipairs(contours) do most = most + #contour end
	local at, rings, count = memory.Doubles(3 * most), {}, 0
	for _, contour in ipairs(contours) do
		local from = count
		for _, p in ipairs(contour) do
			if keep(p[3]) then
				at:set(3 * count, p[1])
				at:set(3 * count + 1, p[2])
				at:set(3 * count + 2, p[3])
				count = count + 1
			end
		end
		local ring = { from = from, size = count - from }
		--: is(ring, Ring)
		if ring.size > 0 then rings[#rings + 1] = ring end
	end
	return { at = at, rings = rings }
end
--: is_function(shape_of, { memories.Memory, List(Contour), Function({ Number }, { Boolean }) }, { Shape })

local function every() return true end
-- An implied point follows the hinted control points around it, so hinting
-- sees outlines without them.
local function explicit(kind) return kind ~= 3 end

-- Accumulation buffers hold each row in w + 2 cells: the w pixels, and the
-- cells a segment at the right edge (x = w) writes to, which come after
-- every pixel of the row in the running sum. A closed outline's cells in a
-- row add up to nothing, so the sum carries nothing into the next row.
local function stride(w) return w + 2 end

-- Adds the signed area of segment (x0,y0)-(x1,y1) to acc, a buffer of h
-- rows of w pixels (font-rs's accumulation rasterizer). Parts of the
-- segment outside the buffer count as on its edge: left of it they cover
-- the whole row, right of it nothing.
local function line(acc, w, h, x0, y0, x1, y1)
	--: is(acc, Floats)
	if y0 == y1 then return end
	local dir = 1
	if y0 > y1 then
		dir = -1
		x0, y0, x1, y1 = x1, y1, x0, y0
	end
	local dxdy = (x1 - x0) / (y1 - y0)
	local x = x0
	if y0 < 0 then x = x - y0 * dxdy end
	for y = max(0, floor(y0)), min(h, ceil(y1)) - 1 do
		local row = y * stride(w)
		local dy = min(y + 1, y1) - max(y, y0)
		local xnext = x + dxdy * dy
		local d = dy * dir
		local xa, xb = min(max(min(x, xnext), 0), w), min(max(max(x, xnext), 0), w)
		local xa_floor = floor(xa)
		local xai = xa_floor
		local xb_ceil = ceil(xb)
		local xbi = xb_ceil
		if xbi <= xai + 1 then
			local xmf = 0.5 * (xa + xb) - xa_floor
			acc:set(row + xai, acc:get(row + xai) + d - d * xmf)
			acc:set(row + xai + 1, acc:get(row + xai + 1) + d * xmf)
		else
			local s = 1 / (xb - xa)
			local xaf = xa - xa_floor
			local a0 = 0.5 * s * (1 - xaf) * (1 - xaf)
			local xbf = xb - xb_ceil + 1
			local am = 0.5 * s * xbf * xbf
			acc:set(row + xai, acc:get(row + xai) + d * a0)
			if xbi == xai + 2 then
				acc:set(row + xai + 1, acc:get(row + xai + 1) + d * (1 - a0 - am))
			else
				local a1 = s * (1.5 - xaf)
				acc:set(row + xai + 1, acc:get(row + xai + 1) + d * (a1 - a0))
				for xi = xai + 2, xbi - 2 do acc:set(row + xi, acc:get(row + xi) + d * s) end
				local a2 = a1 + (xbi - xai - 3) * s
				acc:set(row + xbi - 1, acc:get(row + xbi - 1) + d * (1 - a2 - am))
			end
			acc:set(row + xbi, acc:get(row + xbi) + d * am)
		end
		x = xnext
	end
end

local function quad(acc, w, h, x0, y0, x1, y1, x2, y2)
	--: is(acc, Floats)
	local ddx, ddy = x0 - 2 * x1 + x2, y0 - 2 * y1 + y2
	local devsq = ddx * ddx + ddy * ddy
	if devsq < 0.333 then
		line(acc, w, h, x0, y0, x2, y2)
		return
	end
	local n = 1 + floor(sqrt(sqrt(3 * devsq)))
	local px, py = x0, y0
	for i = 1, n do
		local t = i / n
		local u = 1 - t
		local nx = u * u * x0 + 2 * u * t * x1 + t * t * x2
		local ny = u * u * y0 + 2 * u * t * y1 + t * t * y2
		line(acc, w, h, px, py, nx, ny)
		px, py = nx, ny
	end
end

local function cubic(acc, w, h, x0, y0, x1, y1, x2, y2, x3, y3)
	--: is(acc, Floats)
	local ax, ay = x0 - 2 * x1 + x2, y0 - 2 * y1 + y2
	local bx, by = x1 - 2 * x2 + x3, y1 - 2 * y2 + y3
	local devsq = max(ax * ax + ay * ay, bx * bx + by * by)
	if devsq < 0.037 then
		line(acc, w, h, x0, y0, x3, y3)
		return
	end
	-- Uniform steps keep the chord error of a cubic within 3/4 of its
	-- largest second difference over n squared; this n bounds it as
	-- quad's bounds a quadratic's.
	local n = 1 + floor(sqrt(sqrt(27 * devsq)))
	local px, py = x0, y0
	for i = 1, n do
		local t = i / n
		local u = 1 - t
		local a, b, c, d = u * u * u, 3 * u * u * t, 3 * u * t * t, t * t * t
		local nx = a * x0 + b * x1 + c * x2 + d * x3
		local ny = a * y0 + b * y1 + c * y2 + d * y3
		line(acc, w, h, px, py, nx, ny)
		px, py = nx, ny
	end
end

-- Accumulates the area of a shape in buffer coordinates (x right, y down, in
-- pixels) into acc.
local function fill(acc, w, h, shape)
	--: is(acc, Floats)
	--: is(shape, Shape)
	local at = shape.at
	for _, ring in ipairs(shape.rings) do
		local o = 3 * ring.from
		local sx, sy = at:get(o), at:get(o + 1)
		local cx, cy = sx, sy
		-- The control points since the last point on the curve: how many, and
		-- where. After the last point the curve goes back to the first.
		local controls, ax, ay, bx, by = 0, 0, 0, 0, 0
		for i = 1, ring.size do
			local x, y, kind = sx, sy, 1
			if i < ring.size then
				local p = o + 3 * i
				x, y, kind = at:get(p), at:get(p + 1), at:get(p + 2)
			end
			if kind == 1 or kind == 3 then
				if controls == 0 then
					line(acc, w, h, cx, cy, x, y)
				elseif controls == 1 then
					quad(acc, w, h, cx, cy, ax, ay, x, y)
				else
					cubic(acc, w, h, cx, cy, ax, ay, bx, by, x, y)
				end
				cx, cy, controls = x, y, 0
			elseif controls == 0 then
				ax, ay, controls = x, y, 1
			else
				bx, by, controls = x, y, 2
			end
		end
	end
end

-- Vertical hinting, after FreeType's light autohinter (Werner Lemberg,
-- "The FreeType auto-hinter", and src/autofit/aflatin.c): only y moves.
-- Blue zones (baseline, x-height, cap height, ascender, descender) are
-- measured from reference characters; horizontal edges in a zone snap to
-- it, horizontal stems get a lightly quantized width with one edge on the
-- pixel grid, and every other point is interpolated between the moved
-- edges. Advances and x are left alone.

-- Reference characters per zone: top zones hold the tops of their
-- characters, bottom zones the bottoms.
local BLUES = {
	{ top = true, chars = "THEZOCQS" },
	{ top = true, chars = "xzroesc" },
	{ top = true, chars = "bdhkl" },
	{ top = false, chars = "HEZLOCUSxzroesc" },
	{ top = false, chars = "pqgjy" },
}

-- Ink lies to the right of a contour's direction in TrueType outlines
-- (clockwise outer contours) and to the left in PostScript-derived ones.
-- Returns 1 for the former; decided by the contour of largest area.
local function orientation(shape)
	--: is(shape, Shape)
	local at, best, sign = shape.at, 0, 1
	for _, ring in ipairs(shape.rings) do
		local a = 0
		for i = 0, ring.size - 1 do
			local p, q = 3 * (ring.from + i), 3 * (ring.from + (i + 1) % ring.size)
			a = a + (at:get(p) * at:get(q + 1) - at:get(q) * at:get(p + 1))
		end
		if abs(a) > best then best, sign = abs(a), a < 0 and 1 or -1 end
	end
	return sign
end

-- Horizontal segments of an outline: runs of consecutive points at one y
-- and lone points where the contour turns vertically. top means that the ink is
-- below it; target is where hinting puts it, in pixels.
--: Segment = { y = Number, x0 = Number, x1 = Number, top = Boolean, flat = Boolean, target = Optional(Number) }
local function segments(shape, eps)
	--: is(shape, Shape)
	local out = {}
	--: is(out, List(Segment))
	local at, orient = shape.at, orientation(shape)
	for _, ring in ipairs(shape.rings) do
		local n = ring.size
		-- Where the point is that comes i after the first.
		local function place(i) return 3 * (ring.from + i % n) end
		if n >= 2 then
			-- Start where y changes, so no run wraps around the end.
			local start
			for i = 0, n - 1 do
				if abs(at:get(place(i) + 1) - at:get(place(i - 1) + 1)) > eps then start = i break end
			end
			if start then
				local i = 0
				while i < n do
					local first = place(start + i)
					local y = at:get(first + 1)
					local k = i + 1
					while k < n and abs(at:get(place(start + k) + 1) - y) <= eps do k = k + 1 end
					local last, prev, nxt = place(start + k - 1), place(start + i - 1), place(start + k)
					local x0, x1 = math.huge, -math.huge
					for j = i, k - 1 do
						local x = at:get(place(start + j))
						x0, x1 = min(x0, x), max(x1, x)
					end
					local prev_y, next_y = at:get(prev + 1), at:get(nxt + 1)
					local up, down = prev_y > y and next_y > y, prev_y < y and next_y < y
					-- Flat as FreeType has it: a straight run between on-curve
					-- points; a run ending at a control point is a round top.
					local horizontal = k - i >= 2 and x1 - x0 > eps
					local flat = horizontal and at:get(first + 2) == 1 and at:get(last + 2) == 1
					if horizontal or up or down then
						local dx = at:get(last) - at:get(first)
						if not horizontal then
							local prev_x, next_x = at:get(prev), at:get(nxt)
							dx = next_x - prev_x
							-- A round extremum covers its neighborhood.
							x0 = min(x0, (prev_x + x0) / 2, (next_x + x0) / 2)
							x1 = max(x1, (prev_x + x1) / 2, (next_x + x1) / 2)
						end
						if dx ~= 0 then
							out[#out + 1] = { y = y, x0 = x0, x1 = x1, top = dx * orient > 0, flat = flat }
						end
					end
					i = k
				end
			end
		end
	end
	return out
end

-- Horizontal stems: a top edge paired with the nearest bottom edge below
-- it that it overlaps, at most max_width apart, each edge in one stem,
-- narrowest first.
--: Stem = { top = Segment, bottom = Segment, width = Number }
local function stems(segs, max_width)
	--: is(segs, List(Segment))
	local cand = {}
	--: is(cand, List(Stem))
	for _, t in ipairs(segs) do
		if t.top then
			for _, b in ipairs(segs) do
				if not b.top and b.y < t.y and t.y - b.y <= max_width and min(t.x1, b.x1) > max(t.x0, b.x0) then
					cand[#cand + 1] = { top = t, bottom = b, width = t.y - b.y }
				end
			end
		end
	end
	table.sort(cand, function(p, q) return p.width < q.width end)
	local used, out = {}, {}
	--: is(used, Map(Segment, Boolean))
	for _, stem in ipairs(cand) do
		if not used[stem.top] and not used[stem.bottom] then
			used[stem.top], used[stem.bottom] = true, true
			out[#out + 1] = stem
		end
	end
	return out
end

local function mean(t)
	--: is(t, List(Number))
	local sum = 0
	for _, v in ipairs(t) do sum = sum + v end
	return #t > 0 and sum / #t or nil
end

-- ref: where flat extremes of the reference characters lie, shoot: where round
-- ones do, in font units.
--: Zone = { top = Boolean, ref = Number, shoot = Number }
-- std_width: the median horizontal stem width of those characters (FreeType's
-- standard width), nil when they have none.
--: Blues = { zones = List(Zone), std_width = Optional(Number) }

local function measure(memory, face)
	--: is(memory, memories.Memory)
	--: is(face, fonts.Face)
	local zones, widths, eps = {}, {}, face.units / 1000
	--: is(zones, List(Zone))
	for _, b in ipairs(BLUES) do
		local flats, rounds = {}, {}
		for char in b.chars:gmatch(".") do
			local cp = char:byte()
			local gid = cp and face.font:glyph(cp)
			local contours = gid and face.font:outline(gid)
			if contours then
				local segs = segments(shape_of(memory, contours, explicit), eps)
				local best
				for _, sg in ipairs(segs) do
					if sg.top == b.top and (not best or (b.top and sg.y > best.y) or (not b.top and sg.y < best.y)) then
						best = sg
					end
				end
				if best then
					local list = best.flat and flats or rounds
					list[#list + 1] = best.y
				end
				for _, stem in ipairs(stems(segs, face.units / 4)) do widths[#widths + 1] = stem.width end
			end
		end
		local flat, round = mean(flats), mean(rounds)
		local ref = flat or round
		if ref then zones[#zones + 1] = { top = b.top, ref = ref, shoot = round or ref } end
	end
	table.sort(widths)
	return { zones = zones, std_width = widths[floor((#widths + 1) / 2)] }
end
--: is_function(measure, { memories.Memory, fonts.Face }, { Blues })

-- A stem's hinted width in pixels from its scaled width w: light
-- quantization as in FreeType's af_latin_compute_stem_width without
-- vertical snapping (the light and normal modes). std is the scaled
-- standard width or nil.
local function stem_width(w, round_edge, std)
	if round_edge then
		if w < 80 / 64 then w = 1 end
	elseif w < 56 / 64 then
		w = 56 / 64
	end
	if std then
		if abs(w - std) < 40 / 64 then return max(std, 48 / 64) end
		if w < 3 then
			local i = floor(w)
			local f = w - i
			if f >= 10 / 64 and f < 32 / 64 then
				f = 10 / 64
			elseif f >= 32 / 64 and f < 54 / 64 then
				f = 54 / 64
			end
			return i + f
		end
		return floor(w + 0.5)
	end
	return w
end

-- A function mapping a y in font units to its hinted y in pixels (y up)
-- for a glyph of face, whose blue zones are given, at scale s pixels per unit.
local function hint_y(face, blues, shape, s)
	--: is(face, fonts.Face)
	--: is(blues, Blues)
	--: is(shape, Shape)
	local eps = face.units / 1000
	local segs = segments(shape, eps)
	local std = blues.std_width and blues.std_width * s
	local fuzz = min(face.units / 40, 0.5 / s)
	local function round(v) return floor(v + 0.5) end
	-- Edges in blue zones.
	for _, sg in ipairs(segs) do
		local best, dist
		for _, z in ipairs(blues.zones) do
			if z.top == sg.top then
				local lo, hi = min(z.ref, z.shoot) - fuzz, max(z.ref, z.shoot) + fuzz
				local d = abs(sg.y - z.ref)
				if sg.y >= lo and sg.y <= hi and (not dist or d < dist) then best, dist = z, d end
			end
		end
		if best then sg.target = round(best.ref * s) + round((sg.y - best.ref) * s) end
	end
	-- A stem keeps its edge in a blue zone; a free stem below 1.5 pixels is
	-- centered on a pixel row, a wider one has its lower edge rounded
	-- (af_latin_hint_edges).
	for _, stem in ipairs(stems(segs, face.units / 4)) do
		local t, b = stem.top, stem.bottom
		local w = stem_width(stem.width * s, not (t.flat and b.flat), std)
		if t.target and not b.target then
			b.target = t.target - w
		elseif b.target and not t.target then
			t.target = b.target + w
		elseif not t.target then
			local lower = w < 1.5 and floor((t.y + b.y) / 2 * s) + 0.5 - w / 2 or round(b.y * s)
			b.target, t.target = lower, lower + w
		end
	end
	local fixed = {}
	for _, sg in ipairs(segs) do
		if sg.target then fixed[#fixed + 1] = { y = sg.y, target = sg.target } end
	end
	table.sort(fixed, function(p, q) return p.y < q.y end)
	-- Rising, and one for each y.
	local knots, highest = {}, nil
	--: is(highest, Optional({ y = Number, target = Number }))
	for _, f in ipairs(fixed) do
		if not highest or f.y > highest.y then
			highest = { y = f.y, target = highest and max(f.target, highest.target) or f.target }
			knots[#knots + 1] = highest
		end
	end
	return function(y)
		local below
		for _, k in ipairs(knots) do
			if y < k.y then
				if not below then return k.target + (y - k.y) * s end
				return below.target + (y - below.y) * (k.target - below.target) / (k.y - below.y)
			end
			below = k
		end
		return below and below.target + (y - below.y) * s or y * s
	end
end

-- Coverage to alpha through a 1/GAMMA power, so the partly covered pixels
-- that thin strokes consist of keep their weight instead of washing out
-- (the purpose of Skia's text gamma tables and FreeType's stem darkening).
-- 1.2 stays close to the weight of FreeType's light rendering.
local GAMMA = 1.2
return function(memory)
	--: is(memory, memories.Memory)
	local M = {}

	local function new_acc(w, h)
		return memory.Floats(stride(w) * h)
	end

	local ALPHA = memory.Bytes(256)
	for i = 0, 255 do ALPHA:set(i, floor(255 * (i / 255) ^ (1 / GAMMA) + 0.5)) end

	-- By face.
	local measured = weak_map()
	--: is(measured, Map(fonts.Face, Blues))

	-- The coverage of an outline in a w x h buffer: w * h values from 0 to 1,
	-- row by row from the top. by: from outline coordinates to the buffer's
	-- (pixels, y down).
	function M.coverage(contours, w, h, by)
		--: is(contours, List(Contour))
		--: is(by, Affine)
		local shape = shape_of(memory, contours, every)
		local at = shape.at
		for o = 0, at:size() - 3, 3 do
			local x, y = at:get(o), at:get(o + 1)
			at:set(o, by.a * x + by.c * y + by.e)
			at:set(o + 1, by.b * x + by.d * y + by.f)
		end
		local acc = new_acc(w, h)
		fill(acc, w, h, shape)
		local out = memory.Floats(w * h)
		local sum = 0
		for y = 0, h - 1 do
			local row = y * stride(w)
			for x = 0, w - 1 do
				sum = sum + acc:get(row + x)
				out:set(y * w + x, min(1, abs(sum)))
			end
			sum = sum + acc:get(row + w) + acc:get(row + w + 1)
		end
		return out
	end

	-- The coverage of glyph gid of face at `px` pixels per em with its origin dx
	-- pixels (0 <= dx < 1) right of a whole pixel, hinted vertically: an Image.
	function M.mask(face, gid, px, dx)
		--: is(face, fonts.Face)
		local contours = face.font:outline(gid)
		if not contours or #contours == 0 then return { w = 0, h = 0, left = 0, top = 0 } end
		local s = px / face.units
		local blues = measured[face]
		if not blues then
			blues = measure(memory, face)
			measured[face] = blues
		end
		local hy = hint_y(face, blues, shape_of(memory, contours, explicit), s)
		local shape = shape_of(memory, contours, every)
		local at = shape.at
		local x_min, y_min, x_max, y_max = math.huge, math.huge, -math.huge, -math.huge
		for o = 0, at:size() - 3, 3 do
			if at:get(o + 2) ~= 3 then
				local x, y = at:get(o) * s + dx, hy(at:get(o + 1))
				at:set(o, x)
				at:set(o + 1, y)
				x_min, x_max = min(x_min, x), max(x_max, x)
				y_min, y_max = min(y_min, y), max(y_max, y)
			end
		end
		for _, ring in ipairs(shape.rings) do
			local n = ring.size
			for i = 0, n - 1 do
				local o = 3 * (ring.from + i)
				if at:get(o + 2) == 3 then
					local a, b = 3 * (ring.from + (i - 1) % n), 3 * (ring.from + (i + 1) % n)
					at:set(o, (at:get(a) + at:get(b)) / 2)
					at:set(o + 1, (at:get(a + 1) + at:get(b + 1)) / 2)
				end
			end
		end
		local left, top = floor(x_min), ceil(y_max)
		local w = ceil(x_max) - left + 2
		local h = top - floor(y_min) + 1
		for o = 0, at:size() - 3, 3 do
			at:set(o, at:get(o) - left)
			at:set(o + 1, top - at:get(o + 1))
		end
		local acc = new_acc(w, h)
		fill(acc, w, h, shape)
		local alpha = memory.Bytes(w * h)
		local sum = 0
		for y = 0, h - 1 do
			local row = y * stride(w)
			for x = 0, w - 1 do
				sum = sum + acc:get(row + x)
				alpha:set(y * w + x, ALPHA:get(min(255, floor(abs(sum) * 255 + 0.5))))
			end
			sum = sum + acc:get(row + w) + acc:get(row + w + 1)
		end
		return { w = w, h = h, left = left, top = top, alpha = alpha }
	end
	--: is_function(M.mask, { fonts.Face, Number, Number, Number }, { Image })

	return M
end
