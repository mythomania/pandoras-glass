-- Reads font files, each in a locked process (locked.process, font.work), which gets that one file and nothing else. All that it answers is checked here, as a broken file may have taken it over.
--
--   font.reading({ start, files, memory, root, wake, now_ms }) -> a Reader. start: a locked.process'
--   Reader:
--     open(path, told): told(font), or told(nil, why)
--   Font:
--     faces: how many the file has. They count from 1, everywhere here
--     names(told): told(the names of the faces, with their styles), as many as were read in a short time
--     face(index, told): from now on, all is about this one, at the defaults of its axes and features. told(face), or told(nil, why)
--     set(axes, features): what differs from the defaults, by tag
--     lay(text, size, width, told): the text in lines no wider than width, in logical pixels. told(laid), or told(nil, why)
--     characters(first, count, told): characters of the face from this one on, at most so many. told(them), at least one, or told(nil, why)
--     glyph(id) -> what was read of it by now, for `lay` and `characters`. It's another one after `set`
--     color(id, size, color, told): the picture of a glyph with colors of its own, at `size` device pixels per em. color: of the text, 0xAARRGGBB. told(picture), or told(nil)
--     close(): nothing is told any more
--   Face: what the font says of itself, in its own words; "" where it says nothing. ranges: its code points, as text.harfbuzz' unicodes has them. characters: how many. sample: a text for it. letters: two characters
--   Laid: height: logical pixels. glyphs: three numbers for each: its id, and x and y of its origin from the top left
--   Glyph: contours: as in text.harfbuzz, in units of the face, y up; nil: it has colors
local contents = require("web.json")
local files = require("files.on_disk")
local harfbuzz = require("text.harfbuzz")
local memories = require("bind.memory")
local message = require("locked.message")
local processes = require("locked.process")
local raster = require("draw.raster")
local values = require("web.values")

local M = {}

-- For how long the process may calculate until it's ready, for a file or a face as a whole, and for one text (ms, all threads together).
local START_MS, OPEN_MS, TEXT_MS = 20000, 20000, 10000
-- The addresses that it may have, and what it may hand over at once (bytes).
local MOST_MEMORY, MOST_FILE = 2 ^ 30, 2 ^ 26
local MOST_FACES, MOST_DOUBLES, MOST_SAID, MOST_SIDE = 10000, 2 ^ 23, 2 ^ 24, 8192
-- No position in a font is farther out, in its units or in pixels.
local FARTHEST = 1e7
-- How many outlines are kept. A CJK font has 60,000 glyphs.
local MOST_KEPT = 4000
-- Bytes of text in one question, whose hex has to fit in a message.
local PIECE, MOST_TEXT = 90, 2 ^ 14
-- As in font.work.
local WOFF2, COLORED = 3, -1
local WRONG = "its reader answered wrongly"

--: local Contour = harfbuzz.Contour
--: Axis = { tag = String, name = String, min = Number, default = Number, max = Number, is_hidden = Boolean }
--: Style = { name = String, axes = Map(String, Number) }
--: Feature = { tag = String, name = String }
--: Face = {
--:   family = String,
--:   style = String,
--:   version = String,
--:   manufacturer = String,
--:   designer = String,
--:   description = String,
--:   license = String,
--:   license_url = String,
--:   copyright = String,
--:   glyphs = Number,
--:   characters = Number,
--:   units = Number,
--:   ascender = Number,
--:   descender = Number,
--:   ranges = List(Number),
--:   axes = List(Axis),
--:   styles = List(Style),
--:   features = List(Feature),
--:   sample = String,
--:   letters = String,
--:   is_incomplete = Boolean,
--: }
--: Glyph = { contours = Optional(List(Contour)) }
--: Laid = { height = Number, glyphs = List(Number) }
--: Character = { code = Number, glyph = Number }
--: Colored = { image = raster.Image, left = Number, top = Number }
--: Font = {
--:   faces = Number,
--:   names = Function({ Function({ List(String) }, {}) }, {}),
--:   face = Function({ Number, Function({ Optional(Face), Optional(String) }, {}) }, {}),
--:   set = Function({ Map(String, Number), Map(String, Number) }, {}),
--:   lay = Function({ String, Number, Number, Function({ Optional(Laid), Optional(String) }, {}) }, {}),
--:   characters = Function({ Number, Number, Function({ Optional(List(Character)), Optional(String) }, {}) }, {}),
--:   glyph = Function({ Number }, { Optional(Glyph) }),
--:   color = Function({ Number, Number, Number, Function({ Optional(Colored) }, {}) }, {}),
--:   close = Function({}, {}),
--: }
--: Reader = { open = Function({ String, Function({ Optional(Font), Optional(String) }, {}) }, {}) }
--: Options = {
--:   start = Function({ processes.Work }, { Optional(processes.Process), Optional(String) }),
--:   files = files.Files,
--:   memory = memories.Memory,
--:   root = String,
--:   wake = Function({ Function({}, {}), Optional(Number) }, {}),
--:   now_ms = Function({}, { Number }),
--: }

