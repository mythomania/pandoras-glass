-- A toolbar for the content of a window, such as the controls of a video player: buttons, sliders, texts and level meters. It doesn't know
-- what they do.
local layout_functions = require("ui.layout_functions")
local behaviors = require("ui.behaviors")
local control_height = require("ui.control_height")
local controls = require("ui.control")
local curve = require("ui.curve")
local display_lists = require("draw.display_list")
local harfbuzz = require("text.harfbuzz")
local elements = require("ui.elements")
local marking_menu = require("ui.marking_menu")
local pixel_images = require("draw.pixel_image")
local icons = require("ui.icons")

local M = {}

local floor, max, min = math.floor, math.max, math.min

--: SliderTip = { text = String, image = Optional(pixel_images.PixelImage) }
-- The waveform of a recording, displayed as the track of a slider. As long as it doesn't change, it must be the same table.
-- sample_pairs: pair_count times two bytes: the smallest and the largest sample of each section, as signed 8-bit integers (WaveformPeaks in
-- video.video_reader).
-- known_fraction: the part of the slider's range that they cover. It's less than 1 while only the start has been read.
-- samples: only for pages, which can't read bytes: the smallest and the largest sample of sections with the same length, from -127 to 127.
-- Windows ignore it.
--: Waveform = {
--:   sample_pairs = String,
--:   pair_count = Number,
--:   known_fraction = Number,
--:   samples = Optional(List(Number)),
--: }
-- id: that of the action. icon_name: from ui.icons. label: that of the action with its shortcut.
-- min_toolbar_width_px: the item is only visible if the toolbar is at least this wide. nil: it's always visible.
--: ToolbarButton = { discriminator = "button", id = String, icon_name = String, label = String, min_toolbar_width_px = Optional(Number) }
-- A slider from 0 to 1.
-- width_px: nil for the remaining space.
-- set_value(value, is_dragging): called during a drag with true, and at its end with false.
-- get_tip(value): returns what the tooltip shows for the value under the pointer. nil: no tooltip.
-- get_waveform: the waveform is only visible if the track is at least 100 logical pixels long.
-- get_live_value: returns the current value if it changes by itself, such as the playback position. Only this slider is drawn again when
-- what the function has read (object_store.change_tracking) changes, so the function must cause such a change before the next frame that
-- should show another value. It must be the same function as long as it's the same slider. Pages don't call it.
--: ToolbarSlider = {
--:   discriminator = "slider", id = String, label = String, width_px = Optional(Number), get_value = Function({}, { Number }),
--:   get_value_text = Function({}, { String }), set_value = Function({ Number, Boolean }, {}), get_tip = Optional(Function({ Number }, { SliderTip })),
--:   on_pointer_leave = Optional(Function({}, {})), min_toolbar_width_px = Optional(Number),
--:   get_waveform = Optional(Function({}, { Optional(Waveform) })), get_live_value = Optional(Function({}, { Number })),
--: }
--: is_data_type(ToolbarSlider)
-- widest_text: the widest text that can appear here. The item always has its width, so that nothing moves when the text changes.
--: ToolbarText = { discriminator = "text", id = String, text = String, widest_text = String, min_toolbar_width_px = Optional(Number) }
-- A display that moves with the sound. A click runs the action with action_id, or else that with `id`.
-- get_values: returns the values for draw_sound_levels(). It must be the same function as long as it's the same display. Only the display
-- is drawn again when what the function has read (object_store.change_tracking) changes, so list_items() shouldn't read the same.
--: SoundLevelsDisplay = {
--:   discriminator = "levels",
--:   id = String,
--:   label = String,
--:   visualization_type = String,
--:   width_px = Number,
--:   get_values = Function({}, { List(Number) }),
--:   min_toolbar_width_px = Optional(Number),
--:   action_id = Optional(String),
--: }
--: is_data_type(SoundLevelsDisplay)
--: ToolbarItem = OneOf(ToolbarButton, ToolbarSlider, ToolbarText, SoundLevelsDisplay)
-- is_idle_hidden: returns whether the toolbar disappears while the pointer doesn't move, as during a video. list_items: returns the current
-- items from left to right.
--: Toolbar = { id = String, label = String, is_idle_hidden = Function({}, { Boolean }), list_items = Function({}, { List(ToolbarItem) }) }
--: is_data_type(Toolbar)
-- on_hovered_tip_changed(get_tip): the pointer has moved over a slider with a tooltip. nil: it has left the slider.
-- on_hint_changed(label): the pointer is over a button, whose label isn't visible. nil: it has left the button.
-- on_slider_wheel(id): the user has turned the wheel over a slider.
--: ToolbarOptions = {
--:   user_preferences = elements.UserPreferences, colors = marking_menu.ControlColors, width_px = Number, run_action = Function({ String }, {}),
--:   on_hovered_tip_changed = Function({ Optional(Function({}, { SliderTip })) }, {}), on_hint_changed = Optional(Function({ Optional(String) }, {})),
--:   on_slider_wheel = Function({ String }, {}),
--: }
--: is_data_type(ToolbarOptions)

