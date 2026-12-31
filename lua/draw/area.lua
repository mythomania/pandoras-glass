-- Calculates which part of each pixel an outline covers. The areas are exact: they are accumulated for each line segment, as in font-rs
-- (Raph Levien), without oversampling.
-- calculate_outline_coverage does all of it. The other functions are its steps, for callers that change the points in between.
local harfbuzz = require("text.harfbuzz")
local memories = require("bind.memory")

local floor, ceil, min, max, abs, sqrt = math.floor, math.ceil, math.min, math.max, math.abs, math.sqrt

--: local Contour = harfbuzz.Contour
--: local Affine = harfbuzz.Affine
--: local Floats = memories.Floats
--: local Doubles = memories.Doubles
-- start_point_index: From 0.
--: ContourRange = { start_point_index = Number, contour_point_count = Number }
-- point_data: x, y and type of each point, one after the other. The types are those of harfbuzz.Point.
--: OutlinePoints = { point_data = Doubles, contour_ranges = List(ContourRange) }

local M = {}

-- Copies the points for whose type is_included returns true. Contours without such points are omitted.
function M.create_outline_points(memory, contours, is_included)
	--: is(memory, memories.Memory)
	--: is(contours, List(Contour))
	--: is(is_included, Function({ Number }, { Boolean }))
	--: returns(OutlinePoints)
	local max_point_count = 0
	for _, contour in ipairs(contours) do max_point_count = max_point_count + #contour end
	local point_data, contour_ranges, point_count = memory.Doubles(3 * max_point_count), {}, 0
	for _, contour in ipairs(contours) do
		local start_point_index = point_count
		for _, p in ipairs(contour) do
			if is_included(p[3]) then
				point_data:set(3 * point_count, p[1])
				point_data:set(3 * point_count + 1, p[2])
				point_data:set(3 * point_count + 2, p[3])
				point_count = point_count + 1
			end
		end
		local contour_range = { start_point_index = start_point_index, contour_point_count = point_count - start_point_index }
		--: is(contour_range, ContourRange)
		if contour_range.contour_point_count > 0 then contour_ranges[#contour_ranges + 1] = contour_range end
	end
	return { point_data = point_data, contour_ranges = contour_ranges }
end

-- For create_outline_points.
function M.include_every_point(point_type)
	--: is(point_type, Number)
	--: returns(Boolean)
	return true
end

-- Returns the number of cells for each row of an accumulation buffer. The running sum of the cells is the coverage of the pixels.
-- The two cells after those of the pixels are written by segments at the right edge (x = width). For closed outlines the cells of each row
-- add up to 0, so nothing carries over into the next row.
local function get_accumulation_stride(width)
	--: is(width, Number)
	--: returns(Number)
	return width + 2
end
M.get_accumulation_stride = get_accumulation_stride

-- Adds the signed area of the segment from (x0, y0) to (x1, y1) to acc, an accumulation buffer for height rows of width pixels.
-- Parts of the segment outside of the buffer are moved to its nearest edge: left of it they cover the whole row, right of it nothing.
local function accumulate_line_segment(acc, width, height, x0, y0, x1, y1)
	--: is(acc, Floats)
	--: is(width, Number)
	--: is(height, Number)
	--: is(x0, Number)
	--: is(y0, Number)
	--: is(x1, Number)
	--: is(y1, Number)
	--: returns()
	if y0 == y1 then return end
	local direction = 1
	if y0 > y1 then
		direction = -1
		x0, y0, x1, y1 = x1, y1, x0, y0
	end
	local dxdy = (x1 - x0) / (y1 - y0)
	local x = x0
	if y0 < 0 then x = x - y0 * dxdy end
	for y = max(0, floor(y0)), min(height, ceil(y1)) - 1 do
		local row = y * get_accumulation_stride(width)
		local dy = min(y + 1, y1) - max(y, y0)
		local xnext = x + dxdy * dy
		local d = dy * direction
		local xa, xb = min(max(min(x, xnext), 0), width), min(max(max(x, xnext), 0), width)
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

-- precision: The maximum distance between the curve and its chords is 1/7 pixel, divided by the square root of precision.
local function accumulate_quadratic_curve(acc, width, height, x0, y0, x1, y1, x2, y2, precision)
	--: is(acc, Floats)
	--: returns()
	local ddx, ddy = x0 - 2 * x1 + x2, y0 - 2 * y1 + y2
	local devsq = (ddx * ddx + ddy * ddy) * precision
	if devsq < 0.333 then
		accumulate_line_segment(acc, width, height, x0, y0, x2, y2)
		return
	end
	local n = 1 + floor(sqrt(sqrt(3 * devsq)))
	local px, py = x0, y0
	for i = 1, n do
		local t = i / n
		local u = 1 - t
		local nx = u * u * x0 + 2 * u * t * x1 + t * t * x2
		local ny = u * u * y0 + 2 * u * t * y1 + t * t * y2
		accumulate_line_segment(acc, width, height, px, py, nx, ny)
		px, py = nx, ny
	end
end

local function accumulate_cubic_curve(acc, width, height, x0, y0, x1, y1, x2, y2, x3, y3, precision)
	--: is(acc, Floats)
	--: returns()
	local ax, ay = x0 - 2 * x1 + x2, y0 - 2 * y1 + y2
	local bx, by = x1 - 2 * x2 + x3, y1 - 2 * y2 + y3
	local devsq = max(ax * ax + ay * ay, bx * bx + by * by) * precision
	if devsq < 0.037 then
		accumulate_line_segment(acc, width, height, x0, y0, x3, y3)
		return
	end
	-- Uniform steps keep the chord error of a cubic curve within 3/4 of its largest second difference over n squared. This n limits it to
	-- the same error as in accumulate_quadratic_curve.
	local n = 1 + floor(sqrt(sqrt(27 * devsq)))
	local px, py = x0, y0
	for i = 1, n do
		local t = i / n
		local u = 1 - t
		local a, b, c, d = u * u * u, 3 * u * u * t, 3 * u * t * t, t * t * t
		local nx = a * x0 + b * x1 + c * x2 + d * x3
		local ny = a * y0 + b * y1 + c * y2 + d * y3
		accumulate_line_segment(acc, width, height, px, py, nx, ny)
		px, py = nx, ny
	end
end

-- Adds the area of an outline to acc, an accumulation buffer for height rows of width pixels. The points are in pixels, with y down.
-- precision: As for accumulate_quadratic_curve; 1 is enough for glyphs.
local function accumulate_outline(acc, width, height, outline_points, precision)
	--: is(acc, Floats)
	--: is(width, Number)
	--: is(height, Number)
	--: is(outline_points, OutlinePoints)
	--: is(precision, Number)
	--: returns()
	local point_data = outline_points.point_data
	for _, contour_range in ipairs(outline_points.contour_ranges) do
		local o = 3 * contour_range.start_point_index
		local sx, sy = point_data:get(o), point_data:get(o + 1)
		local cx, cy = sx, sy
		-- The control points since the last point on the curve. After the last point, the contour returns to its first point.
		local control_point_count, ax, ay, bx, by = 0, 0, 0, 0, 0
		for i = 1, contour_range.contour_point_count do
			local x, y, kind = sx, sy, 1
			if i < contour_range.contour_point_count then
				local p = o + 3 * i
				x, y, kind = point_data:get(p), point_data:get(p + 1), point_data:get(p + 2)
			end
			if kind == 1 or kind == 3 then
				if control_point_count == 0 then
					accumulate_line_segment(acc, width, height, cx, cy, x, y)
				elseif control_point_count == 1 then
					accumulate_quadratic_curve(acc, width, height, cx, cy, ax, ay, x, y, precision)
				else
					accumulate_cubic_curve(acc, width, height, cx, cy, ax, ay, bx, by, x, y, precision)
				end
				cx, cy, control_point_count = x, y, 0
			elseif control_point_count == 0 then
				ax, ay, control_point_count = x, y, 1
			else
				bx, by, control_point_count = x, y, 2
			end
		end
	end
end

M.accumulate_line_segment, M.accumulate_outline = accumulate_line_segment, accumulate_outline

-- Returns width * height values from 0 to 1, row by row from the top. outline_to_buffer: Converts the coordinates of the outline to pixels,
-- with y down.
function M.calculate_outline_coverage(memory, contours, width, height, outline_to_buffer)
	--: is(memory, memories.Memory)
	--: is(contours, List(Contour))
	--: is(width, Number)
	--: is(height, Number)
	--: is(outline_to_buffer, Affine)
	--: returns(Floats)
	local outline_points = M.create_outline_points(memory, contours, M.include_every_point)
	local point_data = outline_points.point_data
	for o = 0, point_data:size() - 3, 3 do
		local x, y = point_data:get(o), point_data:get(o + 1)
		point_data:set(o, outline_to_buffer.a * x + outline_to_buffer.c * y + outline_to_buffer.e)
		point_data:set(o + 1, outline_to_buffer.b * x + outline_to_buffer.d * y + outline_to_buffer.f)
	end
	local acc = memory.Floats(get_accumulation_stride(width) * height)
	accumulate_outline(acc, width, height, outline_points, 1)
	local coverage = memory.Floats(width * height)
	local sum = 0
	for y = 0, height - 1 do
		local row = y * get_accumulation_stride(width)
		for x = 0, width - 1 do
			sum = sum + acc:get(row + x)
			coverage:set(y * width + x, min(1, abs(sum)))
		end
		sum = sum + acc:get(row + width) + acc:get(row + width + 1)
	end
	return coverage
end

return M
