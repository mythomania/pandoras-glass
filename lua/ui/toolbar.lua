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
-- sample_pairs: pair_count times two bytes: the smallest and the largest sample of each section, as signed 8-bit integers (Peaks in
-- video.video).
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
--: ToolbarItem = OneOf(ToolbarButton, ToolbarSlider, ToolbarText, SoundLevelsDisplay)
-- is_idle_hidden: returns whether the toolbar disappears while the pointer doesn't move, as during a video. list_items: returns the current
-- items from left to right.
--: Toolbar = { id = String, label = String, is_idle_hidden = Function({}, { Boolean }), list_items = Function({}, { List(ToolbarItem) }) }
-- on_hovered_tip_changed(get_tip): the pointer has moved over a slider with a tooltip. nil: it has left the slider.
-- on_hint_changed(label): the pointer is over a button, whose label isn't visible. nil: it has left the button.
-- on_slider_wheel(id): the user has turned the wheel over a slider.
--: ToolbarOptions = {
--:   user_preferences = elements.UserPreferences, colors = marking_menu.ControlColors, width_px = Number, run_action = Function({ String }, {}),
--:   on_hovered_tip_changed = Function({ Optional(Function({}, { SliderTip })) }, {}), on_hint_changed = Optional(Function({ Optional(String) }, {})),
--:   on_slider_wheel = Function({ String }, {}),
--: }

-- In logical pixels. MIN_SLIDER_WIDTH_PX: that of a slider that gets the remaining space. KNOB_RADIUS_PX: also the distance between the
-- ends of the track and the ends of the slider.
local FONT_SIZE_PX, TOOLBAR_HEIGHT_PX, ICON_SIZE_PX, MIN_SLIDER_WIDTH_PX, KNOB_RADIUS_PX, TRACK_HEIGHT_PX = 13, control_height.HEIGHT, icons.ICON_SIZE_PX, 60, 6, 4

local function draw_toolbar_background(list, w, h, args) list:round_rect(0, 0, w, h, args[3] or 0, args[1], 1, args[2]) end
--: is(draw_toolbar_background, elements.DrawFunction)
local function draw_hover_background(list, w, h, args, status)
	if status.is_hovered then list:round_rect(0, 0, w, h, args[1] or 0, args[2]) end
end
--: is(draw_hover_background, elements.DrawFunction)

