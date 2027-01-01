-- Calculates which part of each pixel an outline covers. The areas are exact: they are accumulated for each line segment, as in font-rs
-- (Raph Levien), without oversampling.
-- calculate_outline_coverage does all of it. The other functions are its steps, for callers that change the points in between.
local harfbuzz = require("text.harfbuzz")
local memories = require("bind.memory")

local floor, ceil, min, max, abs, sqrt = math.floor, math.ceil, math.min, math.max, math.abs, math.sqrt

--: local Contour = harfbuzz.GlyphContour
--: local Affine = harfbuzz.AffineTransform
--: local Floats = memories.Floats
--: local Doubles = memories.Doubles
-- start_point_index: from 0.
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

-- Adds the signed area of the segment from (x0, y0) to (x1, y1) to `accumulation`, a buffer for height rows of width pixels.
-- Parts of the segment outside of the buffer are moved to its nearest edge: left of it they cover the whole row, right of it nothing.
local function accumulate_line_segment(accumulation, width, height, x0, y0, x1, y1)
	--: is(accumulation, Floats)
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
	local x_per_y = (x1 - x0) / (y1 - y0)
	local x = x0
	if y0 < 0 then x = x - y0 * x_per_y end
	for y = max(0, floor(y0)), min(height, ceil(y1)) - 1 do
		local row_offset = y * get_accumulation_stride(width)
		local covered_height = min(y + 1, y1) - max(y, y0)
		local next_x = x + x_per_y * covered_height
		local signed_height = covered_height * direction
		local left, right = min(max(min(x, next_x), 0), width), min(max(max(x, next_x), 0), width)
		local left_floor = floor(left)
		local first_cell = left_floor
		local right_ceil = ceil(right)
		local end_cell = right_ceil
		if end_cell <= first_cell + 1 then
			local mean_fraction = 0.5 * (left + right) - left_floor
			accumulation:set(row_offset + first_cell, accumulation:get(row_offset + first_cell) + signed_height - signed_height * mean_fraction)
			accumulation:set(row_offset + first_cell + 1, accumulation:get(row_offset + first_cell + 1) + signed_height * mean_fraction)
		else
			local height_per_pixel = 1 / (right - left)
			local left_fraction = left - left_floor
			local first_area = 0.5 * height_per_pixel * (1 - left_fraction) * (1 - left_fraction)
			local right_fraction = right - right_ceil + 1
			local last_area = 0.5 * height_per_pixel * right_fraction * right_fraction
			accumulation:set(row_offset + first_cell, accumulation:get(row_offset + first_cell) + signed_height * first_area)
			if end_cell == first_cell + 2 then
				accumulation:set(row_offset + first_cell + 1, accumulation:get(row_offset + first_cell + 1) + signed_height * (1 - first_area - last_area))
			else
				local first_two_areas = height_per_pixel * (1.5 - left_fraction)
				accumulation:set(row_offset + first_cell + 1, accumulation:get(row_offset + first_cell + 1) + signed_height * (first_two_areas - first_area))
				for cell = first_cell + 2, end_cell - 2 do accumulation:set(row_offset + cell, accumulation:get(row_offset + cell) + signed_height * height_per_pixel) end
				local areas_before_last = first_two_areas + (end_cell - first_cell - 3) * height_per_pixel
				accumulation:set(row_offset + end_cell - 1, accumulation:get(row_offset + end_cell - 1) + signed_height * (1 - areas_before_last - last_area))
			end
			accumulation:set(row_offset + end_cell, accumulation:get(row_offset + end_cell) + signed_height * last_area)
		end
		x = next_x
	end
end

-- precision: The maximum distance between the curve and its chords is 1/7 pixel, divided by the square root of precision.
local function accumulate_quadratic_curve(accumulation, width, height, x0, y0, x1, y1, x2, y2, precision)
	--: is(accumulation, Floats)
	--: returns()
	local second_difference_x, second_difference_y = x0 - 2 * x1 + x2, y0 - 2 * y1 + y2
	local squared_deviation = (second_difference_x * second_difference_x + second_difference_y * second_difference_y) * precision
	if squared_deviation < 0.333 then
		accumulate_line_segment(accumulation, width, height, x0, y0, x2, y2)
		return
	end
	local chord_count = 1 + floor(sqrt(sqrt(3 * squared_deviation)))
	local previous_x, previous_y = x0, y0
	for index = 1, chord_count do
		local t = index / chord_count
		local u = 1 - t
		local next_x = u * u * x0 + 2 * u * t * x1 + t * t * x2
		local next_y = u * u * y0 + 2 * u * t * y1 + t * t * y2
		accumulate_line_segment(accumulation, width, height, previous_x, previous_y, next_x, next_y)
		previous_x, previous_y = next_x, next_y
	end