local function hex(text)
	--: is(text, String)
	return (text:gsub(".", function(one) return ("%02x"):format(one:byte() or 0) end))
end
--: is_function(hex, { String }, { String })

local function finite(value, most)
	--: is(value, Number); is(most, Number)
	-- NaN isn't as large as itself.
	if value ~= value or value > most or value < -most then error(WRONG, 0) end
	return value
end
--: is_function(finite, { Number, Number }, { Number })

-- What a face says of itself, from the JSON object that font.work has written.
function M.face_of(text)
	--: is(text, String)
	local f = values.fields((contents.read(text)))
	local function word(value) return value ~= nil and values.text(value) or "" end
	--: is_function(word, { Optional(contents.Json) }, { String })
	local function map(value)
		--: is(value, Optional(contents.Json))
		local out = {} --: is(out, Map(String, Number))
		for key, one in pairs(values.fields(value)) do out[key] = values.number(one) end
		return out
	end
	--: is_function(map, { Optional(contents.Json) }, { Map(String, Number) })
	local ranges, axes, styles, features = {}, {}, {}, {} --: is(ranges, List(Number)); is(axes, List(Axis)); is(styles, List(Style)); is(features, List(Feature))
	local last = -1
	for i, one in ipairs(values.items(f.ranges)) do
		local code = values.number(one)
		-- Ascending, and only characters.
		if code % 1 ~= 0 or code < last or code > 0x10FFFF then error(WRONG, 0) end
		ranges[i], last = code, code
	end
	if #ranges % 2 ~= 0 then error(WRONG, 0) end
	for i, one in ipairs(values.items(f.axes)) do
		local axis = values.fields(one)
		local least, usual, most = values.number(axis.min), values.number(axis.default), values.number(axis.max)
		if not (least <= usual and usual <= most) then error(WRONG, 0) end
		axes[i] = { tag = values.text(axis.tag), name = values.text(axis.name), min = finite(least, 32768), default = usual, max = finite(most, 32768), is_hidden = values.boolean(axis.is_hidden) }
	end
	for i, one in ipairs(values.items(f.styles)) do
		local style = values.fields(one)
		styles[i] = { name = values.text(style.name), axes = map(style.axes) }
	end
	for i, one in ipairs(values.items(f.features)) do
		local feature = values.fields(one)
		features[i] = { tag = values.text(feature.tag), name = values.text(feature.name) }
	end
	local units, count = values.number(f.units), 0
	if not (units > 0 and units <= 65536) then error(WRONG, 0) end
	for i = 1, #ranges, 2 do count = count + (ranges[i + 1] or 0) - (ranges[i] or 0) + 1 end
	local out = { family = word(f.family), style = word(f.style), version = word(f.version), manufacturer = word(f.manufacturer), designer = word(f.designer), description = word(f.description), license = word(f.license),
		license_url = word(f.license_url), copyright = word(f.copyright), glyphs = values.number(f.glyphs), characters = count, units = units, ascender = finite(values.number(f.ascender), FARTHEST),
		descender = finite(values.number(f.descender), FARTHEST), ranges = ranges, axes = axes, styles = styles, features = features, sample = word(f.sample), letters = word(f.letters), is_incomplete = values.boolean(f.is_incomplete) }
	--: is(out, Face)
	return out
end
--: is_function(M.face_of, { String }, { Face })