-- args: the value, its color, the color of the rest, and that of the outline or 0.
local function draw_slider(list, w, h, args, status)
	local value, color, line, outline, y = args[1] or 0, args[2] or 0, args[3] or 0, args[4] or 0, h / 2 - TRACK_HEIGHT_PX / 2
	local long = max(0, w - 2 * KNOB_RADIUS_PX)
	local at = KNOB_RADIUS_PX + long * value
	if outline ~= 0 then list:round_rect(KNOB_RADIUS_PX - 1.5, y - 1.5, long + 3, TRACK_HEIGHT_PX + 3, TRACK_HEIGHT_PX / 2 + 1.5, outline) end
	list:round_rect(KNOB_RADIUS_PX, y, long, TRACK_HEIGHT_PX, TRACK_HEIGHT_PX / 2, line)
	list:round_rect(KNOB_RADIUS_PX, y, max(TRACK_HEIGHT_PX, at - KNOB_RADIUS_PX), TRACK_HEIGHT_PX, TRACK_HEIGHT_PX / 2, color)
	local r = (status.is_hovered or status.is_pressed) and KNOB_RADIUS_PX or KNOB_RADIUS_PX - 1.5
	if outline ~= 0 then list:round_rect(at - r - 1.5, h / 2 - r - 1.5, 2 * r + 3, 2 * r + 3, r + 1.5, outline) end
	list:round_rect(at - r, h / 2 - r, 2 * r, 2 * r, r, color)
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
--:   top_points = List(harfbuzz.Point),
--:   bottom_points = List(harfbuzz.Point),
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
		local out, pairs_count = {}, wave.pair_count --: is(out, List(Number))
		local per = pairs_count / (count * max(wave.known_fraction, 1e-9))
		local function low_at(at)
			--: is(at, Number)
			--: returns(Number)
			return signed_byte_from_unsigned(wave.sample_pairs:byte(2 * at + 1) or 0)
		end
		local function high_at(at)
			--: is(at, Number)
			--: returns(Number)
			return signed_byte_from_unsigned(wave.sample_pairs:byte(2 * at + 2) or 0)
		end
		for i = 1, count do
			local from, to = floor((i - 1) * per), floor(i * per)
			if from >= pairs_count then break end
			local low, high = 127, -127
			if per >= 1 then
				for at = from, max(from, min(to, pairs_count) - 1) do
					low, high = min(low, low_at(at)), max(high, high_at(at))
				end
			else
				local middle = max(0, (i - 0.5) * per - 0.5)
				local before = min(pairs_count - 1, floor(middle))
				local after, share = min(pairs_count - 1, before + 1), middle - before
				low, high = low_at(before) + (low_at(after) - low_at(before)) * share, high_at(before) + (high_at(after) - high_at(before)) * share
			end
			out[2 * i - 1], out[2 * i] = low, high
		end
		return out
	end
	-- Returns the outline for a track in a drawing.
	local outlines = {} --: is(outlines, List(WaveformOutline))
	local function get_outline(long, height)
		--: is(long, Number); is(height, Number)
		--: returns(WaveformOutline)
		for _, outline in ipairs(outlines) do
			if outline.track_width_px == long and outline.height_px == height then return outline end
		end
		local columns = max(1, floor(long))
		local levels, middle, half = compute_sample_ranges(columns), height / 2, height / 2 - 1
		local known, each = #levels / 2, long / columns
		local outline = { track_width_px = long, height_px = height, point_count = 0, xs = {}, top_ys = {}, bottom_ys = {}, top_points = {}, bottom_points = {}, known_end_x = KNOB_RADIUS_PX + known * each } --: is(outline, WaveformOutline)
		local function add(x, low, high)
			--: is(x, Number); is(low, Number); is(high, Number)
			--: returns()
			local n = outline.point_count + 1
			-- At least one pixel high, so that silence is a line.
			local top, bottom = min(middle - high * half / 127, middle - 0.5), max(middle - low * half / 127, middle + 0.5)
			outline.point_count, outline.xs[n], outline.top_ys[n], outline.bottom_ys[n] = n, x, top, bottom
			outline.top_points[n], outline.bottom_points[n] = { x, top, 1 }, { x, bottom, 1 }
		end
		if known > 0 then
			add(KNOB_RADIUS_PX, levels[1] or 0, levels[2] or 0)
			for i = 1, known do add(KNOB_RADIUS_PX + (i - 0.5) * each, levels[2 * i - 1] or 0, levels[2 * i] or 0) end
			add(outline.known_end_x, levels[2 * known - 1] or 0, levels[2 * known] or 0)
		end
		if #outlines >= MAX_CACHED_OUTLINES then table.remove(outlines, 1) end
		outlines[#outlines + 1] = outline
		return outline
	end
	local function draw(list, w, h, args, status)
		local long = max(0, w - 2 * KNOB_RADIUS_PX)
		if long < MIN_WAVEFORM_WIDTH_PX then return draw_slider(list, w, h, args, status) end
		local value, color, line, middle = args[1] or 0, args[2] or 0, args[3] or 0, h / 2
		local outline, at = get_outline(long, h), KNOB_RADIUS_PX + long * value
		local count, xs = outline.point_count, outline.xs
		if count > 0 then
			-- Split the shape at the current value. The part on the left has the color of the value.
			local cut = max(KNOB_RADIUS_PX, min(outline.known_end_x, at))
			-- The last point that isn't on the right of the split.
			local last = max(1, min(count - 1, floor((cut - KNOB_RADIUS_PX) / long * max(1, floor(long)) + 0.5) + 1))
			while last > 1 and (xs[last] or 0) > cut do last = last - 1 end
			while last < count - 1 and (xs[last + 1] or 0) <= cut do last = last + 1 end
			local from, to = xs[last] or 0, xs[last + 1] or 0
			local share = to > from and (cut - from) / (to - from) or 0
			local top = (outline.top_ys[last] or 0) + ((outline.top_ys[last + 1] or 0) - (outline.top_ys[last] or 0)) * share
			local bottom = (outline.bottom_ys[last] or 0) + ((outline.bottom_ys[last + 1] or 0) - (outline.bottom_ys[last] or 0)) * share
			if cut - KNOB_RADIUS_PX > 0.01 then
				local played = {} --: is(played, harfbuzz.Contour)
				for i = 1, last do played[#played + 1] = outline.top_points[i] end
				played[#played + 1], played[#played + 2] = { cut, top, 1 }, { cut, bottom, 1 }
				for i = last, 1, -1 do played[#played + 1] = outline.bottom_points[i] end
				list:shape({ path = { played } }, color)
			end
			if outline.known_end_x - cut > 0.01 then
				local rest = { { cut, top, 1 } } --: is(rest, harfbuzz.Contour)
				for i = last + 1, count do
					if (xs[i] or 0) > cut then rest[#rest + 1] = outline.top_points[i] end
				end
				for i = count, last + 1, -1 do
					if (xs[i] or 0) > cut then rest[#rest + 1] = outline.bottom_points[i] end
				end
				rest[#rest + 1] = { cut, bottom, 1 }
				list:shape({ path = { rest } }, line)
			end
		end
		-- The part that isn't known yet.
		local x = outline.known_end_x
		while x < KNOB_RADIUS_PX + long do
			local width = min(DASH_WIDTH_PX, KNOB_RADIUS_PX + long - x)
			list:fill(x, middle - 0.5, width, 1, x + width / 2 <= at and color or line)
			x = x + DASH_WIDTH_PX + DASH_GAP_PX
		end
		list:fill(at - 1, 0, 2, h, color)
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
		local ink, line, halo = encoded_colors:match("^(%d+) (%d+) (%d+)$")
		local drawing = { discriminator = "drawing", width = 0, height = 0, draw = waveform and M.get_waveform_draw_function(waveform) or draw_slider, draw_arguments = { get_value(), tonumber(ink) or 0, tonumber(line) or 0, tonumber(halo) or 0 } } --: is(drawing, elements.Element)
		return drawing
	end
	if #cached_live_sliders >= MAX_CACHED_LIVE_SLIDERS then table.remove(cached_live_sliders, 1) end
	cached_live_sliders[#cached_live_sliders + 1] = { get_value = get_value, waveform = waveform, create_drawing = create_drawing }
	return elements.create_part("live", create_drawing, encoded_colors)
end

-- Draws the sound levels in a rectangle. Uses the values after values[from].
-- "spectrum": the first half of the values are bars from 0 to 1, and the second half are the marks for their peaks. "smooth": the same as a
-- filled curve, with a line for the peaks. "oscilloscope": samples from -1 to 1, as a line.
function M.draw_sound_levels(display_list, x, y, w, height, kind, color, peak_color, values, from)
	--: is(display_list, display_lists.DisplayList); is(x, Number); is(y, Number); is(w, Number); is(height, Number); is(kind, String); is(color, Number)
	--: is(peak_color, Number); is(values, List(Number)); is(from, Number)
	--: returns()
	local count = #values - from
	if kind == "spectrum" then
		local bars = count / 2
		local each = w / max(1, bars)
		for i = 1, bars do
			local level, peak = values[from + i] or 0, values[from + bars + i] or 0
			local left, high = x + (i - 1) * each, max(1, level * height)
			display_list:fill(left, y + height - high, max(1, each - 1), high, color)
			if peak > level then display_list:fill(left, y + height - max(1, peak * height), max(1, each - 1), 1, peak_color) end
		end
	elseif kind == "smooth" then
		local bars = floor(count / 2)
		if bars < 1 then return end
		-- The curve goes through the middle of each bar, and continues horizontally to both edges.
		local each, heights, peaks = w / bars, curve.interpolate_catmull_rom(values, from, bars), curve.interpolate_catmull_rom(values, from + bars, bars)
		local places = #heights
		local first, width = x + each / 2, (w - each) / max(1, places - 1)
		-- Fill a column for each pixel. Filling a path of this size takes twice as long: 43 % of a core instead of 26 %, in a window 760 px
		-- wide with software rendering.
		for column = 0, max(1, floor(w)) - 1 do
			local place = min(places - 1, max(0, (x + column + 0.5 - first) / max(1e-9, width)))
			local before = floor(place)
			local low, high = heights[before + 1] or 0, heights[min(places, before + 2)] or 0
			local tall = max(1, (low + (high - low) * (place - before)) * height)
			display_list:fill(x + column, y + height - tall, 1, tall, color)
		end
		local above, is_held = { x, y + height - max(1, (peaks[1] or 0) * height) }, false --: is(above, List(Number))
		for i, peak in ipairs(peaks) do
			above[#above + 1], above[#above + 2] = first + (i - 1) * width, y + height - max(1, peak * height)
			is_held = is_held or (peak - (heights[i] or 0)) * height > 1
		end
		above[#above + 1], above[#above + 2] = x + w, y + height - max(1, (peaks[#peaks] or 0) * height)
		-- If no peak is above its bar, the line would only thicken the edge.
		if is_held then display_list:stroke(above, 1, peak_color) end
	elseif count > 1 then
		local line = {} --: is(line, List(Number))
		for i = 1, count do
			line[#line + 1] = x + (i - 1) * w / (count - 1)
			line[#line + 1] = y + height / 2 - (values[from + i] or 0) * height / 2
		end
		display_list:stroke(line, 1.2, color)
	end
end
-- args: 1 for "spectrum", 2 for "smooth" or 0 for "oscilloscope", the color, that of the peaks, and then the values.
local function draw_levels(list, w, h, args) M.draw_sound_levels(list, 0, 0, w, h, args[1] == 1 and "spectrum" or args[1] == 2 and "smooth" or "oscilloscope", args[2] or 0, args[3] or 0, args, 3) end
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
		local kind, ink, line, wide = encoded_options:match("^(%S+) (%d+) (%d+) (%d+)$")
		local args = { kind == "spectrum" and 1 or kind == "smooth" and 2 or 0, tonumber(ink) or 0, tonumber(line) or 0 } --: is(args, List(Number))
		for _, value in ipairs(get_values()) do args[#args + 1] = value end
		local drawing = { discriminator = "drawing", width = tonumber(wide) or 0, height = TOOLBAR_HEIGHT_PX - 10, draw = draw_levels, draw_arguments = args } --: is(drawing, elements.Element)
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
	local w, height = children.get_child(1):measure(width, nil)
	children.get_child(1):set_position(width - w, 0)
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

local function create_slider_element(part, options)
	--: is(part, ToolbarSlider); is(options, ToolbarOptions)
	--: returns(elements.Element)
	local colors, width = options.colors, part.width_px
	local tip, left = part.get_tip, part.on_pointer_leave
	local control = { role = "slider", name = part.label, value_text = part.get_value_text(), cursor_shape = "pointer", on_pointer_input = function(p)
		if p.discriminator == "wheel" then
			options.on_slider_wheel(part.id)
			return true
		end
		if p.discriminator == "press" and p.button ~= "left" then return false end
		local value = M.value_from_pointer_input(p)
		if p.discriminator == "press" or p.discriminator == "move" and p.button == "left" then part.set_value(value, true) elseif p.discriminator == "release" then part.set_value(value, false) end
		if tip then options.on_hovered_tip_changed(function() return tip(value) end) end
		return true
	end, on_pointer_leave = tip and function()
		options.on_hovered_tip_changed(nil)
		if left then left() end
	end or nil } --: is(control, controls.ControlProperties)
	local arrange = FLEXIBLE_SLIDER_LAYOUT --: is(arrange, elements.LayoutManager)
	if width then
		arrange = slider_layouts_by_width[width] or create_centering_layout(width, TOOLBAR_HEIGHT_PX - 4, false)
		slider_layouts_by_width[width] = arrange
	end
	local wave, live = part.get_waveform and part.get_waveform(), part.get_live_value
	local drawing = { discriminator = "drawing", width = 0, height = 0, draw = wave and M.get_waveform_draw_function(wave) or draw_slider, draw_arguments = { part.get_value(), colors.text_color, colors.border_color, colors.text_halo and colors.text_halo.color or 0 } } --: is(drawing, elements.Element)
	if live then drawing = M.create_live_slider_drawing(live, wave, { colors.text_color, colors.border_color, colors.text_halo and colors.text_halo.color or 0 }) end
	return { discriminator = "group", key = part.id, control = control, layout_manager = arrange, children = { drawing } }
end

function M.create_toolbar_element(bar, options)
	--: is(bar, Toolbar); is(options, ToolbarOptions)
	--: returns(elements.Element)
	local colors, children, flexible = options.colors, {}, 0 --: is(children, List(elements.Element)); is(flexible, Number)
	local function text(which)
		--: is(which, String)
		--: returns(elements.Element)
		return { discriminator = "text", text = which, style = options.user_preferences.get_text_style(FONT_SIZE_PX), color = colors.text_color, text_halo = colors.text_halo, is_single_line = true }
	end
	for _, part in ipairs(bar.list_items()) do
		if part.min_toolbar_width_px and options.width_px < part.min_toolbar_width_px then continue end
		if part.discriminator == "button" then
			local id, label, hint = part.id, part.label, options.on_hint_changed
			local control = behaviors.create_button_control({ name = label, press = function() options.run_action(id) end }) --: is(control, controls.ControlProperties)
			control.cursor_shape = "pointer"
			if hint then
				control.on_pointer_enter = function() hint(label) end
				control.on_pointer_leave = function() hint(nil) end
			end
			children[#children + 1] = { discriminator = "group", key = id, control = control, layout_manager = BUTTON_LAYOUT, children = { { discriminator = "drawing", width = 0, height = 0, draw = draw_hover_background, draw_arguments = { colors.corner_radius_px, colors.active_background_color } },
				icons.create_icon_element(part.icon_name, colors.text_color, colors.text_halo and colors.text_halo.color or 0) or { discriminator = "drawing", width = ICON_SIZE_PX, height = ICON_SIZE_PX, draw = draw_toolbar_background, draw_arguments = { colors.text_color, colors.text_halo and colors.text_halo.color or 0 } } } }
		elseif part.discriminator == "slider" then
			children[#children + 1] = create_slider_element(part, options)
			if not part.width_px then flexible = #children end
		elseif part.discriminator == "levels" then
			local id, width, action = part.id, part.width_px, part.action_id or part.id
			local control = behaviors.create_button_control({ name = part.label, press = function() options.run_action(action) end }) --: is(control, controls.ControlProperties)
			control.cursor_shape = "pointer"
			local arrange = slider_layouts_by_width[width] or create_centering_layout(width, TOOLBAR_HEIGHT_PX - 4, false)
			slider_layouts_by_width[width] = arrange
			-- The levels change many times per second, so only this part is created again.
			children[#children + 1] = { discriminator = "group", key = id, control = control, layout_manager = arrange, children = { elements.create_part("levels", get_levels_drawing_function(part.get_values), ("%s %d %d %d"):format(part.visualization_type, colors.text_color, colors.border_color, width)) } }
		else
			children[#children + 1] = { discriminator = "group", key = part.id, layout_manager = WIDEST_TEXT_LAYOUT, children = { text(part.text), text(part.widest_text) } }
		end
	end
	local row = row_layouts_by_flexible_index[flexible] or layout_functions.create_row_layout(4, { [flexible] = 1 })
	row_layouts_by_flexible_index[flexible] = row
	local arrange = toolbar_layouts_by_width[options.width_px] or create_toolbar_layout(options.width_px)
	toolbar_layouts_by_width = { [options.width_px] = arrange }
	return { discriminator = "group", key = bar.id, control = { role = "toolbar", name = bar.label }, layout_manager = arrange, children = { { discriminator = "drawing", width = 0, height = 0, draw = draw_toolbar_background, draw_arguments = { colors.background_color, colors.border_color, colors.corner_radius_px }, background_corner_radius = colors.corner_radius_px }, { discriminator = "group", key = "", layout_manager = row, children = children } } }
end

M.TOOLBAR_HEIGHT_PX = TOOLBAR_HEIGHT_PX

return M
