-- A font file's family and style as properties (finding.property), read from its name table alone, without the process that draws fonts: for the index, the search and the columns of
-- folders, which read many files. They are chosen as the font's own window chooses them (text.font_names): the typographic family before the family, English first.
--
--   properties.find_by({ memory }, others) -> a files.finding ReadProperties: font_family and font_style of files named as fonts, of a collection its first font; what `others` reads of the rest
--     TrueType, OpenType, collections and WOFF. Not WOFF2, whose tables are compressed as one, so that all of the file would be unpacked for a name
--   properties.names(bytes) -> the entries of a name table that say a family or a style: id, language ("en", "" or "x": another one), text
-- https://learn.microsoft.com/typography/opentype/spec/name, https://www.w3.org/TR/WOFF/
local file_finding = require("files.finding")
local files = require("files.file")
local font_names = require("text.font_names")
local inflate = require("inflate")
local kinds = require("files.kinds")
local memories = require("bind.memory")
local property = require("finding.property")
local results = require("results")

local M = {}

--: Tools = {
--:   memory = memories.Memory,
--: }
-- Where a table is in the file. packed: how many bytes it has there, if they are compressed.
--: Place = {
--:   at = Number,
--:   size = Number,
--:   packed = Optional(Number),
--: }

-- The names of one font, as text.font_names takes them from a face.
local Named = {}
Named.__index = Named
function Named:names() return self.all end
--: is_function(Named.names, { Named }, { List(font_names.Name) })
function Named:meta(_) return nil end
--: is_function(Named.meta, { Named, String }, { Optional(String) })
--: extends(Named, font_names.Face)

-- A font's table directory fits in this at up to 250 tables; a name table is read up to MOST_NAMES (bytes).
local HEAD, MOST_NAMES = 4096, 2 ^ 20
-- The ids of the names that say a family or a style.
local WANTED = { [1] = true, [2] = true, [16] = true, [17] = true, [21] = true }
--: is(WANTED, Map(Number, Boolean))

local function u16(s, o)
	--: is(s, String); is(o, Number)
	local high, low = s:byte(o + 1), s:byte(o + 2)
	return high and low and high * 256 + low or nil
end
--: is_function(u16, { String, Number }, { Optional(Number) })
local function u32(s, o)
	--: is(s, String); is(o, Number)
	local high, low = u16(s, o), u16(s, o + 2)
	return high and low and high * 65536 + low or nil
end
--: is_function(u32, { String, Number }, { Optional(Number) })

local function utf8_of(code)
	--: is(code, Number)
	local floor, char = math.floor, string.char
	if code < 0x80 then return char(code) end
	if code < 0x800 then return char(0xC0 + floor(code / 64), 0x80 + code % 64) end
	if code < 0x10000 then return char(0xE0 + floor(code / 4096), 0x80 + floor(code / 64) % 64, 0x80 + code % 64) end
	return char(0xF0 + floor(code / 262144), 0x80 + floor(code / 4096) % 64, 0x80 + floor(code / 64) % 64, 0x80 + code % 64)
end
--: is_function(utf8_of, { Number }, { String })

