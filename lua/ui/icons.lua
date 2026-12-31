-- The signs that stand for an action or a choice where a sign is unmistakable, such as close, undo and play. One set for every row of controls, menu and page, so that the same thing
-- looks the same everywhere. An action names its sign in pdog.default_configuration (`sign`); what has none is shown by its label.
--
--   signs.SIGNS[name] -> Sign: strokes: lines, each a list of x, y, x, y, … in a square of SIDE logical pixels, all drawn WIDE wide with round ends; solids: closed convex shapes that are filled
--   signs.SIDE, signs.WIDE, signs.MOST_JOINED
--   signs.shown(name, color, outline) -> an element of SIDE by SIDE that draws it in that color, with an outline in that color behind it unless that is 0; nil: there is no such sign
--   signs.path(name) -> the strokes and the solids as the `d` of an SVG path each, "" for none, in a viewBox of 0 0 SIDE SIDE; nil: there is no such sign
local elements = require("ui.elements")

local M = {}

local ceil, cos, floor, max, min, pi, sin = math.ceil, math.cos, math.floor, math.max, math.min, math.pi, math.sin

local ICON_SIZE_PX, STROKE_WIDTH_PX = 16, 1.5
M.ICON_SIZE_PX, M.STROKE_WIDTH_PX = ICON_SIZE_PX, STROKE_WIDTH_PX
-- So many choices at most stand side by side as signs in one control; more are a menu.
M.MAX_SEGMENT_COUNT = 5

--: Icon = { stroke_lines = List(List(Number)), filled_polygons = List(List(Number)) }

local function round_to_hundredths(v)
	--: is(v, Number)
	--: returns(Number)
	return floor(v * 100 + 0.5) / 100
end

