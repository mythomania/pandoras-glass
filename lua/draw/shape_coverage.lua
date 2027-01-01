-- Calculates how much of each pixel a shape covers, row by row. Shapes are boxes with round corners, sharp or blurred, outlines, and any of
-- these with a hole. Positions are in device pixels. Ranges of pixels don't include x1.
local outline_areas = require("draw.outline_area")
local bounding_box_indexes = require("draw.bounding_box_index")
local harfbuzz = require("text.harfbuzz")
local memories = require("bind.memory")

local floor, ceil, min, max, sqrt, exp, abs = math.floor, math.ceil, math.min, math.max, math.sqrt, math.exp, math.abs
local acos, cos, sin, huge = math.acos, math.cos, math.sin, math.huge
local QUARTER = math.pi / 2

--: local Doubles = memories.Doubles
--: local Floats = memories.Floats
--: local Affine = harfbuzz.AffineTransform
--: local BoundingBox = bounding_box_indexes.BoundingBox
--: extends(RoundedBox, BoundingBox)
-- corners: eight radii, horizontal and vertical for each of top left, top right, bottom right and bottom left. nil: sharp corners.
--: RoundedBox = { x0 = Number, y0 = Number, x1 = Number, y1 = Number, corners = Optional(List(Number)) }
--: CornerRadii = {
--:   top_left_x = Number, top_left_y = Number, top_right_x = Number, top_right_y = Number,
--:   bottom_right_x = Number, bottom_right_y = Number, bottom_left_x = Number, bottom_left_y = Number,
--: }
--: BlurSlice = { top = Number, bottom = Number, x0 = Number, x1 = Number }
--: BoxParameters = { discriminator = "box", bounds = BoundingBox, corner_radii = CornerRadii }
--: BlurredBoxParameters = { discriminator = "blurred_box", bounds = BoundingBox, blur_standard_deviation = Number, slices = List(BlurSlice) }
--: RowsParameters = { discriminator = "rows", bounds = BoundingBox }
--: HoleParameters = { discriminator = "hole", source = Coverage, hole = Coverage, is_hole_inside_source = Boolean }
-- write_row(y, out, x0, x1) -> covered_x0, covered_x1, even_x0, even_x1, even_coverage
--   Calculates pixels x0 to x1 of row y. The coverage is 0 outside of covered_x0 to covered_x1, even_coverage from even_x0 to even_x1, and
--   out[x], from 0 to 1, in the rest. Rows can be requested in any order.
-- shape_parameters: for callers that do the calculation themselves. "rows" means that only write_row can do it.
--: Coverage = {
--:   write_row = Method({ Number, Doubles, Number, Number }, { Number, Number, Number, Number, Number }),
--:   shape_parameters = OneOf(BoxParameters, BlurredBoxParameters, RowsParameters, HoleParameters),
--: }

local M = {}

local CoverageFactory = {}
CoverageFactory.__index = CoverageFactory

-- row_width: rows can be requested for x from 0 to this.
function M.new(memory, row_width)
	--: is(memory, memories.Memory); is(row_width, Number)
	--: returns(CoverageFactory)
	return setmetatable({ memory = memory, row_width = row_width, accumulation_row = memory.Floats(outline_areas.get_accumulation_stride(row_width)), hole_row = nil }, CoverageFactory)
end

-- Returns the radii after reducing all of them by the same factor, if two on one side are longer than the side (CSS Backgrounds 3, 4.5).
function M.calculate_corner_radii(box)
	--: is(box, RoundedBox)
	--: returns(CornerRadii)
	local corners = box.corners or {}
	local width, height = box.x1 - box.x0, box.y1 - box.y0
	-- A corner with a width or height of 0 is sharp.
	local function radius(index, other_index) return max(0, (corners[other_index] or 0) > 0 and corners[index] or 0) end
	local top_left_x, top_left_y, top_right_x, top_right_y = radius(1, 2), radius(2, 1), radius(3, 4), radius(4, 3)
	local bottom_right_x, bottom_right_y, bottom_left_x, bottom_left_y = radius(5, 6), radius(6, 5), radius(7, 8), radius(8, 7)
	local scale = min(1, width / max(top_left_x + top_right_x, 1e-9), width / max(bottom_left_x + bottom_right_x, 1e-9), height / max(top_left_y + bottom_left_y, 1e-9), height / max(top_right_y + bottom_right_y, 1e-9))
	return { top_left_x = top_left_x * scale, top_left_y = top_left_y * scale, top_right_x = top_right_x * scale, top_right_y = top_right_y * scale, bottom_right_x = bottom_right_x * scale, bottom_right_y = bottom_right_y * scale, bottom_left_x = bottom_left_x * scale, bottom_left_y = bottom_left_y * scale }
