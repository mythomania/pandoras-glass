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
--: FontViewColors = { ink = Number, secondary_text_color = Number, line = Number, hover_background_color = Number, fill = Number }
-- set_axis(tag, value): Is called when the user moves the slider of an axis. The caller then calls the method set of the view.
-- copy(text): Copies to the clipboard. get_slider_colors: Returns the colors of the sliders.
--: FontViewOptions = {
--:   font = readings.OpenedFont,
--:   face = faces.FaceDescription,
--:   character_names = names.CharacterNames,
--:   timers = timers.TimerQueue,
--:   person = elements.UserPreferences,
--:   get_colors = Function({}, { FontViewColors }),
--:   copy = Function({ String }, {}),
--:   show_message = Function({ String }, {}),
--:   get_slider_colors = Function({}, { markings.ControlColors }),
--:   set_axis = Function({ String, Number }, {}),
--: }
--: is_data_type(FontViewOptions)
-- A text size. requested_width, requested_epoch: The width and the epoch for which it was requested. The epoch changes with the axes, the
-- features and the text.
-- glyph_request_count: The number of requests in this epoch.
--: TextSize = { text_size_px = Number, laid_out_text = Optional(readings.LaidOutText), revision = Number, requested_width = Number, requested_epoch = Number, glyph_request_count = Number, draw = elements.DrawFunction }
-- CHUNK_CHARACTERS consecutive characters. chunk_start_index: The index of the first one.
--: CharacterChunk = { chunk_start_index = Number, revision = Number, requested_epoch = Number, glyph_request_count = Number, glyph_ids = List(Number) }
--: DrawnGlyph = { glyph_list = display.DisplayList, ink = Number, min_x = Number, max_x = Number }
-- first_row_item_index: The index of the axis, or of the first character of a section or of a row of cells. section: The section that the
-- row is in.
--: FontViewRow = { discriminator = OneOf("axis", "size", "section", "cells"), text_size_px = Number, section = Optional(characters.BlockSection), first_row_item_index = Number, cell_count = Number }

-- Logical pixels.
local SIZES = { 14, 18, 24, 36, 48, 72 } --: is(SIZES, List(Number))
local MARGIN, CELL_SIZE, CELL_GLYPH_SIZE, LABEL_SIZE, GROUP_GAP, TOOLTIP_TEXT_SIZE = 16, 52, 28, 12, 14, 13
local CHUNK_CHARACTERS, MAX_REQUESTS = 64, 3
-- The height of a text before it's laid out, relative to its size.
local ESTIMATED_HEIGHT_RATIO = 1.4
-- The largest width of the sliders.
local MAX_SLIDER_WIDTH_PX = 560

local View = {}
View.__index = View

local PADDED, COLUMN, ROW, HINTED = arrange.create_padded_layout(MARGIN, 0), arrange.create_column_layout(2), arrange.create_row_layout(0), arrange.create_padded_layout(8, 5)
local ON = arrange.create_padded_layout(0, 0)
local ROWS = arrange.create_scrolling_grid_layout(nil, 0, MARGIN, MARGIN)

local function draw_cell_background(list, w, h, args, status)
	if status.is_hovered then list:round_rect(1, 1, w - 2, h - 2, 6, args[1] or 0) end
end
--: is(draw_cell_background, elements.DrawFunction)
local function draw_tooltip_background(list, w, h, args) list:round_rect(0, 0, w, h, 6, args[1] or 0, 1, args[2]) end
--: is(draw_tooltip_background, elements.DrawFunction)
local function draw_nothing() end
--: is(draw_nothing, elements.DrawFunction)

local request_next

-- Requests what is missing after the current drawing is finished.
local function schedule_request(self)
	--: is(self, View)
	--: returns()
	if self.is_waiting or self.is_busy or self.is_closed then return end
	self.is_waiting = true
	self.options.timers:schedule_after(0, function()
		self.is_waiting = false
		request_next(self)
	end)