-- In logical pixels. MIN_SLIDER_WIDTH_PX: that of a slider that gets the remaining space. KNOB_RADIUS_PX: also the distance between the
-- ends of the track and the ends of the slider.
local FONT_SIZE_PX, TOOLBAR_HEIGHT_PX, ICON_SIZE_PX, MIN_SLIDER_WIDTH_PX, KNOB_RADIUS_PX, TRACK_HEIGHT_PX = 13, control_height.HEIGHT, icons.ICON_SIZE_PX, 60, 6, 4

local function draw_toolbar_background(display_list, width, height, args) display_list:round_rect(0, 0, width, height, args[3] or 0, args[1], 1, args[2]) end
--: is(draw_toolbar_background, elements.DrawFunction)
local function draw_hover_background(display_list, width, height, args, status)
	if status.is_hovered then display_list:round_rect(0, 0, width, height, args[1] or 0, args[2]) end
end
--: is(draw_hover_background, elements.DrawFunction)

-- args: the value, its color, the color of the rest, and that of the outline or 0.
local function draw_slider(display_list, width, height, args, status)
	local value, color, line, outline, y = args[1] or 0, args[2] or 0, args[3] or 0, args[4] or 0, height / 2 - TRACK_HEIGHT_PX / 2
	local track_width = max(0, width - 2 * KNOB_RADIUS_PX)
	local knob_x = KNOB_RADIUS_PX + track_width * value
	if outline ~= 0 then display_list:round_rect(KNOB_RADIUS_PX - 1.5, y - 1.5, track_width + 3, TRACK_HEIGHT_PX + 3, TRACK_HEIGHT_PX / 2 + 1.5, outline) end
	display_list:round_rect(KNOB_RADIUS_PX, y, track_width, TRACK_HEIGHT_PX, TRACK_HEIGHT_PX / 2, line)
	display_list:round_rect(KNOB_RADIUS_PX, y, max(TRACK_HEIGHT_PX, knob_x - KNOB_RADIUS_PX), TRACK_HEIGHT_PX, TRACK_HEIGHT_PX / 2, color)
	local knob_radius = (status.is_hovered or status.is_pressed) and KNOB_RADIUS_PX or KNOB_RADIUS_PX - 1.5
	if outline ~= 0 then display_list:round_rect(knob_x - knob_radius - 1.5, height / 2 - knob_radius - 1.5, 2 * knob_radius + 3, 2 * knob_radius + 3, knob_radius + 1.5, outline) end
	display_list:round_rect(knob_x - knob_radius, height / 2 - knob_radius, 2 * knob_radius, 2 * knob_radius, knob_radius, color)
end
--: is(draw_slider, elements.DrawFunction)
M.draw_slider = draw_slider

-- In logical pixels. A shorter track doesn't show the waveform. The part that isn't known yet is a dashed line.
local MIN_WAVEFORM_WIDTH_PX, DASH_WIDTH_PX, DASH_GAP_PX = 100, 2, 4
-- The shape of a waveform for one size.
-- point_count points from left to right, at `xs`, where the shape extends from top_ys to bottom_ys. top_points and bottom_points are the
-- same as points. The first and the last are at the edges of the known part, and the others in the middle of each pixel.
--: WaveformOutline = {
--:   track_width_px = Number,
--:   height_px = Number,
--:   point_count = Number,
--:   xs = List(Number),
--:   top_ys = List(Number),
--:   bottom_ys = List(Number),
--:   top_points = List(harfbuzz.OutlinePoint),
--:   bottom_points = List(harfbuzz.OutlinePoint),
--:   known_end_x = Number,
--: }
-- The toolbar and the row of a list can show the same waveform.
local MAX_CACHED_OUTLINES = 4
local function signed_byte_from_unsigned(byte)
	--: is(byte, Number)
	--: returns(Number)
	return byte >= 128 and byte - 256 or byte