end

-- Boxes ---------------------------------------------------------------------------

local BoxRows = {}
BoxRows.__index = BoxRows

function CoverageFactory:create_box(box)
	--: is(box, RoundedBox)
	--: returns(BoxRows)
	local radii = M.calculate_corner_radii(box)
	local upper_corner_height, lower_corner_height = max(radii.top_left_y, radii.top_right_y), max(radii.bottom_left_y, radii.bottom_right_y)
	local parameters = { discriminator = "box", bounds = box, corner_radii = radii }
	--: is(parameters, BoxParameters)
	return setmetatable({ accumulation_row = self.accumulation_row, row_width = self.row_width, x0 = box.x0, y0 = box.y0, x1 = box.x1, y1 = box.y1, radii = radii, straight_top = box.y0 + upper_corner_height,
		straight_bottom = box.y1 - lower_corner_height, is_sharp = upper_corner_height == 0 and lower_corner_height == 0, shape_parameters = parameters }, BoxRows)
end

-- Accumulates the part from from_y to to_y of an arc that is a quarter of an ellipse. radius_x is negative if the arc is to the left of the
-- center, and radius_y if it's above. is_downward: the direction of the edge.
local function accumulate_arc(accumulation_row, row_width, row_y, center_x, center_y, radius_x, radius_y, from_y, to_y, is_downward)
	--: is(accumulation_row, Floats); is(row_width, Number); is(row_y, Number); is(center_x, Number); is(center_y, Number)
	--: is(radius_x, Number); is(radius_y, Number); is(from_y, Number); is(to_y, Number); is(is_downward, Boolean)
	--: returns()
	-- The arc is split into chords that differ from it by less than 1/250 pixel.
	local from_angle, to_angle = acos(max(-1, min(1, (from_y - center_y) / radius_y))), acos(max(-1, min(1, (to_y - center_y) / radius_y)))
	local chord_count = 1 + floor(abs(to_angle - from_angle) * 6 * sqrt(max(abs(radius_x), abs(radius_y))))
	local start_x, start_y = center_x + radius_x * sin(from_angle), from_y - row_y
	for index = 1, chord_count do
		local angle = from_angle + (to_angle - from_angle) * index / chord_count
		local end_x, end_y = center_x + radius_x * sin(angle), index == chord_count and to_y - row_y or center_y + radius_y * cos(angle) - row_y
		if is_downward then outline_areas.accumulate_line_segment(accumulation_row, row_width, 1, start_x, start_y, end_x, end_y) else outline_areas.accumulate_line_segment(accumulation_row, row_width, 1, end_x, end_y, start_x, start_y) end
		start_x, start_y = end_x, end_y
	end
end

