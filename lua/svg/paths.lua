-- Parses SVG path data and creates the paths of the basic shapes (SVG 2, 9 and 10), then measures, transforms and flattens them.
local harfbuzz = require("text.harfbuzz")

local M = {}

-- Commands, each followed by its absolute coordinates: MOVE_TO x y, LINE_TO x y, CURVE_TO x1 y1 x2 y2 x y (a cubic Bezier curve) and
-- CLOSE_PATH. Arcs and quadratic curves are converted to cubic curves.
--: SvgPath = List(Number)
-- points: x and y of each point in turn. are_segment_ends: For each point, whether a segment of the path ends there. Otherwise the point is
-- an approximation within a curve.
--: FlattenedSubpath = { points = List(Number), are_segment_ends = List(Boolean), is_closed = Boolean }
--: local Affine = harfbuzz.AffineTransform

local MOVE_TO, LINE_TO, CURVE_TO, CLOSE_PATH = 1, 2, 3, 4
M.MOVE_TO, M.LINE_TO, M.CURVE_TO, M.CLOSE_PATH = MOVE_TO, LINE_TO, CURVE_TO, CLOSE_PATH
-- The number of coordinates after each command.
local COORDINATE_COUNTS = { 2, 2, 6, 0 } --: is(COORDINATE_COUNTS, List(Number))
M.COORDINATE_COUNTS = COORDINATE_COUNTS

local abs, acos, cos, max, min, pi, sin, sqrt, tan = math.abs, math.acos, math.cos, math.max, math.min, math.pi, math.sin, math.sqrt, math.tan
-- How far the control points are from the end points of a cubic curve that approximates a quarter of a circle with radius 1.
local QUARTER_CIRCLE_CONTROL_DISTANCE = 0.5522847498

local function append_command(path, command, a, b, c, d, e, f)
	--: is(path, SvgPath); is(command, Number); is(a, Optional(Number)); is(b, Optional(Number)); is(c, Optional(Number)); is(d, Optional(Number)); is(e, Optional(Number)); is(f, Optional(Number))
	--: returns()
	local length = #path
	path[length + 1] = command
	if a and b then path[length + 2], path[length + 3] = a, b end
	if c and d and e and f then path[length + 4], path[length + 5], path[length + 6], path[length + 7] = c, d, e, f end
end

