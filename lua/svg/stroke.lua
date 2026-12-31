-- Converts strokes with caps, joins and dashes to polygons (SVG 2, 13.5 to 13.7).
local paths = require("svg.paths")

local M = {}

--: local Line = paths.FlattenedSubpath
-- x and y of each point in turn.
--: StrokePolygon = List(Number)
-- line_cap: "butt", "round" or "square". line_join: "round", "bevel" or anything else, which is a miter join. dash_lengths: Dashes and gaps
-- in turn, or empty for a solid line. tolerance: The largest distance of round caps and joins from a circle.
--: StrokeStyle = { stroke_width = Number, line_cap = String, line_join = String, miter_limit = Number, dash_lengths = List(Number), dash_offset = Number, tolerance = Number }

local abs, acos, atan2, ceil, cos, floor, max, min, pi, sin, sqrt = math.abs, math.acos, math.atan2, math.ceil, math.cos, math.floor, math.max, math.min, math.pi, math.sin, math.sqrt

-- With more dashes, the stroke is drawn as a solid line, because they are either too small to see or meant to use up time.
local MAX_DASHES = 100000

local function split_into_dashes(subpaths, stroke_style)
	--: is(subpaths, List(Line)); is(stroke_style, StrokeStyle)
	--: returns(List(Line))
	local pattern_length = 0
	for _, dash_length in ipairs(stroke_style.dash_lengths) do pattern_length = pattern_length + dash_length end
	if #stroke_style.dash_lengths == 0 or not (pattern_length > 0) then return subpaths end
	local total_length = 0
	for _, subpath in ipairs(subpaths) do
		local points = subpath.points
		for i = 3, #points - 1, 2 do total_length = total_length + sqrt(((points[i] or 0) - (points[i - 2] or 0)) ^ 2 + ((points[i + 1] or 0) - (points[i - 1] or 0)) ^ 2) end
	end
	if total_length / pattern_length * #stroke_style.dash_lengths > MAX_DASHES then return subpaths end
	local repeated_dash_lengths = {} --: is(repeated_dash_lengths, List(Number))
	-- An odd number of lengths is repeated once, so that dashes and gaps alternate.
	for _ = 1, #stroke_style.dash_lengths % 2 + 1 do for _, dash_length in ipairs(stroke_style.dash_lengths) do repeated_dash_lengths[#repeated_dash_lengths + 1] = dash_length end end
	local dashes = {} --: is(dashes, List(Line))
	for _, subpath in ipairs(subpaths) do
		local repeated_pattern_length = #stroke_style.dash_lengths % 2 == 1 and 2 * pattern_length or pattern_length
		local dash_index, remaining_length = 1, stroke_style.dash_offset - floor(stroke_style.dash_offset / repeated_pattern_length) * repeated_pattern_length
		while remaining_length >= (repeated_dash_lengths[dash_index] or 0) and remaining_length > 0 do remaining_length, dash_index = remaining_length - (repeated_dash_lengths[dash_index] or 0), dash_index % #repeated_dash_lengths + 1 end
		remaining_length = (repeated_dash_lengths[dash_index] or 0) - remaining_length
		local points, is_corner, count = subpath.points, subpath.are_segment_ends, #subpath.points / 2
		local first_dash, dash = nil, nil --: is(first_dash, Optional(Line)); is(dash, Optional(Line))
		local x, y = points[1] or 0, points[2] or 0
		local function start_dash()
			--: returns(Line)
			local new_dash = { points = { x, y }, are_segment_ends = { true }, is_closed = false } --: is(new_dash, Line)
			dash, dashes[#dashes + 1] = new_dash, new_dash
			return new_dash
		end
		if dash_index % 2 == 1 then first_dash = start_dash() end
		for i = 2, subpath.is_closed and count + 1 or count do
			local point_index = (i - 1) % count
			local end_x, end_y = points[2 * point_index + 1] or 0, points[2 * point_index + 2] or 0
			local distance = sqrt((end_x - x) ^ 2 + (end_y - y) ^ 2)
			while distance > remaining_length do
				local fraction = remaining_length / distance
				x, y, distance = x + (end_x - x) * fraction, y + (end_y - y) * fraction, distance - remaining_length
				if dash then
					dash.points[#dash.points + 1], dash.points[#dash.points + 2], dash.are_segment_ends[#dash.are_segment_ends + 1] = x, y, true
					dash = nil
				else start_dash() end
				dash_index = dash_index % #repeated_dash_lengths + 1
				remaining_length = repeated_dash_lengths[dash_index] or 0
				if remaining_length == 0 and distance <= 0 then break end
			end
			remaining_length, x, y = remaining_length - distance, end_x, end_y
			if dash and distance > 0 then dash.points[#dash.points + 1], dash.points[#dash.points + 2], dash.are_segment_ends[#dash.are_segment_ends + 1] = x, y, is_corner[point_index + 1] or false end
		end
		-- On a closed subpath, the last dash continues into the first one.
		local last_dash = dash
		if subpath.is_closed and first_dash and last_dash and first_dash ~= last_dash then
			for i = 3, #first_dash.points do last_dash.points[#last_dash.points + 1] = first_dash.points[i] or 0 end
			for i = 2, #first_dash.are_segment_ends do last_dash.are_segment_ends[#last_dash.are_segment_ends + 1] = first_dash.are_segment_ends[i] or false end
			first_dash.points = {}
		end
	end
	return dashes
end

-- Returns polygons that can overlap. Their union, by the nonzero rule, is the area of the stroke.
function M.create_stroke_polygons(subpaths, stroke_style)
	--: is(subpaths, List(Line)); is(stroke_style, StrokeStyle)
	--: returns(List(StrokePolygon))
	local polygons, half_width = {}, stroke_style.stroke_width / 2 --: is(polygons, List(StrokePolygon))
	if not (half_width > 0) then return polygons end
	local max_arc_step = max(0.05, min(pi / 4, 2 * acos(max(0, 1 - stroke_style.tolerance / half_width))))

	-- Appends the points of an arc, without its start and end.
	local function append_arc_points(polygon, x, y, start_angle, arc_angle)
		--: is(polygon, StrokePolygon); is(x, Number); is(y, Number); is(start_angle, Number); is(arc_angle, Number)
		--: returns()
		local line_count = ceil(abs(arc_angle) / max_arc_step)
		for i = 1, line_count - 1 do
			local angle = start_angle + arc_angle * i / line_count
			polygon[#polygon + 1], polygon[#polygon + 2] = x + half_width * cos(angle), y + half_width * sin(angle)
		end
	end
	-- dx, dy: The direction of the line at this end, pointing away from the line.
	local function add_cap(x, y, dx, dy)
		--: is(x, Number); is(y, Number); is(dx, Number); is(dy, Number)
		--: returns()
		local normal_x, normal_y = -dy * half_width, dx * half_width
		if stroke_style.line_cap == "square" then
			local extension_x, extension_y = dx * half_width, dy * half_width
			polygons[#polygons + 1] = { x + normal_x, y + normal_y, x + normal_x + extension_x, y + normal_y + extension_y, x - normal_x + extension_x, y - normal_y + extension_y, x - normal_x, y - normal_y }
		elseif stroke_style.line_cap == "round" then
			local polygon = { x + normal_x, y + normal_y } --: is(polygon, StrokePolygon)
			append_arc_points(polygon, x, y, atan2(normal_y, normal_x), -pi)
			polygon[#polygon + 1], polygon[#polygon + 2] = x - normal_x, y - normal_y
			polygons[#polygons + 1] = polygon
		end
	end
	local function add_join(x, y, ax, ay, bx, by, is_corner)
		--: is(x, Number); is(y, Number); is(ax, Number); is(ay, Number); is(bx, Number); is(by, Number); is(is_corner, Boolean)
		--: returns()
		local cross, dot = ax * by - ay * bx, ax * bx + ay * by
		if abs(cross) < 1e-9 and dot > 0 then return end
		local outer_side = cross > 0 and -half_width or half_width
		local start_x, start_y, end_x, end_y = x - ay * outer_side, y + ax * outer_side, x - by * outer_side, y + bx * outer_side
		local join_type = is_corner and stroke_style.line_join or dot > 0.8 and "bevel" or "round"
		local polygon = { x, y, start_x, start_y } --: is(polygon, StrokePolygon)
		if join_type == "round" then
			-- If the line turns back on itself, outer_side is positive, and the arc has to go around the end of the line.
			local turn_angle = cross == 0 and -pi or atan2(cross, dot)
			append_arc_points(polygon, x, y, atan2(start_y - y, start_x - x), turn_angle)
		elseif join_type ~= "bevel" then
			-- The ratio of the miter length to the stroke width is 1 / sin(half the angle between the lines).
			local half_angle_sine_squared = (1 + dot) / 2
			if half_angle_sine_squared > 0 and 1 / half_angle_sine_squared <= stroke_style.miter_limit * stroke_style.miter_limit then
				polygon[5], polygon[6] = x + (start_x + end_x - 2 * x) / (2 * half_angle_sine_squared), y + (start_y + end_y - 2 * y) / (2 * half_angle_sine_squared)
			end
		end
		polygon[#polygon + 1], polygon[#polygon + 2] = end_x, end_y
		if outer_side > 0 then polygons[#polygons + 1] = polygon else
			local reversed_polygon = {} --: is(reversed_polygon, StrokePolygon)
			for i = #polygon - 1, 1, -2 do reversed_polygon[#reversed_polygon + 1], reversed_polygon[#reversed_polygon + 2] = polygon[i] or 0, polygon[i + 1] or 0 end
			polygons[#polygons + 1] = reversed_polygon
		end
	end

	for _, subpath in ipairs(split_into_dashes(subpaths, stroke_style)) do
		local points = subpath.points
		local count = #points / 2
		local first_x, first_y, first_dx, first_dy = points[1] or 0, points[2] or 0, nil, nil --: is(first_dx, Optional(Number)); is(first_dy, Optional(Number))
		local x, y, dx, dy, is_segment_end = first_x, first_y, 0, 0, true
		for i = 2, subpath.is_closed and count + 1 or count do
			local point_index = (i - 1) % count
			local end_x, end_y = points[2 * point_index + 1] or 0, points[2 * point_index + 2] or 0
			local distance = sqrt((end_x - x) ^ 2 + (end_y - y) ^ 2)
			if distance > 1e-9 * half_width then
				local next_dx, next_dy = (end_x - x) / distance, (end_y - y) / distance
				local normal_x, normal_y = -next_dy * half_width, next_dx * half_width
				polygons[#polygons + 1] = { x + normal_x, y + normal_y, end_x + normal_x, end_y + normal_y, end_x - normal_x, end_y - normal_y, x - normal_x, y - normal_y }
				if first_dx then add_join(x, y, dx, dy, next_dx, next_dy, is_segment_end) else first_dx, first_dy = next_dx, next_dy end
				x, y, dx, dy, is_segment_end = end_x, end_y, next_dx, next_dy, subpath.are_segment_ends[point_index + 1] or false
			else is_segment_end = is_segment_end or subpath.are_segment_ends[point_index + 1] or false end
		end
		if not first_dx or not first_dy then
			-- A subpath of length 0 is drawn as its caps.
			if count > 0 and stroke_style.line_cap ~= "butt" then
				add_cap(first_x, first_y, 1, 0)
				add_cap(first_x, first_y, -1, 0)
			end
		elseif subpath.is_closed then add_join(x, y, dx, dy, first_dx, first_dy, true)
		else
			add_cap(x, y, dx, dy)
			add_cap(first_x, first_y, -first_dx, -first_dy)
		end
	end
	return polygons
end

return M