-- Accumulates the part of the left or right side that is in a row of pixels: the arcs of the two corners and the straight part between
-- them.
local function accumulate_side(accumulation_row, row_width, row_y, x, top, bottom, top_radius_x, top_radius_y, bottom_radius_x, bottom_radius_y, is_downward)
	--: is(accumulation_row, Floats); is(row_width, Number); is(row_y, Number); is(x, Number); is(top, Number); is(bottom, Number)
	--: is(top_radius_x, Number); is(top_radius_y, Number); is(bottom_radius_x, Number); is(bottom_radius_y, Number)
	--: is(is_downward, Boolean)
	--: returns()
	local from_y, to_y = max(row_y, top), min(row_y + 1, bottom)
	local straight_top, straight_bottom = top + top_radius_y, bottom - bottom_radius_y
	if top_radius_y > 0 and from_y < straight_top then accumulate_arc(accumulation_row, row_width, row_y, x + top_radius_x, straight_top, -top_radius_x, -top_radius_y, from_y, min(to_y, straight_top), is_downward) end
	local straight_from, straight_to = max(from_y, straight_top), min(to_y, straight_bottom)
	if straight_from < straight_to then
		if is_downward then outline_areas.accumulate_line_segment(accumulation_row, row_width, 1, x, straight_from - row_y, x, straight_to - row_y) else outline_areas.accumulate_line_segment(accumulation_row, row_width, 1, x, straight_to - row_y, x, straight_from - row_y) end
	end
	if bottom_radius_y > 0 and to_y > straight_bottom then accumulate_arc(accumulation_row, row_width, row_y, x + bottom_radius_x, straight_bottom, -bottom_radius_x, bottom_radius_y, max(from_y, straight_bottom), to_y, is_downward) end
end

-- Returns how far a round corner is from the side of the box, at a vertical distance from the center of its ellipse.
local function calculate_corner_inset(radius_x, radius_y, distance)
	if distance <= 0 or radius_y <= 0 then return 0 end
	if distance >= radius_y then return radius_x end
	return radius_x * (1 - sqrt(1 - distance * distance / (radius_y * radius_y)))
end

function BoxRows:write_row(y, out, x0, x1)
	--: is(y, Number); is(out, Doubles); is(x0, Number); is(x1, Number)
	--: returns(Number, Number, Number, Number, Number)
	local box_x0, box_x1, covered_height = self.x0, self.x1, min(y + 1, self.y1) - max(y, self.y0)
	local covered_x0, covered_x1 = max(x0, floor(box_x0)), min(x1, ceil(box_x1))
	if covered_height <= 0 or covered_x0 >= covered_x1 then return x0, x0, x0, x0, 0 end
	if self.is_sharp or y >= self.straight_top and y + 1 <= self.straight_bottom then
		local even_x0, even_x1 = max(covered_x0, ceil(box_x0)), min(covered_x1, floor(box_x1))
		if even_x0 >= even_x1 then
			for x = covered_x0, covered_x1 - 1 do out:set(x, covered_height * max(0, min(x + 1, box_x1) - max(x, box_x0))) end
			return covered_x0, covered_x1, covered_x1, covered_x1, 0
		end
		if covered_x0 < even_x0 then out:set(covered_x0, covered_height * (even_x0 - box_x0)) end
		if covered_x1 > even_x1 then out:set(even_x1, covered_height * (box_x1 - even_x1)) end
		return covered_x0, covered_x1, even_x0, even_x1, covered_height
	end
	-- The largest insets within the row.
	local radii = self.radii
	local from_y, to_y = max(y, self.y0), min(y + 1, self.y1)
	local above_top, below_bottom = self.y0 - from_y, to_y - self.y1
	local left_inset = max(calculate_corner_inset(radii.top_left_x, radii.top_left_y, above_top + radii.top_left_y), calculate_corner_inset(radii.bottom_left_x, radii.bottom_left_y, below_bottom + radii.bottom_left_y))
	local right_inset = max(calculate_corner_inset(radii.top_right_x, radii.top_right_y, above_top + radii.top_right_y), calculate_corner_inset(radii.bottom_right_x, radii.bottom_right_y, below_bottom + radii.bottom_right_y))
	-- Always accumulates the whole row. Starting at x0 would give slightly different results, which are visible where two parts meet.
	local accumulation_row, row_width = self.accumulation_row, self.row_width
	local first_x, end_x = max(0, floor(box_x0)), min(row_width, ceil(box_x1))
	local even_x0, even_x1 = max(first_x, ceil(box_x0 + left_inset)), min(end_x, floor(box_x1 - right_inset))
	if even_x0 >= even_x1 then even_x0, even_x1 = end_x, end_x end
	-- The cells between them aren't used.
	accumulation_row:fill(first_x, even_x0 - first_x + 2, 0)
	accumulation_row:fill(even_x1, end_x - even_x1 + 2, 0)
	accumulate_side(accumulation_row, row_width, y, box_x0, self.y0, self.y1, radii.top_left_x, radii.top_left_y, radii.bottom_left_x, radii.bottom_left_y, true)
	accumulate_side(accumulation_row, row_width, y, box_x1, self.y0, self.y1, -radii.top_right_x, radii.top_right_y, -radii.bottom_right_x, radii.bottom_right_y, false)
	local sum = 0
	for x = first_x, even_x0 - 1 do
		sum = sum + accumulation_row:get(x)
		if x >= covered_x0 and x < covered_x1 then out:set(x, max(0, min(1, sum))) end
	end
	if even_x1 < end_x then
		sum = covered_height
		for x = even_x1, end_x - 1 do
			sum = sum + accumulation_row:get(x)
			if x >= covered_x0 and x < covered_x1 then out:set(x, max(0, min(1, sum))) end
		end
	end
	even_x0, even_x1 = max(covered_x0, even_x0), min(covered_x1, even_x1)
	if even_x0 >= even_x1 then even_x0, even_x1 = covered_x1, covered_x1 end
	return covered_x0, covered_x1, even_x0, even_x1, covered_height
