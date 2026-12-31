-- Turns glyph outlines (text.harfbuzz) into antialiased coverage masks: hints them vertically, and computes the exact area that they cover
-- of each pixel (draw.outline_area).
local area = require("draw.outline_area")
local fonts = require("text.fonts")
local harfbuzz = require("text.harfbuzz")
local memories = require("bind.memory")

local floor, ceil, min, max, abs, sqrt = math.floor, math.ceil, math.min, math.max, math.abs, math.sqrt

--: local Contour = harfbuzz.GlyphContour
--: local Affine = harfbuzz.AffineTransform
--: local Floats = memories.Floats
--: local Shape = area.OutlinePoints
--: local Doubles = memories.Doubles
-- left, top: The upper left corner in whole pixels, relative to the whole pixel on the baseline where the glyph is. y grows upward.
--
-- Has either alpha, the coverage to draw in the text color, or color_pixels, premultiplied 0xAARRGGBB pixels to draw as they are. Has
-- neither if it is empty. uses_text_color: Whether some of color_pixels were drawn in the text color.
--: GlyphBitmap = { width = Number, height = Number, left = Number, top = Number, alpha = Optional(memories.Bytes), color_pixels = Optional(memories.UInt32s), uses_text_color = Optional(Boolean) }
-- Hinting ignores implied points, because they follow from the hinted control points around them.
local function is_explicit_point(point_kind) return point_kind ~= 3 end

-- Vertical hinting as in FreeType's light autohinter (Werner Lemberg, "The FreeType auto-hinter", and src/autofit/aflatin.c). It only moves
-- y; x and the advances stay the same.
--
-- The blue zones (baseline, x-height, cap height, ascender, descender) are measured with reference characters. A horizontal edge in a zone
-- snaps to it. The width of a horizontal stem is lightly quantized, and one of its edges is aligned to the pixel grid. All other points are
-- interpolated between the moved edges.

-- A top zone is at the top of its characters, and a bottom zone at the bottom.
local BLUE_ZONE_REFERENCES = {
	{ is_top = true, characters = "THEZOCQS" },
	{ is_top = true, characters = "xzroesc" },
	{ is_top = true, characters = "bdhkl" },
	{ is_top = false, characters = "HEZLOCUSxzroesc" },
	{ is_top = false, characters = "pqgjy" },
}

-- Returns 1 if the ink is to the right of the contour's direction, as in TrueType (clockwise outer contours), and -1 if it is to the left,
-- as in PostScript outlines. The contour with the largest area decides.
local function get_ink_direction(shape)
	--: is(shape, Shape)
	--: returns(Number)
	local point_data, largest_area, direction = shape.point_data, 0, 1
	for _, contour_range in ipairs(shape.contour_ranges) do
		local doubled_area = 0
		for i = 0, contour_range.contour_point_count - 1 do
			local p, q = 3 * (contour_range.start_point_index + i), 3 * (contour_range.start_point_index + (i + 1) % contour_range.contour_point_count)
			doubled_area = doubled_area + (point_data:get(p) * point_data:get(q + 1) - point_data:get(q) * point_data:get(p + 1))
		end
		if abs(doubled_area) > largest_area then largest_area, direction = abs(doubled_area), doubled_area < 0 and 1 or -1 end
	end
	return direction
end

