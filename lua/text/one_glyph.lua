-- The outline or bitmap of one glyph as tables of a font that has no other.
-- The tables that hold all glyphs make up nearly all of a large font (29 of
-- 31 MB in Noto Sans CJK), and a text needs few of them.
--
--   one_glyph(tables) -> glyph, or nil when this font has to be read whole;
--     tables: of a face (text.font_file)
--   glyph(gid) -> tables, { [tag] = bytes }, of a font whose glyph 0 is gid;
--     nil when that glyph needs more than is read here
--
-- HarfBuzz then reads these tables like those of any font, with all of its
-- checks. The formats: OpenType's glyf, loca, gvar, CBLC and CBDT chapters,
-- CFF2 (OpenType) and CFF (Adobe Technical Note #5176).
local font_file = require("text.font_file")

local floor = math.floor
local char, concat = string.char, table.concat
local number = font_file.read_big_endian_number

--: local Table = font_file.FontTable
--: local Tables = font_file.FontTablesByTag
--: Bytes = Map(String, String)
-- Adds a glyph's tables to out. False when it can't.
--: Reader = Function({ Number, Bytes }, { Boolean })

local function u16(v) return char(floor(v / 256) % 256, v % 256) end
local function u32(v) return u16(floor(v / 65536)) .. u16(v % 65536) end

-- The number of `size` bytes at offset o of a table.
local function read(t, o, size)
	--: is(t, Table)
	--: returns(Optional(Number))
	local bytes = t:read_range(o, size)
	return bytes and number(bytes, 0, size)
end

-- Two numbers of `size` bytes that follow each other.
local function read_pair(t, o, size)
	--: is(t, Table)
	local bytes = t:read_range(o, 2 * size)
	if not bytes then return nil end
	return number(bytes, 0, size), number(bytes, size, size)
end

local function text(t, from, count)
	--: is(t, Table)
	--: returns(Optional(String))
	local bytes = t:read_range(from, count)
	return bytes and bytes:text(0, count)
end

-- glyf ------------------------------------------------------------------------

-- Bits of a component's flags.
local WORDS, SCALE, MORE, TWO_SCALES, MATRIX = 0x1, 0x8, 0x20, 0x40, 0x80
-- Glyphs that one may be made of.
local MOST_PARTS = 64

local function has(flags, bit) return floor(flags / bit) % 2 == 1 end

-- An outline whose components are renumbered with id_of(gid), or nil when it
-- ends early.
local function renumbered(outline, id_of)
	--: is(outline, String)
	--: is(id_of, Function({ Number }, { Number }))
	--: returns(Optional(String))
	local high = outline:byte(1)
	if not high or high < 128 then return outline end -- not a composite
	local parts, at, done = {}, 11, 1
	while true do
		local f1, f2, g1, g2 = outline:byte(at, at + 3)
		if not (f1 and f2 and g1 and g2) then return nil end
		local flags = f1 * 256 + f2
		parts[#parts + 1] = outline:sub(done, at + 1) .. u16(id_of(g1 * 256 + g2))
		done = at + 4
		if not has(flags, MORE) then break end
		at = done + (has(flags, WORDS) and 4 or 2)
			+ (has(flags, SCALE) and 2 or has(flags, TWO_SCALES) and 4 or has(flags, MATRIX) and 8 or 0)
	end
	parts[#parts + 1] = outline:sub(done)
	return concat(parts)
end

-- Items that follow each other, and their offsets, one more than there are items.
local function packed(items)
	--: is(items, List(String))
	--: returns(String, String)
	local offsets, at = { u32(0) }, 0
	for _, item in ipairs(items) do
		at = at + #item
		offsets[#offsets + 1] = u32(at)
	end
	return concat(items), concat(offsets)
end

local function glyf_reader(tables, count)
	--: is(tables, Tables)
	--: is(count, Number)
	--: returns(Optional(Reader))
	local glyf, loca, head, hhea, hmtx = tables.glyf, tables.loca, tables.head, tables.hhea, tables.hmtx
	if not (glyf and loca and head and hhea and hmtx) then return nil end
	local head_bytes, hhea_bytes = text(head, 0, 54), text(hhea, 0, 36)
	local format, metrics = read(head, 50, 2), read(hhea, 34, 2)
	if not (head_bytes and hhea_bytes and format and metrics) or metrics == 0 then return nil end
	local size = format == 0 and 2 or 4
	if loca.size < (count + 1) * size then return nil end

	-- The deltas of its points.
	local gvar = tables.gvar
	local axes, shared, shared_count, long, first = 0, "", 0, false, 0
	if gvar then
		local gvar_head = gvar:read_range(0, 20)
		if not gvar_head then return nil end
		axes, shared_count = number(gvar_head, 4, 2) or 0, number(gvar_head, 6, 2) or 0
		local tuples = text(gvar, number(gvar_head, 8, 4) or 0, shared_count * axes * 2)
		if number(gvar_head, 0, 2) ~= 1 or number(gvar_head, 12, 2) ~= count or not tuples then return nil end
		shared, long, first = tuples, has(number(gvar_head, 14, 2) or 0, 1), number(gvar_head, 16, 4) or 0
	end

	-- What lies between two offsets of a table; "" where there's nothing.
	local function item(t, from, to, base)
		--: is(t, Table)
		--: returns(Optional(String))
		if from >= to or base + to > t.size then return "" end
		return text(t, base + from, to - from)
	end

	return function(gid, out)
		--: is(out, Bytes)
		if gid >= count then return false end
		-- Glyph i of the new font is ids[i + 1] of this one.
		local ids, index = { gid }, { [gid] = 0 }
		local function id_of(part)
			local id = index[part]
			if not id then
				id = #ids
				ids[id + 1], index[part] = part, id
			end
			return id
		end
		local outlines, widths, deltas = {}, {}, {}
		local i = 1
		while true do
			local id = ids[i]
			if not id then break end
			if i > MOST_PARTS or id >= count then return false end
			local from, to = read_pair(loca, id * size, size)
			if not from or not to then return false end
			local scale = size == 2 and 2 or 1
			local whole = item(glyf, from * scale, to * scale, 0)
			local outline = whole and renumbered(whole, id_of)
			if not outline then return false end
			outlines[i] = outline
			-- A glyph after the last width has that, and a side bearing of its own.
			local width = text(hmtx, 4 * math.min(id, metrics - 1), 4)
			if width and id >= metrics then
				local bearing = text(hmtx, 4 * metrics + 2 * (id - metrics), 2)
				width = bearing and width:sub(1, 2) .. bearing
			end
			if not width then return false end
			widths[i] = width
			if gvar then
				local bytes = long and 4 or 2
				local start, stop = read_pair(gvar, 20 + id * bytes, bytes)
				if not start or not stop then return false end
				local delta = item(gvar, start * (long and 1 or 2), stop * (long and 1 or 2), first)
				if not delta then return false end
				deltas[i] = delta
			end
			i = i + 1
		end
		out.glyf, out.loca = packed(outlines)
		-- HarfBuzz takes an empty table for a missing one.
		if out.glyf == "" then out.glyf = "\0" end
		out.head = head_bytes:sub(1, 50) .. u16(1) .. head_bytes:sub(53)
		out.hhea = hhea_bytes:sub(1, 34) .. u16(#ids)
		out.hmtx = concat(widths)
		if gvar then
			local data, offsets = packed(deltas)
			local after = 20 + #offsets
			out.gvar = concat({ u16(1), u16(0), u16(axes), u16(shared_count), u32(after), u16(#ids), u16(1),
				u32(after + #shared), offsets, shared, data })
		end
		out.maxp = u16(#ids)
		return true
	end
end

-- CFF and CFF2 ----------------------------------------------------------------

-- Operators of dictionaries: those of two bytes are 256 + the second.
local CHARSTRINGS, PRIVATE, SUBRS, VSINDEX, BLEND, VSTORE = 17, 18, 19, 22, 23, 24
local CHARSTRING_TYPE, FD_ARRAY, FD_SELECT = 256 + 6, 256 + 36, 256 + 37

-- The numbers before each operator of a dictionary, or nil when it isn't one.
-- Real numbers and what is blended from masters are nil in the list.
local function dictionary(bytes)
	--: is(bytes, String)
	--: returns(Optional(Map(Number, Map(Number, Number))))
	local found, list, count = {}, {}, 0
	--: is(found, Map(Number, Map(Number, Number)))
	--: is(list, Map(Number, Number))
	local at = 1
	while at <= #bytes do
		local b, b1, b2, b3, b4 = bytes:byte(at, at + 4)
		if not b then return nil end
		if b == BLEND then
			list, count = {}, 0
			at = at + 1
		elseif b <= 27 then
			if b == 12 then
				if not b1 then return nil end
				b, at = 256 + b1, at + 1
			end
			found[b] = list
			list, count = {}, 0
			at = at + 1
		elseif b == 30 then
			-- Digits of four bits each, up to one of 15.
			local last = bytes:find("[\15\31\47\63\79\95\111\127\143\159\175\191\207\223\239\240-\255]", at + 1)
			if not last then return nil end
			count, at = count + 1, last + 1
		else
			local value, length
			if b == 28 and b1 and b2 then
				value, length = b1 * 256 + b2, 3
				if value >= 32768 then value = value - 65536 end
			elseif b == 29 and b1 and b2 and b3 and b4 then
				value, length = ((b1 * 256 + b2) * 256 + b3) * 256 + b4, 5
				if value >= 2 ^ 31 then value = value - 2 ^ 32 end
			elseif b >= 32 and b <= 246 then
				value, length = b - 139, 1
			elseif b >= 247 and b <= 250 and b1 then
				value, length = (b - 247) * 256 + b1 + 108, 2
			elseif b >= 251 and b <= 254 and b1 then
				value, length = -(b - 251) * 256 - b1 - 108, 2
			else
				return nil
			end
			count = count + 1
			list[count] = value
			at = at + length
		end
	end
	return found
end

-- A number of a dictionary, always in five bytes.
local function integer(value) return char(29) .. u32(value) end

-- An INDEX: a list of items of bytes. count_size: 2 in CFF, 4 in CFF2.
--: Index = { at = Number, count = Number, offset_size = Number, offsets = Number, data = Number, finish = Number }
local function read_index(t, at, count_size)
	--: is(t, Table)
	--: is(at, Number); is(count_size, Number)
	--: returns(Optional(Index))
	local count = read(t, at, count_size)
	if not count then return nil end
	local offsets = at + count_size + 1
	if count == 0 then
		return { at = at, count = 0, offset_size = 1, offsets = offsets, data = offsets, finish = at + count_size }
	end
	local size = read(t, at + count_size, 1)
	if not size or size < 1 or size > 4 then return nil end
	-- Offsets count from the byte before the items.
	local data = offsets + (count + 1) * size - 1
	local last = read(t, offsets + count * size, size)
	if not last then return nil end
	return { at = at, count = count, offset_size = size, offsets = offsets, data = data, finish = data + last }
end

local function index_item(t, index, i)
	--: is(t, Table)
	--: is(index, Index)
	--: returns(Optional(String))
	if i >= index.count then return nil end
	local from, to = read_pair(t, index.offsets + i * index.offset_size, index.offset_size)
	if not from or not to or from < 1 or from > to then return nil end
	return text(t, index.data + from, to - from)
end

-- An INDEX of one item.
local function index_of(item, count_size)
	--: is(item, String)
	--: returns(String)
	return (count_size == 4 and u32(1) or u16(1)) .. char(4) .. u32(1) .. u32(#item + 1) .. item
end

-- fd(gid) -> which font dictionary has the subroutines of a glyph.
local function fd_select(t, at, count)
	--: is(t, Table)
	--: is(at, Number); is(count, Number)
	--: returns(Optional(Function({ Number }, { Optional(Number) })))
	local format = read(t, at, 1)
	if format == 0 then
		return function(gid) return read(t, at + 1 + gid, 1) end
	elseif format ~= 3 then
		return nil
	end
	local ranges = read(t, at + 1, 2)
	local bytes = ranges and ranges > 0 and t:read_range(at + 3, 3 * ranges + 2)
	if not ranges or not bytes or number(bytes, 0, 2) ~= 0 or number(bytes, 3 * ranges, 2) ~= count then return nil end
	return function(gid)
		local lo, hi = 0, ranges - 1
		while lo < hi do
			local middle = floor((lo + hi + 1) / 2)
			if (number(bytes, 3 * middle, 2) or 0) <= gid then lo = middle else hi = middle - 1 end
		end
		return number(bytes, 3 * lo + 2, 1)
	end
end

-- The private dictionary that font dictionary `font` names, with its
-- subroutines after it, as they are found from there.
local function private_of(t, font, count_size)
	--: is(t, Table)
	--: is(font, Map(Number, Map(Number, Number)))
	local place = font[PRIVATE]
	local size, at = place and place[1], place and place[2]
	if not size or not at then return nil end
	local bytes = text(t, at, size)
	local private = bytes and dictionary(bytes)
	if not private then return nil end
	local out = ""
	local vsindex, subrs = private[VSINDEX], private[SUBRS]
	if vsindex then
		local which = vsindex[1]
		if not which then return nil end
		out = integer(which) .. char(VSINDEX)
	end
	if not subrs then return out, "" end
	local offset = subrs[1]
	local index = offset and read_index(t, at + offset, count_size)
	local routines = index and text(t, index.at, index.finish - index.at)
	if not routines then return nil end
	return out .. integer(#out + 6) .. char(SUBRS), routines
end

-- More bytes of subroutines than this aren't worth copying for each glyph.
local MOST_ROUTINES = 65536

-- Font dictionaries hold little but their subroutines, so what comes before
-- the glyph is made once for each.
local function cff_reader(t, count, is_2)
	--: is(t, Table)
	--: is(is_2, Boolean)
	--: is(count, Number)
	--: returns(Optional(Reader))
	local count_size = is_2 and 4 or 2
	local header = read(t, 2, 1)
	if not header or read(t, 0, 1) ~= (is_2 and 2 or 1) then return nil end
	local top_bytes, globals_at
	if is_2 then
		local size = read(t, 3, 2)
		if not size then return nil end
		top_bytes, globals_at = text(t, header, size), header + size
	else
		local names = read_index(t, header, 2)
		local tops = names and read_index(t, names.finish, 2)
		local strings = tops and read_index(t, tops.finish, 2)
		if not tops or not strings then return nil end
		top_bytes, globals_at = index_item(t, tops, 0), strings.finish
	end
	local top = top_bytes and dictionary(top_bytes)
	local globals_index = read_index(t, globals_at, count_size)
	local globals = globals_index and text(t, globals_index.at, globals_index.finish - globals_index.at)
	if not top or not globals or #globals > MOST_ROUTINES then return nil end
	local strings_at = top[CHARSTRINGS]
	local glyphs = strings_at and strings_at[1] and read_index(t, strings_at[1], count_size)
	if not glyphs or glyphs.count ~= count or top[CHARSTRING_TYPE] then return nil end

	local variations = ""
	local store = top[VSTORE]
	if store then
		local at = store[1]
		local size = at and read(t, at, 2)
		local bytes = at and size and text(t, at, size + 2)
		if not bytes then return nil end
		variations = bytes
	end

	local array, select = top[FD_ARRAY], top[FD_SELECT]
	local fonts = array and array[1] and read_index(t, array[1], count_size)
	local fd = select and select[1] and fd_select(t, select[1], count)
	if (array and not fonts) or (select and not fd) or (is_2 and not fonts) then return nil end

	local function make_start(which)
		--: is(which, Number)
		--: returns(Optional(String))
		local font = top
		if fonts then
			local bytes = index_item(t, fonts, which)
			local own = bytes and dictionary(bytes)
			if not own then return nil end
			font = own
		end
		local private, routines = private_of(t, font, count_size)
		if not private or not routines or #routines > MOST_ROUTINES then return nil end
		if is_2 then
			-- Header, top dictionary, global subroutines, variation store, font dictionary, private one, its subroutines.
			local top_size = 6 + 7 + (store and 6 or 0)
			local store_at = 5 + top_size + #globals
			local fonts_at = store_at + #variations
			local private_at = fonts_at + #index_of(integer(0) .. integer(0) .. char(PRIVATE), 4)
			local glyphs_at = private_at + #private + #routines
			return concat({ char(2, 0, 5), u16(top_size), integer(glyphs_at), char(CHARSTRINGS),
				integer(fonts_at), char(12, FD_ARRAY - 256), store and integer(store_at) .. char(VSTORE) or "", globals, variations,
				index_of(integer(#private) .. integer(private_at) .. char(PRIVATE), 4), private, routines })
		end
		-- Header, names, top dictionary, strings, global subroutines, private dictionary, its subroutines. One without
		-- font dictionaries of its own, whichever it was.
		local names, no_strings = index_of("A", 2), u16(0)
		local private_at = 4 + #names + #index_of(integer(0) .. integer(0) .. integer(0) .. char(0, 0), 2) + #no_strings + #globals
		local glyphs_at = private_at + #private + #routines
		return concat({ char(1, 0, 4, 4), names,
			index_of(integer(glyphs_at) .. char(CHARSTRINGS) .. integer(#private) .. integer(private_at) .. char(PRIVATE), 2),
			no_strings, globals, private, routines })
	end

	local starts = {}
	--: is(starts, Map(Number, String))
	return function(gid, out)
		--: is(out, Bytes)
		local which = 0
		if fd then
			local found = fd(gid)
			if not found then return false end
			which = found
		end
		local glyph = index_item(t, glyphs, gid)
		local start = starts[which] or make_start(which)
		if not glyph or not start then return false end
		starts[which] = start
		out[is_2 and "CFF2" or "CFF "] = start .. index_of(glyph, count_size)
		out.maxp = u16(1)
		return true
	end
end

-- CBLC and CBDT ----------------------------------------------------------------

-- Bytes that describe a size of the bitmaps.
local STRIKE = 48

local function bitmap_reader(cblc, cbdt)
	--: is(cblc, Table)
	--: is(cbdt, Table)
	--: returns(Optional(Reader))
	local index = cblc:read_all_bytes()
	local head = text(cbdt, 0, 4)
	local strikes = index and number(index, 4, 4)
	if not index or not head or not strikes or 8 + strikes * STRIKE > index:size() then return nil end

	-- What CBLC says of a glyph in the strike at `at`: { format of the index, of the image, place, size, metrics }
	-- or nil when the strike doesn't have it.
	--: Place = { format = Number, image = Number, at = Number, size = Number, metrics = String }
	local function find(at, gid)
		--: is(at, Number); is(gid, Number)
		--: returns(Optional(Place), Optional(Boolean))
		local array, count = number(index, at, 4) or 0, number(index, at + 8, 4) or 0
		for i = 0, count - 1 do
			local first, last = number(index, array + 8 * i, 2), number(index, array + 8 * i + 2, 2)
			local offset = number(index, array + 8 * i + 4, 4)
			if not (first and last and offset) then return nil, true end
			if gid >= first and gid <= last then
				local sub = array + offset
				local format, image, base = number(index, sub, 2), number(index, sub + 2, 2), number(index, sub + 4, 4)
				if not (format and image and base) then return nil, true end
				local k = gid - first
				if format == 1 or format == 3 then
					local size = format == 1 and 4 or 2
					local from, to = number(index, sub + 8 + k * size, size), number(index, sub + 8 + (k + 1) * size, size)
					if not (from and to) then return nil, true end
					if to <= from then return nil end
					return { format = 1, image = image, at = base + from, size = to - from, metrics = "" }
				elseif format == 2 and sub + 20 <= index:size() then
					local size = number(index, sub + 8, 4) or 0
					return { format = 2, image = image, at = base + k * size, size = size, metrics = index:text(sub + 12, 8) }
				end
				return nil, true
			end
		end
		return nil
	end

	return function(gid, out)
		--: is(out, Bytes)
		local records, places, images = {}, {}, { head }
		local at, image_at = 8 + strikes * STRIKE, #head
		for i = 0, strikes - 1 do
			local record = 8 + i * STRIKE
			local place, is_odd = find(record, gid)
			if is_odd then return false end
			local sub = ""
			if place then
				local image = text(cbdt, place.at, place.size)
				if not image then return false end
				sub = u16(0) .. u16(0) .. u32(8) .. u16(place.format) .. u16(place.image) .. u32(image_at)
					.. (place.format == 1 and u32(0) .. u32(place.size) or u32(place.size) .. place.metrics)
				images[#images + 1] = image
				image_at = image_at + #image
			end
			records[#records + 1] = u32(at) .. u32(#sub) .. u32(place and 1 or 0) .. index:text(record + 12, 28) .. u32(0)
				.. index:text(record + 44, 4)
			places[#places + 1] = sub
			at = at + #sub
		end
		out.CBLC = index:text(0, 8) .. concat(records) .. concat(places)
		out.CBDT = concat(images)
		out.maxp = out.maxp or u16(1)
		return true
	end
end

-- A face ------------------------------------------------------------------------

local function one_glyph(tables)
	--: is(tables, Tables)
	--: returns(Optional(Function({ Number }, { Optional(Bytes) })))
	local count = tables.maxp and read(tables.maxp, 4, 2)
	local version = tables.maxp and text(tables.maxp, 0, 4)
	if not count or not version then return nil end
	-- Layers of a color glyph are glyphs. sbix isn't read here, nor are the tables for more than 65,535 glyphs.
	if tables.COLR or tables.sbix or tables.VARC or tables.GLYF or tables.LOCA then return nil end
	-- Without HVAR, HarfBuzz asks gvar for the width of each glyph.
	if tables.gvar and not tables.HVAR then return nil end
	local glyf, cff, cff2 = tables.glyf, tables["CFF "], tables.CFF2
	if (glyf and 1 or 0) + (cff and 1 or 0) + (cff2 and 1 or 0) > 1 then return nil end

	local readers = {}
	--: is(readers, List(Reader))
	if glyf then
		readers[#readers + 1] = glyf_reader(tables, count)
	elseif cff then
		readers[#readers + 1] = cff_reader(cff, count, false)
	elseif cff2 then
		readers[#readers + 1] = cff_reader(cff2, count, true)
	end
	if glyf or cff or cff2 then
		if #readers == 0 then return nil end
	end
	local cblc, cbdt = tables.CBLC, tables.CBDT
	if cblc and cbdt then
		local bitmaps = bitmap_reader(cblc, cbdt)
		if not bitmaps then return nil end
		readers[#readers + 1] = bitmaps
	end
	if #readers == 0 then return nil end

	return function(gid)
		if gid >= count then return nil end
		local out = {}
		--: is(out, Bytes)
		for _, reader in ipairs(readers) do
			if not reader(gid, out) then return nil end
		end
		-- Version 0.5 has nothing but the number of glyphs, which HarfBuzz takes for any outlines.
		out.maxp = "\0\0\80\0" .. (out.maxp or u16(1))
		return out
	end
end

return one_glyph