end

--: extends(BoxRows, Coverage)

-- Blurred boxes ----------------------------------------------------------------------

-- The cumulative distribution function of the normal distribution (Abramowitz and Stegun 7.1.26). The error is at most 1.5e-7.
local function calculate_normal_distribution(value)
	local scaled = abs(value) * 0.7071067811865476
	local t = 1 / (1 + 0.3275911 * scaled)
	local tail = t * (0.254829592 + t * (-0.284496736 + t * (1.421413741 + t * (-1.453152027 + t * 1.061405429)))) * exp(-scaled * scaled) / 2
	return value < 0 and tail or 1 - tail
end

local BlurredBoxRows = {}
BlurredBoxRows.__index = BlurredBoxRows
-- Blurs are cut off at this many standard deviations. What remains is 0.13 %, less than half of 1/255.
M.BLUR_CUTOFF_DEVIATIONS = 3

-- A blurred box is the sum of horizontal slices, each of which is a function of x times a function of y. The height of the corners is split
-- at equal angles, and the part between them is one slice.
function CoverageFactory:create_blurred_box(box, standard_deviation)
	--: is(box, RoundedBox); is(standard_deviation, Number)
	--: returns(BlurredBoxRows)
	local radii = M.calculate_corner_radii(box)
	-- A pixel shows the mean of its area, which is like another blur with a standard deviation of 1 / sqrt(12).
	local effective_deviation = sqrt(standard_deviation * standard_deviation + 1 / 12)
	local slices = {}
	--: is(slices, List(BlurSlice))
	local function add_slice(top, bottom)
		if bottom > top then
			local middle = (top + bottom) / 2
			local above_top, below_bottom = box.y0 - middle, middle - box.y1
			local slice = { top = top, bottom = bottom,
				x0 = box.x0 + max(calculate_corner_inset(radii.top_left_x, radii.top_left_y, above_top + radii.top_left_y), calculate_corner_inset(radii.bottom_left_x, radii.bottom_left_y, below_bottom + radii.bottom_left_y)),
				x1 = box.x1 - max(calculate_corner_inset(radii.top_right_x, radii.top_right_y, above_top + radii.top_right_y), calculate_corner_inset(radii.bottom_right_x, radii.bottom_right_y, below_bottom + radii.bottom_right_y)) }
			--: is(slice, BlurSlice)
			slices[#slices + 1] = slice
		end
	end
	local upper_corner_height, lower_corner_height = max(radii.top_left_y, radii.top_right_y), max(radii.bottom_left_y, radii.bottom_right_y)
	local top, bottom = box.y0 + upper_corner_height, max(box.y0 + upper_corner_height, box.y1 - lower_corner_height)
	local slice_count = upper_corner_height > 0 and 6 + min(40, ceil(2.5 * upper_corner_height / effective_deviation)) or 0
	for index = 1, slice_count do
		add_slice(box.y0 + upper_corner_height * (1 - cos((index - 1) / slice_count * QUARTER)), box.y0 + upper_corner_height * (1 - cos(index / slice_count * QUARTER)))
	end
	add_slice(top, bottom)
	slice_count = lower_corner_height > 0 and 6 + min(40, ceil(2.5 * lower_corner_height / effective_deviation)) or 0
	local curved_height = box.y1 - bottom
	for index = slice_count, 1, -1 do
		add_slice(box.y1 - curved_height * (1 - cos(index / slice_count * QUARTER)), box.y1 - curved_height * (1 - cos((index - 1) / slice_count * QUARTER)))
	end
	local reach = M.BLUR_CUTOFF_DEVIATIONS * effective_deviation
	local first_x, end_x = floor(box.x0 - reach), ceil(box.x1 + reach)
	-- Between these, all slices have reached their maximum.
	local even_x0, even_x1 = ceil(box.x0 + max(radii.top_left_x, radii.bottom_left_x) + reach), floor(box.x1 - max(radii.top_right_x, radii.bottom_right_x) - reach)
	if even_x0 >= even_x1 then even_x0, even_x1 = end_x, end_x end
	local parameters = { discriminator = "blurred_box", bounds = { x0 = first_x, y0 = floor(box.y0 - reach), x1 = end_x, y1 = ceil(box.y1 + reach) }, blur_standard_deviation = effective_deviation, slices = slices }
	--: is(parameters, BlurredBoxParameters)
	return setmetatable({ memory = self.memory, effective_deviation = effective_deviation, slices = slices, first_x = first_x, end_x = end_x, even_x0 = even_x0, even_x1 = even_x1, y0 = box.y0 - reach, y1 = box.y1 + reach,
		prepared_x0 = 0, prepared_x1 = 0, prepared_coverage = nil, shape_parameters = parameters }, BlurredBoxRows)
end

-- Calculates all slices for pixels x0 to x1, except between even_x0 and even_x1.
function BlurredBoxRows:prepare_slices(x0, x1)
	--: is(x0, Number); is(x1, Number)
	--: returns(Doubles)
	local slice_count, width, effective_deviation = #self.slices, x1 - x0, self.effective_deviation
	local prepared_coverage = self.memory.Doubles(max(1, slice_count * width))
	for index, slice in ipairs(self.slices) do
		local row_offset, slice_x0, slice_x1 = (index - 1) * width - x0, slice.x0, slice.x1
		for x = x0, min(x1, self.even_x0) - 1 do prepared_coverage:set(row_offset + x, calculate_normal_distribution((x + 0.5 - slice_x0) / effective_deviation) - calculate_normal_distribution((x + 0.5 - slice_x1) / effective_deviation)) end
		for x = max(x0, self.even_x1), x1 - 1 do prepared_coverage:set(row_offset + x, calculate_normal_distribution((x + 0.5 - slice_x0) / effective_deviation) - calculate_normal_distribution((x + 0.5 - slice_x1) / effective_deviation)) end
	end
	self.prepared_coverage, self.prepared_x0, self.prepared_x1 = prepared_coverage, x0, x1
	return prepared_coverage
end

function BlurredBoxRows:write_row(y, out, x0, x1)
	--: is(y, Number); is(out, Doubles); is(x0, Number); is(x1, Number)
	--: returns(Number, Number, Number, Number, Number)
	local covered_x0, covered_x1 = max(x0, self.first_x), min(x1, self.end_x)
	if covered_x0 >= covered_x1 or y + 1 <= self.y0 or y >= self.y1 then return x0, x0, x0, x0, 0 end
	local prepared_coverage = self.prepared_coverage
	if not prepared_coverage or covered_x0 < self.prepared_x0 or covered_x1 > self.prepared_x1 then prepared_coverage = self:prepare_slices(covered_x0, covered_x1) end
	local effective_deviation, width, prepared_x0 = self.effective_deviation, self.prepared_x1 - self.prepared_x0, self.prepared_x0
	local even_x0, even_x1 = min(covered_x1, max(covered_x0, self.even_x0)), max(covered_x0, min(covered_x1, self.even_x1))
	if even_x0 >= even_x1 then even_x0, even_x1 = covered_x1, covered_x1 end
	out:fill(covered_x0, even_x0 - covered_x0, 0)
	out:fill(even_x1, covered_x1 - even_x1, 0)
	local even_coverage = 0
	for index, slice in ipairs(self.slices) do
		local weight = calculate_normal_distribution((slice.bottom - y - 0.5) / effective_deviation) - calculate_normal_distribution((slice.top - y - 0.5) / effective_deviation)
		if weight > 1e-6 then
			even_coverage = even_coverage + weight
			local row_offset = (index - 1) * width - prepared_x0
			for x = covered_x0, even_x0 - 1 do out:set(x, out:get(x) + weight * prepared_coverage:get(row_offset + x)) end
			for x = even_x1, covered_x1 - 1 do out:set(x, out:get(x) + weight * prepared_coverage:get(row_offset + x)) end
		end
	end
	return covered_x0, covered_x1, even_x0, even_x1, min(1, even_coverage)
end

--: extends(BlurredBoxRows, Coverage)

-- Outlines -------------------------------------------------------------------------------

local function create_rows_parameters(x0, y0, x1, y1)
	--: is(x0, Number); is(y0, Number); is(x1, Number); is(y1, Number)
	--: returns(RowsParameters)
	local parameters = { discriminator = "rows", bounds = { x0 = x0, y0 = y0, x1 = x1, y1 = y1 } }
	--: is(parameters, RowsParameters)
	return parameters
end

local OutlineRows = {}
OutlineRows.__index = OutlineRows

-- to_device: from the coordinates of the contours to device pixels. Only the part within the box is calculated.
function CoverageFactory:create_outline(contours, to_device, x0, y0, x1, y1)
	--: is(contours, List(harfbuzz.GlyphContour)); is(to_device, Affine); is(x0, Number); is(y0, Number); is(x1, Number); is(y1, Number)
	--: returns(OutlineRows)
	local width, height = max(0, x1 - x0), max(0, y1 - y0)
	local outline_points = outline_areas.create_outline_points(self.memory, contours, outline_areas.include_every_point)
	local point_data = outline_points.point_data
	for offset = 0, point_data:size() - 3, 3 do
		local x, y = point_data:get(offset), point_data:get(offset + 1)
		point_data:set(offset, to_device.a * x + to_device.c * y + to_device.e - x0)
		point_data:set(offset + 1, to_device.b * x + to_device.d * y + to_device.f - y0)
	end
	local accumulation = self.memory.Floats(outline_areas.get_accumulation_stride(width) * height)
	outline_areas.accumulate_outline(accumulation, width, height, outline_points, 25)
	return setmetatable({ accumulation = accumulation, x0 = x0, y0 = y0, x1 = x1, y1 = y1, stride = outline_areas.get_accumulation_stride(width), shape_parameters = create_rows_parameters(x0, y0, x1, y1) }, OutlineRows)
end

function OutlineRows:write_row(y, out, x0, x1)
	--: is(y, Number); is(out, Doubles); is(x0, Number); is(x1, Number)
	--: returns(Number, Number, Number, Number, Number)
	local covered_x0, covered_x1 = max(x0, self.x0), min(x1, self.x1)
	if y < self.y0 or y >= self.y1 or covered_x0 >= covered_x1 then return x0, x0, x0, x0, 0 end
	local accumulation, row_offset = self.accumulation, (y - self.y0) * self.stride - self.x0
	-- Each row begins with a sum of 0, so the order of the rows doesn't matter.
	local sum, found_x0, found_x1, full_x0, full_x1 = 0, covered_x1, covered_x0, covered_x1, covered_x1
	for x = self.x0, covered_x1 - 1 do
		sum = sum + accumulation:get(row_offset + x)
		if x >= covered_x0 then
			local coverage = abs(sum)
			-- Rounding errors keep the sums from being exactly 0 or 1.
			if coverage < 1e-4 then
				coverage = 0
			else
				if found_x0 == covered_x1 then found_x0 = x end
				found_x1 = x + 1
				if coverage > 0.9999 then
					coverage = 1
					-- Only the first run of full pixels is returned. Shapes with more than one are rare.
					if full_x0 == covered_x1 then full_x0, full_x1 = x, x + 1 elseif full_x1 == x then full_x1 = x + 1 end
				end
			end
			out:set(x, coverage)
		end
	end
	if found_x0 >= found_x1 then return x0, x0, x0, x0, 0 end
	return found_x0, found_x1, full_x0, full_x1, 1
end

--: extends(OutlineRows, Coverage)

-- Transformed coverage -----------------------------------------------------------------------

local TransformedRows = {}
TransformedRows.__index = TransformedRows

-- Transforms pixels 0 to source_width and 0 to source_height of another coverage, for blurred shapes that are rotated.
-- to_source: from device pixels to pixels of the source.
function CoverageFactory:create_transformed(source, x0, y0, x1, y1, to_source, source_width, source_height)
	--: is(source, Coverage); is(x0, Number); is(y0, Number); is(x1, Number); is(y1, Number); is(to_source, Affine)
	--: is(source_width, Number); is(source_height, Number)
	--: returns(TransformedRows)
	-- With a transparent margin, so that samples at the edges can read beyond them.
	local mask, source_row = self.memory.Floats((source_width + 2) * (source_height + 2)), self.memory.Doubles(max(1, source_width))
	for y = 0, source_height - 1 do
		local covered_x0, covered_x1, even_x0, even_x1, even_coverage = source:write_row(y, source_row, 0, source_width)
		local row_offset = (y + 1) * (source_width + 2) + 1
		for x = covered_x0, covered_x1 - 1 do mask:set(row_offset + x, x >= even_x0 and x < even_x1 and even_coverage or source_row:get(x)) end
	end
	return setmetatable({ mask = mask, to_source = to_source, mask_width = source_width + 2, mask_height = source_height + 2, x0 = x0, y0 = y0, x1 = x1, y1 = y1, shape_parameters = create_rows_parameters(x0, y0, x1, y1) }, TransformedRows)
end

-- Returns the part of low to high in which start + t * step is between 0 and limit. It's empty if the first result is above the second.
local function clip_parameter_range(low, high, start, step, limit)
	--: is(low, Number); is(high, Number); is(start, Number); is(step, Number); is(limit, Number)
	--: returns(Number, Number)
	if step == 0 then
		if start < 0 or start > limit then return huge, -huge end
		return low, high
	end
	local at_zero, at_limit = -start / step, (limit - start) / step
	return max(low, min(at_zero, at_limit)), min(high, max(at_zero, at_limit))
end

function TransformedRows:write_row(y, out, x0, x1)
	--: is(y, Number); is(out, Doubles); is(x0, Number); is(x1, Number)
	--: returns(Number, Number, Number, Number, Number)
	if y < self.y0 or y >= self.y1 then return x0, x0, x0, x0, 0 end
	local to_source, mask, mask_width, mask_height = self.to_source, self.mask, self.mask_width, self.mask_height
	-- In pixels of the mask, whose centers are at whole numbers.
	local start_u = to_source.a * 0.5 + to_source.c * (y + 0.5) + to_source.e + 0.5
	local start_v = to_source.b * 0.5 + to_source.d * (y + 0.5) + to_source.f + 0.5
	local step_u, step_v = to_source.a, to_source.b
	local low, high = clip_parameter_range(max(x0, self.x0), min(x1, self.x1) - 1, start_u, step_u, mask_width - 1.001)
	low, high = clip_parameter_range(low, high, start_v, step_v, mask_height - 1.001)
	if low > high then return x0, x0, x0, x0, 0 end
	local covered_x0, covered_x1 = ceil(low), floor(high) + 1
	if covered_x0 >= covered_x1 then return x0, x0, x0, x0, 0 end
	for x = covered_x0, covered_x1 - 1 do
		local u, v = start_u + x * step_u, start_v + x * step_v
		local whole_u, whole_v = floor(u), floor(v)
		local fraction_u, fraction_v = u - whole_u, v - whole_v
		local offset = whole_v * mask_width + whole_u
		out:set(x, (mask:get(offset) * (1 - fraction_u) + mask:get(offset + 1) * fraction_u) * (1 - fraction_v) + (mask:get(offset + mask_width) * (1 - fraction_u) + mask:get(offset + mask_width + 1) * fraction_u) * fraction_v)
	end
	return covered_x0, covered_x1, covered_x1, covered_x1, 0
end

--: extends(TransformedRows, Coverage)

-- Holes ------------------------------------------------------------------------------------

local HoleRows = {}
HoleRows.__index = HoleRows

-- is_hole_inside_source: the hole is within the source and both are sharp, so that their coverages can be subtracted exactly.
function CoverageFactory:create_with_hole(source, hole, is_hole_inside_source)
	--: is(source, Coverage)
	--: is(hole, Coverage)
	--: is(is_hole_inside_source, Boolean)
	--: returns(HoleRows)
	local hole_row = self.hole_row
	if not hole_row then
		hole_row = self.memory.Doubles(self.row_width)
		self.hole_row = hole_row
	end
	local parameters = { discriminator = "hole", source = source, hole = hole, is_hole_inside_source = is_hole_inside_source }
	--: is(parameters, HoleParameters)
	return setmetatable({ source = source, hole = hole, hole_row = hole_row, is_hole_inside_source = is_hole_inside_source, shape_parameters = parameters }, HoleRows)
end

function HoleRows:write_row(y, out, x0, x1)
	--: is(y, Number); is(out, Doubles); is(x0, Number); is(x1, Number)
	--: returns(Number, Number, Number, Number, Number)
	local source, hole, hole_row, is_hole_inside_source = self.source, self.hole, self.hole_row, self.is_hole_inside_source
	local covered_x0, covered_x1, even_x0, even_x1, even_coverage = source:write_row(y, out, x0, x1)
	if covered_x0 >= covered_x1 then return covered_x0, covered_x1, even_x0, even_x1, even_coverage end
	local hole_x0, hole_x1, hole_even_x0, hole_even_x1, hole_coverage = hole:write_row(y, hole_row, covered_x0, covered_x1)
	if hole_x0 >= hole_x1 then return covered_x0, covered_x1, even_x0, even_x1, even_coverage end
	local result_even_x0, result_even_x1, result_coverage = covered_x1, covered_x1, 0
	if hole_even_x0 < hole_even_x1 and hole_coverage >= 0.9999 then
		-- The hole is completely solid here, so nothing remains.
		result_even_x0, result_even_x1 = hole_even_x0, hole_even_x1
	elseif max(even_x0, hole_even_x0) < min(even_x1, hole_even_x1) then
		result_even_x0, result_even_x1, result_coverage = max(even_x0, hole_even_x0), min(even_x1, hole_even_x1), is_hole_inside_source and max(0, even_coverage - hole_coverage) or even_coverage * (1 - hole_coverage)
	end
	for part = 1, 2 do
		local part_x0, part_x1 = covered_x0, result_even_x0
		if part == 2 then part_x0, part_x1 = result_even_x1, covered_x1 end
		for x = part_x0, part_x1 - 1 do
			local source_coverage = x >= even_x0 and x < even_x1 and even_coverage or out:get(x)
			local removed_coverage = (x < hole_x0 or x >= hole_x1) and 0 or x >= hole_even_x0 and x < hole_even_x1 and hole_coverage or hole_row:get(x)
			out:set(x, is_hole_inside_source and max(0, source_coverage - removed_coverage) or source_coverage * (1 - removed_coverage))
		end
	end
	return covered_x0, covered_x1, result_even_x0, result_even_x1, result_coverage
end

--: extends(HoleRows, Coverage)

return M