-- UTF-16, big-endian; nil: it isn't.
local function from_utf16(s)
	--: is(s, String)
	local out, i = {}, 0 --: is(out, List(String))
	while i + 2 <= #s do
		local unit = u16(s, i) or 0
		i = i + 2
		if unit >= 0xD800 and unit < 0xDC00 then
			local low = u16(s, i)
			if not low or low < 0xDC00 or low > 0xDFFF then return nil end
			i = i + 2
			unit = 0x10000 + (unit - 0xD800) * 1024 + (low - 0xDC00)
		elseif unit >= 0xDC00 and unit < 0xE000 then return nil end
		out[#out + 1] = utf8_of(unit)
	end
	return table.concat(out)
end
--: is_function(from_utf16, { String }, { Optional(String) })

function M.names(bytes)
	--: is(bytes, String)
	local out, count, texts_at = {}, u16(bytes, 2), u16(bytes, 4) --: is(out, List(font_names.Name))
	if not count or not texts_at then return out end
	for i = 0, count - 1 do
		local at = 6 + i * 12
		local platform, encoding, language, id, size, from = u16(bytes, at), u16(bytes, at + 2), u16(bytes, at + 4), u16(bytes, at + 6), u16(bytes, at + 8), u16(bytes, at + 10)
		if not platform or not encoding or not language or not id or not size or not from then break end
		if not WANTED[id] or texts_at + from + size > #bytes then continue end
		local raw, text, said = bytes:sub(texts_at + from + 1, texts_at + from + size), nil, "x" --: is(text, Optional(String))
		if platform == 0 or platform == 3 then
			text = from_utf16(raw)
			-- Windows: the primary language of the id is its low 10 bits, and 9 is English. Unicode: no language is said.
			said = platform == 0 and "" or language % 1024 == 9 and "en" or "x"
		elseif platform == 1 and encoding == 0 and not raw:find("[\128-\255]") then
			-- Macintosh Roman, as far as it's ASCII; language 0 is English.
			text, said = raw, language == 0 and "en" or "x"
		end
		if text and text ~= "" then out[#out + 1] = { id = id, language = said, text = text } end
	end
	return out
end
--: is_function(M.names, { String }, { List(font_names.Name) })

-- Where the name table of the font is whose table directory begins at `from` in `head`; entry: the size of an entry, and where in it the offset is and the sizes are.
local function place_in(head, from, count, entry, at_in, packed_in, size_in)
	--: is(head, String); is(from, Number); is(count, Number); is(entry, Number); is(at_in, Number); is(packed_in, Optional(Number)); is(size_in, Number)
	for i = 0, count - 1 do
		local one = from + i * entry
		if head:sub(one + 1, one + 4) == "name" then
			local at, size, packed = u32(head, one + at_in), u32(head, one + size_in), packed_in and u32(head, one + packed_in) or nil
			if not at or not size then return nil end
			local place = { at = at, size = size, packed = packed and packed < size and packed or nil } --: is(place, Place)
			return place
		end
	end
	return nil
end
--: is_function(place_in, { String, Number, Number, Number, Number, Optional(Number), Number }, { Optional(Place) })

function M.find_by(o, others)
	--: is(o, Tools); is(others, file_finding.ReadProperties)
	local inflater = inflate(o.memory)
	local function read(file, name, told)
		--: is(file, files.File); is(name, Optional(String)); is(told, results.Told(Optional(List(property.Property))))
		if not name or kinds.of(name) ~= "font" then return others.read(file, name, told) end
		local steps = results.steps()
		local nothing = results.done(nil) --: is(nothing, results.Result(Optional(List(property.Property))))
		-- Without them, the file can still be found by its name.
		local function part(from, count, next_)
			--: is(from, Number); is(count, Number); is(next_, Function({ String }, {}))
			steps.now(file.read_part({ from_byte = from, count_bytes = count }, function(got)
				if got.is == "failed" then return told(nothing) end
				if got.is ~= "done" then return told(got) end
				next_(got.value)
			end))
		end
		--: is_function(part, { Number, Number, Function({ String }, {}) }, {})
		local function tell(place)
			--: is(place, Optional(Place))
			if not place or (place.packed or place.size) > MOST_NAMES then return told(nothing) end
			part(place.at, place.packed or place.size, function(bytes)
				local whole = place.packed and inflater.decompress(bytes) or bytes
				if not whole or #whole ~= place.size then return told(nothing) end
				local all = M.names(whole)
				local families, style = font_names.names(setmetatable({ all = all }, Named), nil)
				local out, family = {}, families[1] --: is(out, List(property.Property))
				if family then out[#out + 1] = { is = "text", name = "font_family", text = family } end
				if style ~= "" then out[#out + 1] = { is = "text", name = "font_style", text = style } end
				told(results.done(#out > 0 and out or nil))
			end)
		end
		--: is_function(tell, { Optional(Place) }, {})
		local function tell_font(head, from)
			--: is(head, String); is(from, Number)
			tell(place_in(head, from + 12, u16(head, from + 4) or 0, 16, 8, nil, 12))
		end
		--: is_function(tell_font, { String, Number }, {})
		part(0, HEAD, function(head)
			local tag = head:sub(1, 4)
			if tag == "\0\1\0\0" or tag == "OTTO" or tag == "true" then return tell_font(head, 0) end
			if tag == "wOFF" then return tell(place_in(head, 44, u16(head, 12) or 0, 20, 4, 8, 12)) end
			local first = tag == "ttcf" and u32(head, 12) or nil
			if not first then return told(nothing) end
			part(first, HEAD, function(own) tell_font(own, 0) end)
		end)
		return steps.running
	end
	--: is(read, file_finding.ReadPropertiesOf)
	-- Has to change when `read` returns something else for the same file.
	local own = { version = others.version .. ", fonts 1", read = read } --: is(own, file_finding.ReadProperties)
	return own
end
--: is_function(M.find_by, { Tools, file_finding.ReadProperties }, { file_finding.ReadProperties })

return M
