-- Icons for actions and choices that are easy to recognize as icons, such as close, undo and play. Toolbars, menus and pages use the same
-- set, so that the same thing looks the same everywhere. pdog.default_configuration defines the icon of an action (`sign`). An action
-- without one is displayed by its label.
local elements = require("ui.elements")

local M = {}

local ceil, cos, floor, max, min, pi, sin = math.ceil, math.cos, math.floor, math.max, math.min, math.pi, math.sin

local ICON_SIZE_PX, STROKE_WIDTH_PX = 16, 1.5
M.ICON_SIZE_PX, M.STROKE_WIDTH_PX = ICON_SIZE_PX, STROKE_WIDTH_PX
-- The maximum number of choices displayed beside each other as icons in one control. More choices are displayed as a menu.
M.MAX_SEGMENT_COUNT = 5

-- Coordinates are in a square with a side of ICON_SIZE_PX logical pixels. Each line or polygon is a list of x, y, x, y, …
-- stroke_lines: drawn with round ends. filled_polygons: closed convex shapes.
--: Icon = { stroke_lines = List(List(Number)), filled_polygons = List(List(Number)) }

local function round_to_hundredths(number)
	--: is(number, Number)
	--: returns(Number)
	return floor(number * 100 + 0.5) / 100
end

-- Returns the points of an arc around x, y. The angles are in degrees, clockwise from the top.
local function create_arc(x, y, radius, start_degrees, end_degrees)
	--: is(x, Number); is(y, Number); is(radius, Number); is(start_degrees, Number); is(end_degrees, Number)
	--: returns(List(Number))
	local points, count = {}, max(2, ceil(math.abs(end_degrees - start_degrees) / 15)) --: is(points, List(Number))
	for i = 0, count do
		local angle = (start_degrees + (end_degrees - start_degrees) * i / count) * pi / 180
		points[#points + 1] = round_to_hundredths(x + radius * sin(angle))
		points[#points + 1] = round_to_hundredths(y - radius * cos(angle))
	end
	return points
end
local function create_circle(x, y, radius)
	--: is(x, Number); is(y, Number); is(radius, Number)
	--: returns(List(Number))
	return create_arc(x, y, radius, 0, 360)
end
-- Joins several lines to one.
local function join_lines(parts)
	--: is(parts, List(List(Number)))
	--: returns(List(Number))
	local points = {} --: is(points, List(Number))
	for _, line in ipairs(parts) do
		for _, coordinate in ipairs(line) do points[#points + 1] = coordinate end
	end
	return points
end
local function create_rectangle(x, y, width, height)
	--: is(x, Number); is(y, Number); is(width, Number); is(height, Number)
	--: returns(List(Number))
	return { x, y, x + width, y, x + width, y + height, x, y + height, x, y }
end
-- Exchanges left and right.
local function mirror_horizontally(lines)
	--: is(lines, List(List(Number)))
	--: returns(List(List(Number)))
	local mirrored_lines = {} --: is(mirrored_lines, List(List(Number)))
	for i, line in ipairs(lines) do
		local mirrored_line = {} --: is(mirrored_line, List(Number))
		for index, coordinate in ipairs(line) do mirrored_line[index] = index % 2 == 1 and ICON_SIZE_PX - coordinate or coordinate end
		mirrored_lines[i] = mirrored_line
	end
	return mirrored_lines
end
local function create_icon(strokes, solids)
	--: is(strokes, List(List(Number))); is(solids, Optional(List(List(Number))))
	--: returns(Icon)
	return { stroke_lines = strokes, filled_polygons = solids or {} }
end

local SPEAKER = { 2, 6.25, 4.75, 6.25, 8, 3.5, 8, 12.5, 4.75, 9.75, 2, 9.75, 2, 6.25 } --: is(SPEAKER, List(Number))
local LENS, GRIP = create_circle(7, 7, 4.5), { 10.3, 10.3, 13.75, 13.75 } --: is(LENS, List(Number)); is(GRIP, List(Number))
local UNDO = { { 6, 3, 2.5, 6.5, 6, 10 }, join_lines({ { 2.5, 6.5, 9.75, 6.5 }, create_arc(9.75, 10, 3.5, 0, 180), { 5.5, 13.5 } }) } --: is(UNDO, List(List(Number)))
local BACK = { { 13, 8, 3, 8 }, { 7.25, 3.75, 3, 8, 7.25, 12.25 } } --: is(BACK, List(List(Number)))
local TRAY = { 2.5, 11, 2.5, 13.5, 13.5, 13.5, 13.5, 11 } --: is(TRAY, List(Number))

M.ICONS = {
	-- Playback.
	play = create_icon({}, { { 4.5, 2.75, 13, 8, 4.5, 13.25 } }),
	pause = create_icon({}, { { 3.75, 3, 6.5, 3, 6.5, 13, 3.75, 13 }, { 9.5, 3, 12.25, 3, 12.25, 13, 9.5, 13 } }),
	stop = create_icon({}, { { 3.75, 3.75, 12.25, 3.75, 12.25, 12.25, 3.75, 12.25 } }),
	again = create_icon({ create_arc(8, 8.5, 4.75, 0, -270), { 8, 3.75, 10, 3.75 } }, { { 10, 1.25, 10, 6.25, 6.75, 3.75 } }),
	step_back = create_icon({ { 3.75, 3.5, 3.75, 12.5 } }, { { 12.5, 3.25, 12.5, 12.75, 5.75, 8 } }),
	step_forward = create_icon({ { 12.25, 3.5, 12.25, 12.5 } }, { { 3.5, 3.25, 3.5, 12.75, 10.25, 8 } }),
	sound = create_icon({ SPEAKER, create_arc(8, 8, 3, 45, 135), create_arc(8, 8, 5.75, 45, 135) }),
	no_sound = create_icon({ SPEAKER, { 10.5, 6, 14.5, 10 }, { 14.5, 6, 10.5, 10 } }),
	levels = create_icon({ { 4, 12.5, 4, 8.5 }, { 8, 12.5, 8, 3.5 }, { 12, 12.5, 12, 6.5 } }),
	speed = create_icon({ create_arc(8, 9.5, 5.75, -100, 100), { 8, 9.5, 10.75, 5.75 } }),
	subtitles = create_icon({ create_rectangle(2, 3.5, 12, 9), { 4.5, 9.75, 7, 9.75 }, { 9, 9.75, 11.5, 9.75 } }),
	-- Windows and navigation.
	close = create_icon({ { 4, 4, 12, 12 }, { 12, 4, 4, 12 } }),
	back = create_icon(BACK),
	forward = create_icon(mirror_horizontally(BACK)),
	up = create_icon({ { 8, 13, 8, 3 }, { 3.75, 7.25, 8, 3, 12.25, 7.25 } }),
	search = create_icon({ LENS, GRIP }),
	zoom_in = create_icon({ LENS, GRIP, { 5, 7, 9, 7 }, { 7, 5, 7, 9 } }),
	zoom_out = create_icon({ LENS, GRIP, { 5, 7, 9, 7 } }),
	menu = create_icon({ { 2.5, 4, 13.5, 4 }, { 2.5, 8, 13.5, 8 }, { 2.5, 12, 13.5, 12 } }),
	more_choices = create_icon({ { 4.5, 6.25, 8, 9.75, 11.5, 6.25 } }),
	info = create_icon({ create_circle(8, 8, 6.25), { 8, 7.5, 8, 11.25 }, { 8, 4.75, 8, 5 } }),
	-- Files and editing.
	new_folder = create_icon({ { 1.5, 3.5, 6, 3.5, 7.75, 5.5, 14.5, 5.5, 14.5, 13, 1.5, 13, 1.5, 3.5 }, { 5.75, 9.25, 10.25, 9.25 }, { 8, 7, 8, 11.5 } }),
	undo = create_icon(UNDO),
	redo = create_icon(mirror_horizontally(UNDO)),
	reload = create_icon({ create_arc(8, 8, 5.25, 48, -250), { 12.5, 1.75, 12.5, 5, 9.25, 5 } }),
	copy = create_icon({ { 10.5, 2.5, 2.5, 2.5, 2.5, 10.5 }, create_rectangle(5.5, 5.5, 8, 8) }),
	cut = create_icon({ create_circle(4.5, 11.75, 2), create_circle(11.5, 11.75, 2), { 5.75, 10.25, 11.5, 2 }, { 10.25, 10.25, 4.5, 2 } }),
	paste = create_icon({ { 5.5, 3.5, 3, 3.5, 3, 14, 13, 14, 13, 3.5, 10.5, 3.5 }, create_rectangle(5.5, 2, 5, 3), { 5.75, 8.5, 10.25, 8.5 }, { 5.75, 11, 10.25, 11 } }),
	trash = create_icon({ { 2.5, 4.5, 13.5, 4.5 }, { 6, 4.5, 6, 2.25, 10, 2.25, 10, 4.5 }, { 4, 4.5, 4.75, 14, 11.25, 14, 12, 4.5 }, { 6.75, 7.25, 6.75, 11.25 }, { 9.25, 7.25, 9.25, 11.25 } }),
	save = create_icon({ { 2.5, 2.5, 11, 2.5, 13.5, 5, 13.5, 13.5, 2.5, 13.5, 2.5, 2.5 }, { 5, 2.5, 5, 6, 10, 6, 10, 2.5 }, { 4.75, 13.5, 4.75, 9.5, 11.25, 9.5, 11.25, 13.5 } }),
	download = create_icon({ { 8, 2, 8, 10 }, { 4.5, 6.5, 8, 10, 11.5, 6.5 }, TRAY }),
	upload = create_icon({ { 8, 10, 8, 2 }, { 4.5, 5.5, 8, 2, 11.5, 5.5 }, TRAY }),
	-- View settings.
	sort = create_icon({ { 5, 13, 5, 3, 2.5, 5.5 }, { 5, 3, 7.5, 5.5 }, { 11, 3, 11, 13, 8.5, 10.5 }, { 11, 13, 13.5, 10.5 } }),
	filter = create_icon({ { 2.5, 3.5, 13.5, 3.5, 9.5, 8.5, 9.5, 13, 6.5, 11.5, 6.5, 8.5, 2.5, 3.5 } }),
	stroke_size = create_icon({ { 2.5, 3.5, 13.5, 3.5 }, { 2.5, 7.5, 13.5, 7.5 }, { 2.5, 8, 13.5, 8 }, { 2.5, 11.5, 13.5, 11.5 }, { 2.5, 12.5, 13.5, 12.5 }, { 2.5, 13, 13.5, 13 } }),
	tick = create_icon({ { 3, 8.5, 6.5, 12, 13, 4 } }),
	clear = create_icon({ { 4.5, 4.5, 11.5, 11.5 }, { 11.5, 4.5, 4.5, 11.5 } }),
	none = create_icon({}),
	-- Layouts of lists.
	layout_list = create_icon({ { 2.5, 4, 3.5, 4 }, { 6.5, 4, 13.5, 4 }, { 2.5, 8, 3.5, 8 }, { 6.5, 8, 13.5, 8 }, { 2.5, 12, 3.5, 12 }, { 6.5, 12, 13.5, 12 } }),
	layout_tiles = create_icon({ create_rectangle(2.5, 2.5, 4.25, 4.25), create_rectangle(9.25, 2.5, 4.25, 4.25), create_rectangle(2.5, 9.25, 4.25, 4.25), create_rectangle(9.25, 9.25, 4.25, 4.25) }),
	layout_squares = create_icon({ create_rectangle(2.5, 2.5, 11, 11), { 8.5, 2.5, 8.5, 13.5 }, { 8.5, 7.5, 13.5, 7.5 }, { 11, 7.5, 11, 13.5 } }),
	-- Tools for drawing on an image.
	crop = create_icon({ { 5, 1.5, 5, 11, 14.5, 11 }, { 1.5, 5, 11, 5, 11, 14.5 } }),
	draw_select = create_icon({ { 4.5, 2.5, 4.5, 12.5, 7.2, 9.8, 11.8, 9.8, 4.5, 2.5 } }),
	draw_pen = create_icon({ { 2.5, 13.5, 3.3, 10.2, 10.8, 2.7, 13.3, 5.2, 5.8, 12.7, 2.5, 13.5 } }),
	draw_rectangle = create_icon({ create_rectangle(2.5, 4, 11, 8) }),
	draw_ellipse = create_icon({ create_circle(8, 8, 5.25) }),
	draw_arrow = create_icon({ { 3, 13, 13, 3 }, { 6.5, 3, 13, 3, 13, 9.5 } }),
	draw_text = create_icon({ { 3.5, 4.8, 3.5, 3, 12.5, 3, 12.5, 4.8 }, { 8, 3, 8, 13 }, { 6, 13, 10, 13 } }),
	draw_erase = create_icon({ { 6, 13.2, 2.8, 10, 9.5, 3.3, 13.5, 7.3, 7.6, 13.2, 6, 13.2 }, { 5.9, 6.9, 9.9, 10.9 }, { 7.6, 13.2, 13.5, 13.2 } }),
} --: is(M.ICONS, Map(String, Icon))
M.ICONS.sound_track = M.ICONS.sound

-- The distance and the width of the lines that fill a polygon in a window. They overlap, and their round ends reach the edge of the shape.
local FILL_LINE_DISTANCE_PX, FILL_LINE_WIDTH_PX = 0.5, 1
-- Returns the horizontal lines that fill a convex shape.
local function create_fill_lines(shape)
	--: is(shape, List(Number))
	--: returns(List(List(Number)))
	local fill_lines, top, bottom = {}, math.huge, -math.huge --: is(fill_lines, List(List(Number)))
	for i = 2, #shape, 2 do top, bottom = min(top, shape[i] or 0), max(bottom, shape[i] or 0) end
	local y = top + FILL_LINE_WIDTH_PX / 2
	while y <= bottom - FILL_LINE_WIDTH_PX / 2 + 1e-9 do
		local left, right = math.huge, -math.huge
		for i = 1, #shape, 2 do
			local x0, y0 = shape[i] or 0, shape[i + 1] or 0
			local next_index = i + 2 <= #shape and i + 2 or 1
			local x1, y1 = shape[next_index] or 0, shape[next_index + 1] or 0
			if y0 ~= y1 and y >= min(y0, y1) and y <= max(y0, y1) then
				local x = x0 + (x1 - x0) * (y - y0) / (y1 - y0)
				left, right = min(left, x), max(right, x)
			end
		end
		if right - left >= FILL_LINE_WIDTH_PX then fill_lines[#fill_lines + 1] = { left + FILL_LINE_WIDTH_PX / 2, y, right - FILL_LINE_WIDTH_PX / 2, y } end
		y = y + FILL_LINE_DISTANCE_PX
	end
	return fill_lines
end

local draw_functions_by_name = {} --: is(draw_functions_by_name, Map(String, elements.DrawFunction))
-- args: the color, and that of the outline or 0.
local function get_draw_function(name)
	--: is(name, String)
	--: returns(Optional(elements.DrawFunction))
	local cached_function, icon = draw_functions_by_name[name], M.ICONS[name]
	if cached_function or not icon then return cached_function end
	local strokes, fills = icon.stroke_lines, {} --: is(fills, List(List(Number)))
	for _, shape in ipairs(icon.filled_polygons) do
		for _, line in ipairs(create_fill_lines(shape)) do fills[#fills + 1] = line end
	end
	local function draw(display_list, _, _, args)
		local color, outline = args[1] or 0, args[2] or 0
		if outline ~= 0 then
			for _, line in ipairs(strokes) do display_list:stroke(line, STROKE_WIDTH_PX + 2.5, outline) end
			for _, line in ipairs(fills) do display_list:stroke(line, FILL_LINE_WIDTH_PX + 2.5, outline) end
		end
		for _, line in ipairs(strokes) do display_list:stroke(line, STROKE_WIDTH_PX, color) end
		for _, line in ipairs(fills) do display_list:stroke(line, FILL_LINE_WIDTH_PX, color) end
	end
	--: is(draw, elements.DrawFunction)
	draw_functions_by_name[name] = draw
	return draw
end

-- Returns an element that draws the icon in this color, or nil if there is no icon with this name. outline: the color of the outline behind
-- it, or 0.
function M.create_icon_element(name, color, outline)
	--: is(name, String); is(color, Number); is(outline, Number)
	--: returns(Optional(elements.Element))
	local draw = get_draw_function(name)
	if not draw then return nil end
	return { discriminator = "drawing", width = ICON_SIZE_PX, height = ICON_SIZE_PX, draw = draw, draw_arguments = { color, outline } }
end

local function format_svg_path(lines, closes)
	--: is(lines, List(List(Number))); is(closes, Boolean)
	--: returns(String)
	local parts = {} --: is(parts, List(String))
	for _, line in ipairs(lines) do
		for i = 1, #line, 2 do parts[#parts + 1] = (i == 1 and "M" or "L") .. tostring(line[i] or 0) .. " " .. tostring(line[i + 1] or 0) end
		if closes then parts[#parts + 1] = "Z" end
	end
	return table.concat(parts)
end

-- Returns the `d` attributes of two SVG paths, for the lines and for the polygons, or nil if there is no icon with this name. They are for
-- a viewBox from 0 0 to ICON_SIZE_PX, and "" if there is nothing to draw.
function M.get_svg_paths(name)
	--: is(name, String)
	--: returns(Optional(String), Optional(String))
	local icon = M.ICONS[name]
	if not icon then return nil, nil end
	return format_svg_path(icon.stroke_lines, false), format_svg_path(icon.filled_polygons, true)
end

return M
