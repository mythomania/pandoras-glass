-- Reads and draws a font file in a sandboxed process, with HarfBuzz and the program's own layout. font.font_reader sends the requests, and
-- validates all answers, because a malicious file may have taken over this process.
--
-- A request is a text with a command, and numbers. An answer is a list of numbers, and for some commands data at the start of the shared
-- memory. Faces and glyphs are numbered from 0. "doubles" is the number of doubles in the shared memory.
--   "open" file_size -> 1, face count; or 0, NO_FONT or FAILED
--   "face" index -> byte count of the JSON object that `described` writes. Selects the face for all other commands, with the defaults of
--     its axes and features.
--   "names" -> byte count of a JSON list with the names of the faces, or as many as can be read in SLICE_MS
--   "axis TAG" value * 65536, "feature TAG" value -> nothing. TAG is the tag in hexadecimal digits.
--   "usual" -> nothing. Resets all axes and features to their defaults.
--   "text TEXT" is_first -> nothing. TEXT is UTF-8 in hexadecimal digits. It's appended to the previous text, unless is_first is 1.
--   "lay" size, width -> glyph count, height, doubles. Lays out the text in lines that fit into the width, all in 64ths of a pixel. The
--     data is the ID of each glyph and the x and y of its origin, in pixels from the top left, then outlines.
--   "characters" first, count -> count, doubles. Lists characters of the face in the order of their code points: at least one, and as many
--     as can be read in SLICE_MS. The data is the code point and the glyph of each, then outlines.
--   "forget" -> nothing. Makes the process send all outlines again.
--   "color" glyph, size, color -> width, height, left, top; or 0 if it can't be drawn. Draws a glyph with colors at `size` pixels per em,
--     with the text color 0xAARRGGBB. The data is its premultiplied pixels. left and top are their position from the origin, with y
--     pointing up.
--
-- Outlines are only sent for glyphs that weren't sent since the last "face", "axis", "usual" or "forget". The data is the number of glyphs,
-- and for each its ID and the number of its contours, or COLORED; for each contour the number of its points; for each point x, y and its
-- kind, as in text.harfbuzz, in font units.
local brotli = require("brotli")
local child = require("sandboxed_process.child")
local c_harfbuzz = require("c.harfbuzz")
local font_file = require("text.font_file")
local font_names = require("text.font_names")
local fonts = require("text.fonts")
local harfbuzz = require("text.harfbuzz")
local inflate = require("inflate")
local json = require("web.json")
local layouts = require("text.layout")
local memories = require("bind.memory")
local outline = require("text.glyph_rasterizer")
local paint = require("text.color_glyphs")
local png = require("draw.png_decoder")
local samples = require("font.samples")
local tables_of = require("font.tables")
local woff = require("font.woff")
local woff2 = require("font.woff2")

--: System = child.ModulePlatform({ harfbuzz = c_harfbuzz.Library })
-- The selected face. list: A list with only this face, at the current axes and features, or nil until it's needed. tables: Those of the
-- file.
-- ranges: The first and last code point of each range. count: The number of characters. given: The glyphs whose outlines were sent.
--: Own = { index = Number, tables = font_file.Tables, face = fonts.Face, list = Optional(fonts.FontList), ranges = List(Number), count = Number, given = Set(Number) }
--: local Json = json.Json
--: extends(fonts.FontList, layouts.Fonts)

local NO_FONT, FAILED = 1, 2
local COLORED = -1
local SLICE_MS = 20
-- Limits against malicious files: the points of a glyph, the doubles of an answer, the bytes of a text and of a name, and the pixels of a
-- glyph's side.
local MOST_POINTS, MOST_DOUBLES, MOST_TEXT, MOST_NAME, MOST_SIDE = 2 ^ 17, 2 ^ 22, 2 ^ 14, 2 ^ 14, 1024
-- The largest compressed file, in bytes, because it has to be read as a whole.
local MOST_PACKED = 2 ^ 27
-- RFC 7932, appendix A.
local BROTLI_DICTIONARY_SIZE = 122784
local NAME = "font"

