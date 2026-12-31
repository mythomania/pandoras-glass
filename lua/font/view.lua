-- Shows a font: a text in it at several sizes, then its characters by the blocks of Unicode. Pressing one copies it.
--
--   view.new({ font, face, names, timers, person, colors, controls, copy, said, set_axis }) -> View, for a `document` of ui.window_renderer
--     font, face: of font.font_reader. names: of unicode.names. colors() -> ink, pale, line, over: of letters, of small ones, of the edge of a hint and behind a character under the pointer; fill: of the hint
--     controls(): of ui.marking_menu, for the sliders of its axes. set_axis(tag, value): one was moved; whoever has this calls set()
--     copy(text): to the clipboard. said(text): tells the user
--   View: create_element, scroll_bar_state, searchable_content: as ui.window_renderer has them. set_text(text). set(axes, features): as font.font_reader's. set_face(face): after the font has another one. trouble(): why it can't be drawn, or nil. close(): the font's as well
--     changes: "" when that has changed
local faces = require("font.font_face")
local arrange = require("ui.layout_functions")
local bars = require("ui.bar")
local changes = require("object_store.change_tracking")
local characters = require("font.characters")
local controls = require("ui.control")
local display = require("draw.display_list")
local elements = require("ui.elements")
local harfbuzz = require("text.harfbuzz")
local markings = require("ui.marking_menu")
local names = require("unicode.names")
local readings = require("font.font_reader")
local searching = require("ui.search")
local timers = require("ui.timer")
local toolbars = require("ui.toolbar")
local utf8 = require("unicode.utf8")

local M = {}

local ceil, floor, max, min = math.ceil, math.floor, math.max, math.min

--: Colors = { ink = Number, secondary_text_color = Number, line = Number, hover_background_color = Number, fill = Number }
--: Options = {
--:   font = readings.Font,
--:   face = faces.Face,
--:   names = names.Names,
--:   timers = timers.TimerQueue,
--:   person = elements.UserPreferences,
--:   colors = Function({}, { Colors }),
--:   copy = Function({ String }, {}),
--:   show_message = Function({ String }, {}),
--:   controls = Function({}, { markings.ControlColors }),
--:   set_axis = Function({ String, Number }, {}),
--: }
-- w, epoch: for which width and which axes, features and text. tries: how often it was asked for in this epoch.
--: Size = { size = Number, laid = Optional(readings.Laid), stamp = Number, w = Number, epoch = Number, tries = Number, draw = elements.DrawFunction }
-- CHUNK characters from place first on.
--: Chunk = { first = Number, stamp = Number, epoch = Number, tries = Number, glyphs = List(Number) }
--: Drawn = { list = display.DisplayList, ink = Number, x0 = Number, x1 = Number }
-- axis: its number. section: its heading. first: the place of the first character of a row
--: Row = { discriminator = OneOf("axis", "size", "section", "cells"), size = Number, section = Optional(characters.Section), first = Number, count = Number }

-- Logical pixels.
local SIZES = { 14, 18, 24, 36, 48, 72 } --: is(SIZES, List(Number))
local MARGIN, CELL, GLYPH, LABEL, BETWEEN, HINT = 16, 52, 28, 12, 14, 13
local CHUNK, TRIES = 64, 3
-- Heights of a line, until it's laid out.
local HIGH = 1.4
-- How wide the sliders of the axes are at most.
local SLIDER = 560

local View = {}
View.__index = View

local PADDED, COLUMN, ROW, HINTED = arrange.create_padded_layout(MARGIN, 0), arrange.create_column_layout(2), arrange.create_row_layout(0), arrange.create_padded_layout(8, 5)
local ON = arrange.create_padded_layout(0, 0)
local ROWS = arrange.create_scrolling_grid_layout(nil, 0, MARGIN, MARGIN)

local function back(list, w, h, args, status)
	if status.is_hovered then list:round_rect(1, 1, w - 2, h - 2, 6, args[1] or 0) end