end

local function accumulate_cubic_curve(accumulation, width, height, x0, y0, x1, y1, x2, y2, x3, y3, precision)
	--: is(accumulation, Floats)
	--: returns()
	local first_difference_x, first_difference_y = x0 - 2 * x1 + x2, y0 - 2 * y1 + y2
	local second_difference_x, second_difference_y = x1 - 2 * x2 + x3, y1 - 2 * y2 + y3
	local squared_deviation = max(first_difference_x * first_difference_x + first_difference_y * first_difference_y, second_difference_x * second_difference_x + second_difference_y * second_difference_y) * precision
	if squared_deviation < 0.037 then
		accumulate_line_segment(accumulation, width, height, x0, y0, x3, y3)
		return
	end
	-- Uniform steps keep the chord error of a cubic curve within 3/4 of its largest second difference over chord_count squared. This limits
	-- it to the same error as in accumulate_quadratic_curve.
	local chord_count = 1 + floor(sqrt(sqrt(27 * squared_deviation)))
	local previous_x, previous_y = x0, y0
	for index = 1, chord_count do
		local t = index / chord_count
		local u = 1 - t
		local weight0, weight1, weight2, weight3 = u * u * u, 3 * u * u * t, 3 * u * t * t, t * t * t
		local next_x = weight0 * x0 + weight1 * x1 + weight2 * x2 + weight3 * x3
		local next_y = weight0 * y0 + weight1 * y1 + weight2 * y2 + weight3 * y3
		accumulate_line_segment(accumulation, width, height, previous_x, previous_y, next_x, next_y)
		previous_x, previous_y = next_x, next_y
	end
end

-- Adds the area of an outline to `accumulation`, a buffer for height rows of width pixels. The points are in pixels, with y down.
-- precision: As for accumulate_quadratic_curve; 1 is enough for glyphs.
local function accumulate_outline(accumulation, width, height, outline_points, precision)
	--: is(accumulation, Floats)
	--: is(width, Number)
	--: is(height, Number)
	--: is(outline_points, OutlinePoints)
	--: is(precision, Number)
	--: returns()
	local point_data = outline_points.point_data
	for _, contour_range in ipairs(outline_points.contour_ranges) do
		local first_offset = 3 * contour_range.start_point_index
		local start_x, start_y = point_data:get(first_offset), point_data:get(first_offset + 1)
		local current_x, current_y = start_x, start_y
		-- The control points since the last point on the curve. After the last point, the contour returns to its first point.
		local control_point_count, control1_x, control1_y, control2_x, control2_y = 0, 0, 0, 0, 0
		for index = 1, contour_range.contour_point_count do
			local x, y, point_type = start_x, start_y, 1
			if index < contour_range.contour_point_count then
				local point_offset = first_offset + 3 * index
				x, y, point_type = point_data:get(point_offset), point_data:get(point_offset + 1), point_data:get(point_offset + 2)
			end
			if point_type == 1 or point_type == 3 then
				if control_point_count == 0 then
					accumulate_line_segment(accumulation, width, height, current_x, current_y, x, y)
				elseif control_point_count == 1 then
					accumulate_quadratic_curve(accumulation, width, height, current_x, current_y, control1_x, control1_y, x, y, precision)
				else
					accumulate_cubic_curve(accumulation, width, height, current_x, current_y, control1_x, control1_y, control2_x, control2_y, x, y, precision)
				end
				current_x, current_y, control_point_count = x, y, 0
			elseif control_point_count == 0 then
				control1_x, control1_y, control_point_count = x, y, 1
			else
				control2_x, control2_y, control_point_count = x, y, 2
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