-- The points of an arc around x, y from one angle to the other, in degrees clockwise from the top.
local function create_arc(x, y, r, from, to)
	--: is(x, Number); is(y, Number); is(r, Number); is(from, Number); is(to, Number)
	--: returns(List(Number))
	local out, count = {}, max(2, ceil(math.abs(to - from) / 15)) --: is(out, List(Number))
	for i = 0, count do
		local a = (from + (to - from) * i / count) * pi / 180
		out[#out + 1] = round_to_hundredths(x + r * sin(a))
		out[#out + 1] = round_to_hundredths(y - r * cos(a))
	end
	return out
end
local function create_circle(x, y, r)
	--: is(x, Number); is(y, Number); is(r, Number)
	--: returns(List(Number))
	return create_arc(x, y, r, 0, 360)
end
-- One line through all of these lines.
local function join_lines(parts)
	--: is(parts, List(List(Number)))
	--: returns(List(Number))
	local out = {} --: is(out, List(Number))
	for _, part in ipairs(parts) do
		for _, v in ipairs(part) do out[#out + 1] = v end
	end
	return out
end
local function create_rectangle(x, y, w, h)
	--: is(x, Number); is(y, Number); is(w, Number); is(h, Number)
	--: returns(List(Number))
	return { x, y, x + w, y, x + w, y + h, x, y + h, x, y }
end
-- The same lines, with left and right exchanged.
local function mirror_horizontally(lines)
	--: is(lines, List(List(Number)))
	--: returns(List(List(Number)))
	local out = {} --: is(out, List(List(Number)))
	for i, line in ipairs(lines) do
		local new = {} --: is(new, List(Number))
		for index, v in ipairs(line) do new[index] = index % 2 == 1 and ICON_SIZE_PX - v or v end
		out[i] = new
	end
	return out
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
	-- What goes on.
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
	-- Windows and places.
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
	-- Files and changes.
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
	-- Settings of what is shown.
	sort = create_icon({ { 5, 13, 5, 3, 2.5, 5.5 }, { 5, 3, 7.5, 5.5 }, { 11, 3, 11, 13, 8.5, 10.5 }, { 11, 13, 13.5, 10.5 } }),
	filter = create_icon({ { 2.5, 3.5, 13.5, 3.5, 9.5, 8.5, 9.5, 13, 6.5, 11.5, 6.5, 8.5, 2.5, 3.5 } }),
	stroke_size = create_icon({ { 2.5, 3.5, 13.5, 3.5 }, { 2.5, 7.5, 13.5, 7.5 }, { 2.5, 8, 13.5, 8 }, { 2.5, 11.5, 13.5, 11.5 }, { 2.5, 12.5, 13.5, 12.5 }, { 2.5, 13, 13.5, 13 } }),
	tick = create_icon({ { 3, 8.5, 6.5, 12, 13, 4 } }),
	clear = create_icon({ { 4.5, 4.5, 11.5, 11.5 }, { 11.5, 4.5, 4.5, 11.5 } }),
	none = create_icon({}),
	-- The layouts of a list.
	layout_list = create_icon({ { 2.5, 4, 3.5, 4 }, { 6.5, 4, 13.5, 4 }, { 2.5, 8, 3.5, 8 }, { 6.5, 8, 13.5, 8 }, { 2.5, 12, 3.5, 12 }, { 6.5, 12, 13.5, 12 } }),
	layout_tiles = create_icon({ create_rectangle(2.5, 2.5, 4.25, 4.25), create_rectangle(9.25, 2.5, 4.25, 4.25), create_rectangle(2.5, 9.25, 4.25, 4.25), create_rectangle(9.25, 9.25, 4.25, 4.25) }),
	layout_squares = create_icon({ create_rectangle(2.5, 2.5, 11, 11), { 8.5, 2.5, 8.5, 13.5 }, { 8.5, 7.5, 13.5, 7.5 }, { 11, 7.5, 11, 13.5 } }),
	-- The tools for drawing on an image.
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

-- How far apart the lines are that fill a solid in a window, and how wide: they overlap, and their round ends reach the shape's edge.
local FILL_LINE_DISTANCE_PX, FILL_LINE_WIDTH_PX = 0.5, 1
-- The lines that fill a convex shape, from side to side.
local function create_fill_lines(shape)
	--: is(shape, List(Number))
	--: returns(List(List(Number)))
	local out, top, bottom = {}, math.huge, -math.huge --: is(out, List(List(Number)))
	for i = 2, #shape, 2 do top, bottom = min(top, shape[i] or 0), max(bottom, shape[i] or 0) end
	local y = top + FILL_LINE_WIDTH_PX / 2
	while y <= bottom - FILL_LINE_WIDTH_PX / 2 + 1e-9 do
		local left, right = math.huge, -math.huge
		for i = 1, #shape, 2 do
			local x0, y0 = shape[i] or 0, shape[i + 1] or 0
			local after = i + 2 <= #shape and i + 2 or 1
			local x1, y1 = shape[after] or 0, shape[after + 1] or 0
			if y0 ~= y1 and y >= min(y0, y1) and y <= max(y0, y1) then
				local x = x0 + (x1 - x0) * (y - y0) / (y1 - y0)
				left, right = min(left, x), max(right, x)
			end
		end
		if right - left >= FILL_LINE_WIDTH_PX then out[#out + 1] = { left + FILL_LINE_WIDTH_PX / 2, y, right - FILL_LINE_WIDTH_PX / 2, y } end
		y = y + FILL_LINE_DISTANCE_PX
	end
	return out
end

local draw_functions_by_name = {} --: is(draw_functions_by_name, Map(String, elements.DrawFunction))
-- args: the color, and that of the outline or 0.
local function get_draw_function(name)
	--: is(name, String)
	--: returns(Optional(elements.DrawFunction))
	local known, one = draw_functions_by_name[name], M.ICONS[name]
	if known or not one then return known end
	local strokes, fills = one.stroke_lines, {} --: is(fills, List(List(Number)))
	for _, shape in ipairs(one.filled_polygons) do
		for _, line in ipairs(create_fill_lines(shape)) do fills[#fills + 1] = line end
	end
	local function draw(list, _, _, args)
		local color, outline = args[1] or 0, args[2] or 0
		if outline ~= 0 then
			for _, line in ipairs(strokes) do list:stroke(line, STROKE_WIDTH_PX + 2.5, outline) end
			for _, line in ipairs(fills) do list:stroke(line, FILL_LINE_WIDTH_PX + 2.5, outline) end
		end
		for _, line in ipairs(strokes) do list:stroke(line, STROKE_WIDTH_PX, color) end
		for _, line in ipairs(fills) do list:stroke(line, FILL_LINE_WIDTH_PX, color) end
	end
	--: is(draw, elements.DrawFunction)
	draw_functions_by_name[name] = draw
	return draw
end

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

function M.get_svg_paths(name)
	--: is(name, String)
	--: returns(Optional(String), Optional(String))
	local one = M.ICONS[name]
	if not one then return nil, nil end
	return format_svg_path(one.stroke_lines, false), format_svg_path(one.filled_polygons, true)
end

return M
