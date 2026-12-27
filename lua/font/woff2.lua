-- WOFF 2.0 files (https://www.w3.org/TR/WOFF2/): the tables of a font or of a collection, compressed together with Brotli, some of them after a transform.
--
--   woff2.read(bytes, brotli, memory) -> the font file in them, or nil and why. brotli: brotli(memory, dictionary)
local bit = require("bit")
local brotli_of = require("brotli")
local font_file = require("text.font_file")
local memories = require("bind.memory")

local M = {}

--: local Bytes = memories.Bytes
--: local View = memories.View
local band, rshift = bit.band, bit.rshift

local HEADER = 48
-- Section 4.1, by their numbers from 0 on.
local TAGS = {} --: is(TAGS, List(String))
for tag in ("cmap head hhea hmtx maxp name OS/2 post cvt_ fpgm glyf loca prep CFF_ VORG EBDT EBLC gasp hdmx kern LTSH PCLT VDMX vhea vmtx BASE GDEF GPOS GSUB EBSC JSTF MATH CBDT CBLC COLR CPAL SVG_ sbix acnt avar bdat bloc bsln cvar fdsc feat fmtx fvar gvar hsty just lcar mort morx opbd prop trak Zapf Silf Glat Gloc Feat Sill"):gmatch("%S+") do
	TAGS[#TAGS + 1] = (tag:gsub("_", " "))
end
local OTHER_TAG, NO_TRANSFORM = 63, 3
-- What all tables may be together (bytes), and how many there may be of them and of fonts.
local MOST, MOST_TABLES, MOST_FONTS = 2 ^ 28, 4096, 4096
local DAMAGED = "it's damaged"

local function fail() error(DAMAGED, 0) end

-- Reads one stream of numbers after another. It fails at the end.
local Reader = {}
Reader.__index = Reader

local function reader(view, from, size)
	--: is(view, View); is(from, Number); is(size, Number)
	if from < 0 or size < 0 or from + size > view:size() then fail() end
	return setmetatable({ view = view, at = from, stop = from + size }, Reader)
end
--: is_function(reader, { View, Number, Number }, { Reader })

function Reader:byte()
	local at = self.at
	if at >= self.stop then fail() end
	self.at = at + 1
	return self.view:get(at)
end
function Reader:short()
	local high = self:byte()
	return high * 256 + self:byte()
end
function Reader:signed()
	local value = self:short()
	return value >= 32768 and value - 65536 or value
end
function Reader:long()
	local high = self:short()
	return high * 65536 + self:short()
end
-- 255UInt16
function Reader:packed_short()
	local code = self:byte()
	if code == 253 then return self:short() end
	if code == 254 then return self:byte() + 506 end
	if code == 255 then return self:byte() + 253 end
	return code
end
-- UIntBase128
function Reader:packed_long()
	local value = 0
	for i = 1, 5 do
		local byte = self:byte()
		if i == 1 and byte == 128 or value >= 2 ^ 25 then fail() end
		value = value * 128 + band(byte, 127)
		if byte < 128 then return value end
	end
	return fail()
end
function Reader:text(count)
	--: is(count, Number)
	if count > self.stop - self.at then fail() end
	self.at = self.at + count
	return self.view:text(self.at - count, count)
end

-- Bytes that are written one after another.
local Writer = {}
Writer.__index = Writer

local function writer(memory, room)
	--: is(memory, memories.Memory); is(room, Number)
	return setmetatable({ memory = memory, bytes = memory.Bytes(room), room = room, at = 0 }, Writer)
end
--: is_function(writer, { memories.Memory, Number }, { Writer })

function Writer:need(count)
	--: is(count, Number)
	if self.at + count <= self.room then return end
	local room = math.max(self.room * 2, self.at + count)
	if room > 2 * MOST then fail() end
	local bytes = self.memory.Bytes(room)
	bytes:copy(0, self.bytes, 0, self.at)
	self.bytes, self.room = bytes, room
end
-- `need` comes before the others.
function Writer:byte(value)
	--: is(value, Number)
	self.bytes:set(self.at, value)
	self.at = self.at + 1
end
function Writer:short(value)
	--: is(value, Number)
	self:byte(band(rshift(value, 8), 255))
	self:byte(band(value, 255))
end
function Writer:text(text)
	--: is(text, String)
	self.bytes:put(self.at, text)
	self.at = self.at + #text
end

local function u16(value)
	--: is(value, Number)
	return string.char(math.floor(value / 256) % 256, value % 256)
end
--: is_function(u16, { Number }, { String })

-- glyf, loca: the tables. first_x: the xMin of each glyph, from 0 on
--: Outlines = { glyf = String, loca = String, first_x = memories.Int32s, count = Number }

-- Section 5.2: the sign of what follows from the flag.
local function signed(flag, value)
	--: is(flag, Number); is(value, Number)
	return band(flag, 1) == 1 and value or -value
end
--: is_function(signed, { Number, Number }, { Number })

-- Section 5.1. The table that it makes repeats no flags, so it's larger than the original, and its offsets are always long.
local function outlines(memory, table_)
	--: is(memory, memories.Memory); is(table_, String)
	local view = memory.view(table_)
	local head = reader(view, 0, #table_)
	head:short()
	local options, count = head:short(), head:short()
	head:short()
	local sizes, at = {}, 36 --: is(sizes, List(Number))
	for i = 1, 7 do sizes[i] = head:long() end
	local function next_stream(size)
		--: is(size, Number)
		at = at + size
		return reader(view, at - size, size)
	end
	--: is_function(next_stream, { Number }, { Reader })
	local contours, points, flags, places, parts = next_stream(sizes[1] or 0), next_stream(sizes[2] or 0), next_stream(sizes[3] or 0), next_stream(sizes[4] or 0), next_stream(sizes[5] or 0)
	local bitmap_size = 4 * math.floor((count + 31) / 32)
	local bitmap, boxes, instructions = next_stream(bitmap_size), next_stream((sizes[6] or 0) - bitmap_size), next_stream(sizes[7] or 0)
	local overlaps = band(options, 1) == 1 and next_stream(math.floor((count + 7) / 8)) or nil

	local out, loca, first_x = writer(memory, #table_ * 2 + 64), writer(memory, 4 * count + 4), memory.Int32s(math.max(1, count))
	local xs, ys, on, room = memory.Int32s(256), memory.Int32s(256), memory.Bytes(256), 256
	local function bit_of(stream, glyph)
		--: is(stream, Reader); is(glyph, Number)
		return band(rshift(stream.view:get(stream.at + rshift(glyph, 3)), 7 - band(glyph, 7)), 1) == 1
	end
	--: is_function(bit_of, { Reader, Number }, { Boolean })
	local function end_glyph()
		out:need(3)
		while out.at % 4 ~= 0 do out:byte(0) end
	end
	--: is_function(end_glyph, {}, {})
	local function offset()
		loca:short(math.floor(out.at / 65536))
		loca:short(out.at % 65536)
	end
	--: is_function(offset, {}, {})

	for glyph = 0, count - 1 do
		offset()
		local how_many, has_box = contours:signed(), bit_of(bitmap, glyph)
		if how_many == 0 then
			if has_box then fail() end
		elseif how_many < 0 then
			if how_many ~= -1 or not has_box then fail() end
			out:need(10)
			out:short(65535)
			for i = 1, 4 do
				local side = boxes:signed()
				if i == 1 then first_x:set(glyph, side) end
				out:short(side)
			end
			local has_instructions, more = false, true
			while more do
				local own = parts:short()
				-- Flags of the glyf table: ARG_1_AND_2_ARE_WORDS, WE_HAVE_A_SCALE, WE_HAVE_AN_X_AND_Y_SCALE, WE_HAVE_A_TWO_BY_TWO, MORE_COMPONENTS, WE_HAVE_INSTRUCTIONS
				local size = 2 + (band(own, 1) ~= 0 and 4 or 2) + (band(own, 8) ~= 0 and 2 or band(own, 64) ~= 0 and 4 or band(own, 128) ~= 0 and 8 or 0)
				out:need(2 + size)
				out:short(own)
				out:text(parts:text(size))
				has_instructions, more = has_instructions or band(own, 256) ~= 0, band(own, 32) ~= 0
			end
			if has_instructions then
				local size = places:packed_short()
				out:need(2 + size)
				out:short(size)
				out:text(instructions:text(size))
			end
			end_glyph()
		else
			local start, total = out.at, 0
			out:need(12 + 2 * how_many)
			out:short(how_many)
			out.at = start + 10
			for _ = 1, how_many do
				total = total + points:packed_short()
				if total > 65536 or total == 0 then fail() end
				out:short(total - 1)
			end
			if total > room then
				room = 65536
				xs, ys, on = memory.Int32s(room), memory.Int32s(room), memory.Bytes(room)
			end
			local x, y, left, top, right, bottom = 0, 0, 32767, 32767, -32768, -32768
			for i = 0, total - 1 do
				local flag = flags:byte()
				local own, dx, dy = band(flag, 127), 0, 0
				if own < 10 then dy = signed(own, places:byte() + rshift(own, 1) * 256)
				elseif own < 20 then dx = signed(own, places:byte() + rshift(own - 10, 1) * 256)
				else
					local one = places:byte()
					local dx_, dy_ = 0, 0
					if own < 84 then
						local base = own - 20
						dx_, dy_ = 1 + band(base, 48) + rshift(one, 4), 1 + band(base, 12) * 4 + band(one, 15)
					elseif own < 120 then
						local base = own - 84
						dx_, dy_ = 1 + math.floor(base / 12) * 256 + one, 1 + rshift(base % 12, 2) * 256 + places:byte()
					elseif own < 124 then
						local two = places:byte()
						dx_, dy_ = one * 16 + rshift(two, 4), band(two, 15) * 256 + places:byte()
					else dx_, dy_ = one * 256 + places:byte(), places:short() end
					dx, dy = signed(own, dx_), signed(rshift(own, 1), dy_)
				end
				xs:set(i, dx)
				ys:set(i, dy)
				on:set(i, flag < 128 and 1 or 0)
				x, y = x + dx, y + dy
				left, right, top, bottom = math.min(left, x), math.max(right, x), math.min(top, y), math.max(bottom, y)
			end
			local size = places:packed_short()
			out:need(2 + size + 5 * total)
			out:short(size)
			out:text(instructions:text(size))
			local has_overlap = overlaps ~= nil and bit_of(overlaps, glyph)
			-- Flags of the glyf table: ON_CURVE_POINT 1, X_SHORT_VECTOR 2, Y_SHORT_VECTOR 4, X_IS_SAME_OR_POSITIVE_X_SHORT_VECTOR 16, the same for y 32, OVERLAP_SIMPLE 64
			for i = 0, total - 1 do
				local dx, dy = xs:get(i), ys:get(i)
				local flag = on:get(i) + (dx == 0 and 16 or dx > 0 and dx < 256 and 18 or dx < 0 and dx > -256 and 2 or 0) + (dy == 0 and 32 or dy > 0 and dy < 256 and 36 or dy < 0 and dy > -256 and 4 or 0)
				out:byte(i == 0 and has_overlap and flag + 64 or flag)
			end
			for _, all in ipairs({ xs, ys }) do
				for i = 0, total - 1 do
					local value = all:get(i)
					if value > -256 and value < 256 then if value ~= 0 then out:byte(math.abs(value)) end else out:short(value) end
				end
			end
			if has_box then left, top, right, bottom = boxes:signed(), boxes:signed(), boxes:signed(), boxes:signed() end
			first_x:set(glyph, left)
			local stop = out.at
			out.at = start + 2
			for _, side in ipairs({ left, top, right, bottom }) do out:short(side) end
			out.at = stop
			end_glyph()
		end
	end
	offset()
	return { glyf = out.bytes:text(0, out.at), loca = loca.bytes:text(0, loca.at), first_x = first_x, count = count }
end
--: is_function(outlines, { memories.Memory, String }, { Outlines })

-- Section 5.4. wide: how many glyphs have a width of their own, numberOfHMetrics of the hhea table
local function metrics(memory, table_, of, wide)
	--: is(memory, memories.Memory); is(table_, String); is(of, Outlines); is(wide, Number)
	local all = reader(memory.view(table_), 0, #table_)
	local flags, count = all:byte(), of.count
	if flags == 0 or flags > 3 or wide < 1 or wide > count then fail() end
	local widths, out = {}, writer(memory, 2 * wide + 2 * count) --: is(widths, List(Number))
	for i = 1, wide do widths[i] = all:short() end
	for glyph = 0, count - 1 do
		local width = widths[glyph + 1]
		if width then out:short(width) end
		out:short(band(flags, width and 1 or 2) ~= 0 and of.first_x:get(glyph) or all:short())
	end
	return out.bytes:text(0, out.at)
end
--: is_function(metrics, { memories.Memory, String, Outlines, Number }, { String })

-- version: of its transform. size: in the data
--: Entry = { tag = String, version = Number, size = Number }

function M.read(bytes, brotli, memory)
	--: is(bytes, View); is(brotli, brotli_of.brotli); is(memory, memories.Memory)
	return attempt(function()
		local all = reader(bytes, 0, bytes:size())
		all:long()
		local flavor = all:text(4)
		all:long()
		local count = all:short()
		if count == 0 or count > MOST_TABLES then fail() end
		all.at = 20
		local packed = all:long()
		all.at = HEADER
		local entries, total = {}, 0 --: is(entries, List(Entry))
		for i = 1, count do
			local flags = all:byte()
			local number, version = band(flags, 63), rshift(flags, 6)
			local tag = number == OTHER_TAG and all:text(4) or TAGS[number + 1] or ""
			local size = all:packed_long()
			local is_outline = tag == "glyf" or tag == "loca"
			if is_outline and version == NO_TRANSFORM then version = 0
			elseif is_outline and version == 0 or tag == "hmtx" and version == 1 then
				version, size = 1, all:packed_long()
				if tag == "loca" and size ~= 0 then fail() end
			elseif version ~= 0 then fail() end
			total = total + size
			if total > MOST then error("it's too large", 0) end
			entries[i] = { tag = tag, version = version, size = size }
		end
		-- Each a font, with the numbers of its tables from 1 on.
		local lists = {} --: is(lists, List(List(Number)))
		if flavor == "ttcf" then
			all:long()
			local fonts = all:packed_short()
			if fonts == 0 or fonts > MOST_FONTS then fail() end
			for i = 1, fonts do
				local list, own = {}, all:packed_short() --: is(list, List(Number))
				all:long()
				for k = 1, own do list[k] = all:packed_short() + 1 end
				lists[i] = list
			end
		else
			local list = {} --: is(list, List(Number))
			for i = 1, count do list[i] = i end
			lists[1] = list
		end
		local content, why = brotli.decompress(all:text(packed), total)
		if not content then error(why or DAMAGED, 0) end
		if #content ~= total then fail() end
		local contents, at = {}, 1 --: is(contents, List(String))
		for i, one in ipairs(entries) do
			contents[i] = content:sub(at, at + one.size - 1)
			at = at + one.size
		end

		local made = {} --: is(made, Map(Number, Outlines))
		local fonts = {} --: is(fonts, List(Map(String, String)))
		for i, list in ipairs(lists) do
			local tables, own, changed_metrics, changed_offsets = {}, nil, nil, false --: is(tables, Map(String, String)); is(own, Optional(Outlines)); is(changed_metrics, Optional(String))
			for _, k in ipairs(list) do
				local entry, text = entries[k], contents[k]
				if not entry or not text then return fail() end
				if entry.version == 1 then
					if entry.tag == "glyf" then
						own = made[k] or outlines(memory, text)
						made[k] = own
					elseif entry.tag == "hmtx" then changed_metrics = text else changed_offsets = true end
				else tables[entry.tag] = text end
			end
			local outline = own
			if (outline ~= nil) ~= changed_offsets or changed_metrics and not outline then fail() end
			if outline then
				tables.glyf, tables.loca = outline.glyf, outline.loca
				local head = tables.head
				if not head or #head < 54 then return fail() end
				-- indexToLocFormat
				tables.head = head:sub(1, 50) .. u16(1) .. head:sub(53)
				if changed_metrics then
					local high, low = (tables.hhea or ""):byte(35, 36)
					if not high or not low then return fail() end
					tables.hmtx = metrics(memory, changed_metrics, outline, high * 256 + low)
				end
			end
			fonts[i] = tables
		end
		local first = fonts[1]
		if flavor == "ttcf" or not first then return font_file.collect(fonts) end
		return font_file.join(first)
	end)
end
--: is_function(M.read, { View, brotli_of.brotli, memories.Memory }, { Optional(String), Optional(String) })

return M