end

-- Sends one request at a time, for what was drawn last.
function request_next(self)
	--: is(self, View)
	--: returns()
	if self.is_busy or self.is_closed then return end
	local font, epoch = self.options.font, self.epoch
	font.set_axes_and_features(self.axes, self.features)
	local function finish_request(error_message)
		--: is(error_message, Optional(String))
		--: returns()
		self.is_busy = false
		if self.is_closed then return end
		if error_message ~= self.error_message and error_message then
			self.error_message = error_message
			self.changes:record_change("")
		end
		if not error_message then request_next(self) end
	end
	for _, text_size in ipairs(self.sizes) do
		local line_width = self.wanted_sizes[text_size.text_size_px]
		if line_width then
			self.wanted_sizes[text_size.text_size_px] = nil
			if text_size.requested_epoch ~= epoch then text_size.glyph_request_count = 0 end
			self.is_busy, text_size.requested_width, text_size.requested_epoch, text_size.glyph_request_count = true, line_width, epoch, text_size.glyph_request_count + 1
			return font.lay_out_text(self.text, text_size.text_size_px, line_width, function(laid_out_text, layout_error_message)
				if laid_out_text then
					text_size.laid_out_text, text_size.revision = laid_out_text, text_size.revision + 1
					self.changes:record_change("size " .. text_size.text_size_px)
				end
				finish_request(layout_error_message)
			end)
		end
	end
	for first, chunk in pairs(self.wanted_chunks) do
		self.wanted_chunks[first] = nil
		if chunk.requested_epoch ~= epoch then chunk.glyph_request_count = 0 end
		self.is_busy, chunk.requested_epoch, chunk.glyph_request_count = true, epoch, chunk.glyph_request_count + 1
		local loaded_glyph_ids = {} --: is(loaded_glyph_ids, List(Number))
		local function read_more()
			--: returns()
			local missing_count = min(CHUNK_CHARACTERS, self.face.character_count - first + 1) - #loaded_glyph_ids
			if missing_count <= 0 then
				chunk.glyph_ids, chunk.revision = loaded_glyph_ids, chunk.revision + 1
				self.changes:record_change("chunk " .. first)
				return finish_request(nil)
			end
			font.read_characters(first + #loaded_glyph_ids, missing_count, function(loaded_characters, characters_error_message)
				if not loaded_characters then return finish_request(characters_error_message) end
				for _, one in ipairs(loaded_characters) do loaded_glyph_ids[#loaded_glyph_ids + 1] = one.character_glyph_id end
				read_more()
			end)
		end
		return read_more()
	end
	for key, color_request in pairs(self.wanted_colors) do
		self.wanted_colors[key] = nil
		self.is_busy = true
		return font.draw_color_glyph(color_request.glyph, color_request.size, color_request.color, function(color_image)
			self.color_image_by_key[key] = { picture = color_image }
			self.color_draw_count_by_glyph_id[color_request.glyph] = (self.color_draw_count_by_glyph_id[color_request.glyph] or 0) + 1
			self.color_draw_count = self.color_draw_count + 1
			self.changes:record_change("painted " .. color_request.glyph)
			self.changes:record_change("painted")
			finish_request(nil)
		end)
	end
end

-- Draws a glyph with its origin at x, y, at `size` logical pixels per em. centered: If set, centers it in this width after x instead.
-- Returns false if the glyph isn't loaded yet.
local function draw_glyph(self, list, glyph_id, x, y, size, cell_width, device_pixel_ratio)
	--: is(self, View); is(list, display.DisplayList); is(glyph_id, Number); is(x, Number); is(y, Number); is(size, Number); is(cell_width, Optional(Number)); is(device_pixel_ratio, Number)
	--: returns(Boolean)
	local glyph, ink = self.options.font.get_glyph_outline(glyph_id), self.options.get_colors().ink
	if not glyph then return false end
	local contours, scale = glyph.contours, size / self.face.units_per_em
	if not contours then
		local pixels_per_em = max(1, min(1024, floor(size * device_pixel_ratio + 0.5)))
		local key = ("%d %d %d %d"):format(self.epoch, glyph_id, pixels_per_em, ink)
		local color_glyph = self.color_image_by_key[key]
		if not color_glyph then
			self.wanted_colors[key] = { glyph = glyph_id, size = pixels_per_em, color = ink }
			schedule_request(self)
			return true
		end
		local picture = color_glyph.picture
		if picture then
			local image_width = picture.image.width / device_pixel_ratio
			list:image(picture.image, cell_width and x + (cell_width - image_width) / 2 or x + picture.left_px / device_pixel_ratio, y - picture.top_px / device_pixel_ratio, image_width, picture.image.height / device_pixel_ratio, false)
		end
		return true
	end
	if #contours == 0 then return true end
	local drawn = self.drawn_glyph_by_outline[glyph]
	if not drawn or drawn.ink ~= ink then
		local x0, x1, glyph_list = math.huge, -math.huge, display.new()
		for _, contour in ipairs(contours) do for _, point in ipairs(contour) do x0, x1 = min(x0, point[1]), max(x1, point[1]) end end
		glyph_list:shape({ path = contours }, ink)
		drawn = { glyph_list = glyph_list, ink = ink, min_x = x0, max_x = x1 } --: is(drawn, DrawnGlyph)
		self.drawn_glyph_by_outline[glyph] = drawn
	end
	if cell_width then x = x + (cell_width - (drawn.min_x + drawn.max_x) * scale) / 2 end
	list:group(drawn.glyph_list, { transform = { a = scale, b = 0, c = 0, d = -scale, e = x, f = y } })
	return true
end

local function create_text_size(self, size)
	--: is(self, View); is(size, Number)
	--: returns(TextSize)
	local text_size = { text_size_px = size, laid_out_text = nil, revision = 0, requested_width = 0, requested_epoch = -1, glyph_request_count = 0, draw = function() end } --: is(text_size, TextSize)
	text_size.draw = function(list, w, _, _, status)
		local laid_out_text, is_whole = text_size.laid_out_text, true
		local glyphs = laid_out_text and laid_out_text.glyph_positions or {} --: is(glyphs, List(Number))
		for i = 1, #glyphs, 3 do
			if not draw_glyph(self, list, glyphs[i] or 0, glyphs[i + 1] or 0, glyphs[i + 2] or 0, size, nil, status.pixels_per_unit or 1) then is_whole = false end
		end
		if text_size.requested_width ~= w or text_size.requested_epoch ~= self.epoch or not is_whole and text_size.glyph_request_count < MAX_REQUESTS then
			self.wanted_sizes[size] = w
			schedule_request(self)
		end
	end
	return text_size
end

local function get_chunk(self, character_index)
	--: is(self, View); is(character_index, Number)
	--: returns(CharacterChunk)
	local chunk_start_index = floor((character_index - 1) / CHUNK_CHARACTERS) * CHUNK_CHARACTERS + 1
	local chunk = self.chunks[chunk_start_index]
	if not chunk then
		chunk = { chunk_start_index = chunk_start_index, revision = 0, requested_epoch = -1, glyph_request_count = 0, glyph_ids = {} } --: is(chunk, CharacterChunk)
		self.chunks[chunk_start_index] = chunk
	end
	return chunk
end

-- The first item of args is the index of the character. The others only make it draw again when they change.
local function create_draw_cell(self)
	--: is(self, View)
	--: returns(elements.DrawFunction)
	return function(list, w, h, args, status)
		local character_index = args[1] or 1
		local chunk = get_chunk(self, character_index)
		local glyph_id, is_there = chunk.glyph_ids[character_index - chunk.chunk_start_index + 1], false
		if glyph_id then
			local face, scale = self.face, CELL_GLYPH_SIZE / self.face.units_per_em
			is_there = draw_glyph(self, list, glyph_id, 0, (h + (face.ascender + face.descender) * scale) / 2, CELL_GLYPH_SIZE, w, status.pixels_per_unit or 1)
		end
		if chunk.requested_epoch ~= self.epoch or not is_there and chunk.glyph_request_count < MAX_REQUESTS then
			self.wanted_chunks[chunk.chunk_start_index] = chunk
			schedule_request(self)
		end
	end
end

-- Updates the rows for the current number of columns.
local function update_rows(self)
	--: is(self, View)
	--: returns()
	local row_keys, row_by_key = {}, {} --: is(row_keys, List(String)); is(row_by_key, Map(String, FontViewRow))
	local function add(key, row)
		--: is(key, String); is(row, FontViewRow)
		--: returns()
		row_keys[#row_keys + 1], row_by_key[key] = key, row
	end
	for i, axis in ipairs(self.face.variation_axes) do if not axis.is_hidden and axis.max_axis_value > axis.min_axis_value then add("axis " .. axis.axis_tag, { discriminator = "axis", text_size_px = 0, section = nil, first_row_item_index = i, cell_count = 0 }) end end
	for _, size in ipairs(SIZES) do add("size " .. size, { discriminator = "size", text_size_px = size, section = nil, first_row_item_index = 0, cell_count = 0 }) end
	for _, section in ipairs(self.sections) do
		add("section " .. section.first_character_index, { discriminator = "section", text_size_px = 0, section = section, first_row_item_index = section.first_character_index, cell_count = 0 })
		for at = 0, section.character_count - 1, self.column_count do
			add("cells " .. section.first_character_index + at, { discriminator = "cells", text_size_px = 0, section = section, first_row_item_index = section.first_character_index + at, cell_count = min(self.column_count, section.character_count - at) })
		end
	end
	self.row_keys, self.row_by_key, self.row_index_by_key = row_keys, row_by_key, {}
	for i, key in ipairs(row_keys) do self.row_index_by_key[key] = i end
end

local function create_label(self, key, words, size, color)
	--: is(self, View); is(key, String); is(words, String); is(size, Number); is(color, Number)
	--: returns(elements.Element)
	return { discriminator = "text", key = key, text = words, style = self.options.person.get_text_style(size), color = color, is_single_line = true }
end

local function describe_character(character_names, code_point)
	--: is(character_names, names.CharacterNames); is(code_point, Number)
	--: returns(String)
	local name = character_names.find_character_name(code_point)
	return ("U+%04X"):format(code_point) .. (name and " " .. name or "")
end

local function create_cell(self, character_index)
	--: is(self, View); is(character_index, Number)
	--: returns(elements.Element)
	return elements.create_part("cell " .. character_index, function()
		local code_point = characters.code_point_at_index(self.face.code_point_ranges, character_index)
		local colors, words = self.options.get_colors(), describe_character(self.options.character_names, code_point)
		self.changes:record_read("over " .. character_index)
		local chunk = get_chunk(self, character_index)
		local glyph = chunk.glyph_ids[character_index - chunk.chunk_start_index + 1] or -1
		self.changes:record_read("chunk " .. chunk.chunk_start_index)
		self.changes:record_read("epoch")
		self.changes:record_read("painted " .. glyph)
		local children = { { discriminator = "drawing", key = "back", width = 0, height = 0, draw = draw_cell_background, draw_arguments = { colors.hover_background_color } }, { discriminator = "drawing", key = "glyph", width = CELL_SIZE, height = CELL_SIZE, draw = self.draw_cell, draw_arguments = { character_index, chunk.revision, self.epoch, self.color_draw_count_by_glyph_id[glyph] or 0, colors.ink }, needs_visible_box = true } } --: is(children, List(elements.Element))
		if self.hovered_character_index == character_index then
			children[3] = { discriminator = "group", key = "hint", layout_manager = HINTED, overlay = { measure_and_place = arrange.place_below, on_outside_press = nil }, children = { { discriminator = "drawing", key = "plate", width = 0, height = 0, draw = draw_tooltip_background, draw_arguments = { colors.fill, colors.line } }, create_label(self, "name", words, TOOLTIP_TEXT_SIZE, colors.ink) } }
		end
		local function set_over(new_character_index)
			--: is(new_character_index, Optional(Number))
			--: returns()
			local previous_character_index = self.hovered_character_index
			if previous_character_index == new_character_index then return end
			self.hovered_character_index = new_character_index
			if previous_character_index then self.changes:record_change("over " .. previous_character_index) end
			if new_character_index then self.changes:record_change("over " .. new_character_index) end
		end
		local is = { role = "button", name = words, press = function()
			self.options.copy(utf8.encode_code_point(code_point))
			self.options.show_message("Copied " .. ("U+%04X"):format(code_point) .. ".")
		end, on_pointer_enter = function() set_over(character_index) end, on_pointer_leave = function() if self.hovered_character_index == character_index then set_over(nil) end end } --: is(is, controls.ControlProperties)
		return { discriminator = "group", key = "cell", is_merged_with_inner_control = true, layout_manager = ON, control = is, children = children }
	end)
end

local function format_axis_value(value)
	--: is(value, Number)
	--: returns(String)
	return ("%g"):format(floor(value * 10 + 0.5) / 10)
end

-- Returns the slider of an axis between its name and its value.
local function create_axis_row(self, axis)
	--: is(self, View); is(axis, faces.VariationAxis)
	--: returns(elements.Element)
	self.changes:record_read("epoch")
	local value, range = self.axes[axis.axis_tag] or axis.default_axis_value, axis.max_axis_value - axis.min_axis_value
	local label, widest = axis.axis_name ~= "" and axis.axis_name or axis.axis_tag, "" --: is(widest, String)
	for _, other_axis in ipairs(self.face.variation_axes) do
		local name = other_axis.axis_name ~= "" and other_axis.axis_name or other_axis.axis_tag
		if #name > #widest then widest = name end
	end
	local bar = { id = "axis", label = label, is_idle_hidden = function() return false end, list_items = function()
		return { { discriminator = "text", id = "name", text = label, widest_text = widest, min_toolbar_width_px = nil }, { discriminator = "slider", id = "value", label = label, width_px = nil, get_value = function() return (value - axis.min_axis_value) / range end, get_value_text = function() return format_axis_value(value) end,
			set_value = function(slider_ratio) self.options.set_axis(axis.axis_tag, axis.min_axis_value + slider_ratio * range) end, get_tip = nil, on_pointer_leave = nil, min_toolbar_width_px = nil }, { discriminator = "text", id = "said", text = format_axis_value(value), widest_text = format_axis_value(-axis.max_axis_value - 0.1), min_toolbar_width_px = nil } }
	end } --: is(bar, toolbars.Toolbar)
	return toolbars.create_toolbar_element(bar, { user_preferences = self.options.person, colors = self.options.get_slider_colors(), width_px = max(200, min(MAX_SLIDER_WIDTH_PX, self.view_width - 2 * MARGIN)), run_action = function() end, on_hovered_tip_changed = function() end, on_slider_wheel = function() end })
end

local function create_item(self, key)
	--: is(self, View); is(key, String)
	--: returns(elements.Element)
	return elements.create_part(key, function()
		self.changes:record_read("rows")
		local row, colors = self.row_by_key[key], self.options.get_colors()
		if not row then return { discriminator = "drawing", width = 0, height = 0, draw = draw_nothing, draw_arguments = {} } end
		local section = row.section
		if row.discriminator == "axis" then
			local axis = self.face.variation_axes[row.first_row_item_index]
			if not axis then return { discriminator = "drawing", width = 0, height = 0, draw = draw_nothing, draw_arguments = {} } end
			return { discriminator = "group", layout_manager = PADDED, children = { { discriminator = "group", key = "in", layout_manager = COLUMN, children = { create_axis_row(self, axis), { discriminator = "drawing", key = "below", width = 0, height = 4, draw = draw_nothing, draw_arguments = {} } } } } }
		elseif row.discriminator == "size" then
			self.changes:record_read("size " .. row.text_size_px)
			self.changes:record_read("epoch")
			self.changes:record_read("painted")
			local text_size = nil --: is(text_size, Optional(TextSize))
			for _, each in ipairs(self.sizes) do if each.text_size_px == row.text_size_px then text_size = each end end
			if not text_size then return { discriminator = "drawing", width = 0, height = 0, draw = draw_nothing, draw_arguments = {} } end
			local laid_out_text = text_size.laid_out_text
			return { discriminator = "group", layout_manager = PADDED, children = { { discriminator = "group", key = "in", layout_manager = COLUMN, control = { role = "img", name = ("%s, %d px"):format(self.text, row.text_size_px) }, children = {
				create_label(self, "label", ("%d px"):format(row.text_size_px), LABEL_SIZE, colors.secondary_text_color),
				{ discriminator = "drawing", key = "sample", width = 0, height = ceil(laid_out_text and laid_out_text.height_px or row.text_size_px * ESTIMATED_HEIGHT_RATIO), draw = text_size.draw, draw_arguments = { colors.ink, text_size.revision, self.epoch, self.color_draw_count }, needs_visible_box = true },
				{ discriminator = "drawing", key = "below", width = 0, height = GROUP_GAP, draw = draw_nothing, draw_arguments = {} },
			} } } }
		elseif row.discriminator == "section" and section then
			return { discriminator = "group", layout_manager = PADDED, children = { { discriminator = "group", key = "in", layout_manager = COLUMN, control = { role = "heading", name = section.section_block_name }, children = {
				{ discriminator = "drawing", key = "above", width = 0, height = GROUP_GAP, draw = draw_nothing, draw_arguments = {} },
				create_label(self, "name", section.section_block_name, TOOLTIP_TEXT_SIZE + 1, colors.ink), create_label(self, "count", section.character_count == 1 and "1 character" or ("%d characters"):format(section.character_count), LABEL_SIZE, colors.secondary_text_color),
			} } } }
		end
		local cells = {} --: is(cells, List(elements.Element))
		for i = 1, row.cell_count do cells[i] = create_cell(self, row.first_row_item_index + i - 1) end
		return { discriminator = "group", layout_manager = PADDED, children = { { discriminator = "group", key = "in", layout_manager = ROW, children = cells } } }
	end)
end

function View:create_element(key)
	--: is(key, String)
	--: returns(elements.Element)
	local known_element = self.element_cache
	if known_element then return known_element end
	local source = { count_items = function()
		self.changes:record_read("rows")
		return #self.row_keys
	end, find_key_at = function(index) return self.row_keys[index] end, find_index_of = function(name) return self.row_index_by_key[name], self.row_index_by_key[name] ~= nil end, get_name = function(name) return name end }
	--: is(source, controls.ItemSource)
	local own = { discriminator = "view", key = key, scroll_bar_state = self.scroll_bar_state, item_source = source, create_item_element = function(name) return create_item(self, name) end, control = { role = "document", name = self.face.family_name, is_focusable = true },
		scrolling_layout = { leading_space_px = MARGIN, trailing_space_px = MARGIN, find_item_delta_for_key = ROWS.find_item_delta_for_key, place_visible_items = function(items, available_space, index, offset)
			self.view_width = available_space.width
			local columns = max(1, floor((available_space.width - 2 * MARGIN) / CELL_SIZE))
			if columns ~= self.column_count then
				self.column_count = columns
				self.options.timers:schedule_after(0, function()
					update_rows(self)
					self.changes:record_change("rows")
				end)
			end
			return ROWS.place_visible_items(items, available_space, index, offset)
		end } }
	--: is(own, elements.ViewElement)
	self.element_cache = own
	return own
end

local function redraw_all(self)
	--: is(self, View)
	--: returns()
	self.epoch = self.epoch + 1
	self.color_image_by_key = {}
	self.changes:record_change("epoch")
end

function View:set_text(new_text)
	--: is(new_text, String)
	--: returns()
	if new_text == self.text then return end
	self.text = new_text
	redraw_all(self)
end

function View:set(axes, features)
	--: is(axes, Map(String, Number)); is(features, Map(String, Number))
	--: returns()
	self.axes, self.features = axes, features
	redraw_all(self)
end

-- Call this after the font has selected another face.
function View:set_face(face)
	--: is(face, faces.FaceDescription)
	--: returns()
	self.face, self.chunks, self.hovered_character_index, self.axes, self.features = face, {}, nil, {}, {}
	for _, text_size in ipairs(self.sizes) do text_size.laid_out_text = nil end
	self.sections = characters.list_block_sections(face.code_point_ranges, self.options.character_names.blocks)
	update_rows(self)
	self.changes:record_change("rows")
	redraw_all(self)
end

-- Returns why the font can't be drawn, or nil.
function View:get_error_message()
	--: returns(Optional(String))
	self.changes:record_read("")
	return self.error_message
end

-- Also closes the font.
function View:close()
	--: returns()
	self.is_closed = true
	self.options.font.close_font()
end

function M.create_font_view(options)
	--: is(options, FontViewOptions)
	--: returns(View)
	local view = setmetatable({ options = options, face = options.face, text = options.face.sample_text, scroll_bar_state = bars.new(), changes = changes.create_change_log(), searchable_content = nil, has_fixed_size = nil, sections = characters.list_block_sections(options.face.code_point_ranges, options.character_names.blocks), column_count = 16, epoch = 0, view_width = 600, axes = {}, features = {},
		sizes = {}, chunks = {}, wanted_sizes = {}, wanted_chunks = {}, wanted_colors = {}, color_image_by_key = {}, color_draw_count_by_glyph_id = {}, color_draw_count = 0, drawn_glyph_by_outline = weak_map(), row_keys = {}, row_by_key = {}, row_index_by_key = {}, hovered_character_index = nil, error_message = nil, element_cache = nil,
		is_busy = false, is_waiting = false, is_closed = false, draw_cell = draw_nothing }, View)
	--: is(view.searchable_content, Optional(searching.SearchableContent)); is(view.has_fixed_size, Optional(Boolean))
	--: is(view.axes, Map(String, Number)); is(view.features, Map(String, Number)); is(view.sizes, List(TextSize)); is(view.chunks, Map(Number, CharacterChunk)); is(view.wanted_sizes, Map(Number, Number)); is(view.wanted_chunks, Map(Number, CharacterChunk))
	--: is(view.wanted_colors, Map(String, { glyph = Number, size = Number, color = Number })); is(view.color_image_by_key, Map(String, { picture = Optional(readings.ColorGlyphImage) }))
	--: is(view.color_draw_count_by_glyph_id, Map(Number, Number))
	--: is(view.drawn_glyph_by_outline, Map(readings.GlyphOutline, DrawnGlyph)); is(view.row_keys, List(String)); is(view.row_by_key, Map(String, FontViewRow)); is(view.row_index_by_key, Map(String, Number))
	--: is(view.hovered_character_index, Optional(Number)); is(view.error_message, Optional(String)); is(view.element_cache, Optional(elements.Element)); is(view.draw_cell, elements.DrawFunction)
	for i, size in ipairs(SIZES) do view.sizes[i] = create_text_size(view, size) end
	view.draw_cell = create_draw_cell(view)
	update_rows(view)
	return view
end

M.View = View

return M
