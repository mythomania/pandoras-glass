-- Shows a font: a text at several sizes, and its characters by Unicode block. Clicking a character copies it.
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
local names = require("unicode.character_names")
local readings = require("font.font_reader")
local searching = require("ui.search")
local timers = require("ui.timer")
local toolbars = require("ui.toolbar")
local utf8 = require("unicode.utf8")

local M = {}

local ceil, floor, max, min = math.ceil, math.floor, math.max, math.min

-- ink: Of glyphs. secondary_text_color: Of labels. line, fill: Of the border and the background of a tooltip. hover_background_color:
-- Behind the character under the pointer.
--: Colors = { ink = Number, secondary_text_color = Number, line = Number, hover_background_color = Number, fill = Number }
-- set_axis(tag, value): Is called when the user moves the slider of an axis. The caller then calls View:set.
-- copy(text): Copies to the clipboard. controls: Returns the colors of the sliders.
--: Options = {
--:   font = readings.OpenedFont,
--:   face = faces.FaceDescription,
--:   names = names.CharacterNames,
--:   timers = timers.Timers,
--:   person = elements.Person,
--:   colors = Function({}, { Colors }),
--:   copy = Function({ String }, {}),
--:   show_message = Function({ String }, {}),
--:   controls = Function({}, { markings.Colors }),
--:   set_axis = Function({ String, Number }, {}),
--: }
-- A text size. w, epoch: The width and the epoch for which it was requested. The epoch changes with the axes, the features and the text.
-- tries: The number of requests in this epoch.
--: Size = { size = Number, laid = Optional(readings.LaidOutText), stamp = Number, w = Number, epoch = Number, tries = Number, draw = elements.Draw }
-- CHUNK consecutive characters. first: The index of the first one.
--: Chunk = { first = Number, stamp = Number, epoch = Number, tries = Number, glyphs = List(Number) }
--: Drawn = { list = display.DisplayList, ink = Number, x0 = Number, x1 = Number }
-- first: The index of the axis, or of the first character of a section or of a row of cells. section: The section that the row is in.
--: Row = { discriminator = OneOf("axis", "size", "section", "cells"), size = Number, section = Optional(characters.BlockSection), first = Number, count = Number }

-- Logical pixels.
local SIZES = { 14, 18, 24, 36, 48, 72 } --: is(SIZES, List(Number))
local MARGIN, CELL, GLYPH, LABEL, BETWEEN, HINT = 16, 52, 28, 12, 14, 13
local CHUNK, TRIES = 64, 3
-- The height of a text before it's laid out, relative to its size.
local HIGH = 1.4
-- The largest width of the sliders.
local SLIDER = 560

local View = {}
View.__index = View

local PADDED, COLUMN, ROW, HINTED = arrange.padded_with_background(MARGIN, 0), arrange.column(2), arrange.row(0), arrange.padded_with_background(8, 5)
local ON = arrange.padded_with_background(0, 0)
local ROWS = arrange.grid(nil, 0, MARGIN, MARGIN)

local function back(list, w, h, args, status)
	if status.hovered then list:round_rect(1, 1, w - 2, h - 2, 6, args[1] or 0) end
end
--: is(back, elements.Draw)
local function plate(list, w, h, args) list:round_rect(0, 0, w, h, 6, args[1] or 0, 1, args[2]) end
--: is(plate, elements.Draw)
local function space() end
--: is(space, elements.Draw)

local request

-- Requests what is missing after the current drawing is finished.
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