end
-- The most recent waveforms, the newest last.
--: CachedWaveformDrawing = {
--:   wave = Waveform,
--:   draw = elements.DrawFunction,
--: }
local cached_waveform_drawings, MAX_CACHED_WAVEFORM_DRAWINGS = {}, 8 --: is(cached_waveform_drawings, List(CachedWaveformDrawing))
-- Returns the function that draws a slider with a waveform. It's the same for the same waveform, because a drawing is only updated if its
-- function or its arguments change.
function M.get_waveform_draw_function(wave)
	--: is(wave, Waveform)
	--: returns(elements.DrawFunction)
	for _, cached_waveform_drawing in ipairs(cached_waveform_drawings) do
		if cached_waveform_drawing.wave == wave then return cached_waveform_drawing.draw end
	end
	-- Returns the smallest and the largest sample for each pixel of the known part of a track. If there are more sections than pixels,
	-- combines them. If there are fewer, interpolates.
	local function compute_sample_ranges(count)
		--: is(count, Number)
		--: returns(List(Number))
		local sample_ranges, pair_count = {}, wave.pair_count --: is(sample_ranges, List(Number))
		local pairs_per_pixel = pair_count / (count * max(wave.known_fraction, 1e-9))
		local function get_low(pair_index)
			--: is(pair_index, Number)
			--: returns(Number)
			return signed_byte_from_unsigned(wave.sample_pairs:byte(2 * pair_index + 1) or 0)
		end
		local function get_high(pair_index)
			--: is(pair_index, Number)
			--: returns(Number)
			return signed_byte_from_unsigned(wave.sample_pairs:byte(2 * pair_index + 2) or 0)
		end
		for i = 1, count do
			local start_pair, end_pair = floor((i - 1) * pairs_per_pixel), floor(i * pairs_per_pixel)
			if start_pair >= pair_count then break end
			local low, high = 127, -127
			if pairs_per_pixel >= 1 then
				for pair_index = start_pair, max(start_pair, min(end_pair, pair_count) - 1) do
					low, high = min(low, get_low(pair_index)), max(high, get_high(pair_index))
				end
			else
				local pair_position = max(0, (i - 0.5) * pairs_per_pixel - 0.5)
				local previous_pair = min(pair_count - 1, floor(pair_position))
				local next_pair, fraction = min(pair_count - 1, previous_pair + 1), pair_position - previous_pair
				low, high = get_low(previous_pair) + (get_low(next_pair) - get_low(previous_pair)) * fraction, get_high(previous_pair) + (get_high(next_pair) - get_high(previous_pair)) * fraction
			end
			sample_ranges[2 * i - 1], sample_ranges[2 * i] = low, high
		end
		return sample_ranges
	end
	-- Returns the outline for a track in a drawing.
	local outlines = {} --: is(outlines, List(WaveformOutline))
	local function get_outline(track_width, height)
		--: is(track_width, Number); is(height, Number)
		--: returns(WaveformOutline)
		for _, outline in ipairs(outlines) do
			if outline.track_width_px == track_width and outline.height_px == height then return outline end
		end
		local column_count = max(1, floor(track_width))
		local sample_ranges, center_y, half_height = compute_sample_ranges(column_count), height / 2, height / 2 - 1
		local known_column_count, column_width = #sample_ranges / 2, track_width / column_count
		local outline = { track_width_px = track_width, height_px = height, point_count = 0, xs = {}, top_ys = {}, bottom_ys = {}, top_points = {}, bottom_points = {}, known_end_x = KNOB_RADIUS_PX + known_column_count * column_width } --: is(outline, WaveformOutline)
		local function add_point(x, low, high)
			--: is(x, Number); is(low, Number); is(high, Number)
			--: returns()
			local point_index = outline.point_count + 1
			-- At least one pixel high, so that silence is a line.
			local top, bottom = min(center_y - high * half_height / 127, center_y - 0.5), max(center_y - low * half_height / 127, center_y + 0.5)
			outline.point_count, outline.xs[point_index], outline.top_ys[point_index], outline.bottom_ys[point_index] = point_index, x, top, bottom
			outline.top_points[point_index], outline.bottom_points[point_index] = { x, top, 1 }, { x, bottom, 1 }
		end
		if known_column_count > 0 then
			add_point(KNOB_RADIUS_PX, sample_ranges[1] or 0, sample_ranges[2] or 0)
			for i = 1, known_column_count do add_point(KNOB_RADIUS_PX + (i - 0.5) * column_width, sample_ranges[2 * i - 1] or 0, sample_ranges[2 * i] or 0) end
			add_point(outline.known_end_x, sample_ranges[2 * known_column_count - 1] or 0, sample_ranges[2 * known_column_count] or 0)
		end
		if #outlines >= MAX_CACHED_OUTLINES then table.remove(outlines, 1) end
		outlines[#outlines + 1] = outline
		return outline
	end
	local function draw(display_list, width, height, args, status)
		local track_width = max(0, width - 2 * KNOB_RADIUS_PX)
		if track_width < MIN_WAVEFORM_WIDTH_PX then return draw_slider(display_list, width, height, args, status) end
		local value, color, track_color, center_y = args[1] or 0, args[2] or 0, args[3] or 0, height / 2
		local outline, knob_x = get_outline(track_width, height), KNOB_RADIUS_PX + track_width * value
		local point_count, xs = outline.point_count, outline.xs
		if point_count > 0 then
			-- Split the shape at the current value. The part on the left has the color of the value.
			local split_x = max(KNOB_RADIUS_PX, min(outline.known_end_x, knob_x))
			-- The last point that isn't on the right of the split.
			local last_played_point = max(1, min(point_count - 1, floor((split_x - KNOB_RADIUS_PX) / track_width * max(1, floor(track_width)) + 0.5) + 1))
			while last_played_point > 1 and (xs[last_played_point] or 0) > split_x do last_played_point = last_played_point - 1 end
			while last_played_point < point_count - 1 and (xs[last_played_point + 1] or 0) <= split_x do last_played_point = last_played_point + 1 end
			local left_x, right_x = xs[last_played_point] or 0, xs[last_played_point + 1] or 0
			local fraction = right_x > left_x and (split_x - left_x) / (right_x - left_x) or 0
			local top = (outline.top_ys[last_played_point] or 0) + ((outline.top_ys[last_played_point + 1] or 0) - (outline.top_ys[last_played_point] or 0)) * fraction
			local bottom = (outline.bottom_ys[last_played_point] or 0) + ((outline.bottom_ys[last_played_point + 1] or 0) - (outline.bottom_ys[last_played_point] or 0)) * fraction
			if split_x - KNOB_RADIUS_PX > 0.01 then
				local played_contour = {} --: is(played_contour, harfbuzz.GlyphContour)
				for i = 1, last_played_point do played_contour[#played_contour + 1] = outline.top_points[i] end
				played_contour[#played_contour + 1], played_contour[#played_contour + 2] = { split_x, top, 1 }, { split_x, bottom, 1 }
				for i = last_played_point, 1, -1 do played_contour[#played_contour + 1] = outline.bottom_points[i] end
				display_list:shape({ path = { played_contour } }, color)
			end
			if outline.known_end_x - split_x > 0.01 then
				local remaining_contour = { { split_x, top, 1 } } --: is(remaining_contour, harfbuzz.GlyphContour)
				for i = last_played_point + 1, point_count do
					if (xs[i] or 0) > split_x then remaining_contour[#remaining_contour + 1] = outline.top_points[i] end
				end
				for i = point_count, last_played_point + 1, -1 do
					if (xs[i] or 0) > split_x then remaining_contour[#remaining_contour + 1] = outline.bottom_points[i] end
				end
				remaining_contour[#remaining_contour + 1] = { split_x, bottom, 1 }
				display_list:shape({ path = { remaining_contour } }, track_color)
			end
		end
		-- The part that isn't known yet.
		local x = outline.known_end_x
		while x < KNOB_RADIUS_PX + track_width do
			local dash_width = min(DASH_WIDTH_PX, KNOB_RADIUS_PX + track_width - x)
			display_list:fill(x, center_y - 0.5, dash_width, 1, x + dash_width / 2 <= knob_x and color or track_color)
			x = x + DASH_WIDTH_PX + DASH_GAP_PX
		end
		display_list:fill(knob_x - 1, 0, 2, height, color)
	end
	--: is(draw, elements.DrawFunction)
	if #cached_waveform_drawings >= MAX_CACHED_WAVEFORM_DRAWINGS then table.remove(cached_waveform_drawings, 1) end
	cached_waveform_drawings[#cached_waveform_drawings + 1] = { wave = wave, draw = draw }
	return draw
end

--: CachedLiveSlider = {
--:   get_value = Function({}, { Number }),
--:   waveform = Optional(Waveform),
--:   create_drawing = Function({ String }, { elements.Element }),
--: }
local cached_live_sliders, MAX_CACHED_LIVE_SLIDERS = {}, 32 --: is(cached_live_sliders, List(CachedLiveSlider))
-- Returns the drawing of a slider whose value changes by itself, as in ToolbarSlider.get_live_value. colors: those of the value, of the
-- rest, and of the outline or 0.
function M.create_live_slider_drawing(get_value, waveform, colors)
	--: is(get_value, Function({}, { Number })); is(waveform, Optional(Waveform)); is(colors, List(Number))
	--: returns(elements.Element)
	local encoded_colors = ("%d %d %d"):format(colors[1] or 0, colors[2] or 0, colors[3] or 0)
	for _, cached in ipairs(cached_live_sliders) do
		if cached.get_value == get_value and cached.waveform == waveform then return elements.create_part("live", cached.create_drawing, encoded_colors) end
	end
	-- Reuse the function for the same slider, so that the part is only created again when something that get_value() has read changes.
	local function create_drawing(encoded_colors)
		--: is(encoded_colors, String)
		--: returns(elements.Element)
		local value_color, track_color, outline_color = encoded_colors:match("^(%d+) (%d+) (%d+)$")
		local drawing = { discriminator = "drawing", width = 0, height = 0, draw = waveform and M.get_waveform_draw_function(waveform) or draw_slider, draw_arguments = { get_value(), tonumber(value_color) or 0, tonumber(track_color) or 0, tonumber(outline_color) or 0 } } --: is(drawing, elements.Element)
		return drawing
	end
	if #cached_live_sliders >= MAX_CACHED_LIVE_SLIDERS then table.remove(cached_live_sliders, 1) end
	cached_live_sliders[#cached_live_sliders + 1] = { get_value = get_value, waveform = waveform, create_drawing = create_drawing }
	return elements.create_part("live", create_drawing, encoded_colors)
end

-- Draws the sound levels in a rectangle. Uses the values after values[from].
-- "spectrum": the first half of the values are bars from 0 to 1, and the second half are the marks for their peaks. "smooth": the same as a
-- filled curve, with a line for the peaks. "oscilloscope": samples from -1 to 1, as a line.
function M.draw_sound_levels(display_list, x, y, width, height, visualization_type, color, peak_color, values, values_start)
	--: is(display_list, display_lists.DisplayList); is(x, Number); is(y, Number); is(width, Number); is(height, Number); is(visualization_type, String); is(color, Number)
	--: is(peak_color, Number); is(values, List(Number)); is(values_start, Number)
	--: returns()
	local count = #values - values_start
	if visualization_type == "spectrum" then
		local bar_count = count / 2
		local bar_width = width / max(1, bar_count)
		for i = 1, bar_count do
			local level, peak = values[values_start + i] or 0, values[values_start + bar_count + i] or 0
			local bar_x, bar_height = x + (i - 1) * bar_width, max(1, level * height)
			display_list:fill(bar_x, y + height - bar_height, max(1, bar_width - 1), bar_height, color)
			if peak > level then display_list:fill(bar_x, y + height - max(1, peak * height), max(1, bar_width - 1), 1, peak_color) end
		end
	elseif visualization_type == "smooth" then
		local bar_count = floor(count / 2)
		if bar_count < 1 then return end
		-- The curve goes through the middle of each bar, and continues horizontally to both edges.
		local bar_width, heights, peaks = width / bar_count, curve.interpolate_catmull_rom(values, values_start, bar_count), curve.interpolate_catmull_rom(values, values_start + bar_count, bar_count)
		local point_count = #heights
		local first_x, point_distance = x + bar_width / 2, (width - bar_width) / max(1, point_count - 1)
		-- Fill a column for each pixel. Filling a path of this size takes twice as long: 43 % of a core instead of 26 %, in a window 760 px
		-- wide with software rendering.
		for column = 0, max(1, floor(width)) - 1 do
			local point_position = min(point_count - 1, max(0, (x + column + 0.5 - first_x) / max(1e-9, point_distance)))
			local previous_index = floor(point_position)
			local left_level, right_level = heights[previous_index + 1] or 0, heights[min(point_count, previous_index + 2)] or 0
			local column_height = max(1, (left_level + (right_level - left_level) * (point_position - previous_index)) * height)
			display_list:fill(x + column, y + height - column_height, 1, column_height, color)
		end
		local peak_line, has_peak_above_bars = { x, y + height - max(1, (peaks[1] or 0) * height) }, false --: is(peak_line, List(Number))
		for i, peak in ipairs(peaks) do
			peak_line[#peak_line + 1], peak_line[#peak_line + 2] = first_x + (i - 1) * point_distance, y + height - max(1, peak * height)
			has_peak_above_bars = has_peak_above_bars or (peak - (heights[i] or 0)) * height > 1
		end
		peak_line[#peak_line + 1], peak_line[#peak_line + 2] = x + width, y + height - max(1, (peaks[#peaks] or 0) * height)
		-- If no peak is above its bar, the line would only thicken the edge.
		if has_peak_above_bars then display_list:stroke(peak_line, 1, peak_color) end
	elseif count > 1 then
		local line_points = {} --: is(line_points, List(Number))
		for i = 1, count do
			line_points[#line_points + 1] = x + (i - 1) * width / (count - 1)
			line_points[#line_points + 1] = y + height / 2 - (values[values_start + i] or 0) * height / 2
		end
		display_list:stroke(line_points, 1.2, color)
	end
end
-- args: 1 for "spectrum", 2 for "smooth" or 0 for "oscilloscope", the color, that of the peaks, and then the values.
local function draw_levels(display_list, width, height, args) M.draw_sound_levels(display_list, 0, 0, width, height, args[1] == 1 and "spectrum" or args[1] == 2 and "smooth" or "oscilloscope", args[2] or 0, args[3] or 0, args, 3) end
--: is(draw_levels, elements.DrawFunction)

-- Returns the function that creates the display for a function that returns values. It's the same for the same values, so that only this
-- part is created again when they change.
--: CachedLevelsDrawing = {
--:   get_values = Function({}, { List(Number) }),
--:   create_drawing = Function({ String }, { elements.Element }),
--: }
local cached_levels_drawings, MAX_CACHED_LEVELS_DRAWINGS = {}, 8 --: is(cached_levels_drawings, List(CachedLevelsDrawing))
local function get_levels_drawing_function(get_values)
	--: is(get_values, Function({}, { List(Number) }))
	--: returns(Function({ String }, { elements.Element }))
	for _, cached in ipairs(cached_levels_drawings) do
		if cached.get_values == get_values then return cached.create_drawing end
	end
	local function create_drawing(encoded_options)
		--: is(encoded_options, String)
		--: returns(elements.Element)
		local visualization_type, color, peak_color, width = encoded_options:match("^(%S+) (%d+) (%d+) (%d+)$")
		local args = { visualization_type == "spectrum" and 1 or visualization_type == "smooth" and 2 or 0, tonumber(color) or 0, tonumber(peak_color) or 0 } --: is(args, List(Number))
		for _, value in ipairs(get_values()) do args[#args + 1] = value end
		local drawing = { discriminator = "drawing", width = tonumber(width) or 0, height = TOOLBAR_HEIGHT_PX - 10, draw = draw_levels, draw_arguments = args } --: is(drawing, elements.Element)
		return drawing
	end
	if #cached_levels_drawings >= MAX_CACHED_LEVELS_DRAWINGS then table.remove(cached_levels_drawings, 1) end
	cached_levels_drawings[#cached_levels_drawings + 1] = { get_values = get_values, create_drawing = create_drawing }
	return create_drawing
end

local function create_centering_layout(width_px, height_px, should_fill_width)
	--: is(width_px, Number); is(height_px, Number); is(should_fill_width, Boolean)
	--: returns(elements.LayoutManager)
	return { measure_intrinsic_widths = function() return width_px, width_px end, place_children = function(children, available_size)
		local width = should_fill_width and max(width_px, available_size.width) or width_px
		for i = 1, children.count do
			local child = children.get_child(i)
			local own_w, own_h = child:measure(width, height_px)
			child:set_position((width - own_w) / 2, (height_px - own_h) / 2)
		end
		return width, height_px
	end }
end
local BUTTON_LAYOUT, FLEXIBLE_SLIDER_LAYOUT = create_centering_layout(28, TOOLBAR_HEIGHT_PX - 4, false), create_centering_layout(MIN_SLIDER_WIDTH_PX, TOOLBAR_HEIGHT_PX - 4, true)
local slider_layouts_by_width = {} --: is(slider_layouts_by_width, Map(Number, elements.LayoutManager))
local row_layouts_by_flexible_index = {} --: is(row_layouts_by_flexible_index, Map(Number, elements.LayoutManager))
-- Has the width of the second child, which isn't drawn.
local WIDEST_TEXT_LAYOUT = { measure_intrinsic_widths = function(children) return children.get_child(2):measure_intrinsic_widths() end, place_children = function(children)
	local _, width = children.get_child(2):measure_intrinsic_widths()
	local text_width, height = children.get_child(1):measure(width, nil)
	children.get_child(1):set_position(width - text_width, 0)
	return width, height
end } --: is(WIDEST_TEXT_LAYOUT, elements.LayoutManager)

local function create_toolbar_layout(width)
	--: is(width, Number)
	--: returns(elements.LayoutManager)
	return { measure_intrinsic_widths = function() return width, width end, place_children = function(children)
		children.get_child(1):measure(width, TOOLBAR_HEIGHT_PX)
		children.get_child(1):set_position(0, 0)
		local _, height = children.get_child(2):measure(width - 12, TOOLBAR_HEIGHT_PX)
		children.get_child(2):set_position(6, (TOOLBAR_HEIGHT_PX - height) / 2)
		return width, TOOLBAR_HEIGHT_PX
	end }
end
local toolbar_layouts_by_width = {} --: is(toolbar_layouts_by_width, Map(Number, elements.LayoutManager))

-- Returns the value at the position of the pointer.
function M.value_from_pointer_input(pointer_input)
	--: is(pointer_input, controls.PointerInput)
	--: returns(Number)
	return max(0, min(1, (pointer_input.x - KNOB_RADIUS_PX) / max(1, pointer_input.element_width - 2 * KNOB_RADIUS_PX)))
end

local function create_slider_element(slider, options)
	--: is(slider, ToolbarSlider); is(options, ToolbarOptions)
	--: returns(elements.Element)
	local colors, width = options.colors, slider.width_px
	local get_tip, on_pointer_leave = slider.get_tip, slider.on_pointer_leave
	local control = { role = "slider", name = slider.label, value_text = slider.get_value_text(), cursor_shape = "pointer", on_pointer_input = function(pointer_input)
		if pointer_input.discriminator == "wheel" then
			options.on_slider_wheel(slider.id)
			return true
		end
		if pointer_input.discriminator == "press" and pointer_input.button ~= "left" then return false end
		local value = M.value_from_pointer_input(pointer_input)
		if pointer_input.discriminator == "press" or pointer_input.discriminator == "move" and pointer_input.button == "left" then slider.set_value(value, true) elseif pointer_input.discriminator == "release" then slider.set_value(value, false) end
		if get_tip then options.on_hovered_tip_changed(function() return get_tip(value) end) end
		return true
	end, on_pointer_leave = get_tip and function()
		options.on_hovered_tip_changed(nil)
		if on_pointer_leave then on_pointer_leave() end
	end or nil } --: is(control, controls.ControlProperties)
	local layout_manager = FLEXIBLE_SLIDER_LAYOUT --: is(layout_manager, elements.LayoutManager)
	if width then
		layout_manager = slider_layouts_by_width[width] or create_centering_layout(width, TOOLBAR_HEIGHT_PX - 4, false)
		slider_layouts_by_width[width] = layout_manager
	end
	local waveform, get_live_value = slider.get_waveform and slider.get_waveform(), slider.get_live_value
	local drawing = { discriminator = "drawing", width = 0, height = 0, draw = waveform and M.get_waveform_draw_function(waveform) or draw_slider, draw_arguments = { slider.get_value(), colors.text_color, colors.border_color, colors.text_halo and colors.text_halo.color or 0 } } --: is(drawing, elements.Element)
	if get_live_value then drawing = M.create_live_slider_drawing(get_live_value, waveform, { colors.text_color, colors.border_color, colors.text_halo and colors.text_halo.color or 0 }) end
	return { discriminator = "group", key = slider.id, control = control, layout_manager = layout_manager, children = { drawing } }
end

function M.create_toolbar_element(toolbar, options)
	--: is(toolbar, Toolbar); is(options, ToolbarOptions)
	--: returns(elements.Element)
	local colors, children, flexible_child_index = options.colors, {}, 0 --: is(children, List(elements.Element)); is(flexible_child_index, Number)
	local function create_text(text)
		--: is(text, String)
		--: returns(elements.Element)
		return { discriminator = "text", text = text, style = options.user_preferences.get_text_style(FONT_SIZE_PX), color = colors.text_color, text_halo = colors.text_halo, is_single_line = true }
	end
	for _, toolbar_item in ipairs(toolbar.list_items()) do
		if toolbar_item.min_toolbar_width_px and options.width_px < toolbar_item.min_toolbar_width_px then continue end
		if toolbar_item.discriminator == "button" then
			local id, label, on_hint_changed = toolbar_item.id, toolbar_item.label, options.on_hint_changed
			local control = behaviors.create_button_control({ name = label, press = function() options.run_action(id) end }) --: is(control, controls.ControlProperties)
			control.cursor_shape = "pointer"
			if on_hint_changed then
				control.on_pointer_enter = function() on_hint_changed(label) end
				control.on_pointer_leave = function() on_hint_changed(nil) end
			end
			children[#children + 1] = { discriminator = "group", key = id, control = control, layout_manager = BUTTON_LAYOUT, children = { { discriminator = "drawing", width = 0, height = 0, draw = draw_hover_background, draw_arguments = { colors.corner_radius_px, colors.active_background_color } },
				icons.create_icon_element(toolbar_item.icon_name, colors.text_color, colors.text_halo and colors.text_halo.color or 0) or { discriminator = "drawing", width = ICON_SIZE_PX, height = ICON_SIZE_PX, draw = draw_toolbar_background, draw_arguments = { colors.text_color, colors.text_halo and colors.text_halo.color or 0 } } } }
		elseif toolbar_item.discriminator == "slider" then
			children[#children + 1] = create_slider_element(toolbar_item, options)
			if not toolbar_item.width_px then flexible_child_index = #children end
		elseif toolbar_item.discriminator == "levels" then
			local id, width, action_id = toolbar_item.id, toolbar_item.width_px, toolbar_item.action_id or toolbar_item.id
			local control = behaviors.create_button_control({ name = toolbar_item.label, press = function() options.run_action(action_id) end }) --: is(control, controls.ControlProperties)
			control.cursor_shape = "pointer"
			local layout_manager = slider_layouts_by_width[width] or create_centering_layout(width, TOOLBAR_HEIGHT_PX - 4, false)
			slider_layouts_by_width[width] = layout_manager
			-- The levels change many times per second, so only this part is created again.
			children[#children + 1] = { discriminator = "group", key = id, control = control, layout_manager = layout_manager, children = { elements.create_part("levels", get_levels_drawing_function(toolbar_item.get_values), ("%s %d %d %d"):format(toolbar_item.visualization_type, colors.text_color, colors.border_color, width)) } }
		else
			children[#children + 1] = { discriminator = "group", key = toolbar_item.id, layout_manager = WIDEST_TEXT_LAYOUT, children = { create_text(toolbar_item.text), create_text(toolbar_item.widest_text) } }
		end
	end
	local row = row_layouts_by_flexible_index[flexible_child_index] or layout_functions.create_row_layout(4, { [flexible_child_index] = 1 })
	row_layouts_by_flexible_index[flexible_child_index] = row
	local arrange = toolbar_layouts_by_width[options.width_px] or create_toolbar_layout(options.width_px)
	toolbar_layouts_by_width = { [options.width_px] = arrange }
	return { discriminator = "group", key = toolbar.id, control = { role = "toolbar", name = toolbar.label }, layout_manager = arrange, children = { { discriminator = "drawing", width = 0, height = 0, draw = draw_toolbar_background, draw_arguments = { colors.background_color, colors.border_color, colors.corner_radius_px }, background_corner_radius = colors.corner_radius_px }, { discriminator = "group", key = "", layout_manager = row, children = children } } }
end


return M
