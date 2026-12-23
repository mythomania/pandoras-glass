-- Glyph outlines to anti-aliased coverage: the exact area each pixel
-- covers, accumulated per line segment as in font-rs (Raph Levien),
-- without oversampling, after vertical hinting for text. Outlines come
-- from system.harfbuzz's Font:outline, glyf, CFF and CFF2 alike.
--
--   outline(memory) -> { coverage, mask }; memory: system.memory
local floor, ceil, min, max, abs, sqrt = math.floor, math.ceil, math.min, math.max, math.abs, math.sqrt

-- The outline without its implied points (kind 3), as hinting sees
-- outlines: an implied point follows the hinted control points around it.
local function explicit(contours)
	local out = {}
	for i, c in ipairs(contours) do
		local e = {}
		for _, p in ipairs(c) do
			if p[3] ~= 3 then e[#e + 1] = p end
		end
		out[i] = e
	end
	return out
end

-- Code points of an ASCII string.
local function utf8_codes(s)
	return function(_, i)
		i = i + 1
		if i <= #s then return i, s:byte(i) end
	end, nil, 0
end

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
			acc[row + xai] = acc[row + xai] + d - d * xmf
			acc[row + xai + 1] = acc[row + xai + 1] + d * xmf
		else
			local s = 1 / (xb - xa)
			local xaf = xa - xa_floor
			local a0 = 0.5 * s * (1 - xaf) * (1 - xaf)
			local xbf = xb - xb_ceil + 1
			local am = 0.5 * s * xbf * xbf
			acc[row + xai] = acc[row + xai] + d * a0
			if xbi == xai + 2 then
				acc[row + xai + 1] = acc[row + xai + 1] + d * (1 - a0 - am)
			else
				local a1 = s * (1.5 - xaf)
				acc[row + xai + 1] = acc[row + xai + 1] + d * (a1 - a0)
				for xi = xai + 2, xbi - 2 do acc[row + xi] = acc[row + xi] + d * s end
				local a2 = a1 + (xbi - xai - 3) * s
				acc[row + xbi - 1] = acc[row + xbi - 1] + d * (1 - a2 - am)
			end
			acc[row + xbi] = acc[row + xbi] + d * am
		end
		x = xnext
	end
end

local function quad(acc, w, h, x0, y0, x1, y1, x2, y2)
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

-- Accumulates the outline's area into acc, its points mapped to buffer
-- coordinates (x right, y down, in pixels) by tx and ty.
local function fill(acc, w, h, contours, tx, ty)
	for _, c in ipairs(contours) do
		local n = #c
		local sx, sy = tx(c[1][1], c[1][2]), ty(c[1][1], c[1][2])
		local cx, cy = sx, sy
		local i = 2
		while i <= n do
			local p = c[i]
			local kind = p[3]
			if kind == 1 or kind == 3 then
				local x, y = tx(p[1], p[2]), ty(p[1], p[2])
				line(acc, w, h, cx, cy, x, y)
				cx, cy = x, y
				i = i + 1
			elseif kind == 0 then
				local q = c[i + 1] or c[1]
				local x, y = tx(q[1], q[2]), ty(q[1], q[2])
				quad(acc, w, h, cx, cy, tx(p[1], p[2]), ty(p[1], p[2]), x, y)
				cx, cy = x, y
				i = i + 2
			else
				local q, r = c[i + 1], c[i + 2] or c[1]
				local x, y = tx(r[1], r[2]), ty(r[1], r[2])
				cubic(acc, w, h, cx, cy, tx(p[1], p[2]), ty(p[1], p[2]), tx(q[1], q[2]), ty(q[1], q[2]), x, y)
				cx, cy = x, y
				i = i + 3
			end
		end
		if cx ~= sx or cy ~= sy then line(acc, w, h, cx, cy, sx, sy) end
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
local function orientation(contours)
	local best, sign = 0, 1
	for _, c in ipairs(contours) do
		local a = 0
		for i = 1, #c do
			local p, q = c[i], c[i % #c + 1]
			a = a + (p[1] * q[2] - q[1] * p[2])
		end
		if abs(a) > best then best, sign = abs(a), a < 0 and 1 or -1 end
	end
	return sign
end

-- Horizontal segments of an outline: runs of consecutive points at one y
-- and lone points where the contour turns vertically. Each is
-- { y, x0, x1, top, flat }, top meaning the ink is below it.
local function segments(contours, eps)
	local out = {}
	local orient = orientation(contours)
	for _, c in ipairs(contours) do
		local n = #c
		if n >= 2 then
			-- Start where y changes, so no run wraps around the end.
			local start
			for i = 1, n do
				if abs(c[i][2] - c[(i - 2) % n + 1][2]) > eps then start = i break end
			end
			if start then
				local i = 0
				while i < n do
					local first = (start + i - 1) % n + 1
					local y = c[first][2]
					local k = i + 1
					while k < n and abs(c[(start + k - 1) % n + 1][2] - y) <= eps do k = k + 1 end
					local last = (start + k - 2) % n + 1
					local prev, nxt = c[(first - 2) % n + 1], c[last % n + 1]
					local x0, x1 = math.huge, -math.huge
					for j = i, k - 1 do
						local x = c[(start + j - 1) % n + 1][1]
						x0, x1 = min(x0, x), max(x1, x)
					end
					local up, down = prev[2] > y and nxt[2] > y, prev[2] < y and nxt[2] < y
					-- Flat as FreeType has it: a straight run between on-curve
					-- points; a run ending at a control point is a round top.
					local flat = k - i >= 2 and x1 - x0 > eps and c[first][3] == 1 and c[last][3] == 1
					local horizontal = k - i >= 2 and x1 - x0 > eps
					if horizontal or up or down then
						local dx = c[last][1] - c[first][1]
						if not horizontal then
							dx = nxt[1] - prev[1]
							-- A round extremum covers its neighborhood.
							x0 = min(x0, (prev[1] + x0) / 2, (nxt[1] + x0) / 2)
							x1 = max(x1, (prev[1] + x1) / 2, (nxt[1] + x1) / 2)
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
-- narrowest first. Returns a list of { top, bottom, width }.
local function stems(segs, max_width)
	local cand = {}
	for _, t in ipairs(segs) do
		if t.top then
			for _, b in ipairs(segs) do
				if not b.top and b.y < t.y and t.y - b.y <= max_width and min(t.x1, b.x1) > max(t.x0, b.x0) then
					cand[#cand + 1] = { t, b, t.y - b.y }
				end
			end
		end
	end
	table.sort(cand, function(p, q) return p[3] < q[3] end)
	local used, out = {}, {}
	for _, c in ipairs(cand) do
		if not used[c[1]] and not used[c[2]] then
			used[c[1]], used[c[2]] = true, true
			out[#out + 1] = c
		end
	end
	return out
end

local function mean(t)
	local sum = 0
	for _, v in ipairs(t) do sum = sum + v end
	return #t > 0 and sum / #t or nil
end

-- Blue zones of a face (text.fonts) in font units, { top,
-- ref, shoot }: ref is where flat extremes of the reference characters
-- lie, shoot where round ones do. Also sets face.std_width, the median
-- horizontal stem width of those characters (FreeType's standard width).
local function blue_zones(self)
	if self.blues then return self.blues end
	self.blues = {}
	local eps = self.units / 1000
	local widths = {}
	for _, b in ipairs(BLUES) do
		local flats, rounds = {}, {}
		for _, cp in utf8_codes(b.chars) do
			local gid = self.font:glyph(cp)
			local contours = gid and self.font:outline(gid)
			if contours then
				contours = explicit(contours)
				local segs = segments(contours, eps)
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
				for _, st in ipairs(stems(segs, self.units / 4)) do widths[#widths + 1] = st[3] end
			end
		end
		local ref, shoot = mean(flats), mean(rounds)
		ref, shoot = ref or shoot, shoot or ref
		if ref then self.blues[#self.blues + 1] = { top = b.top, ref = ref, shoot = shoot } end
	end
	table.sort(widths)
	self.std_width = widths[floor((#widths + 1) / 2)]
	return self.blues
end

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
-- for the contours of a glyph of face at scale s pixels per unit.
local function hint_y(self, contours, s)
	local eps = self.units / 1000
	local segs = segments(contours, eps)
	local zones = blue_zones(self)
	local std = self.std_width and self.std_width * s
	local fuzz = min(self.units / 40, 0.5 / s)
	local function round(v) return floor(v + 0.5) end
	-- Edges in blue zones.
	for _, sg in ipairs(segs) do
		local best, dist
		for _, z in ipairs(zones) do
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
	for _, st in ipairs(stems(segs, self.units / 4)) do
		local t, b = st[1], st[2]
		local w = stem_width(st[3] * s, not (t.flat and b.flat), std)
		if t.target and not b.target then
			b.target = t.target - w
		elseif b.target and not t.target then
			t.target = b.target + w
		elseif not t.target then
			if w < 1.5 then
				local c = (t.y + b.y) / 2 * s
				b.target = floor(c) + 0.5 - w / 2
			else
				b.target = round(b.y * s)
			end
			t.target = b.target + w
		end
	end
	local fixed = {}
	for _, sg in ipairs(segs) do
		if sg.target then fixed[#fixed + 1] = { sg.y, sg.target } end
	end
	table.sort(fixed, function(p, q) return p[1] < q[1] end)
	local ys, ts = {}, {}
	for _, f in ipairs(fixed) do
		local n = #ys
		if n == 0 or f[1] > ys[n] then
			ys[n + 1], ts[n + 1] = f[1], max(f[2], ts[n] or -math.huge)
		end
	end
	local n = #ys
	if n == 0 then return function(y) return y * s end end
	return function(y)
		if y <= ys[1] then return ts[1] + (y - ys[1]) * s end
		if y >= ys[n] then return ts[n] + (y - ys[n]) * s end
		local lo, hi = 1, n
		while hi - lo > 1 do
			local mid = floor((lo + hi) / 2)
			if ys[mid] <= y then lo = mid else hi = mid end
		end
		return ts[lo] + (y - ys[lo]) * (ts[hi] - ts[lo]) / (ys[hi] - ys[lo])
	end
end

-- Coverage to alpha through a 1/GAMMA power, so the partly covered pixels
-- that thin strokes consist of keep their weight instead of washing out
-- (the purpose of Skia's text gamma tables and FreeType's stem darkening).
-- 1.2 stays close to the weight of FreeType's light rendering.
local GAMMA = 1.2
return function(memory)
	local M = {}

	local function new_acc(w, h)
		return memory.floats(stride(w) * h)
	end

	local ALPHA = memory.bytes(256)
	for i = 0, 255 do ALPHA[i] = floor(255 * (i / 255) ^ (1 / GAMMA) + 0.5) end

	-- The coverage of an outline in a w x h buffer: a float array of w * h
	-- values from 0 to 1, row by row from the top. tx(x, y) and ty(x, y) map
	-- outline coordinates to the buffer's (pixels, y down).
	function M.coverage(contours, w, h, tx, ty)
		local acc = new_acc(w, h)
		fill(acc, w, h, contours, tx, ty)
		local out = memory.floats(w * h)
		local sum = 0
		for y = 0, h - 1 do
			local row = y * stride(w)
			for x = 0, w - 1 do
				sum = sum + acc[row + x]
				out[y * w + x] = min(1, abs(sum))
			end
			sum = sum + acc[row + w] + acc[row + w + 1]
		end
		return out
	end

	-- The glyph of face (text.fonts) at `px` pixels per em with
	-- its origin dx pixels (0 <= dx < 1) right of a whole pixel, hinted
	-- vertically: { w, h, left, top, alpha } where alpha is a uint8 array of
	-- w * h values and (left, top) is the bitmap's top-left corner relative
	-- to that whole pixel on the baseline, in whole pixels.
	function M.mask(face, gid, px, dx)
		dx = dx or 0
		local contours = face.font:outline(gid)
		if not contours or #contours == 0 then return { w = 0, h = 0, left = 0, top = 0 } end
		local s = px / face.units
		local hy = hint_y(face, explicit(contours), s)
		local x_min, y_min, x_max, y_max = math.huge, math.huge, -math.huge, -math.huge
		for _, c in ipairs(contours) do
			for _, pt in ipairs(c) do
				if pt[3] ~= 3 then
					pt[1], pt[2] = pt[1] * s + dx, hy(pt[2])
					x_min, x_max = min(x_min, pt[1]), max(x_max, pt[1])
					y_min, y_max = min(y_min, pt[2]), max(y_max, pt[2])
				end
			end
			local n = #c
			for i, pt in ipairs(c) do
				if pt[3] == 3 then
					local a, b = c[(i - 2) % n + 1], c[i % n + 1]
					pt[1], pt[2] = (a[1] + b[1]) / 2, (a[2] + b[2]) / 2
				end
			end
		end
		local left, top = floor(x_min), ceil(y_max)
		local w = ceil(x_max) - left + 2
		local h = top - floor(y_min) + 1
		local acc = new_acc(w, h)
		fill(acc, w, h, contours, function(x) return x - left end, function(_, y) return top - y end)
		local alpha = memory.bytes(w * h)
		local sum = 0
		for y = 0, h - 1 do
			local row = y * stride(w)
			for x = 0, w - 1 do
				sum = sum + acc[row + x]
				alpha[y * w + x] = ALPHA[min(255, floor(abs(sum) * 255 + 0.5))]
			end
			sum = sum + acc[row + w] + acc[row + w + 1]
		end
		return { w = w, h = h, left = left, top = top, alpha = alpha }
	end

	return M
end