local function new_font(o, process, file, count)
	--: is(o, Options); is(process, processes.Process); is(file, files.File); is(count, Number)
	local memory = o.memory
	local is_closed = false
	local glyphs, kept, asked_axes, asked_features = {}, 0, {}, {} --: is(glyphs, Map(Number, Glyph)); is(asked_axes, Map(String, Number)); is(asked_features, Map(String, Number))
	local told_text = nil --: is(told_text, Optional(String))

	-- take gets the numbers of the answer, and raises an error if they can't be right.
	local function ask(numbers, text, most_ms, take, lost)
		--: is(numbers, List(Number)); is(text, String); is(most_ms, Number); is(take, Function({ List(Number) }, {})); is(lost, Function({ String }, {}))
		process:ask(numbers, text, most_ms, function(answer, why)
			--: is(answer, Optional(message.Message)); is(why, Optional(String))
			if is_closed then return end
			if not answer then return lost(why or "it can't be read") end
			local ok, trouble = attempt(function()
				take(answer.numbers)
				return true
			end)
			if not ok then lost(trouble or WRONG) end
		end)
	end
	--: is_function(ask, { List(Number), String, Number, Function({ List(Number) }, {}), Function({ String }, {}) }, {})
	local function tell_only(numbers, text) process:ask(numbers, text, TEXT_MS, function() end) end
	--: is_function(tell_only, { List(Number), String }, {})

	local function doubles(size)
		--: is(size, Number)
		if not (size >= 0 and size <= MOST_DOUBLES) then error(WRONG, 0) end
		local out = memory.Doubles(math.max(1, size))
		if size > 0 and not process:read(0, out:part(0, size):bytes()) then error(WRONG, 0) end
		return out
	end
	--: is_function(doubles, { Number }, { memories.Doubles })

	local function take_outlines(all, at, size)
		--: is(all, memories.Doubles); is(at, Number); is(size, Number)
		local function number()
			if at >= size then error(WRONG, 0) end
			at = at + 1
			return finite(all:get(at - 1), FARTHEST)
		end
		--: is_function(number, {}, { Number })
		for _ = 1, number() do
			local id, how_many = number(), number()
			if how_many == COLORED then
				local new = { contours = nil } --: is(new, Glyph)
				glyphs[id] = new
			else
				local contours = {} --: is(contours, List(Contour))
				for i = 1, how_many do
					local contour, controls = {}, 0 --: is(contour, Contour)
					for k = 1, number() do
						local x, y, kind = number(), number(), number()
						local is_on = kind == 1 or kind == 3
						-- One control point of a quadratic curve or two of a cubic one lie between points on the curve.
						if not is_on and kind ~= 0 and kind ~= 2 or k == 1 and not is_on then error(WRONG, 0) end
						if is_on then
							if controls == 1 then error(WRONG, 0) end
							controls = 0
						elseif kind == 0 then
							if controls ~= 0 then error(WRONG, 0) end
							controls = 3
						else
							if controls > 1 then error(WRONG, 0) end
							controls = controls + 1
						end
						contour[k] = { x, y, kind }
					end
					if controls == 1 then error(WRONG, 0) end
					contours[i] = contour
				end
				local new = { contours = contours } --: is(new, Glyph)
				glyphs[id] = new
			end
			kept = kept + 1
		end
	end
	--: is_function(take_outlines, { memories.Doubles, Number, Number }, {})
	-- Between two questions, as the process only writes what it hasn't written.
	local function forget()
		if kept < MOST_KEPT then return end
		glyphs, kept = {}, 0
		tell_only({}, "forget")
	end
	--: is_function(forget, {}, {})

	local own = { faces = count, names = function(told)
		ask({}, "names", OPEN_MS, function(numbers)
			local size, out = numbers[1] or 0, {} --: is(out, List(String))
			if not (size > 0 and size <= MOST_SAID) then error(WRONG, 0) end
			local room = memory.Bytes(size)
			if not process:read(0, room) then error(WRONG, 0) end
			for i, one in ipairs(values.items((contents.read(room:text(0, size))))) do if i <= count then out[i] = values.text(one) end end
			told(out)
		end, function() told({}) end)
	end, face = function(index, told)
		ask({ index - 1 }, "face", OPEN_MS, function(numbers)
			local size = numbers[1] or 0
			if not (size > 0 and size <= MOST_SAID) then error(WRONG, 0) end
			local room = memory.Bytes(size)
			if not process:read(0, room) then error(WRONG, 0) end
			local face = M.face_of(room:text(0, size))
			glyphs, kept, asked_axes, asked_features = {}, 0, {}, {}
			told(face, nil)
		end, function(why) told(nil, why) end)
	end, set = function(axes, features)
		local is_axis, is_feature = false, false
		for tag, value in pairs(axes) do is_axis = is_axis or asked_axes[tag] ~= value end
		for tag in pairs(asked_axes) do is_axis = is_axis or axes[tag] == nil end
		for tag, value in pairs(features) do is_feature = is_feature or asked_features[tag] ~= value end
		for tag in pairs(asked_features) do is_feature = is_feature or features[tag] == nil end
		if not is_axis and not is_feature then return end
		asked_axes, asked_features = {}, {}
		tell_only({}, "usual")
		for tag, value in pairs(axes) do
			asked_axes[tag] = value
			tell_only({ math.floor(value * 65536 + 0.5) }, "axis " .. hex(tag))
		end
		for tag, value in pairs(features) do
			asked_features[tag] = value
			tell_only({ value }, "feature " .. hex(tag))
		end
	end, lay = function(text, size, width, told)
		if #text > MOST_TEXT then return told(nil, "the text is too long") end
		if text ~= told_text then
			told_text = text
			for at = 1, math.max(1, #text), PIECE do tell_only({ at == 1 and 1 or 0 }, "text " .. hex(text:sub(at, at + PIECE - 1))) end
		end
		ask({ math.floor(size * 64 + 0.5), math.floor(width * 64) }, "lay", TEXT_MS, function(numbers)
			local how_many, height, all_size = numbers[1] or -1, numbers[2] or -1, numbers[3] or -1
			if how_many < 0 or height < 0 or how_many * 3 > all_size then error(WRONG, 0) end
			local all, places = doubles(all_size), {} --: is(places, List(Number))
			for i = 0, how_many * 3 - 1 do places[i + 1] = finite(all:get(i), FARTHEST) end
			take_outlines(all, how_many * 3, all_size)
			told({ height = finite(height / 64, FARTHEST), glyphs = places }, nil)
			forget()
		end, function(why) told(nil, why) end)
	end, characters = function(first, most, told)
		ask({ first - 1, most }, "characters", TEXT_MS, function(numbers)
			local how_many, all_size = numbers[1] or -1, numbers[2] or -1
			if how_many < 1 or how_many > most or how_many * 2 > all_size then error(WRONG, 0) end
			local all, out = doubles(all_size), {} --: is(out, List(Character))
			for i = 0, how_many - 1 do
				local code = all:get(i * 2)
				if not (code >= 0 and code <= 0x10FFFF and code % 1 == 0) then error(WRONG, 0) end
				out[i + 1] = { code = code, glyph = finite(all:get(i * 2 + 1), FARTHEST) }
			end
			take_outlines(all, how_many * 2, all_size)
			told(out, nil)
			forget()
		end, function(why) told(nil, why) end)
	end, glyph = function(id) return glyphs[id] end, color = function(id, size, color, told)
		ask({ id, size, color }, "color", TEXT_MS, function(numbers)
			local w, h, left, top = numbers[1] or 0, numbers[2] or 0, numbers[3] or 0, numbers[4] or 0
			if w == 0 then return told(nil) end
			if not (w > 0 and h > 0 and w <= MOST_SIDE and h <= MOST_SIDE and math.abs(left) <= MOST_SIDE and math.abs(top) <= MOST_SIDE) then error(WRONG, 0) end
			local px = memory.UInt32s(w * h)
			if not process:read(0, px:bytes()) then error(WRONG, 0) end
			told({ image = { px = px, w = w, h = h }, left = left, top = top })
		end, function() told(nil) end)
	end, close = function()
		if is_closed then return end
		is_closed = true
		process:close()
		file:close()
	end }
	--: is(own, Font)
	return own
end
--: is_function(new_font, { Options, processes.Process, files.File, Number }, { Font })

function M.new(o)
	--: is(o, Options)
	local reader = { open = function(path, told)
		local file, why = o.files.open(path)
		if not file then return told(nil, why or "it can't be read") end
		local own = file
		local size = own:size()
		local work = { directory = o.root .. "/lua/", module = "font/work", libraries = { "harfbuzz" }, film = own, readable = {}, limits = { memory = MOST_MEMORY, file = MOST_FILE }, start_ms = START_MS }
		--: is(work, processes.Work)
		local process, cause = nil, nil --: is(process, Optional(processes.Process)); is(cause, Optional(String))
		if size then process, cause = o.start(work) end
		if not process then
			own:close()
			return told(nil, cause or "it can't be read")
		end
		local running = process
		running:ask({ size or 0 }, "open", OPEN_MS, function(answer, stops)
			--: is(answer, Optional(message.Message)); is(stops, Optional(String))
			local numbers = answer and answer.numbers
			local count = numbers and numbers[2] or 0
			if numbers and numbers[1] == 1 and count >= 1 and count <= MOST_FACES then return told(new_font(o, running, own, count), nil) end
			running:close()
			own:close()
			if not numbers then return told(nil, stops or "its reader failed") end
			told(nil, count == WOFF2 and "WOFF2 files aren't supported yet" or "it isn't a font file, or it's damaged")
		end)
	end }
	--: is(reader, Reader)
	return reader
end
--: is_function(M.new, { Options }, { Reader })

return M