-- The name IDs of the texts in the description.
local SHOWN = { version = 5, manufacturer = 8, designer = 9, description = 10, license = 13, license_url = 14, copyright = 0 }
--: is(SHOWN, Map(String, Number))

-- Font files in memory (InMemory), and the input file of the process (Film).
local InMemory = {}
InMemory.__index = InMemory
function InMemory:bytes(from, count)
	--: is(from, Number); is(count, Number)
	local view = self.view
	if from >= view:size() then return view:view(0, 0), nil end
	return view:view(from, math.min(count, view:size() - from)), nil
end
function InMemory:size() return self.view:size(), nil end
function InMemory:close() end
--: extends(InMemory, font_file.File)
local function in_memory(view)
	--: is(view, memories.View)
	--: returns(font_file.File)
	return setmetatable({ view = view }, InMemory)
end

local Film = {}
Film.__index = Film
function Film:bytes(from, count)
	--: is(from, Number); is(count, Number)
	local wanted, got = math.max(0, math.min(count, self.count - from)), 0
	local room = self.memory.Bytes(wanted)
	while got < wanted do
		local more = self.film.read(from + got, room:subarray(got, wanted - got))
		if not more or more == 0 then break end
		got = got + more
	end
	return room:view(0, got), nil
end
function Film:size() return self.count, nil end
function Film:close() end
--: extends(Film, font_file.File)
local function of_film(memory, film, size)
	--: is(memory, memories.Memory); is(film, child.InputFile); is(size, Number)
	--: returns(font_file.File)
	return setmetatable({ memory = memory, film = film, count = size }, Film)
end