-- Sends one request at a time, for what was drawn last.
function request(self)
	--: is(self, View)
	--: returns()
	if self.is_busy or self.is_closed then return end
	local font, epoch = self.options.font, self.epoch
	font.set_axes_and_features(self.axes, self.features)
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
			return font.lay_out_text(self.text, one.size, w, function(laid, why)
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
			local wanted = min(CHUNK, self.face.character_count - first + 1) - #got
			if wanted <= 0 then
				chunk.glyphs, chunk.stamp = got, chunk.stamp + 1
				self.changes:record_change("chunk " .. first)
				return done(nil)
			end
			font.read_characters(first + #got, wanted, function(all, why)
				if not all then return done(why) end
				for _, one in ipairs(all) do got[#got + 1] = one.character_glyph_id end
				more()
			end)
		end
		return more()
	end
	for key, one in pairs(self.wanted_colors) do
		self.wanted_colors[key] = nil
		self.is_busy = true
		return font.draw_color_glyph(one.glyph, one.size, one.color, function(colored)
			self.colored[key] = { picture = colored }
			self.painted[one.glyph] = (self.painted[one.glyph] or 0) + 1
			self.paintings = self.paintings + 1
			self.changes:record_change("painted " .. one.glyph)
			self.changes:record_change("painted")
			done(nil)
		end)
	end
end

-- Draws a glyph with its origin at x, y, at `size` logical pixels per em. centered: If set, centers it in this width after x instead.
-- Returns false if the glyph isn't loaded yet.
local function draw_glyph(self, list, id, x, y, size, centered, dense)
	--: is(self, View); is(list, display.DisplayList); is(id, Number); is(x, Number); is(y, Number); is(size, Number); is(centered, Optional(Number)); is(dense, Number)
	--: returns(Boolean)
	local glyph, ink = self.options.font.get_glyph_outline(id), self.options.colors().ink
	if not glyph then return false end
	local contours, scale = glyph.contours, size / self.face.units_per_em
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
			list:image(picture.image, centered and x + (centered - w) / 2 or x + picture.left_px / dense, y - picture.top_px / dense, w, picture.image.height / dense, false)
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
		local glyphs = laid and laid.glyph_positions or {} --: is(glyphs, List(Number))
		for i = 1, #glyphs, 3 do
			if not draw_glyph(self, list, glyphs[i] or 0, glyphs[i + 1] or 0, glyphs[i + 2] or 0, size, nil, status.scale or 1) then is_whole = false end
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

-- The first item of args is the index of the character. The others only make it draw again when they change.
local function new_cell(self)
	--: is(self, View)
	--: returns(elements.Draw)
	return function(list, w, h, args, status)
		local place = args[1] or 1
		local chunk = chunk_at(self, place)
		local id, is_there = chunk.glyphs[place - chunk.first + 1], false
		if id then
			local face, scale = self.face, GLYPH / self.face.units_per_em
			is_there = draw_glyph(self, list, id, 0, (h + (face.ascender + face.descender) * scale) / 2, GLYPH, w, status.scale or 1)
		end
		if chunk.epoch ~= self.epoch or not is_there and chunk.tries < TRIES then
			self.wanted_chunks[chunk.first] = chunk
			soon(self)
		end
	end
end

-- Updates the rows for the current number of columns.
local function rows_of(self)
	--: is(self, View)
	--: returns()
	local rows, index = {}, {} --: is(rows, List(String)); is(index, Map(String, Row))
	local function add(key, row)
		--: is(key, String); is(row, Row)
		--: returns()
		rows[#rows + 1], index[key] = key, row
	end
	for i, axis in ipairs(self.face.variation_axes) do if not axis.is_hidden and axis.max_axis_value > axis.min_axis_value then add("axis " .. axis.axis_tag, { discriminator = "axis", size = 0, section = nil, first = i, count = 0 }) end end
	for _, size in ipairs(SIZES) do add("size " .. size, { discriminator = "size", size = size, section = nil, first = 0, count = 0 }) end
	for _, section in ipairs(self.sections) do
		add("section " .. section.first_character_index, { discriminator = "section", size = 0, section = section, first = section.first_character_index, count = 0 })
		for at = 0, section.character_count - 1, self.columns do
			add("cells " .. section.first_character_index + at, { discriminator = "cells", size = 0, section = section, first = section.first_character_index + at, count = min(self.columns, section.character_count - at) })
		end
	end
	self.keys, self.rows, self.places = rows, index, {}
	for i, key in ipairs(rows) do self.places[key] = i end
end

local function text(self, key, words, size, color)
	--: is(self, View); is(key, String); is(words, String); is(size, Number); is(color, Number)
	--: returns(elements.Element)
	return { discriminator = "text", key = key, text = words, style = self.options.person.style(size), color = color, is_single_line = true }
end

local function said(known, code)
	--: is(known, names.CharacterNames); is(code, Number)
	--: returns(String)
	local name = known.find_character_name(code)
	return ("U+%04X"):format(code) .. (name and " " .. name or "")
end

local function cell(self, place)
	--: is(self, View); is(place, Number)
	--: returns(elements.Element)
	return elements.create_part("cell " .. place, function()
		local code = characters.code_point_at_index(self.face.code_point_ranges, place)
		local colors, words = self.options.colors(), said(self.options.names, code)
		self.changes:read("over " .. place)
		local chunk = chunk_at(self, place)
		local glyph = chunk.glyphs[place - chunk.first + 1] or -1
		self.changes:read("chunk " .. chunk.first)
		self.changes:read("epoch")
		self.changes:read("painted " .. glyph)
		local children = { { discriminator = "drawing", key = "back", w = 0, h = 0, draw = back, args = { colors.hover_background_color } }, { discriminator = "drawing", key = "glyph", w = CELL, h = CELL, draw = self.draw_cell, args = { place, chunk.stamp, self.epoch, self.painted[glyph] or 0, colors.ink }, parted = true } } --: is(children, List(elements.Element))
		if self.over == place then
			children[3] = { discriminator = "group", key = "hint", arrange = HINTED, overlay = { measure_and_place = arrange.place_below, on_outside_press = nil }, children = { { discriminator = "drawing", key = "plate", w = 0, h = 0, draw = plate, args = { colors.fill, colors.line } }, text(self, "name", words, HINT, colors.ink) } }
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
			self.options.copy(utf8.encode_code_point(code))
			self.options.show_message("Copied " .. ("U+%04X"):format(code) .. ".")
		end, entered = function() set_over(place) end, on_pointer_leave = function() if self.over == place then set_over(nil) end end } --: is(is, controls.ControlProperties)
		return { discriminator = "group", key = "cell", is_merged_with_inner_control = true, arrange = ON, is = is, children = children }
	end)
end

local function written(value)
	--: is(value, Number)
	--: returns(String)
	return ("%g"):format(floor(value * 10 + 0.5) / 10)
end

-- Returns the slider of an axis between its name and its value.
local function axis_row(self, axis)
	--: is(self, View); is(axis, faces.VariationAxis)
	--: returns(elements.Element)
	self.changes:read("epoch")
	local value, range = self.axes[axis.axis_tag] or axis.default_axis_value, axis.max_axis_value - axis.min_axis_value
	local label, widest = axis.axis_name ~= "" and axis.axis_name or axis.axis_tag, "" --: is(widest, String)
	for _, one in ipairs(self.face.variation_axes) do
		local name = one.axis_name ~= "" and one.axis_name or one.axis_tag
		if #name > #widest then widest = name end
	end
	local bar = { id = "axis", label = label, is_idle_hidden = function() return false end, list_items = function()
		return { { discriminator = "text", id = "name", text = label, widest = widest, min_toolbar_width_px = nil }, { discriminator = "slider", id = "value", label = label, width_px = nil, value = function() return (value - axis.min_axis_value) / range end, text = function() return written(value) end,
			set = function(part) self.options.set_axis(axis.axis_tag, axis.min_axis_value + part * range) end, tip = nil, on_pointer_leave = nil, min_toolbar_width_px = nil }, { discriminator = "text", id = "said", text = written(value), widest = written(-axis.max_axis_value - 0.1), min_toolbar_width_px = nil } }
	end } --: is(bar, toolbars.Toolbar)
	return toolbars.create_toolbar_element(bar, { person = self.options.person, colors = self.options.controls(), width_px = max(200, min(SLIDER, self.w - 2 * MARGIN)), run = function() end, on_hovered_tip_changed = function() end, wheel = function() end })
end

local function item(self, key)
	--: is(self, View); is(key, String)
	--: returns(elements.Element)
	return elements.create_part(key, function()
		self.changes:read("rows")
		local row, colors = self.rows[key], self.options.colors()
		if not row then return { discriminator = "drawing", w = 0, h = 0, draw = space, args = {} } end
		local section = row.section
		if row.discriminator == "axis" then
			local axis = self.face.variation_axes[row.first]
			if not axis then return { discriminator = "drawing", w = 0, h = 0, draw = space, args = {} } end
			return { discriminator = "group", arrange = PADDED, children = { { discriminator = "group", key = "in", arrange = COLUMN, children = { axis_row(self, axis), { discriminator = "drawing", key = "below", w = 0, h = 4, draw = space, args = {} } } } } }
		elseif row.discriminator == "size" then
			self.changes:read("size " .. row.size)
			self.changes:read("epoch")
			self.changes:read("painted")
			local one = nil --: is(one, Optional(Size))
			for _, each in ipairs(self.sizes) do if each.size == row.size then one = each end end
			if not one then return { discriminator = "drawing", w = 0, h = 0, draw = space, args = {} } end
			local laid = one.laid
			return { discriminator = "group", arrange = PADDED, children = { { discriminator = "group", key = "in", arrange = COLUMN, is = { role = "img", name = ("%s, %d px"):format(self.text, row.size) }, children = {
				text(self, "label", ("%d px"):format(row.size), LABEL, colors.secondary_text_color),
				{ discriminator = "drawing", key = "sample", w = 0, h = ceil(laid and laid.height_px or row.size * HIGH), draw = one.draw, args = { colors.ink, one.stamp, self.epoch, self.paintings }, parted = true },
				{ discriminator = "drawing", key = "below", w = 0, h = BETWEEN, draw = space, args = {} },
			} } } }
		elseif row.discriminator == "section" and section then
			return { discriminator = "group", arrange = PADDED, children = { { discriminator = "group", key = "in", arrange = COLUMN, is = { role = "heading", name = section.section_block_name }, children = {
				{ discriminator = "drawing", key = "above", w = 0, h = BETWEEN, draw = space, args = {} },
				text(self, "name", section.section_block_name, HINT + 1, colors.ink), text(self, "count", section.character_count == 1 and "1 character" or ("%d characters"):format(section.character_count), LABEL, colors.secondary_text_color),
			} } } }
		end
		local cells = {} --: is(cells, List(elements.Element))
		for i = 1, row.count do cells[i] = cell(self, row.first + i - 1) end
		return { discriminator = "group", arrange = PADDED, children = { { discriminator = "group", key = "in", arrange = ROW, children = cells } } }
	end)
end

function View:element(key)
	--: is(key, String)
	--: returns(elements.Element)
	local known = self.own
	if known then return known end
	local source = { count = function()
		self.changes:read("rows")
		return #self.keys
	end, key_at = function(index) return self.keys[index] end, index_of = function(name) return self.places[name], self.places[name] ~= nil end, name = function(name) return name end }
	--: is(source, controls.Source)
	local own = { discriminator = "view", key = key, bar = self.bar, source = source, item = function(name) return item(self, name) end, is = { role = "document", name = self.face.family_name, focusable = true },
		fill = { leading_space_px = MARGIN, tail = MARGIN, find_item_delta_for_key = ROWS.find_item_delta_for_key, fill = function(items, room, index, offset)
			self.w = room.w
			local columns = max(1, floor((room.w - 2 * MARGIN) / CELL))
			if columns ~= self.columns then
				self.columns = columns
				self.options.timers:schedule_after(0, function()
					rows_of(self)
					self.changes:record_change("rows")
				end)
			end
			return ROWS.fill(items, room, index, offset)
		end } }
	--: is(own, elements.View)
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

-- Call this after the font has selected another face.
function View:set_face(face)
	--: is(face, faces.FaceDescription)
	--: returns()
	self.face, self.chunks, self.over, self.axes, self.features = face, {}, nil, {}, {}
	for _, one in ipairs(self.sizes) do one.laid = nil end
	self.sections = characters.list_block_sections(face.code_point_ranges, self.options.names.blocks)
	rows_of(self)
	self.changes:record_change("rows")
	again(self)
end

-- Returns why the font can't be drawn, or nil.
function View:get_error_message()
	--: returns(Optional(String))
	self.changes:read("")
	return self.why
end

-- Also closes the font.
function View:close()
	self.is_closed = true
	self.options.font.close_font()
end

function M.create_font_view(o)
	--: is(o, Options)
	--: returns(View)
	local self = setmetatable({ options = o, face = o.face, text = o.face.sample_text, bar = bars.new(), changes = changes.new(), searched = nil, has_fixed_size = nil, sections = characters.list_block_sections(o.face.code_point_ranges, o.names.blocks), columns = 16, epoch = 0, w = 600, axes = {}, features = {},
		sizes = {}, chunks = {}, wanted_sizes = {}, wanted_chunks = {}, wanted_colors = {}, colored = {}, painted = {}, paintings = 0, drawn = weak_map(), keys = {}, rows = {}, places = {}, over = nil, why = nil, own = nil,
		is_busy = false, is_waiting = false, is_closed = false, draw_cell = space }, View)
	--: is(self.searched, Optional(searching.Searched)); is(self.has_fixed_size, Optional(Boolean))
	--: is(self.axes, Map(String, Number)); is(self.features, Map(String, Number)); is(self.sizes, List(Size)); is(self.chunks, Map(Number, Chunk)); is(self.wanted_sizes, Map(Number, Number)); is(self.wanted_chunks, Map(Number, Chunk))
	--: is(self.wanted_colors, Map(String, { glyph = Number, size = Number, color = Number })); is(self.colored, Map(String, { picture = Optional(readings.ColorGlyphImage) }))
	--: is(self.painted, Map(Number, Number))
	--: is(self.drawn, Map(readings.GlyphOutline, Drawn)); is(self.keys, List(String)); is(self.rows, Map(String, Row)); is(self.places, Map(String, Number))
	--: is(self.over, Optional(Number)); is(self.why, Optional(String)); is(self.own, Optional(elements.Element)); is(self.draw_cell, elements.Draw)
	for i, size in ipairs(SIZES) do self.sizes[i] = new_size(self, size) end
	self.draw_cell = new_cell(self)
	rows_of(self)
	return self
end

M.View = View

return M
