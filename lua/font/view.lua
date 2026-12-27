-- Shows a font: a text in it at several sizes, then its characters by the blocks of Unicode. Pressing one copies it.
--
--   view.new({ font, face, names, timers, person, colors, controls, copy, said, set_axis }) -> View, for a `document` of ui.shown
--     font, face: of font.reading. names: of unicode.names. colors() -> ink, pale, line, over: of letters, of small ones, of the edge of a hint and behind a character under the pointer; fill: of the hint
--     controls(): of ui.marking, for the sliders of its axes. set_axis(tag, value): one was moved; whoever has this calls set()
--     copy(text): to the clipboard. said(text): tells the user
--   View: element, bar, searched: as ui.shown has them. set_text(text). set(axes, features): as font.reading's. set_face(face): after the font has another one. trouble(): why it can't be drawn, or nil. close(): the font's as well
--     changes: "" when that has changed
local faces = require("font.face")
local arrange = require("ui.arrange")
local bars = require("ui.bar")
local changes = require("things.changes")
local characters = require("font.characters")
local controls = require("ui.control")
local display = require("draw.list")
local elements = require("ui.elements")
local harfbuzz = require("text.harfbuzz")
local markings = require("ui.marking")
local names = require("unicode.names")
local readings = require("font.reading")
local searching = require("ui.search")
local timers = require("ui.timer")
local toolbars = require("ui.toolbar")
local utf8 = require("unicode.utf8")

local M = {}

local ceil, floor, max, min = math.ceil, math.floor, math.max, math.min

--: Colors = { ink = Number, pale = Number, line = Number, over = Number, fill = Number }
--: Options = {
--:   font = readings.Font,
--:   face = faces.Face,
--:   names = names.Names,
--:   timers = timers.Timers,
--:   person = elements.Person,
--:   colors = Function({}, { Colors }),
--:   copy = Function({ String }, {}),
--:   said = Function({ String }, {}),
--:   controls = Function({}, { markings.Colors }),
--:   set_axis = Function({ String, Number }, {}),
--: }
-- w, epoch: for which width and which axes, features and text. tries: how often it was asked for in this epoch.
--: Size = { size = Number, laid = Optional(readings.Laid), stamp = Number, w = Number, epoch = Number, tries = Number, draw = elements.Draw }
-- CHUNK characters from place first on.
--: Chunk = { first = Number, stamp = Number, epoch = Number, tries = Number, glyphs = List(Number) }
--: Drawn = { list = display.DisplayList, ink = Number, x0 = Number, x1 = Number }
-- axis: its number. section: its heading. first: the place of the first character of a row
--: Row = { is = OneOf("axis", "size", "section", "cells"), size = Number, section = Optional(characters.Section), first = Number, count = Number }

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

local PADDED, COLUMN, ROW, HINTED = arrange.behind(MARGIN, 0), arrange.column(2), arrange.row(0), arrange.behind(8, 5)
local ON = arrange.behind(0, 0)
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

-- Asks for what is missing, once what is drawn now is done.
local function soon(self)
	--: is(self, View)
	if self.is_waiting or self.is_busy or self.is_closed then return end
	self.is_waiting = true
	self.options.timers:after(0, function()
		self.is_waiting = false
		request(self)
	end)
end
--: is_function(soon, { View }, {})

