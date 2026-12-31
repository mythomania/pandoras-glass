-- A row of controls for something that goes on in a window, such as a film that plays: buttons, sliders and texts. It doesn't know what they do. A Way offers it as View.toolbars, and the presentation decides where it is.
--
--   toolbar.shown(toolbar, options) -> an element, `wide` logical pixels wide. Options: person, colors (ui.marking_menu's), wide, run(id): runs that action,
--     over(tip): the pointer is over a slider that says something about the place, or no longer over it (nil)
--     hint(label): the pointer is over a button, which only shows a sign, or no longer over one (nil)
--     wheel(id): the wheel was turned over that slider
--   Toolbar: id, label: as of an action. is_idle_hidden(): whether the controls go away when the pointer rests on the content, as while a film plays
--     parts(): what is in it now, from left to right
--   Part: least: how wide the toolbar has to be for it to be shown, in logical pixels; nil: it always is
--     button: id: of the action. sign: one of ui.icons'. label: the action's, with its key
--     slider: from 0 to 1. wide: in logical pixels; nil: the remaining space. value(), text(): the current value, and as text. set(value, is_dragged): called while it's dragged, and at the end with false
--       tip(value): what is at that place; nil: nothing is shown while pointing at it
--       live(): the value at this moment, for what moves by itself, such as the position of something that plays. Only the slider's drawing calls it, as a part of its
--         own that is made anew alone: live notes what it reads (object_store.change_tracking) and sees to it that this is written when the next frame should show another value.
--         The same function for as long as it's the same slider. A page doesn't call it
--       peaks(): a Wave, or nil: the waveform of what the slider goes through, drawn in the groove's place where the slider is at least 100 pixels long
--   Wave: pairs: `count` times two bytes, the least and the largest sample of each stretch as int8 (video.video's Peaks). share: how much of the slider's range they cover:
--     below 1 while only the beginning is known. The same table as long as nothing is different. columns: in a page, which can't read bytes, instead of pairs: the
--     least and then the largest sample of each of some stretches of equal length, from -127 to 127; a window doesn't look at them
--     text: widest: one that is as wide as it can get, so that nothing moves when it changes
--     levels: something that moves with the sound, `wide` logical pixels wide. kind: "spectrum" or "smooth" (the same as one curve): values() are bars from 0 to 1, from left to right, followed by as many marks of
--       their peaks; "oscilloscope": values() are samples from -1 to 1. A click runs the action `action`, or else `id`. values is the same function for as long as it's the same display, and
--       notes what it reads (object_store.change_tracking) itself: only the display is made anew when that is written, so parts() shouldn't read it
--   Tip: text, picture: optional
--   toolbar.groove, toolbar.value_at(p): how a slider is drawn, and the value under the pointer, for other sliders. toolbar.wave_groove(wave): like groove, with that waveform.
--   toolbar.draw_levels(list, x, y, w, h, kind, color, peak_color, values, from): draws what a `levels` part shows
--   toolbar.live_groove(live, wave, colors) -> an element: the drawing of a slider whose value is live(), as a part of its own. colors: of the value, of the rest, of the outline or 0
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
--: Waveform = {
--:   sample_pairs = String,
--:   pair_count = Number,
--:   known_fraction = Number,
--:   samples = Optional(List(Number)),
--: }
--: ToolbarButton = { discriminator = "button", id = String, icon_name = String, label = String, min_toolbar_width_px = Optional(Number) }
--: ToolbarSlider = {
--:   discriminator = "slider", id = String, label = String, width_px = Optional(Number), get_value = Function({}, { Number }),
--:   get_value_text = Function({}, { String }), set_value = Function({ Number, Boolean }, {}), get_tip = Optional(Function({ Number }, { SliderTip })),
--:   on_pointer_leave = Optional(Function({}, {})), min_toolbar_width_px = Optional(Number),
--:   get_waveform = Optional(Function({}, { Optional(Waveform) })), get_live_value = Optional(Function({}, { Number })),
--: }
--: ToolbarText = { discriminator = "text", id = String, text = String, widest_text = String, min_toolbar_width_px = Optional(Number) }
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
--: Toolbar = { id = String, label = String, is_idle_hidden = Function({}, { Boolean }), list_items = Function({}, { List(ToolbarItem) }) }
--: ToolbarOptions = {
--:   user_preferences = elements.UserPreferences, colors = marking_menu.ControlColors, width_px = Number, run_action = Function({ String }, {}),
--:   on_hovered_tip_changed = Function({ Optional(Function({}, { SliderTip })) }, {}), on_hint_changed = Optional(Function({ Optional(String) }, {})),
--:   on_slider_wheel = Function({ String }, {}),
--: }

-- Logical pixels. LEAST: the slider that gets the remaining space. KNOB: the radius of what is dragged; the ends of the groove are that far from the ends of the slider.
local FONT_SIZE_PX, TOOLBAR_HEIGHT_PX, ICON_SIZE_PX, MIN_SLIDER_WIDTH_PX, KNOB_RADIUS_PX, TRACK_HEIGHT_PX = 13, control_height.HEIGHT, icons.ICON_SIZE_PX, 60, 6, 4

local function draw_toolbar_background(list, w, h, args) list:round_rect(0, 0, w, h, args[3] or 0, args[1], 1, args[2]) end
--: is(draw_toolbar_background, elements.DrawFunction)
local function draw_hover_background(list, w, h, args, status)
	if status.is_hovered then list:round_rect(0, 0, w, h, args[1] or 0, args[2]) end
end
--: is(draw_hover_background, elements.DrawFunction)

-- args: the value, its color, that of the rest, and that of the outline or 0.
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

-- A waveform is drawn where the groove is at least so long; where it isn't known yet there are dashes, DASH wide and GAP apart (logical pixels).
local MIN_WAVEFORM_WIDTH_PX, DASH_WIDTH_PX, DASH_GAP_PX = 100, 2, 4
-- What a waveform's shape is made of, for one size.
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
-- So many sizes of a wave's outline are kept: the bar's and the row's.
local MOST_OUTLINES = 4
local function signed_byte_from_unsigned(byte)
	--: is(byte, Number)
	--: returns(Number)
	return byte >= 128 and byte - 256 or byte
end
-- The last waves and what draws them, the newest last.
--: Groove = {
--:   wave = Waveform,
--:   draw = elements.DrawFunction,
--: }
local wave_grooves, MOST_GROOVES = {}, 8 --: is(wave_grooves, List(Groove))
-- The same function for the same wave, so that a drawing with it only counts as another one when the wave is.
function M.get_waveform_draw_function(wave)
	--: is(wave, Waveform)
	--: returns(elements.DrawFunction)
	for _, one in ipairs(wave_grooves) do
		if one.wave == wave then return one.draw end
	end
	-- For a groove so long: for each of its pixels the least and the largest sample under it: of all stretches under it where there are more stretches than
	-- pixels, between the two nearest ones where there are fewer. Only as far as the wave is known.
	local function levels_of(count)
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
	-- The outline for a groove `long` wide in a drawing `h` high: `count` places from left to right, at xs, where the shape reaches from tops to bottoms; above
	-- and below are the same as points. The first and the last place are the edges of what is known, the others the middles of the pixels.
	local outlines = {} --: is(outlines, List(WaveformOutline))
	local function outline_of(long, h)
		--: is(long, Number); is(h, Number)
		--: returns(WaveformOutline)
		for _, outline in ipairs(outlines) do
			if outline.track_width_px == long and outline.height_px == h then return outline end
		end
		local columns = max(1, floor(long))
		local levels, middle, half = levels_of(columns), h / 2, h / 2 - 1
		local known, each = #levels / 2, long / columns
		local outline = { track_width_px = long, height_px = h, point_count = 0, xs = {}, top_ys = {}, bottom_ys = {}, top_points = {}, bottom_points = {}, known_end_x = KNOB_RADIUS_PX + known * each } --: is(outline, WaveformOutline)
		local function add(x, low, high)
			--: is(x, Number); is(low, Number); is(high, Number)
			--: returns()
			local n = outline.point_count + 1
			-- At least a pixel high, so that silence is a line.
			local top, bottom = min(middle - high * half / 127, middle - 0.5), max(middle - low * half / 127, middle + 0.5)
			outline.point_count, outline.xs[n], outline.top_ys[n], outline.bottom_ys[n] = n, x, top, bottom
			outline.top_points[n], outline.bottom_points[n] = { x, top, 1 }, { x, bottom, 1 }
		end
		if known > 0 then
			add(KNOB_RADIUS_PX, levels[1] or 0, levels[2] or 0)
			for i = 1, known do add(KNOB_RADIUS_PX + (i - 0.5) * each, levels[2 * i - 1] or 0, levels[2 * i] or 0) end
			add(outline.known_end_x, levels[2 * known - 1] or 0, levels[2 * known] or 0)
		end
		if #outlines >= MOST_OUTLINES then table.remove(outlines, 1) end
		outlines[#outlines + 1] = outline
		return outline
	end
	local function draw(list, w, h, args, status)
		local long = max(0, w - 2 * KNOB_RADIUS_PX)
		if long < MIN_WAVEFORM_WIDTH_PX then return draw_slider(list, w, h, args, status) end
		local value, color, line, middle = args[1] or 0, args[2] or 0, args[3] or 0, h / 2
		local outline, at = outline_of(long, h), KNOB_RADIUS_PX + long * value
		local count, xs = outline.point_count, outline.xs
		if count > 0 then
			-- One filled shape, cut exactly at the position: what is left of it has the value's color, the rest the line's.
			local cut = max(KNOB_RADIUS_PX, min(outline.known_end_x, at))
			-- The last place that isn't right of the cut.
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
		-- What isn't known yet: dashes.
		local x = outline.known_end_x
		while x < KNOB_RADIUS_PX + long do
			local width = min(DASH_WIDTH_PX, KNOB_RADIUS_PX + long - x)
			list:fill(x, middle - 0.5, width, 1, x + width / 2 <= at and color or line)
			x = x + DASH_WIDTH_PX + DASH_GAP_PX
		end
		list:fill(at - 1, 0, 2, h, color)
	end
	--: is(draw, elements.DrawFunction)
	if #wave_grooves >= MOST_GROOVES then table.remove(wave_grooves, 1) end
	wave_grooves[#wave_grooves + 1] = { wave = wave, draw = draw }
	return draw
end

-- wave: the one it was made for; nil: none.
--: Live = {
--:   live = Function({}, { Number }),
--:   wave = Optional(Waveform),
--:   make = Function({ String }, { elements.Element }),
--: }
local lives, MOST_LIVES = {}, 32 --: is(lives, List(Live))
function M.create_live_slider_drawing(live, wave, colors)
	--: is(live, Function({}, { Number })); is(wave, Optional(Waveform)); is(colors, List(Number))
	--: returns(elements.Element)
	local given = ("%d %d %d"):format(colors[1] or 0, colors[2] or 0, colors[3] or 0)
	for _, one in ipairs(lives) do
		if one.live == live and one.wave == wave then return elements.create_part("live", one.make, given) end
	end
	-- The same function for the same slider, so that the part is only made anew when what live() reads is written.
	local function make(colors_given)
		--: is(colors_given, String)
		--: returns(elements.Element)
		local ink, line, halo = colors_given:match("^(%d+) (%d+) (%d+)$")
		local drawing = { discriminator = "drawing", width = 0, height = 0, draw = wave and M.get_waveform_draw_function(wave) or draw_slider, draw_arguments = { live(), tonumber(ink) or 0, tonumber(line) or 0, tonumber(halo) or 0 } } --: is(drawing, elements.Element)
		return drawing
	end
	if #lives >= MOST_LIVES then table.remove(lives, 1) end
	lives[#lives + 1] = { live = live, wave = wave, make = make }
	return elements.create_part("live", make, given)
end

-- Draws what moves with a sound at x, y: kind: "spectrum": values are bars from 0 to 1 followed by as many marks of their peaks; "smooth": the same values as one
-- filled curve through the bars' heights, with a line through their peaks above it; else: the samples of a line. The values begin after values[from].
function M.draw_sound_levels(list, x, y, w, h, kind, color, peak_color, values, from)
	--: is(list, display_lists.DisplayList); is(x, Number); is(y, Number); is(w, Number); is(h, Number); is(kind, String); is(color, Number)
	--: is(peak_color, Number); is(values, List(Number)); is(from, Number)
	--: returns()
	local count = #values - from
	if kind == "spectrum" then
		local bars = count / 2
		local each = w / max(1, bars)
		for i = 1, bars do
			local level, peak = values[from + i] or 0, values[from + bars + i] or 0
			local left, high = x + (i - 1) * each, max(1, level * h)
			list:fill(left, y + h - high, max(1, each - 1), high, color)
			if peak > level then list:fill(left, y + h - max(1, peak * h), max(1, each - 1), 1, peak_color) end
		end
elseif kind == "smooth" then
		local bars = floor(count / 2)
		if bars < 1 then return end
		-- A bar's height is where its middle would be; the curve goes on flat to both edges.
		local each, heights, peaks = w / bars, curve.interpolate_catmull_rom(values, from, bars), curve.interpolate_catmull_rom(values, from + bars, bars)
		local places = #heights
		local first, width = x + each / 2, (w - each) / max(1, places - 1)
		-- Filled as a column for each pixel: a path of this size takes twice as long to fill for each frame (43 % of a core instead of 26 % in a file's own
		-- window of 760 px, drawn on the processor).
		for column = 0, max(1, floor(w)) - 1 do
			local place = min(places - 1, max(0, (x + column + 0.5 - first) / max(1e-9, width)))
			local before = floor(place)
			local low, high = heights[before + 1] or 0, heights[min(places, before + 2)] or 0
			local tall = max(1, (low + (high - low) * (place - before)) * h)
			list:fill(x + column, y + h - tall, 1, tall, color)
		end
		local above, is_held = { x, y + h - max(1, (peaks[1] or 0) * h) }, false --: is(above, List(Number))
		for i, peak in ipairs(peaks) do
			above[#above + 1], above[#above + 2] = first + (i - 1) * width, y + h - max(1, peak * h)
			is_held = is_held or (peak - (heights[i] or 0)) * h > 1
		end
		above[#above + 1], above[#above + 2] = x + w, y + h - max(1, (peaks[#peaks] or 0) * h)
		-- Where no peak is above its bar, the line would only thicken the edge.
		if is_held then list:stroke(above, 1, peak_color) end
	elseif count > 1 then
		local line = {} --: is(line, List(Number))
		for i = 1, count do
			line[#line + 1] = x + (i - 1) * w / (count - 1)
			line[#line + 1] = y + h / 2 - (values[from + i] or 0) * h / 2
		end
		list:stroke(line, 1.2, color)
	end
end
-- args: 1 for a spectrum, 2 for a smooth one and 0 for an oscilloscope, the color, that of the peaks, then the values.
local function levels(list, w, h, args) M.draw_sound_levels(list, 0, 0, w, h, args[1] == 1 and "spectrum" or args[1] == 2 and "smooth" or "oscilloscope", args[2] or 0, args[3] or 0, args, 3) end
--: is(levels, elements.DrawFunction)

-- Makes the drawing of a `levels` part from "kind ink line wide". The same function for the same values, so that the part is only made anew when they say so.
--: Moving = {
--:   values = Function({}, { List(Number) }),
--:   make = Function({ String }, { elements.Element }),
--: }
local movings, MOST_MOVINGS = {}, 8 --: is(movings, List(Moving))
local function moving(values)
	--: is(values, Function({}, { List(Number) }))
	--: returns(Function({ String }, { elements.Element }))
	for _, one in ipairs(movings) do
		if one.values == values then return one.make end
	end
	local function make(given)
		--: is(given, String)
		--: returns(elements.Element)
		local kind, ink, line, wide = given:match("^(%S+) (%d+) (%d+) (%d+)$")
		local args = { kind == "spectrum" and 1 or kind == "smooth" and 2 or 0, tonumber(ink) or 0, tonumber(line) or 0 } --: is(args, List(Number))
		for _, value in ipairs(values()) do args[#args + 1] = value end
		local drawing = { discriminator = "drawing", width = tonumber(wide) or 0, height = TOOLBAR_HEIGHT_PX - 10, draw = levels, draw_arguments = args } --: is(drawing, elements.Element)
		return drawing
	end
	if #movings >= MOST_MOVINGS then table.remove(movings, 1) end
	movings[#movings + 1] = { values = values, make = make }
	return make
end

local function fixed(w, h, most)
	--: is(w, Number); is(h, Number); is(most, Boolean)
	--: returns(elements.LayoutManager)
	return { measure_intrinsic_widths = function() return w, w end, place_children = function(children, room)
		local width = most and max(w, room.width) or w
		for i = 1, children.count do
			local child = children.get_child(i)
			local own_w, own_h = child:measure(width, h)
			child:set_position((width - own_w) / 2, (h - own_h) / 2)
		end
		return width, h
	end }
end
local BUTTON, FLEXIBLE = fixed(28, TOOLBAR_HEIGHT_PX - 4, false), fixed(MIN_SLIDER_WIDTH_PX, TOOLBAR_HEIGHT_PX - 4, true)
local slid = {} --: is(slid, Map(Number, elements.LayoutManager))
local rows = {} --: is(rows, Map(Number, elements.LayoutManager))
-- As wide as the second child, which isn't drawn.
local WIDEST = { measure_intrinsic_widths = function(children) return children.get_child(2):measure_intrinsic_widths() end, place_children = function(children)
	local _, width = children.get_child(2):measure_intrinsic_widths()
	local w, h = children.get_child(1):measure(width, nil)
	children.get_child(1):set_position(width - w, 0)
	return width, h
end } --: is(WIDEST, elements.LayoutManager)

local function whole(width)
	--: is(width, Number)
	--: returns(elements.LayoutManager)
	return { measure_intrinsic_widths = function() return width, width end, place_children = function(children)
		children.get_child(1):measure(width, TOOLBAR_HEIGHT_PX)
		children.get_child(1):set_position(0, 0)
		local _, h = children.get_child(2):measure(width - 12, TOOLBAR_HEIGHT_PX)
		children.get_child(2):set_position(6, (TOOLBAR_HEIGHT_PX - h) / 2)
		return width, TOOLBAR_HEIGHT_PX
	end }
end
local wholes = {} --: is(wholes, Map(Number, elements.LayoutManager))

-- Which value is under the pointer.
function M.value_from_pointer_input(p)
	--: is(p, controls.PointerInput)
	--: returns(Number)
	return max(0, min(1, (p.x - KNOB_RADIUS_PX) / max(1, p.element_width - 2 * KNOB_RADIUS_PX)))
end

local function slider(part, o)
	--: is(part, ToolbarSlider); is(o, ToolbarOptions)
	--: returns(elements.Element)
	local colors, width = o.colors, part.width_px
	local tip, left = part.get_tip, part.on_pointer_leave
	local is = { role = "slider", name = part.label, value_text = part.get_value_text(), cursor_shape = "pointer", on_pointer_input = function(p)
		if p.discriminator == "wheel" then
			o.on_slider_wheel(part.id)
			return true
		end
		if p.discriminator == "press" and p.button ~= "left" then return false end
		local value = M.value_from_pointer_input(p)
		if p.discriminator == "press" or p.discriminator == "move" and p.button == "left" then part.set_value(value, true) elseif p.discriminator == "release" then part.set_value(value, false) end
		if tip then o.on_hovered_tip_changed(function() return tip(value) end) end
		return true
	end, on_pointer_leave = tip and function()
		o.on_hovered_tip_changed(nil)
		if left then left() end
	end or nil } --: is(is, controls.ControlProperties)
	local arrange = FLEXIBLE --: is(arrange, elements.LayoutManager)
	if width then
		arrange = slid[width] or fixed(width, TOOLBAR_HEIGHT_PX - 4, false)
		slid[width] = arrange
	end
	local wave, live = part.get_waveform and part.get_waveform(), part.get_live_value
	local drawing = { discriminator = "drawing", width = 0, height = 0, draw = wave and M.get_waveform_draw_function(wave) or draw_slider, draw_arguments = { part.get_value(), colors.text_color, colors.border_color, colors.text_halo and colors.text_halo.color or 0 } } --: is(drawing, elements.Element)
	if live then drawing = M.create_live_slider_drawing(live, wave, { colors.text_color, colors.border_color, colors.text_halo and colors.text_halo.color or 0 }) end
	return { discriminator = "group", key = part.id, control = is, layout_manager = arrange, children = { drawing } }
end

function M.create_toolbar_element(bar, o)
	--: is(bar, Toolbar); is(o, ToolbarOptions)
	--: returns(elements.Element)
	local colors, children, flexible = o.colors, {}, 0 --: is(children, List(elements.Element)); is(flexible, Number)
	local function text(which)
		--: is(which, String)
		--: returns(elements.Element)
		return { discriminator = "text", text = which, style = o.user_preferences.get_text_style(FONT_SIZE_PX), color = colors.text_color, text_halo = colors.text_halo, is_single_line = true }
	end
	for _, part in ipairs(bar.list_items()) do
		if part.min_toolbar_width_px and o.width_px < part.min_toolbar_width_px then continue end
		if part.discriminator == "button" then
			local id, label, hint = part.id, part.label, o.on_hint_changed
			local is = behaviors.create_button_control({ name = label, press = function() o.run_action(id) end }) --: is(is, controls.ControlProperties)
			is.cursor_shape = "pointer"
			if hint then
				is.on_pointer_enter = function() hint(label) end
				is.on_pointer_leave = function() hint(nil) end
			end
			children[#children + 1] = { discriminator = "group", key = id, control = is, layout_manager = BUTTON, children = { { discriminator = "drawing", width = 0, height = 0, draw = draw_hover_background, draw_arguments = { colors.corner_radius_px, colors.active_background_color } },
				icons.create_icon_element(part.icon_name, colors.text_color, colors.text_halo and colors.text_halo.color or 0) or { discriminator = "drawing", width = ICON_SIZE_PX, height = ICON_SIZE_PX, draw = draw_toolbar_background, draw_arguments = { colors.text_color, colors.text_halo and colors.text_halo.color or 0 } } } }
		elseif part.discriminator == "slider" then
			children[#children + 1] = slider(part, o)
			if not part.width_px then flexible = #children end
		elseif part.discriminator == "levels" then
			local id, width, action = part.id, part.width_px, part.action_id or part.id
			local is = behaviors.create_button_control({ name = part.label, press = function() o.run_action(action) end }) --: is(is, controls.ControlProperties)
			is.cursor_shape = "pointer"
			local arrange = slid[width] or fixed(width, TOOLBAR_HEIGHT_PX - 4, false)
			slid[width] = arrange
			-- A part of its own: what moves is made anew many times a second, and nothing else of the toolbar is.
			children[#children + 1] = { discriminator = "group", key = id, control = is, layout_manager = arrange, children = { elements.create_part("levels", moving(part.get_values), ("%s %d %d %d"):format(part.visualization_type, colors.text_color, colors.border_color, width)) } }
		else
			children[#children + 1] = { discriminator = "group", key = part.id, layout_manager = WIDEST, children = { text(part.text), text(part.widest_text) } }
		end
	end
	local row = rows[flexible] or layout_functions.create_row_layout(4, { [flexible] = 1 })
	rows[flexible] = row
	local arrange = wholes[o.width_px] or whole(o.width_px)
	wholes = { [o.width_px] = arrange }
	return { discriminator = "group", key = bar.id, control = { role = "toolbar", name = bar.label }, layout_manager = arrange, children = { { discriminator = "drawing", width = 0, height = 0, draw = draw_toolbar_background, draw_arguments = { colors.background_color, colors.border_color, colors.corner_radius_px }, background_corner_radius = colors.corner_radius_px }, { discriminator = "group", key = "", layout_manager = row, children = children } } }
end

M.TOOLBAR_HEIGHT_PX = TOOLBAR_HEIGHT_PX

return M