-- A horizontal part of an outline: consecutive points at the same y, or a single point where the contour changes its vertical direction.
-- is_top: The ink is below it. target_y: Where hinting moves it, in pixels.
--: HorizontalSegment = { font_y = Number, min_x = Number, max_x = Number, is_top = Boolean, is_flat = Boolean, target_y = Optional(Number) }
local function find_horizontal_segments(shape, tolerance)
	--: is(shape, Shape)
	--: returns(List(HorizontalSegment))
	local horizontal_segments = {}
	--: is(horizontal_segments, List(HorizontalSegment))
	local point_data, ink_direction = shape.point_data, get_ink_direction(shape)
	for _, contour_range in ipairs(shape.contour_ranges) do
		local point_count = contour_range.contour_point_count
		-- Returns the offset in point_data. Point indices wrap around.
		local function get_point_offset(point_index) return 3 * (contour_range.start_point_index + point_index % point_count) end
		if point_count >= 2 then
			-- Starts where y changes, so that no run continues from the end to the beginning.
			local start_index
			for i = 0, point_count - 1 do
				if abs(point_data:get(get_point_offset(i) + 1) - point_data:get(get_point_offset(i - 1) + 1)) > tolerance then start_index = i break end
			end
			if start_index then
				local run_start = 0
				while run_start < point_count do
					local first_offset = get_point_offset(start_index + run_start)
					local y = point_data:get(first_offset + 1)
					local run_end = run_start + 1
					while run_end < point_count and abs(point_data:get(get_point_offset(start_index + run_end) + 1) - y) <= tolerance do run_end = run_end + 1 end
					local last_offset, previous_offset, next_offset = get_point_offset(start_index + run_end - 1), get_point_offset(start_index + run_start - 1), get_point_offset(start_index + run_end)
					local min_x, max_x = math.huge, -math.huge
					for j = run_start, run_end - 1 do
						local x = point_data:get(get_point_offset(start_index + j))
						min_x, max_x = min(min_x, x), max(max_x, x)
					end
					local previous_y, next_y = point_data:get(previous_offset + 1), point_data:get(next_offset + 1)
					local is_minimum, is_maximum = previous_y > y and next_y > y, previous_y < y and next_y < y
					-- As in FreeType, a straight run between points on the curve is flat. A run that ends at a control point is a round
					-- extreme.
					local is_horizontal_run = run_end - run_start >= 2 and max_x - min_x > tolerance
					local is_flat = is_horizontal_run and point_data:get(first_offset + 2) == 1 and point_data:get(last_offset + 2) == 1
					if is_horizontal_run or is_minimum or is_maximum then
						local dx = point_data:get(last_offset) - point_data:get(first_offset)
						if not is_horizontal_run then
							local previous_x, next_x = point_data:get(previous_offset), point_data:get(next_offset)
							dx = next_x - previous_x
							-- A round extreme includes its surroundings.
							min_x = min(min_x, (previous_x + min_x) / 2, (next_x + min_x) / 2)
							max_x = max(max_x, (previous_x + max_x) / 2, (next_x + max_x) / 2)
						end
						if dx ~= 0 then
							horizontal_segments[#horizontal_segments + 1] = { font_y = y, min_x = min_x, max_x = max_x, is_top = dx * ink_direction > 0, is_flat = is_flat }
						end
					end
					run_start = run_end
				end
			end
		end
	end
	return horizontal_segments
end

-- Pairs each top edge with the nearest bottom edge below it that overlaps it and is at most max_width away. Each edge belongs to one stem
-- at most, and narrow stems are preferred.
--: HorizontalStem = { top = HorizontalSegment, bottom = HorizontalSegment, width = Number }
local function find_horizontal_stems(horizontal_segments, max_width)
	--: is(horizontal_segments, List(HorizontalSegment))
	--: returns(List(HorizontalStem))
	local candidates = {}
	--: is(candidates, List(HorizontalStem))
	for _, top_segment in ipairs(horizontal_segments) do
		if top_segment.is_top then
			for _, bottom_segment in ipairs(horizontal_segments) do
				if not bottom_segment.is_top and bottom_segment.font_y < top_segment.font_y and top_segment.font_y - bottom_segment.font_y <= max_width and min(top_segment.max_x, bottom_segment.max_x) > max(top_segment.min_x, bottom_segment.min_x) then
					candidates[#candidates + 1] = { top = top_segment, bottom = bottom_segment, width = top_segment.font_y - bottom_segment.font_y }
				end
			end
		end
	end
	table.sort(candidates, function(p, q) return p.width < q.width end)
	local is_segment_used, horizontal_stems = {}, {}
	--: is(is_segment_used, Map(HorizontalSegment, Boolean))
	for _, stem in ipairs(candidates) do
		if not is_segment_used[stem.top] and not is_segment_used[stem.bottom] then
			is_segment_used[stem.top], is_segment_used[stem.bottom] = true, true
			horizontal_stems[#horizontal_stems + 1] = stem
		end
	end
	return horizontal_stems
end

local function calculate_mean(values)
	--: is(values, List(Number))
	--: returns(Optional(Number))
	local sum = 0
	for _, value in ipairs(values) do sum = sum + value end
	return #values > 0 and sum / #values or nil
end

-- reference_y: Where the flat extremes of the reference characters are. overshoot_y: Where the round ones are. Both are in font units.
--: BlueZone = { is_top = Boolean, reference_y = Number, overshoot_y = Number }
-- standard_stem_width: The median width of the horizontal stems of these characters, which FreeType calls the standard width. nil if there
-- are none.
--: HintingMetrics = { blue_zones = List(BlueZone), standard_stem_width = Optional(Number) }

local function measure_hinting_metrics(memory, face)
	--: is(memory, memories.Memory)
	--: is(face, fonts.Face)
	--: returns(HintingMetrics)
	local blue_zones, stem_widths, tolerance = {}, {}, face.units_per_em / 1000
	--: is(blue_zones, List(BlueZone))
	for _, reference in ipairs(BLUE_ZONE_REFERENCES) do
		local flat_extremes, round_extremes = {}, {}
		for character in reference.characters:gmatch(".") do
			local code_point = character:byte()
			local glyph_id = code_point and face.harfbuzz_font:find_glyph(code_point)
			local contours = glyph_id and face.harfbuzz_font:get_outline(glyph_id)
			if contours then
				local horizontal_segments = find_horizontal_segments(area.create_outline_points(memory, contours, is_explicit_point), tolerance)
				local extreme_segment
				for _, segment in ipairs(horizontal_segments) do
					if segment.is_top == reference.is_top and (not extreme_segment or (reference.is_top and segment.font_y > extreme_segment.font_y) or (not reference.is_top and segment.font_y < extreme_segment.font_y)) then
						extreme_segment = segment
					end
				end
				if extreme_segment then
					local extremes = extreme_segment.is_flat and flat_extremes or round_extremes
					extremes[#extremes + 1] = extreme_segment.font_y
				end
				for _, stem in ipairs(find_horizontal_stems(horizontal_segments, face.units_per_em / 4)) do stem_widths[#stem_widths + 1] = stem.width end
			end
		end
		local mean_flat_y, mean_round_y = calculate_mean(flat_extremes), calculate_mean(round_extremes)
		local reference_y = mean_flat_y or mean_round_y
		if reference_y then blue_zones[#blue_zones + 1] = { is_top = reference.is_top, reference_y = reference_y, overshoot_y = mean_round_y or reference_y } end
	end
	table.sort(stem_widths)
	return { blue_zones = blue_zones, standard_stem_width = stem_widths[floor((#stem_widths + 1) / 2)] }
end

-- Returns the hinted width of a stem in pixels, as in af_latin_compute_stem_width of FreeType without vertical snapping (the light and
-- normal modes).
-- scaled_width, standard_width: In pixels. standard_width can be nil.
local function calculate_stem_width(scaled_width, has_round_edge, standard_width)
	if has_round_edge then
		if scaled_width < 80 / 64 then scaled_width = 1 end
	elseif scaled_width < 56 / 64 then
		scaled_width = 56 / 64
	end
	if standard_width then
		if abs(scaled_width - standard_width) < 40 / 64 then return max(standard_width, 48 / 64) end
		if scaled_width < 3 then
			local whole_pixels = floor(scaled_width)
			local fraction = scaled_width - whole_pixels
			if fraction >= 10 / 64 and fraction < 32 / 64 then
				fraction = 10 / 64
			elseif fraction >= 32 / 64 and fraction < 54 / 64 then
				fraction = 54 / 64
			end
			return whole_pixels + fraction
		end
		return floor(scaled_width + 0.5)
	end
	return scaled_width
end

-- Returns a function that converts y in font units into the hinted y in pixels, y up.
local function create_y_hinter(face, hinting_metrics, shape, pixels_per_unit)
	--: is(face, fonts.Face)
	--: is(hinting_metrics, HintingMetrics)
	--: is(shape, Shape)
	--: returns(Function({ Number }, { Number }))
	local tolerance = face.units_per_em / 1000
	local horizontal_segments = find_horizontal_segments(shape, tolerance)
	local standard_width = hinting_metrics.standard_stem_width and hinting_metrics.standard_stem_width * pixels_per_unit
	local zone_tolerance = min(face.units_per_em / 40, 0.5 / pixels_per_unit)
	local function round(value) return floor(value + 0.5) end
	-- Edges in blue zones.
	for _, segment in ipairs(horizontal_segments) do
		local nearest_zone, nearest_distance
		for _, blue_zone in ipairs(hinting_metrics.blue_zones) do
			if blue_zone.is_top == segment.is_top then
				local min_y, max_y = min(blue_zone.reference_y, blue_zone.overshoot_y) - zone_tolerance, max(blue_zone.reference_y, blue_zone.overshoot_y) + zone_tolerance
				local distance = abs(segment.font_y - blue_zone.reference_y)
				if segment.font_y >= min_y and segment.font_y <= max_y and (not nearest_distance or distance < nearest_distance) then nearest_zone, nearest_distance = blue_zone, distance end
			end
		end
		if nearest_zone then segment.target_y = round(nearest_zone.reference_y * pixels_per_unit) + round((segment.font_y - nearest_zone.reference_y) * pixels_per_unit) end
	end
	-- A stem keeps its edge in a blue zone. Another stem below 1.5 pixels is centered on a row of pixels, and the lower edge of a wider one
	-- is rounded (af_latin_hint_edges).
	for _, stem in ipairs(find_horizontal_stems(horizontal_segments, face.units_per_em / 4)) do
		local top_segment, bottom_segment = stem.top, stem.bottom
		local scaled_stem_width = calculate_stem_width(stem.width * pixels_per_unit, not (top_segment.is_flat and bottom_segment.is_flat), standard_width)
		if top_segment.target_y and not bottom_segment.target_y then
			bottom_segment.target_y = top_segment.target_y - scaled_stem_width
		elseif bottom_segment.target_y and not top_segment.target_y then
			top_segment.target_y = bottom_segment.target_y + scaled_stem_width
		elseif not top_segment.target_y then
			local lower_target_y = scaled_stem_width < 1.5 and floor((top_segment.font_y + bottom_segment.font_y) / 2 * pixels_per_unit) + 0.5 - scaled_stem_width / 2 or round(bottom_segment.font_y * pixels_per_unit)
			bottom_segment.target_y, top_segment.target_y = lower_target_y, lower_target_y + scaled_stem_width
		end
	end
	local moved_edges = {}
	for _, segment in ipairs(horizontal_segments) do
		if segment.target_y then moved_edges[#moved_edges + 1] = { font_y = segment.font_y, target_y = segment.target_y } end
	end
	table.sort(moved_edges, function(p, q) return p.font_y < q.font_y end)
	-- In ascending order, with one for each y.
	local knots, highest = {}, nil
	--: is(highest, Optional({ font_y = Number, target_y = Number }))
	for _, moved_edge in ipairs(moved_edges) do
		if not highest or moved_edge.font_y > highest.font_y then
			highest = { font_y = moved_edge.font_y, target_y = highest and max(moved_edge.target_y, highest.target_y) or moved_edge.target_y }
			knots[#knots + 1] = highest
		end
	end
	return function(font_y)
		local knot_below
		for _, knot in ipairs(knots) do
			if font_y < knot.font_y then
				if not knot_below then return knot.target_y + (font_y - knot.font_y) * pixels_per_unit end
				return knot_below.target_y + (font_y - knot_below.font_y) * (knot.target_y - knot_below.target_y) / (knot.font_y - knot_below.font_y)
			end
			knot_below = knot
		end
		return knot_below and knot_below.target_y + (font_y - knot_below.font_y) * pixels_per_unit or font_y * pixels_per_unit
	end
end

-- Coverage is raised to the power of 1/GAMMA, so that partly covered pixels, which thin strokes consist of, don't become too light. Skia's
-- text gamma tables and FreeType's stem darkening have the same purpose. With 1.2, the weight is about that of FreeType's light mode.
local GAMMA = 1.2
--: GlyphRasterizer = {
--:   calculate_coverage = Function({ List(Contour), Number, Number, Affine }, { Floats }),
--:   create_mask = Function({ fonts.Face, Number, Number, Number }, { GlyphBitmap }),
--: }
return function(memory)
	--: is(memory, memories.Memory)
	--: returns(GlyphRasterizer)
	local ALPHA_BY_COVERAGE = memory.Bytes(256)
	for i = 0, 255 do ALPHA_BY_COVERAGE:set(i, floor(255 * (i / 255) ^ (1 / GAMMA) + 0.5)) end

	-- Weak, so the metrics are dropped with the face.
	local hinting_metrics_by_face = weak_map()
	--: is(hinting_metrics_by_face, Map(fonts.Face, HintingMetrics))

	-- Does the same as draw.outline_area, for modules that only get this one.
	local function calculate_coverage(contours, width, height, transform)
		--: is(contours, List(Contour)); is(width, Number); is(height, Number); is(transform, Affine)
		--: returns(Floats)
		return (area.calculate_outline_coverage(memory, contours, width, height, transform))
	end

	-- Returns the vertically hinted coverage of a glyph. subpixel_offset: How far its origin is to the right of a whole pixel (0 to less
	-- than 1).
	local function create_mask(face, glyph_id, pixels_per_em, subpixel_offset)
		--: is(face, fonts.Face)
		--: is(glyph_id, Number); is(pixels_per_em, Number); is(subpixel_offset, Number)
		--: returns(GlyphBitmap)
		local contours = face.harfbuzz_font:get_outline(glyph_id)
		if not contours or #contours == 0 then return { width = 0, height = 0, left = 0, top = 0 } end
		local pixels_per_unit = pixels_per_em / face.units_per_em
		local hinting_metrics = hinting_metrics_by_face[face]
		if not hinting_metrics then
			hinting_metrics = measure_hinting_metrics(memory, face)
			hinting_metrics_by_face[face] = hinting_metrics
		end
		local get_hinted_y = create_y_hinter(face, hinting_metrics, area.create_outline_points(memory, contours, is_explicit_point), pixels_per_unit)
		local shape = area.create_outline_points(memory, contours, area.include_every_point)
		local point_data = shape.point_data
		local x_min, y_min, x_max, y_max = math.huge, math.huge, -math.huge, -math.huge
		for point_offset = 0, point_data:size() - 3, 3 do
			if point_data:get(point_offset + 2) ~= 3 then
				local x, y = point_data:get(point_offset) * pixels_per_unit + subpixel_offset, get_hinted_y(point_data:get(point_offset + 1))
				point_data:set(point_offset, x)
				point_data:set(point_offset + 1, y)
				x_min, x_max = min(x_min, x), max(x_max, x)
				y_min, y_max = min(y_min, y), max(y_max, y)
			end
		end
		for _, contour_range in ipairs(shape.contour_ranges) do
			local point_count = contour_range.contour_point_count
			for i = 0, point_count - 1 do
				local point_offset = 3 * (contour_range.start_point_index + i)
				if point_data:get(point_offset + 2) == 3 then
					local previous_offset, next_offset = 3 * (contour_range.start_point_index + (i - 1) % point_count), 3 * (contour_range.start_point_index + (i + 1) % point_count)
					point_data:set(point_offset, (point_data:get(previous_offset) + point_data:get(next_offset)) / 2)
					point_data:set(point_offset + 1, (point_data:get(previous_offset + 1) + point_data:get(next_offset + 1)) / 2)
				end
			end
		end
		local left, top = floor(x_min), ceil(y_max)
		local width = ceil(x_max) - left + 2
		local height = top - floor(y_min) + 1
		for point_offset = 0, point_data:size() - 3, 3 do
			point_data:set(point_offset, point_data:get(point_offset) - left)
			point_data:set(point_offset + 1, top - point_data:get(point_offset + 1))
		end
		local accumulation_buffer = memory.Floats(area.get_accumulation_stride(width) * height)
		area.accumulate_outline(accumulation_buffer, width, height, shape, 1)
		local alpha = memory.Bytes(width * height)
		local accumulated_coverage = 0
		for y = 0, height - 1 do
			local row_offset = y * area.get_accumulation_stride(width)
			for x = 0, width - 1 do
				accumulated_coverage = accumulated_coverage + accumulation_buffer:get(row_offset + x)
				alpha:set(y * width + x, ALPHA_BY_COVERAGE:get(min(255, floor(abs(accumulated_coverage) * 255 + 0.5))))
			end
			accumulated_coverage = accumulated_coverage + accumulation_buffer:get(row_offset + width) + accumulation_buffer:get(row_offset + width + 1)
		end
		return { width = width, height = height, left = left, top = top, alpha = alpha }
	end

	return { calculate_coverage = calculate_coverage, create_mask = create_mask }
end