-- Returns the numbers up to the first thing that isn't one. They are separated by spaces, commas or nothing, as in "1-2".
function M.parse_numbers(text)
	--: is(text, String)
	--: returns(List(Number))
	local numbers, position = {}, 1 --: is(numbers, List(Number))
	while true do
		local number_text, after_number = text:match("^[%s,]*([+-]?%d*%.?%d*)()", position)
		local next_position = tonumber(after_number)
		if not number_text or not next_position or not number_text:find("%d") then break end
		local exponent, after_exponent = text:match("^([eE][+-]?%d+)()", next_position)
		if exponent then number_text, next_position = number_text .. exponent, tonumber(after_exponent) or next_position end
		local number = tonumber((number_text:gsub("^%+", "")))
		if not number or number ~= number or abs(number) == math.huge then break end
		numbers[#numbers + 1], position = number, next_position
	end
	return numbers
end

-- Converts an elliptical arc to cubic curves (SVG 2, B.2.4 and B.2.5).
local function append_arc(path, x1, y1, rx, ry, rotation_degrees, is_large, is_sweep, x2, y2)
	--: is(path, SvgPath); is(x1, Number); is(y1, Number); is(rx, Number); is(ry, Number); is(rotation_degrees, Number); is(is_large, Boolean); is(is_sweep, Boolean); is(x2, Number); is(y2, Number)
	--: returns()
	if x1 == x2 and y1 == y2 then return end
	rx, ry = abs(rx), abs(ry)
	if rx < 1e-12 or ry < 1e-12 then return append_command(path, LINE_TO, x2, y2) end
	local cosine, sine = cos(rotation_degrees * pi / 180), sin(rotation_degrees * pi / 180)
	local dx, dy = (x1 - x2) / 2, (y1 - y2) / 2
	local px, py = cosine * dx + sine * dy, -sine * dx + cosine * dy
	local radii_scale_squared = px * px / (rx * rx) + py * py / (ry * ry)
	if radii_scale_squared > 1 then rx, ry = rx * sqrt(radii_scale_squared), ry * sqrt(radii_scale_squared) end
	local a, b = rx * rx * py * py + ry * ry * px * px, rx * rx * ry * ry
	local center_factor = a == 0 and 0 or sqrt(max(0, (b - a) / a)) * (is_large == is_sweep and -1 or 1)
	local qx, qy = center_factor * rx * py / ry, -center_factor * ry * px / rx
	local cx, cy = cosine * qx - sine * qy + (x1 + x2) / 2, sine * qx + cosine * qy + (y1 + y2) / 2
	local start_angle, end_angle = math.atan2((py - qy) / ry, (px - qx) / rx), math.atan2((-py - qy) / ry, (-px - qx) / rx)
	local sweep_angle = end_angle - start_angle
	if is_sweep and sweep_angle < 0 then sweep_angle = sweep_angle + 2 * pi elseif not is_sweep and sweep_angle > 0 then sweep_angle = sweep_angle - 2 * pi end
	local curve_count = max(1, math.ceil(abs(sweep_angle) / (pi / 2) - 1e-6))
	local curve_angle = sweep_angle / curve_count
	local control_distance = 4 / 3 * tan(curve_angle / 4)
	for i = 1, curve_count do
		local a0, a1 = start_angle + (i - 1) * curve_angle, start_angle + i * curve_angle
		local c0, s0, c1, s1 = cos(a0), sin(a0), cos(a1), sin(a1)
		local ax, ay = rx * (c0 - control_distance * s0), ry * (s0 + control_distance * c0)
		local bx, by = rx * (c1 + control_distance * s1), ry * (s1 - control_distance * c1)
		local ex, ey = rx * c1, ry * s1
		local x, y = cosine * ex - sine * ey + cx, sine * ex + cosine * ey + cy
		-- Without rounding errors, so that the next segment starts exactly here.
		if i == curve_count then x, y = x2, y2 end
		append_command(path, CURVE_TO, cosine * ax - sine * ay + cx, sine * ax + cosine * ay + cy, cosine * bx - sine * by + cx, sine * bx + cosine * by + cy, x, y)
	end
end

local ARGUMENT_COUNTS = { m = 2, l = 2, h = 1, v = 1, c = 6, s = 4, q = 4, t = 2, a = 7, z = 0 } --: is(ARGUMENT_COUNTS, Map(String, Number))

-- Parses the `d` attribute. As SVG 2 requires, an error ends the path, and the segments before it are kept.
function M.parse_path_data(text)
	--: is(text, String)
	--: returns(SvgPath)
	local path, position = {}, 1 --: is(path, SvgPath)
	local x, y, start_x, start_y = 0, 0, 0, 0
	-- The last control point, for the smooth commands S and T.
	local last_curve_command, last_control_x, last_control_y = "", 0, 0
	local arguments = { 0, 0, 0, 0, 0, 0, 0 } --: is(arguments, List(Number))
	while true do
		local letter, after_letter = text:match("^[%s,]*([a-zA-Z])()", position)
		if not letter then break end
		position = tonumber(after_letter) or position + 1
		local command = letter:lower()
		local argument_count, is_first, is_relative = ARGUMENT_COUNTS[command], true, command == letter
		if not argument_count or #path == 0 and command ~= "m" then break end
		if argument_count == 0 then
			append_command(path, CLOSE_PATH)
			x, y, last_curve_command = start_x, start_y, ""
		end
		while argument_count > 0 do
			local has_all_arguments = true
			for i = 1, argument_count do
				local value, next_position = nil, nil --: is(value, Optional(Number)); is(next_position, Optional(Number))
				if command == "a" and (i == 4 or i == 5) then
					-- The two flags don't need a separator after them.
					local flag, after_flag = text:match("^[%s,]*([01])()", position)
					value, next_position = tonumber(flag), tonumber(after_flag)
				else
					local number_text, after_number = text:match("^[%s,]*([+-]?%d*%.?%d*)()", position)
					next_position = tonumber(after_number)
					if number_text and next_position and number_text:find("%d") then
						local exponent, after_exponent = text:match("^([eE][+-]?%d+)()", next_position)
						if exponent then number_text, next_position = number_text .. exponent, tonumber(after_exponent) or next_position end
						value = tonumber((number_text:gsub("^%+", "")))
					end
				end
				if not value or not next_position or abs(value) > 1e30 then
					has_all_arguments = false
					break
				end
				arguments[i], position = value, next_position
			end
			if not has_all_arguments then
				-- A command needs at least one complete set of arguments.
				if is_first then return path end
				break
			end
			local a, b, c, d, e, f, g = arguments[1] or 0, arguments[2] or 0, arguments[3] or 0, arguments[4] or 0, arguments[5] or 0, arguments[6] or 0, arguments[7] or 0
			local origin_x, origin_y = is_relative and x or 0, is_relative and y or 0
			if command == "m" and is_first then
				x, y = origin_x + a, origin_y + b
				start_x, start_y, last_curve_command = x, y, ""
				append_command(path, MOVE_TO, x, y)
			elseif command == "m" or command == "l" then
				x, y, last_curve_command = origin_x + a, origin_y + b, ""
				append_command(path, LINE_TO, x, y)
			elseif command == "h" then
				x, last_curve_command = origin_x + a, ""
				append_command(path, LINE_TO, x, y)
			elseif command == "v" then
				y, last_curve_command = origin_y + a, ""
				append_command(path, LINE_TO, x, y)
			elseif command == "c" or command == "s" then
				local control_x1, control_y1, control_x2, control_y2 = origin_x + a, origin_y + b, origin_x + c, origin_y + d
				if command == "s" then
					control_x1, control_y1, control_x2, control_y2, e, f = x, y, control_x1, control_y1, c, d
					if last_curve_command == "c" then control_x1, control_y1 = 2 * x - last_control_x, 2 * y - last_control_y end
				end
				x, y, last_curve_command, last_control_x, last_control_y = origin_x + e, origin_y + f, "c", control_x2, control_y2
				append_command(path, CURVE_TO, control_x1, control_y1, control_x2, control_y2, x, y)
			elseif command == "q" or command == "t" then
				local control_x, control_y, end_x, end_y = origin_x + a, origin_y + b, origin_x + c, origin_y + d
				if command == "t" then
					end_x, end_y, control_x, control_y = control_x, control_y, x, y
					if last_curve_command == "q" then control_x, control_y = 2 * x - last_control_x, 2 * y - last_control_y end
				end
				append_command(path, CURVE_TO, x + 2 / 3 * (control_x - x), y + 2 / 3 * (control_y - y), end_x + 2 / 3 * (control_x - end_x), end_y + 2 / 3 * (control_y - end_y), end_x, end_y)
				x, y, last_curve_command, last_control_x, last_control_y = end_x, end_y, "q", control_x, control_y
			elseif command == "a" then
				append_arc(path, x, y, a, b, c, d ~= 0, e ~= 0, origin_x + f, origin_y + g)
				x, y, last_curve_command = origin_x + f, origin_y + g, ""
			end
			is_first = false
		end
	end
	return path
end

function M.create_ellipse_path(center_x, center_y, rx, ry)
	--: is(center_x, Number); is(center_y, Number); is(rx, Number); is(ry, Number)
	--: returns(SvgPath)
	local path, control_dx, control_dy = {}, rx * QUARTER_CIRCLE_CONTROL_DISTANCE, ry * QUARTER_CIRCLE_CONTROL_DISTANCE --: is(path, SvgPath)
	append_command(path, MOVE_TO, center_x + rx, center_y)
	append_command(path, CURVE_TO, center_x + rx, center_y + control_dy, center_x + control_dx, center_y + ry, center_x, center_y + ry)
	append_command(path, CURVE_TO, center_x - control_dx, center_y + ry, center_x - rx, center_y + control_dy, center_x - rx, center_y)
	append_command(path, CURVE_TO, center_x - rx, center_y - control_dy, center_x - control_dx, center_y - ry, center_x, center_y - ry)
	append_command(path, CURVE_TO, center_x + control_dx, center_y - ry, center_x + rx, center_y - control_dy, center_x + rx, center_y)
	append_command(path, CLOSE_PATH)
	return path
end

-- rx, ry: The radii of the corners. If one of them isn't positive, the corners are square.
function M.create_rectangle_path(x, y, width, height, rx, ry)
	--: is(x, Number); is(y, Number); is(width, Number); is(height, Number); is(rx, Number); is(ry, Number)
	--: returns(SvgPath)
	local path = {} --: is(path, SvgPath)
	rx, ry = min(rx, width / 2), min(ry, height / 2)
	if rx <= 0 or ry <= 0 then
		append_command(path, MOVE_TO, x, y)
		append_command(path, LINE_TO, x + width, y)
		append_command(path, LINE_TO, x + width, y + height)
		append_command(path, LINE_TO, x, y + height)
		append_command(path, CLOSE_PATH)
		return path
	end
	local control_dx, control_dy = rx * (1 - QUARTER_CIRCLE_CONTROL_DISTANCE), ry * (1 - QUARTER_CIRCLE_CONTROL_DISTANCE)
	append_command(path, MOVE_TO, x + rx, y)
	append_command(path, LINE_TO, x + width - rx, y)
	append_command(path, CURVE_TO, x + width - control_dx, y, x + width, y + control_dy, x + width, y + ry)
	append_command(path, LINE_TO, x + width, y + height - ry)
	append_command(path, CURVE_TO, x + width, y + height - control_dy, x + width - control_dx, y + height, x + width - rx, y + height)
	append_command(path, LINE_TO, x + rx, y + height)
	append_command(path, CURVE_TO, x + control_dx, y + height, x, y + height - control_dy, x, y + height - ry)
	append_command(path, LINE_TO, x, y + ry)
	append_command(path, CURVE_TO, x, y + control_dy, x + control_dx, y, x + rx, y)
	append_command(path, CLOSE_PATH)
	return path
end

-- points: x and y of each point in turn.
function M.create_polyline_path(points, is_closed)
	--: is(points, List(Number)); is(is_closed, Boolean)
	--: returns(SvgPath)
	local path = {} --: is(path, SvgPath)
	for i = 1, #points - 1, 2 do append_command(path, i == 1 and MOVE_TO or LINE_TO, points[i], points[i + 1]) end
	if is_closed and #path > 0 then append_command(path, CLOSE_PATH) end
	return path
end

-- Calls callback with each coordinate at which a cubic curve changes direction along one axis. a, b, c, d: The coordinates of its points.
local function visit_curve_extrema(a, b, c, d, callback)
	--: is(a, Number); is(b, Number); is(c, Number); is(d, Number); is(callback, Function({ Number }, {}))
	--: returns()
	local function visit_point(t)
		--: is(t, Number)
		--: returns()
		if t > 0 and t < 1 then
			local u = 1 - t
			callback(u * u * u * a + 3 * u * u * t * b + 3 * u * t * t * c + t * t * t * d)
		end
	end
	local square_coefficient, linear_coefficient, constant_term = d - 3 * c + 3 * b - a, 2 * (c - 2 * b + a), b - a
	if abs(square_coefficient) < 1e-12 then
		if abs(linear_coefficient) > 1e-12 then visit_point(-constant_term / linear_coefficient) end
		return
	end
	local discriminant = linear_coefficient * linear_coefficient - 4 * square_coefficient * constant_term
	if discriminant < 0 then return end
	visit_point((-linear_coefficient + sqrt(discriminant)) / (2 * square_coefficient))
	visit_point((-linear_coefficient - sqrt(discriminant)) / (2 * square_coefficient))
end

-- Returns x0, y0, x1 and y1 of the exact bounding box without a stroke, or nil if the path is empty.
function M.calculate_bounding_box(path)
	--: is(path, SvgPath)
	--: returns(Optional(Number), Optional(Number), Optional(Number), Optional(Number))
	if #path == 0 then return nil end
	local x0, y0, x1, y1, x, y = math.huge, math.huge, -math.huge, -math.huge, 0, 0
	local function include_x(value)
		--: is(value, Number)
		--: returns()
		x0, x1 = min(x0, value), max(x1, value)
	end
	local function include_y(value)
		--: is(value, Number)
		--: returns()
		y0, y1 = min(y0, value), max(y1, value)
	end
	local index = 1
	while index <= #path do
		local command = path[index] or CLOSE_PATH
		local coordinate_count = COORDINATE_COUNTS[command] or 0
		if coordinate_count > 0 then
			local end_x, end_y = path[index + coordinate_count - 1] or 0, path[index + coordinate_count] or 0
			if command == CURVE_TO then
				local ax, ay, bx, by = path[index + 1] or 0, path[index + 2] or 0, path[index + 3] or 0, path[index + 4] or 0
				if min(ax, bx) < min(x, end_x) or max(ax, bx) > max(x, end_x) then visit_curve_extrema(x, ax, bx, end_x, include_x) end
				if min(ay, by) < min(y, end_y) or max(ay, by) > max(y, end_y) then visit_curve_extrema(y, ay, by, end_y, include_y) end
			end
			x, y = end_x, end_y
			include_x(x)
			include_y(y)
		end
		index = index + 1 + coordinate_count
	end
	return x0, y0, x1, y1
end

function M.transform_path(path, transform)
	--: is(path, SvgPath); is(transform, Affine)
	--: returns(SvgPath)
	local transformed_path, index, a, b, c, d, e, f = {}, 1, transform.a, transform.b, transform.c, transform.d, transform.e, transform.f --: is(transformed_path, SvgPath)
	while index <= #path do
		local command = path[index] or CLOSE_PATH
		local coordinate_count = COORDINATE_COUNTS[command] or 0
		transformed_path[index] = command
		for i = index + 1, index + coordinate_count - 1, 2 do
			local x, y = path[i] or 0, path[i + 1] or 0
			transformed_path[i], transformed_path[i + 1] = a * x + c * y + e, b * x + d * y + f
		end
		index = index + 1 + coordinate_count
	end
	return transformed_path
end

-- Like draw.affine.invert, but also inverts very small scales, which occur in files with large units. Returns nil if the transform maps the
-- plane to a line or a point.
function M.invert_with_relative_tolerance(transform)
	--: is(transform, Affine)
	--: returns(Optional(Affine))
	local a, b, c, d = transform.a, transform.b, transform.c, transform.d
	local determinant = a * d - b * c
	if not (abs(determinant) > 1e-12 * (abs(a * d) + abs(b * c))) then return nil end
	return { a = d / determinant, b = -b / determinant, c = -c / determinant, d = a / determinant, e = (c * transform.f - d * transform.e) / determinant, f = (b * transform.e - a * transform.f) / determinant }
end

local MAX_LINES_PER_CURVE = 200

-- Transforms the path and approximates its curves with lines. tolerance: The largest distance from the curve, in the units after
-- `transform`, unless the curve would need more than MAX_LINES_PER_CURVE lines.
function M.flatten_path(path, transform, tolerance)
	--: is(path, SvgPath); is(transform, Affine); is(tolerance, Number)
	--: returns(List(FlattenedSubpath))
	local subpaths, subpath = {}, nil --: is(subpaths, List(FlattenedSubpath)); is(subpath, Optional(FlattenedSubpath))
	local a, b, c, d, e, f = transform.a, transform.b, transform.c, transform.d, transform.e, transform.f
	local x, y, start_x, start_y, index = 0, 0, 0, 0, 1
	local function start_subpath()
		--: returns(FlattenedSubpath)
		local new_subpath = { points = { x, y }, are_segment_ends = { true }, is_closed = false } --: is(new_subpath, FlattenedSubpath)
		subpath, subpaths[#subpaths + 1] = new_subpath, new_subpath
		return new_subpath
	end
	while index <= #path do
		local command = path[index] or CLOSE_PATH
		local coordinate_count = COORDINATE_COUNTS[command] or 0
		if command == CLOSE_PATH then
			if subpath then subpath.is_closed = true end
			subpath, x, y = nil, start_x, start_y
		else
			local ux, uy = path[index + coordinate_count - 1] or 0, path[index + coordinate_count] or 0
			local end_x, end_y = a * ux + c * uy + e, b * ux + d * uy + f
			if command == MOVE_TO then
				subpath, x, y, start_x, start_y = nil, end_x, end_y, end_x, end_y
				-- A subpath without segments can still have caps.
				start_subpath()
			else
				local current_subpath = subpath or start_subpath()
				local points, is_corner = current_subpath.points, current_subpath.are_segment_ends
				if command == CURVE_TO then
					local vx, vy, wx, wy = path[index + 1] or 0, path[index + 2] or 0, path[index + 3] or 0, path[index + 4] or 0
					local x1, y1, x2, y2 = a * vx + c * vy + e, b * vx + d * vy + f, a * wx + c * wy + e, b * wx + d * wy + f
					-- An upper bound for the distance from a straight line. It is quartered when the number of lines doubles.
					local max_deviation = max(abs(x - 2 * x1 + x2) + abs(y - 2 * y1 + y2), abs(x1 - 2 * x2 + end_x) + abs(y1 - 2 * y2 + end_y))
					local line_count = max(1, min(MAX_LINES_PER_CURVE, math.ceil(sqrt(0.75 * max_deviation / tolerance))))
					for i = 1, line_count - 1 do
						local t = i / line_count
						local u = 1 - t
						local start_weight, first_control_weight, second_control_weight, end_weight = u * u * u, 3 * u * u * t, 3 * u * t * t, t * t * t
						points[#points + 1], points[#points + 2] = start_weight * x + first_control_weight * x1 + second_control_weight * x2 + end_weight * end_x, start_weight * y + first_control_weight * y1 + second_control_weight * y2 + end_weight * end_y
						is_corner[#is_corner + 1] = false
					end
				end
				points[#points + 1], points[#points + 2] = end_x, end_y
				is_corner[#is_corner + 1] = true
				x, y = end_x, end_y
			end
		end
		index = index + 1 + coordinate_count
	end
	return subpaths
end

return M
