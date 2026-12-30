-- The exact area of each pixel that outlines cover, accumulated per line
-- segment as in font-rs (Raph Levien), without oversampling.
--
--   area.coverage(memory, contours, w, h, by); area.shape, area.fill and
--   area.stride are for callers that modify the points of an outline in between
--     (text.glyph_rasterizer)
local harfbuzz = require("text.harfbuzz")
local memories = require("bind.memory")

local floor, ceil, min, max, abs, sqrt = math.floor, math.ceil, math.min, math.max, math.abs, math.sqrt

--: local Contour = harfbuzz.Contour
--: local Affine = harfbuzz.Affine
--: local Floats = memories.Floats
--: local Doubles = memories.Doubles
-- An outline: `at` has x, y and kind (as in Font:outline) of each point.
-- Each contour is `size` points of it, starting at point `from`.
--: Ring = { start_point_index = Number, size = Number }
--: Shape = { point_data = Doubles, rings = List(Ring) }


local M = {}

-- The points for which keep(kind) is true. Contours without any are left out.
function M.shape(memory, contours, keep)
	--: is(memory, memories.Memory)
	--: is(contours, List(Contour))
	--: is(keep, Function({ Number }, { Boolean }))
	--: returns(Shape)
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
		local ring = { start_point_index = from, size = count - from }
		--: is(ring, Ring)
		if ring.size > 0 then rings[#rings + 1] = ring end
	end
	return { point_data = at, rings = rings }
end

function M.every() return true end

-- Accumulation buffers have w + 2 cells per row: the w pixels, and the cells
-- that a segment at the right edge (x = w) writes to, which come after
-- all pixels in the running sum. The cells of a closed outline add up to
-- 0 in each row, so nothing carries over into the next row.
local function stride(w) return w + 2 end
M.stride = stride

-- Adds the signed area of segment (x0,y0)-(x1,y1) to acc, a buffer of h
-- rows of w pixels (font-rs's accumulation rasterizer). Parts of the
-- segment outside the buffer count as on its edge: left of it they cover
-- the whole row, right of it nothing.
local function line(acc, w, h, x0, y0, x1, y1)
	--: is(acc, Floats)
	--: is(y0, Number)
	--: returns()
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

-- fine: the maximum distance between the curve and its chords is 1/7 pixel divided by the square root of this.
local function quad(acc, w, h, x0, y0, x1, y1, x2, y2, fine)
	--: is(acc, Floats)
	--: returns()
	local ddx, ddy = x0 - 2 * x1 + x2, y0 - 2 * y1 + y2
	local devsq = (ddx * ddx + ddy * ddy) * fine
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

local function cubic(acc, w, h, x0, y0, x1, y1, x2, y2, x3, y3, fine)
	--: is(acc, Floats)
	--: returns()
	local ax, ay = x0 - 2 * x1 + x2, y0 - 2 * y1 + y2
	local bx, by = x1 - 2 * x2 + x3, y1 - 2 * y2 + y3
	local devsq = max(ax * ax + ay * ay, bx * bx + by * by) * fine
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
-- pixels) into acc. fine: 1 for glyphs, of which there are many.
local function fill(acc, w, h, shape, fine)
	--: is(acc, Floats)
	--: is(shape, Shape)
	--: is(fine, Number)
	--: returns()
	local at = shape.point_data
	for _, ring in ipairs(shape.rings) do
		local o = 3 * ring.start_point_index
		local sx, sy = at:get(o), at:get(o + 1)
		local cx, cy = sx, sy
		-- The control points since the last point on the curve: their number and
		-- positions. After the last point, the curve returns to the first.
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
					quad(acc, w, h, cx, cy, ax, ay, x, y, fine)
				else
					cubic(acc, w, h, cx, cy, ax, ay, bx, by, x, y, fine)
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

M.line, M.fill = line, fill

-- The coverage of an outline in a w x h buffer: w * h values from 0 to 1,
-- row by row from the top. by: from outline coordinates to the buffer's
-- (pixels, y down).
function M.coverage(memory, contours, w, h, by)
	--: is(memory, memories.Memory)
	--: is(contours, List(Contour))
	--: is(by, Affine)
	--: returns(Floats)
	local shape = M.shape(memory, contours, M.every)
	local at = shape.point_data
	for o = 0, at:size() - 3, 3 do
		local x, y = at:get(o), at:get(o + 1)
		at:set(o, by.a * x + by.c * y + by.e)
		at:set(o + 1, by.b * x + by.d * y + by.f)
	end
	local acc = memory.Floats(stride(w) * h)
	fill(acc, w, h, shape, 1)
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

return M