local function work(sys)
	--: is(sys, System)
	--: returns(child.PrepareRequestHandler)
	local memory, shared_memory = sys.memory, sys.shared_memory
	local hb, inflater = harfbuzz(sys.libraries.harfbuzz, memory), inflate(memory)
	local outlines = outline(memory)
	local painter = paint(memory, outlines, png(memory, inflater))
	local file = nil --: is(file, Optional(font_file.File))
	local faces, all_fonts = {}, nil --: is(faces, List(font_file.Tables))
	local own = nil --: is(own, Optional(Own))
	local axes, features, sample = {}, {}, "" --: is(axes, Map(String, Number)); is(features, Map(String, Number)); is(sample, String)


	local function new_fonts()
		return fonts({ hb = hb, files = { open = function() return file, nil end }, locale = "en", system = nil, home_folder_path = nil })
	end

	local function write(numbers)
		--: is(numbers, List(Number))
		--: returns()
		local room = memory.Doubles(math.max(1, #numbers))
		for i, value in ipairs(numbers) do room:set(i - 1, value) end
		if #numbers > 0 and not shared_memory.write(0, room:subarray(0, #numbers):bytes()) then error("the shared memory can't be written", 0) end
	end

	local function now()
		--: returns(Own)
		local one = own
		if not one then error("no face is open", 0) end
		return one
	end
	-- The face with the axes and features that it has now.
	local function list_of(one)
		--: is(one, Own)
		--: returns(fonts.FontList)
		local known, made = one.list, all_fonts
		if known then return known end
		if not made then error("no face is open", 0) end
		local face = made.face(NAME, one.index, next(axes) and axes or nil, nil, next(features) and features or nil)
		if not face then error("the face can't be read", 0) end
		one.face = face
		local list = made.list({ face }, { system = false, primary = nil, last_resort_face = nil, weight = nil, user_selected_faces = nil, families = nil })
		one.list = list
		return list
	end

	local function add_outlines(out, one, glyphs)
		--: is(out, List(Number)); is(one, Own); is(glyphs, List(Number))
		--: returns()
		local face, font = one.face, one.face.font
		out[#out + 1] = 0
		local at, count = #out, 0
		for _, gid in ipairs(glyphs) do
			if not one.given[gid] and #out < MOST_DOUBLES then
				one.given[gid], count = true, count + 1
				out[#out + 1] = gid
				if face.color and font:color_kind(gid) then
					out[#out + 1] = COLORED
				else
					local contours, points = font:outline(gid) or {}, 0
					for _, contour in ipairs(contours) do points = points + #contour end
					if points > MOST_POINTS then contours = {} end
					out[#out + 1] = #contours
					for _, contour in ipairs(contours) do
						out[#out + 1] = #contour
						for _, point in ipairs(contour) do out[#out + 1], out[#out + 2], out[#out + 3] = point[1], point[2], point[3] end
					end
				end
			end
		end
		out[at] = count
	end

	-- family, style, version and so on as SHOWN has them; glyphs, units, ascender, descender, characters: how many. ranges: first and last
	-- code point of each. sample, letters: of font.samples
	-- axes: { tag, name, min, default, max, is_hidden }. styles: { name, axes: value by tag }. features: { tag, name }. In English where
	-- the font has that
	local function described(one)
		--: is(one, Own)
		--: returns(String)
		local hb_face, names, by_id = one.face.hb, one.face.hb:names(), {} --: is(by_id, Map(Number, String))
		for _, name in ipairs(names) do
			local is_english = name.language == "" or name.language:find("^en") ~= nil
			if name.text ~= "" and (is_english or not by_id[name.id]) then by_id[name.id] = name.text:sub(1, MOST_NAME) end
		end
		local function text(value)
			--: is(value, String)
			--: returns(String)
			return json.is_utf8(value) and value or value:gsub("[\128-\255]", "?")
		end
		local families, style, languages = font_names.names(hb_face, hb_face:table("OS/2"))
		local out = { family = text(families[1] or ""), style = text(style), glyphs = hb_face.glyph_count, units = one.face.units, ascender = one.face.ascender, descender = one.face.descender, characters = one.count, is_incomplete = false }
		--: is(out, Map(String, Json))
		for key, id in pairs(SHOWN) do
			local value = by_id[id]
			if value then out[key] = text(value) end
		end
		local there = file and file:size() or 0
		for _, table_of in pairs(one.tables) do if table_of.file_offset + table_of.size > there then out.is_incomplete = true end end
		local ranges, all_axes, styles, all_features = {}, {}, {}, {} --: is(ranges, List(Json)); is(all_axes, List(Json)); is(styles, List(Json)); is(all_features, List(Json))
		for i, value in ipairs(one.ranges) do ranges[i] = value end
		local fvar = one.tables.fvar and one.tables.fvar:read_all_bytes()
		local varied = fvar and tables_of.read_variations(fvar) or { axes = {}, styles = {} } --: is(varied, tables_of.Variations)
		for i, axis in ipairs(hb_face:axes()) do
			local more = varied.axes[i]
			all_axes[#all_axes + 1] = { discriminator = "object", fields = { tag = text(axis.tag), name = text(more and by_id[more.name] or ""), min = axis.min, default = axis.default, max = axis.max, is_hidden = more ~= nil and more.is_hidden } }
		end
		for _, named in ipairs(varied.styles) do
			local values = {} --: is(values, Map(String, Json))
			for i, value in ipairs(named.values) do
				local axis = varied.axes[i]
				if axis then values[text(axis.tag)] = value end
			end
			styles[#styles + 1] = { discriminator = "object", fields = { name = text(by_id[named.name] or ""), axes = { discriminator = "object", fields = values } } }
		end
		local lists = {} --: is(lists, List(memories.View))
		for _, tag in ipairs({ "GSUB", "GPOS" }) do
			local found = one.tables[tag]
			local view = found and found:read_all_bytes()
			if view then lists[#lists + 1] = view end
		end
		for _, feature in ipairs(tables_of.list_features(lists)) do
			all_features[#all_features + 1] = { discriminator = "object", fields = { tag = text(feature.tag), name = text(feature.name and by_id[feature.name] or "") } }
		end
		out.ranges, out.axes, out.styles, out.features = { discriminator = "list", items = ranges }, { discriminator = "list", items = all_axes }, { discriminator = "list", items = styles }, { discriminator = "list", items = all_features }
		out.sample, out.letters = samples.get_sample_text(one.ranges, languages), samples.get_sample_letters(one.ranges, languages)
		return json.serialize({ discriminator = "object", fields = out })
	end

	local function bytes_of(hex)
		--: is(hex, String)
		--: returns(String)
		if hex:find("[^%x]") or #hex % 2 ~= 0 then error("nobody asks that", 0) end
		local out = {} --: is(out, List(String))
		for i = 1, #hex, 2 do out[#out + 1] = string.char(tonumber(hex:sub(i, i + 1), 16) or 0) end
		return table.concat(out)
	end

	-- Brotli's, from the first readable file.
	local function dictionary()
		--: returns(Optional(String))
		local packed = sys.readable_files[1]
		if not packed then return nil end
		local room = memory.Bytes(packed.size)
		return packed.read(0, room) == packed.size and (inflater.decompress(room:text(0, packed.size), BROTLI_DICTIONARY_SIZE)) or nil
	end

	local function load(size)
		--: is(size, Number)
		--: returns(Number)
		local film = sys.input_file
		if not film then return NO_FONT end
		local whole = of_film(memory, film, size)
		local head = whole:bytes(0, 4)
		local tag = head and head:size() == 4 and head:text(0, 4) or ""
		if tag == "wOFF" or tag == "wOF2" then
			if size > MOST_PACKED then return FAILED end
			local bytes = whole:bytes(0, size)
			if not bytes or bytes:size() ~= size then return FAILED end
			local unpacked = tag == "wOFF" and woff.unpack_woff(bytes, inflater) or tag == "wOF2" and woff2.unpack_woff2(bytes, brotli(memory, dictionary), memory) or nil
			if not unpacked then return FAILED end
			whole = in_memory(memory.view(unpacked))
		end
		file, faces = whole, font_file.faces(whole)
		if #faces == 0 then return NO_FONT end
		all_fonts = new_fonts()
		return 0
	end

	local asked = {} --: is(asked, Map(String, Function({ List(Number), String }, { List(Number) })))
	asked.open = function(numbers)
		local why = load(numbers[1] or 0)
		if why ~= 0 then return { 0, why } end
		return { 1, #faces }
	end
	asked.face = function(numbers)
		local index, made = numbers[1] or 0, all_fonts
		local tables = faces[index + 1]
		if not made or not tables then error("there is no such face", 0) end
		local face, why = made.face(NAME, index)
		if not face then error(why or "the face can't be read", 0) end
		local ranges, count = face.hb:unicodes(), 0
		for i = 1, #ranges, 2 do count = count + (ranges[i + 1] or 0) - (ranges[i] or 0) + 1 end
		axes, features = {}, {}
		local one = { index = index, tables = tables, face = face, list = nil, ranges = ranges, count = count, given = {} } --: is(one, Own)
		own = one
		local text = described(one)
		local room = memory.Bytes(#text)
		room:write_string(0, text)
		if not shared_memory.write(0, room) then error("the shared memory can't be written", 0) end
		return { #text }
	end
	asked.names = function()
		local made, ends, out = all_fonts, sys.now_ms() + SLICE_MS, {} --: is(out, List(Json))
		if not made then error("no file is open", 0) end
		for i = 1, #faces do
			local face = made.face(NAME, i - 1)
			local name = face and made.name(face) or ""
			out[i] = json.is_utf8(name) and name or ""
			if sys.now_ms() >= ends then break end
		end
		local text = json.serialize({ discriminator = "list", items = out })
		local room = memory.Bytes(#text)
		room:write_string(0, text)
		if not shared_memory.write(0, room) then error("the shared memory can't be written", 0) end
		return { #text }
	end
	local function changed(is_outline)
		--: is(is_outline, Boolean)
		--: returns()
		local one = now()
		one.list = nil
		if is_outline then one.given = {} end
	end
	asked.axis = function(numbers, hex)
		axes[bytes_of(hex)] = (numbers[1] or 0) / 65536
		changed(true)
		return {}
	end
	asked.feature = function(numbers, hex)
		features[bytes_of(hex)] = numbers[1] or 0
		changed(false)
		return {}
	end
	asked.usual = function()
		axes, features = {}, {}
		changed(true)
		return {}
	end
	asked.forget = function()
		now().given = {}
		return {}
	end
	asked.text = function(numbers, hex)
		sample = (numbers[1] == 1 and "" or sample) .. bytes_of(hex)
		if #sample > MOST_TEXT then error("the text is too long", 0) end
		return {}
	end
	asked.lay = function(numbers)
		local one, size, width = now(), (numbers[1] or 0) / 64, (numbers[2] or 0) / 64
		if not (size > 0 and width > 0) then error("nobody asks that", 0) end
		local layout = layouts.new(sample, { fonts = list_of(one), size = size, align = "start" })
		layout:set_width(width)
		local out, glyphs, count = {}, {}, 0 --: is(out, List(Number)); is(glyphs, List(Number))
		for _, line in ipairs(layout.lines) do
			for _, run in ipairs(line.glyph_runs) do
				local pen = line.x + run.x
				for _, glyph in ipairs(run.glyphs) do
					local shift = glyph.shift
					count = count + 1
					glyphs[count] = glyph.gid
					out[#out + 1], out[#out + 2], out[#out + 3] = glyph.gid, pen + (shift and shift.x or 0), line.baseline + (shift and shift.y or 0)
					pen = pen + glyph.adv
				end
			end
		end
		add_outlines(out, one, glyphs)
		write(out)
		return { count, math.ceil(layout.height * 64), #out }
	end
	asked.characters = function(numbers)
		local one, first, wanted = now(), numbers[1] or 0, numbers[2] or 0
		list_of(one)
		local font, ends = one.face.font, sys.now_ms() + SLICE_MS
		local out, glyphs, passed = {}, {}, 0 --: is(out, List(Number)); is(glyphs, List(Number))
		for i = 1, #one.ranges, 2 do
			local from, to = one.ranges[i] or 0, one.ranges[i + 1] or -1
			for code = from + math.max(0, first - passed), to do
				if #glyphs >= wanted or #glyphs > 0 and sys.now_ms() >= ends then break end
				local gid = font:glyph(code) or 0
				glyphs[#glyphs + 1] = gid
				out[#out + 1], out[#out + 2] = code, gid
			end
			passed = passed + to - from + 1
			if #glyphs >= wanted then break end
		end
		add_outlines(out, one, glyphs)
		write(out)
		return { #glyphs, #out }
	end
	asked.color = function(numbers)
		local one, gid, size, color = now(), numbers[1] or 0, numbers[2] or 0, numbers[3] or 0
		if size < 1 or size > MOST_SIDE then error("nobody asks that", 0) end
		local extents = one.face.font:glyph_extents(gid)
		-- As text.color_glyphs makes room for it.
		local scale = size / one.face.units
		if extents and (math.abs(extents.width) * scale > MOST_SIDE * 4 or math.abs(extents.height) * scale > MOST_SIDE * 4) then return { 0 } end
		local image = painter.glyph(one.face, gid, size, 0, color)
		local pixels = image and image.px
		if not image or not pixels or image.w == 0 or image.h == 0 then return { 0 } end
		if not shared_memory.write(0, pixels:bytes()) then error("the shared memory can't be written", 0) end
		return { image.w, image.h, image.left, image.top }
	end

	local function prepare()
		-- LuaJIT makes the memory that C calls it through with the first such function, which a locked process can't. No glyph is drawn.
		local font = hb.font(hb.face_from_tables({}), 1000)
		font:outline(0)
		font:paint(0, 0)
		return function(numbers, text)
			--: is(numbers, List(Number)); is(text, String)
			local word, rest = text:match("^(%l+) ?(.*)$")
			local answer = asked[word or ""]
			if not answer then error("nobody asks that", 0) end
			return answer(numbers, rest or ""), ""
		end
	end
	--: is(prepare, child.PrepareRequestHandler)
	return prepare
end
return work