end
--: is(back, elements.DrawFunction)
local function plate(list, w, h, args) list:round_rect(0, 0, w, h, 6, args[1] or 0, 1, args[2]) end
--: is(plate, elements.DrawFunction)
local function space() end
--: is(space, elements.DrawFunction)

local request

-- Asks for what is missing, once what is drawn now is done.
local function soon(self)
	--: is(self, View)
	--: returns()
	if self.is_waiting or self.is_busy or self.is_closed then return end
	self.is_waiting = true
	self.options.timers:schedule_after(0, function()
		self.is_waiting = false
		request(self)
	end)
end

-- One question after the other, for what was drawn last.
function request(self)
	--: is(self, View)
	--: returns()
	if self.is_busy or self.is_closed then return end
	local font, epoch = self.options.font, self.epoch
	font.set(self.axes, self.features)
	local function done(why)
		--: is(why, Optional(String))
		--: returns()
		self.is_busy = false
		if self.is_closed then return end
		if why ~= self.why and why then
			self.why = why
			self.changes:record_change("")
		end
		if not why then request(self) end
	end
	for _, one in ipairs(self.sizes) do
		local w = self.wanted_sizes[one.size]
		if w then
			self.wanted_sizes[one.size] = nil
			if one.epoch ~= epoch then one.tries = 0 end
			self.is_busy, one.w, one.epoch, one.tries = true, w, epoch, one.tries + 1
			return font.lay(self.text, one.size, w, function(laid, why)
				if laid then
					one.laid, one.stamp = laid, one.stamp + 1
					self.changes:record_change("size " .. one.size)
				end
				done(why)
			end)
		end
	end
	for first, chunk in pairs(self.wanted_chunks) do
		self.wanted_chunks[first] = nil
		if chunk.epoch ~= epoch then chunk.tries = 0 end
		self.is_busy, chunk.epoch, chunk.tries = true, epoch, chunk.tries + 1
		local got = {} --: is(got, List(Number))
		local function more()
			--: returns()
			local wanted = min(CHUNK, self.face.characters - first + 1) - #got
			if wanted <= 0 then
				chunk.glyphs, chunk.stamp = got, chunk.stamp + 1
				self.changes:record_change("chunk " .. first)
				return done(nil)
			end
			font.characters(first + #got, wanted, function(all, why)
				if not all then return done(why) end
				for _, one in ipairs(all) do got[#got + 1] = one.glyph end
				more()
			end)
		end
		return more()
	end
	for key, one in pairs(self.wanted_colors) do
		self.wanted_colors[key] = nil
		self.is_busy = true
		return font.color(one.glyph, one.size, one.color, function(colored)
			self.colored[key] = { picture = colored }
			self.painted[one.glyph] = (self.painted[one.glyph] or 0) + 1
			self.paintings = self.paintings + 1
			self.changes:record_change("painted " .. one.glyph)
			self.changes:record_change("painted")
			done(nil)
		end)
	end
end

-- A glyph with its origin at x, y, `size` logical pixels per em. centered: in the middle of so much space after x instead. Returns false if it isn't there yet.
local function draw_glyph(self, list, id, x, y, size, centered, dense)
	--: is(self, View); is(list, display.DisplayList); is(id, Number); is(x, Number); is(y, Number); is(size, Number); is(centered, Optional(Number)); is(dense, Number)
	--: returns(Boolean)
	local glyph, ink = self.options.font.glyph(id), self.options.colors().ink
	if not glyph then return false end
	local contours, scale = glyph.contours, size / self.face.units
	if not contours then
		local px = max(1, min(1024, floor(size * dense + 0.5)))
		local key = ("%d %d %d %d"):format(self.epoch, id, px, ink)
		local known = self.colored[key]
		if not known then
			self.wanted_colors[key] = { glyph = id, size = px, color = ink }
			soon(self)
			return true
		end
		local picture = known.picture
		if picture then
			local w = picture.image.width / dense
			list:image(picture.image, centered and x + (centered - w) / 2 or x + picture.left / dense, y - picture.top / dense, w, picture.image.height / dense, false)
		end
		return true
	end
	if #contours == 0 then return true end
	local drawn = self.drawn[glyph]
	if not drawn or drawn.ink ~= ink then
		local x0, x1, own = math.huge, -math.huge, display.new()
		for _, contour in ipairs(contours) do for _, point in ipairs(contour) do x0, x1 = min(x0, point[1]), max(x1, point[1]) end end
		own:shape({ path = contours }, ink)
		drawn = { list = own, ink = ink, x0 = x0, x1 = x1 } --: is(drawn, Drawn)
		self.drawn[glyph] = drawn
	end
	if centered then x = x + (centered - (drawn.x0 + drawn.x1) * scale) / 2 end
	list:group(drawn.list, { transform = { a = scale, b = 0, c = 0, d = -scale, e = x, f = y } })
	return true
end

local function new_size(self, size)
	--: is(self, View); is(size, Number)
	--: returns(Size)
	local one = { size = size, laid = nil, stamp = 0, w = 0, epoch = -1, tries = 0, draw = function() end } --: is(one, Size)
	one.draw = function(list, w, _, _, status)
		local laid, is_whole = one.laid, true
		local glyphs = laid and laid.glyphs or {} --: is(glyphs, List(Number))
		for i = 1, #glyphs, 3 do
			if not draw_glyph(self, list, glyphs[i] or 0, glyphs[i + 1] or 0, glyphs[i + 2] or 0, size, nil, status.pixels_per_unit or 1) then is_whole = false end
		end
		if one.w ~= w or one.epoch ~= self.epoch or not is_whole and one.tries < TRIES then
			self.wanted_sizes[size] = w
			soon(self)
		end
	end
	return one
end

local function chunk_at(self, place)
	--: is(self, View); is(place, Number)
	--: returns(Chunk)
	local first = floor((place - 1) / CHUNK) * CHUNK + 1
	local chunk = self.chunks[first]
	if not chunk then
		chunk = { first = first, stamp = 0, epoch = -1, tries = 0, glyphs = {} } --: is(chunk, Chunk)
		self.chunks[first] = chunk
	end
	return chunk
end

-- args: the place of the character, then what has to be drawn again when it changes.
local function new_cell(self)
	--: is(self, View)
	--: returns(elements.DrawFunction)
	return function(list, w, h, args, status)
		local place = args[1] or 1
		local chunk = chunk_at(self, place)
		local id, is_there = chunk.glyphs[place - chunk.first + 1], false
		if id then
			local face, scale = self.face, GLYPH / self.face.units
			is_there = draw_glyph(self, list, id, 0, (h + (face.ascender + face.descender) * scale) / 2, GLYPH, w, status.pixels_per_unit or 1)
		end
		if chunk.epoch ~= self.epoch or not is_there and chunk.tries < TRIES then
			self.wanted_chunks[chunk.first] = chunk
			soon(self)
		end
	end
end

-- Which rows there are, for so many characters side by side.
local function rows_of(self)
	--: is(self, View)
	--: returns()
	local rows, index = {}, {} --: is(rows, List(String)); is(index, Map(String, Row))
	local function add(key, row)
		--: is(key, String); is(row, Row)
		--: returns()
		rows[#rows + 1], index[key] = key, row
	end
	for i, axis in ipairs(self.face.axes) do if not axis.is_hidden and axis.max > axis.min then add("axis " .. axis.tag, { discriminator = "axis", size = 0, section = nil, first = i, count = 0 }) end end
	for _, size in ipairs(SIZES) do add("size " .. size, { discriminator = "size", size = size, section = nil, first = 0, count = 0 }) end
	for _, section in ipairs(self.sections) do
		add("section " .. section.first_character_index, { discriminator = "section", size = 0, section = section, first = section.first_character_index, count = 0 })
		for at = 0, section.count - 1, self.columns do
			add("cells " .. section.first_character_index + at, { discriminator = "cells", size = 0, section = section, first = section.first_character_index + at, count = min(self.columns, section.count - at) })
		end
	end
	self.keys, self.rows, self.places = rows, index, {}
	for i, key in ipairs(rows) do self.places[key] = i end
end

local function text(self, key, words, size, color)
	--: is(self, View); is(key, String); is(words, String); is(size, Number); is(color, Number)
	--: returns(elements.Element)
	return { discriminator = "text", key = key, text = words, style = self.options.person.get_text_style(size), color = color, is_single_line = true }
end

local function said(known, code)
	--: is(known, names.Names); is(code, Number)
	--: returns(String)
	local name = known.find_name(code)
	return ("U+%04X"):format(code) .. (name and " " .. name or "")
end

local function cell(self, place)
	--: is(self, View); is(place, Number)
	--: returns(elements.Element)
	return elements.create_part("cell " .. place, function()
		local code = characters.code_point_at_index(self.face.ranges, place)
		local colors, words = self.options.colors(), said(self.options.names, code)
		self.changes:read("over " .. place)
		local chunk = chunk_at(self, place)
		local glyph = chunk.glyphs[place - chunk.first + 1] or -1
		self.changes:read("chunk " .. chunk.first)
		self.changes:read("epoch")
		self.changes:read("painted " .. glyph)
		local children = { { discriminator = "drawing", key = "back", width = 0, height = 0, draw = back, draw_arguments = { colors.hover_background_color } }, { discriminator = "drawing", key = "glyph", width = CELL, height = CELL, draw = self.draw_cell, draw_arguments = { place, chunk.stamp, self.epoch, self.painted[glyph] or 0, colors.ink }, needs_visible_box = true } } --: is(children, List(elements.Element))
		if self.over == place then
			children[3] = { discriminator = "group", key = "hint", layout_manager = HINTED, overlay = { measure_and_place = arrange.place_below, on_outside_press = nil }, children = { { discriminator = "drawing", key = "plate", width = 0, height = 0, draw = plate, draw_arguments = { colors.fill, colors.line } }, text(self, "name", words, HINT, colors.ink) } }
		end
		local function set_over(new)
			--: is(new, Optional(Number))
			--: returns()
			local before = self.over
			if before == new then return end
			self.over = new
			if before then self.changes:record_change("over " .. before) end
			if new then self.changes:record_change("over " .. new) end
		end
		local is = { role = "button", name = words, press = function()
			self.options.copy(utf8.char(code))
			self.options.show_message("Copied " .. ("U+%04X"):format(code) .. ".")
		end, on_pointer_enter = function() set_over(place) end, on_pointer_leave = function() if self.over == place then set_over(nil) end end } --: is(is, controls.ControlProperties)
		return { discriminator = "group", key = "cell", is_merged_with_inner_control = true, layout_manager = ON, control = is, children = children }
	end)
end

local function written(value)
	--: is(value, Number)
	--: returns(String)
	return ("%g"):format(floor(value * 10 + 0.5) / 10)
end

-- The slider of an axis, with its name before it and where it is behind it.
local function axis_row(self, axis)
	--: is(self, View); is(axis, faces.Axis)
	--: returns(elements.Element)
	self.changes:read("epoch")
	local value, range = self.axes[axis.tag] or axis.default, axis.max - axis.min
	local label, widest = axis.name ~= "" and axis.name or axis.tag, "" --: is(widest, String)
	for _, one in ipairs(self.face.axes) do
		local name = one.name ~= "" and one.name or one.tag
		if #name > #widest then widest = name end
	end
	local bar = { id = "axis", label = label, is_idle_hidden = function() return false end, list_items = function()
		return { { discriminator = "text", id = "name", text = label, widest_text = widest, min_toolbar_width_px = nil }, { discriminator = "slider", id = "value", label = label, width_px = nil, get_value = function() return (value - axis.min) / range end, get_value_text = function() return written(value) end,
			set_value = function(part) self.options.set_axis(axis.tag, axis.min + part * range) end, get_tip = nil, on_pointer_leave = nil, min_toolbar_width_px = nil }, { discriminator = "text", id = "said", text = written(value), widest_text = written(-axis.max - 0.1), min_toolbar_width_px = nil } }
	end } --: is(bar, toolbars.Toolbar)
	return toolbars.create_toolbar_element(bar, { user_preferences = self.options.person, colors = self.options.controls(), width_px = max(200, min(SLIDER, self.w - 2 * MARGIN)), run_action = function() end, on_hovered_tip_changed = function() end, on_slider_wheel = function() end })
end

local function item(self, key)
	--: is(self, View); is(key, String)
	--: returns(elements.Element)
	return elements.create_part(key, function()
		self.changes:read("rows")
		local row, colors = self.rows[key], self.options.colors()
		if not row then return { discriminator = "drawing", width = 0, height = 0, draw = space, draw_arguments = {} } end
		local section = row.section
		if row.discriminator == "axis" then
			local axis = self.face.axes[row.first]
			if not axis then return { discriminator = "drawing", width = 0, height = 0, draw = space, draw_arguments = {} } end
			return { discriminator = "group", layout_manager = PADDED, children = { { discriminator = "group", key = "in", layout_manager = COLUMN, children = { axis_row(self, axis), { discriminator = "drawing", key = "below", width = 0, height = 4, draw = space, draw_arguments = {} } } } } }
		elseif row.discriminator == "size" then
			self.changes:read("size " .. row.size)
			self.changes:read("epoch")
			self.changes:read("painted")
			local one = nil --: is(one, Optional(Size))
			for _, each in ipairs(self.sizes) do if each.size == row.size then one = each end end
			if not one then return { discriminator = "drawing", width = 0, height = 0, draw = space, draw_arguments = {} } end
			local laid = one.laid
			return { discriminator = "group", layout_manager = PADDED, children = { { discriminator = "group", key = "in", layout_manager = COLUMN, control = { role = "img", name = ("%s, %d px"):format(self.text, row.size) }, children = {
				text(self, "label", ("%d px"):format(row.size), LABEL, colors.secondary_text_color),
				{ discriminator = "drawing", key = "sample", width = 0, height = ceil(laid and laid.height or row.size * HIGH), draw = one.draw, draw_arguments = { colors.ink, one.stamp, self.epoch, self.paintings }, needs_visible_box = true },
				{ discriminator = "drawing", key = "below", width = 0, height = BETWEEN, draw = space, draw_arguments = {} },
			} } } }
		elseif row.discriminator == "section" and section then
			return { discriminator = "group", layout_manager = PADDED, children = { { discriminator = "group", key = "in", layout_manager = COLUMN, control = { role = "heading", name = section.name }, children = {
				{ discriminator = "drawing", key = "above", width = 0, height = BETWEEN, draw = space, draw_arguments = {} },
				text(self, "name", section.name, HINT + 1, colors.ink), text(self, "count", section.count == 1 and "1 character" or ("%d characters"):format(section.count), LABEL, colors.secondary_text_color),
			} } } }
		end
		local cells = {} --: is(cells, List(elements.Element))
		for i = 1, row.count do cells[i] = cell(self, row.first + i - 1) end
		return { discriminator = "group", layout_manager = PADDED, children = { { discriminator = "group", key = "in", layout_manager = ROW, children = cells } } }
	end)
end

function View:create_element(key)
	--: is(key, String)
	--: returns(elements.Element)
	local known = self.own
	if known then return known end
	local source = { count_items = function()
		self.changes:read("rows")
		return #self.keys
	end, find_key_at = function(index) return self.keys[index] end, find_index_of = function(name) return self.places[name], self.places[name] ~= nil end, get_name = function(name) return name end }
	--: is(source, controls.ItemSource)
	local own = { discriminator = "view", key = key, scroll_bar_state = self.scroll_bar_state, item_source = source, create_item_element = function(name) return item(self, name) end, control = { role = "document", name = self.face.family, is_focusable = true },
		scrolling_layout = { leading_space_px = MARGIN, trailing_space_px = MARGIN, find_item_delta_for_key = ROWS.find_item_delta_for_key, place_visible_items = function(items, room, index, offset)
			self.w = room.width
			local columns = max(1, floor((room.width - 2 * MARGIN) / CELL))
			if columns ~= self.columns then
				self.columns = columns
				self.options.timers:schedule_after(0, function()
					rows_of(self)
					self.changes:record_change("rows")
				end)
			end
			return ROWS.place_visible_items(items, room, index, offset)
		end } }
	--: is(own, elements.ViewElement)
	self.own = own
	return own
end

local function again(self)
	--: is(self, View)
	--: returns()
	self.epoch = self.epoch + 1
	self.colored = {}
	self.changes:record_change("epoch")
end

function View:set_text(new)
	--: is(new, String)
	--: returns()
	if new == self.text then return end
	self.text = new
	again(self)
end

function View:set(axes, features)
	--: is(axes, Map(String, Number)); is(features, Map(String, Number))
	--: returns()
	self.axes, self.features = axes, features
	again(self)
end

function View:set_face(face)
	--: is(face, faces.Face)
	--: returns()
	self.face, self.chunks, self.over, self.axes, self.features = face, {}, nil, {}, {}
	for _, one in ipairs(self.sizes) do one.laid = nil end
	self.sections = characters.sections(face.ranges, self.options.names.blocks)
	rows_of(self)
	self.changes:record_change("rows")
	again(self)
end

function View:get_error_message()
	--: returns(Optional(String))
	self.changes:read("")
	return self.why
end

function View:close()
	self.is_closed = true
	self.options.font.close()
end

function M.new(o)
	--: is(o, Options)
	--: returns(View)
	local self = setmetatable({ options = o, face = o.face, text = o.face.sample, scroll_bar_state = bars.new(), changes = changes.new(), searchable_content = nil, has_fixed_size = nil, sections = characters.sections(o.face.ranges, o.names.blocks), columns = 16, epoch = 0, w = 600, axes = {}, features = {},
		sizes = {}, chunks = {}, wanted_sizes = {}, wanted_chunks = {}, wanted_colors = {}, colored = {}, painted = {}, paintings = 0, drawn = weak_map(), keys = {}, rows = {}, places = {}, over = nil, why = nil, own = nil,
		is_busy = false, is_waiting = false, is_closed = false, draw_cell = space }, View)
	--: is(self.searchable_content, Optional(searching.SearchableContent)); is(self.has_fixed_size, Optional(Boolean))
	--: is(self.axes, Map(String, Number)); is(self.features, Map(String, Number)); is(self.sizes, List(Size)); is(self.chunks, Map(Number, Chunk)); is(self.wanted_sizes, Map(Number, Number)); is(self.wanted_chunks, Map(Number, Chunk))
	--: is(self.wanted_colors, Map(String, { glyph = Number, size = Number, color = Number })); is(self.colored, Map(String, { picture = Optional(readings.Colored) }))
	--: is(self.painted, Map(Number, Number))
	--: is(self.drawn, Map(readings.Glyph, Drawn)); is(self.keys, List(String)); is(self.rows, Map(String, Row)); is(self.places, Map(String, Number))
	--: is(self.over, Optional(Number)); is(self.why, Optional(String)); is(self.own, Optional(elements.Element)); is(self.draw_cell, elements.DrawFunction)
	for i, size in ipairs(SIZES) do self.sizes[i] = new_size(self, size) end
	self.draw_cell = new_cell(self)
	rows_of(self)
	return self
end

M.View = View

return M