-- One question after the other, for what was drawn last.
function request(self)
	--: is(self, View)
	if self.is_busy or self.is_closed then return end
	local font, epoch = self.options.font, self.epoch
	font.set(self.axes, self.features)
	local function done(why)
		--: is(why, Optional(String))
		self.is_busy = false
		if self.is_closed then return end
		if why ~= self.why and why then
			self.why = why
			self.changes:wrote("")
		end
		if not why then request(self) end
	end
	--: is_function(done, { Optional(String) }, {})
	for _, one in ipairs(self.sizes) do
		local w = self.wanted_sizes[one.size]
		if w then
			self.wanted_sizes[one.size] = nil
			if one.epoch ~= epoch then one.tries = 0 end
			self.is_busy, one.w, one.epoch, one.tries = true, w, epoch, one.tries + 1
			return font.lay(self.text, one.size, w, function(laid, why)
				if laid then
					one.laid, one.stamp = laid, one.stamp + 1
					self.changes:wrote("size " .. one.size)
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
			local wanted = min(CHUNK, self.face.characters - first + 1) - #got
			if wanted <= 0 then
				chunk.glyphs, chunk.stamp = got, chunk.stamp + 1
				self.changes:wrote("chunk " .. first)
				return done(nil)
			end
			font.characters(first + #got, wanted, function(all, why)
				if not all then return done(why) end
				for _, one in ipairs(all) do got[#got + 1] = one.glyph end
				more()
			end)
		end
		--: is_function(more, {}, {})
		return more()
	end
	for key, one in pairs(self.wanted_colors) do
		self.wanted_colors[key] = nil
		self.is_busy = true
		return font.color(one.glyph, one.size, one.color, function(colored)
			self.colored[key] = { picture = colored }
			self.painted[one.glyph] = (self.painted[one.glyph] or 0) + 1
			self.paintings = self.paintings + 1
			self.changes:wrote("painted " .. one.glyph)
			self.changes:wrote("painted")
			done(nil)
		end)
	end
end
--: is_function(request, { View }, {})

-- A glyph with its origin at x, y, `size` logical pixels per em. centered: in the middle of so much space after x instead. Returns false if it isn't there yet.
local function draw_glyph(self, list, id, x, y, size, centered, dense)
	--: is(self, View); is(list, display.DisplayList); is(id, Number); is(x, Number); is(y, Number); is(size, Number); is(centered, Optional(Number)); is(dense, Number)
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
			local w = picture.image.w / dense
			list:image(picture.image, centered and x + (centered - w) / 2 or x + picture.left / dense, y - picture.top / dense, w, picture.image.h / dense, false)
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
	list:group(drawn.list, { map = { scale, 0, 0, -scale, x, y } })
	return true
end
--: is_function(draw_glyph, { View, display.DisplayList, Number, Number, Number, Number, Optional(Number), Number }, { Boolean })

local function new_size(self, size)
	--: is(self, View); is(size, Number)
	local one = { size = size, laid = nil, stamp = 0, w = 0, epoch = -1, tries = 0, draw = function() end } --: is(one, Size)
	one.draw = function(list, w, _, _, status)
		local laid, is_whole = one.laid, true
		local glyphs = laid and laid.glyphs or {} --: is(glyphs, List(Number))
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
--: is_function(new_size, { View, Number }, { Size })

local function chunk_at(self, place)
	--: is(self, View); is(place, Number)
	local first = floor((place - 1) / CHUNK) * CHUNK + 1
	local chunk = self.chunks[first]
	if not chunk then
		chunk = { first = first, stamp = 0, epoch = -1, tries = 0, glyphs = {} } --: is(chunk, Chunk)
		self.chunks[first] = chunk
	end
	return chunk
end
--: is_function(chunk_at, { View, Number }, { Chunk })

-- args: the place of the character, then what has to be drawn again when it changes.
local function new_cell(self)
	--: is(self, View)
	return function(list, w, h, args, status)
		local place = args[1] or 1
		local chunk = chunk_at(self, place)
		local id, is_there = chunk.glyphs[place - chunk.first + 1], false
		if id then
			local face, scale = self.face, GLYPH / self.face.units
			is_there = draw_glyph(self, list, id, 0, (h + (face.ascender + face.descender) * scale) / 2, GLYPH, w, status.scale or 1)
		end
		if chunk.epoch ~= self.epoch or not is_there and chunk.tries < TRIES then
			self.wanted_chunks[chunk.first] = chunk
			soon(self)
		end
	end
end
--: is_function(new_cell, { View }, { elements.Draw })

-- Which rows there are, for so many characters side by side.
local function rows_of(self)
	--: is(self, View)
	local rows, index = {}, {} --: is(rows, List(String)); is(index, Map(String, Row))
	local function add(key, row)
		--: is(key, String); is(row, Row)
		rows[#rows + 1], index[key] = key, row
	end
	--: is_function(add, { String, Row }, {})
	for i, axis in ipairs(self.face.axes) do if not axis.is_hidden and axis.max > axis.min then add("axis " .. axis.tag, { is = "axis", size = 0, section = nil, first = i, count = 0 }) end end
	for _, size in ipairs(SIZES) do add("size " .. size, { is = "size", size = size, section = nil, first = 0, count = 0 }) end
	for _, section in ipairs(self.sections) do
		add("section " .. section.first, { is = "section", size = 0, section = section, first = section.first, count = 0 })
		for at = 0, section.count - 1, self.columns do
			add("cells " .. section.first + at, { is = "cells", size = 0, section = section, first = section.first + at, count = min(self.columns, section.count - at) })
		end
	end
	self.keys, self.rows, self.places = rows, index, {}
	for i, key in ipairs(rows) do self.places[key] = i end
end
--: is_function(rows_of, { View }, {})

local function text(self, key, words, size, color)
	--: is(self, View); is(key, String); is(words, String); is(size, Number); is(color, Number)
	return { kind = "text", key = key, text = words, style = self.options.person.style(size), color = color, whole = true }
end
--: is_function(text, { View, String, String, Number, Number }, { elements.Element })

local function said(known, code)
	--: is(known, names.Names); is(code, Number)
	local name = known.of(code)
	return ("U+%04X"):format(code) .. (name and " " .. name or "")
end
--: is_function(said, { names.Names, Number }, { String })

local function cell(self, place)
	--: is(self, View); is(place, Number)
	return elements.part("cell " .. place, function()
		local code = characters.at(self.face.ranges, place)
		local colors, words = self.options.colors(), said(self.options.names, code)
		self.changes:read("over " .. place)
		local chunk = chunk_at(self, place)
		local glyph = chunk.glyphs[place - chunk.first + 1] or -1
		self.changes:read("chunk " .. chunk.first)
		self.changes:read("epoch")
		self.changes:read("painted " .. glyph)
		local children = { { kind = "drawing", key = "back", w = 0, h = 0, draw = back, args = { colors.over } }, { kind = "drawing", key = "glyph", w = CELL, h = CELL, draw = self.draw_cell, args = { place, chunk.stamp, self.epoch, self.painted[glyph] or 0, colors.ink }, parted = true } } --: is(children, List(elements.Element))
		if self.over == place then
			children[3] = { kind = "group", key = "hint", arrange = HINTED, above = { put = arrange.below, away = nil }, children = { { kind = "drawing", key = "plate", w = 0, h = 0, draw = plate, args = { colors.fill, colors.line } }, text(self, "name", words, HINT, colors.ink) } }
		end
		local function set_over(new)
			--: is(new, Optional(Number))
			local before = self.over
			if before == new then return end
			self.over = new
			if before then self.changes:wrote("over " .. before) end
			if new then self.changes:wrote("over " .. new) end
		end
		--: is_function(set_over, { Optional(Number) }, {})
		local is = { role = "button", name = words, press = function()
			self.options.copy(utf8.char(code))
			self.options.said("Copied " .. ("U+%04X"):format(code) .. ".")
		end, entered = function() set_over(place) end, left = function() if self.over == place then set_over(nil) end end } --: is(is, controls.Is)
		return { kind = "group", key = "cell", one = true, arrange = ON, is = is, children = children }
	end)
end
--: is_function(cell, { View, Number }, { elements.Element })

local function written(value)
	--: is(value, Number)
	return ("%g"):format(floor(value * 10 + 0.5) / 10)
end
--: is_function(written, { Number }, { String })

-- The slider of an axis, with its name before it and where it is behind it.
local function axis_row(self, axis)
	--: is(self, View); is(axis, faces.Axis)
	self.changes:read("epoch")
	local value, range = self.axes[axis.tag] or axis.default, axis.max - axis.min
	local label, widest = axis.name ~= "" and axis.name or axis.tag, "" --: is(widest, String)
	for _, one in ipairs(self.face.axes) do
		local name = one.name ~= "" and one.name or one.tag
		if #name > #widest then widest = name end
	end
	local bar = { id = "axis", label = label, is_idle_hidden = function() return false end, parts = function()
		return { { is = "text", id = "name", text = label, widest = widest, least = nil }, { is = "slider", id = "value", label = label, wide = nil, value = function() return (value - axis.min) / range end, text = function() return written(value) end,
			set = function(part) self.options.set_axis(axis.tag, axis.min + part * range) end, tip = nil, left = nil, least = nil }, { is = "text", id = "said", text = written(value), widest = written(-axis.max - 0.1), least = nil } }
	end } --: is(bar, toolbars.Toolbar)
	return toolbars.shown(bar, { person = self.options.person, colors = self.options.controls(), wide = max(200, min(SLIDER, self.w - 2 * MARGIN)), run = function() end, over = function() end, wheel = function() end })
end
--: is_function(axis_row, { View, faces.Axis }, { elements.Element })

local function item(self, key)
	--: is(self, View); is(key, String)
	return elements.part(key, function()
		self.changes:read("rows")
		local row, colors = self.rows[key], self.options.colors()
		if not row then return { kind = "drawing", w = 0, h = 0, draw = space, args = {} } end
		local section = row.section
		if row.is == "axis" then
			local axis = self.face.axes[row.first]
			if not axis then return { kind = "drawing", w = 0, h = 0, draw = space, args = {} } end
			return { kind = "group", arrange = PADDED, children = { { kind = "group", key = "in", arrange = COLUMN, children = { axis_row(self, axis), { kind = "drawing", key = "below", w = 0, h = 4, draw = space, args = {} } } } } }
		elseif row.is == "size" then
			self.changes:read("size " .. row.size)
			self.changes:read("epoch")
			self.changes:read("painted")
			local one = nil --: is(one, Optional(Size))
			for _, each in ipairs(self.sizes) do if each.size == row.size then one = each end end
			if not one then return { kind = "drawing", w = 0, h = 0, draw = space, args = {} } end
			local laid = one.laid
			return { kind = "group", arrange = PADDED, children = { { kind = "group", key = "in", arrange = COLUMN, is = { role = "img", name = ("%s, %d px"):format(self.text, row.size) }, children = {
				text(self, "label", ("%d px"):format(row.size), LABEL, colors.pale),
				{ kind = "drawing", key = "sample", w = 0, h = ceil(laid and laid.height or row.size * HIGH), draw = one.draw, args = { colors.ink, one.stamp, self.epoch, self.paintings }, parted = true },
				{ kind = "drawing", key = "below", w = 0, h = BETWEEN, draw = space, args = {} },
			} } } }
		elseif row.is == "section" and section then
			return { kind = "group", arrange = PADDED, children = { { kind = "group", key = "in", arrange = COLUMN, is = { role = "heading", name = section.name }, children = {
				{ kind = "drawing", key = "above", w = 0, h = BETWEEN, draw = space, args = {} },
				text(self, "name", section.name, HINT + 1, colors.ink), text(self, "count", section.count == 1 and "1 character" or ("%d characters"):format(section.count), LABEL, colors.pale),
			} } } }
		end
		local cells = {} --: is(cells, List(elements.Element))
		for i = 1, row.count do cells[i] = cell(self, row.first + i - 1) end
		return { kind = "group", arrange = PADDED, children = { { kind = "group", key = "in", arrange = ROW, children = cells } } }
	end)
end
--: is_function(item, { View, String }, { elements.Element })

function View:element(key)
	--: is(key, String)
	local known = self.own
	if known then return known end
	local source = { count = function()
		self.changes:read("rows")
		return #self.keys
	end, key_at = function(index) return self.keys[index] end, index_of = function(name) return self.places[name], self.places[name] ~= nil end, name = function(name) return name end }
	--: is(source, controls.Source)
	local own = { kind = "view", key = key, bar = self.bar, source = source, item = function(name) return item(self, name) end, is = { role = "document", name = self.face.family, focusable = true },
		fill = { lead = MARGIN, tail = MARGIN, by = ROWS.by, fill = function(items, room, index, offset)
			self.w = room.w
			local columns = max(1, floor((room.w - 2 * MARGIN) / CELL))
			if columns ~= self.columns then
				self.columns = columns
				self.options.timers:after(0, function()
					rows_of(self)
					self.changes:wrote("rows")
				end)
			end
			return ROWS.fill(items, room, index, offset)
		end } }
	--: is(own, elements.View)
	self.own = own
	return own
end
--: is_function(View.element, { View, String, Boolean }, { elements.Element })

local function again(self)
	--: is(self, View)
	self.epoch = self.epoch + 1
	self.colored = {}
	self.changes:wrote("epoch")
end
--: is_function(again, { View }, {})

function View:set_text(new)
	--: is(new, String)
	if new == self.text then return end
	self.text = new
	again(self)
end
--: is_function(View.set_text, { View, String }, {})

function View:set(axes, features)
	--: is(axes, Map(String, Number)); is(features, Map(String, Number))
	self.axes, self.features = axes, features
	again(self)
end
--: is_function(View.set, { View, Map(String, Number), Map(String, Number) }, {})

function View:set_face(face)
	--: is(face, faces.Face)
	self.face, self.chunks, self.over, self.axes, self.features = face, {}, nil, {}, {}
	for _, one in ipairs(self.sizes) do one.laid = nil end
	self.sections = characters.sections(face.ranges, self.options.names.blocks)
	rows_of(self)
	self.changes:wrote("rows")
	again(self)
end
--: is_function(View.set_face, { View, faces.Face }, {})

function View:trouble()
	self.changes:read("")
	return self.why
end
--: is_function(View.trouble, { View }, { Optional(String) })

function View:close()
	self.is_closed = true
	self.options.font.close()
end

function M.new(o)
	--: is(o, Options)
	local self = setmetatable({ options = o, face = o.face, text = o.face.sample, bar = bars.new(), changes = changes.new(), searched = nil, is_still = nil, sections = characters.sections(o.face.ranges, o.names.blocks), columns = 16, epoch = 0, w = 600, axes = {}, features = {},
		sizes = {}, chunks = {}, wanted_sizes = {}, wanted_chunks = {}, wanted_colors = {}, colored = {}, painted = {}, paintings = 0, drawn = weak_map(), keys = {}, rows = {}, places = {}, over = nil, why = nil, own = nil,
		is_busy = false, is_waiting = false, is_closed = false, draw_cell = space }, View)
	--: is(self.searched, Optional(searching.Searched)); is(self.is_still, Optional(Boolean))
	--: is(self.axes, Map(String, Number)); is(self.features, Map(String, Number)); is(self.sizes, List(Size)); is(self.chunks, Map(Number, Chunk)); is(self.wanted_sizes, Map(Number, Number)); is(self.wanted_chunks, Map(Number, Chunk))
	--: is(self.wanted_colors, Map(String, { glyph = Number, size = Number, color = Number })); is(self.colored, Map(String, { picture = Optional(readings.Colored) }))
	--: is(self.painted, Map(Number, Number))
	--: is(self.drawn, Map(readings.Glyph, Drawn)); is(self.keys, List(String)); is(self.rows, Map(String, Row)); is(self.places, Map(String, Number))
	--: is(self.over, Optional(Number)); is(self.why, Optional(String)); is(self.own, Optional(elements.Element)); is(self.draw_cell, elements.Draw)
	for i, size in ipairs(SIZES) do self.sizes[i] = new_size(self, size) end
	self.draw_cell = new_cell(self)
	rows_of(self)
	return self
end
--: is_function(M.new, { Options }, { View })

M.View = View

return M
