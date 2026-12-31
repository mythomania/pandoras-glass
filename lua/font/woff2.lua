-- Unpacks WOFF 2.0 files (https://www.w3.org/TR/WOFF2/), in which all tables of a font or a collection are compressed together with Brotli,
-- some of them after a transform. The sections in comments are those of this specification.
local bit = require("bit")
local create_brotli = require("brotli")
local font_file = require("text.font_file")
local memories = require("bind.memory")

local M = {}

--: local Bytes = memories.Bytes
--: local View = memories.View
local band, rshift = bit.band, bit.rshift

local HEADER_BYTES = 48
-- Section 4.1: the known table tags, by their numbers from 0.
local TAGS = {} --: is(TAGS, List(String))
for tag in ("cmap head hhea hmtx maxp name OS/2 post cvt_ fpgm glyf loca prep CFF_ VORG EBDT EBLC gasp hdmx kern LTSH PCLT VDMX vhea vmtx BASE GDEF GPOS GSUB EBSC JSTF MATH CBDT CBLC COLR CPAL SVG_ sbix acnt avar bdat bloc bsln cvar fdsc feat fmtx fvar gvar hsty just lcar mort morx opbd prop trak Zapf Silf Glat Gloc Feat Sill"):gmatch("%S+") do
	TAGS[#TAGS + 1] = (tag:gsub("_", " "))
end
local OTHER_TAG, NO_TRANSFORM = 63, 3
-- Limits for the size of all tables together, in bytes, and for the number of tables and of fonts.
local MAX_TOTAL_BYTES, MAX_TABLES, MAX_FONTS = 2 ^ 28, 4096, 4096
local DAMAGED = "it's damaged"

local function fail() error(DAMAGED, 0) end

-- Reads one stream of numbers after another. It fails at the end.
local Reader = {}
Reader.__index = Reader

local function new_reader(view, start_offset, size)
	--: is(view, View); is(start_offset, Number); is(size, Number)
	--: returns(Reader)
	if start_offset < 0 or size < 0 or start_offset + size > view:size() then fail() end
	return setmetatable({ view = view, at = start_offset, stop = start_offset + size }, Reader)
end

function Reader:byte()
	local offset = self.at
	if offset >= self.stop then fail() end
	self.at = offset + 1
	return self.view:get(offset)
end
function Reader:short()
	local high_byte = self:byte()
	return high_byte * 256 + self:byte()
end
function Reader:signed()
	local value = self:short()
	return value >= 32768 and value - 65536 or value
end
function Reader:long()
	local high_short = self:short()
	return high_short * 65536 + self:short()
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

local function new_writer(memory, capacity)
	--: is(memory, memories.Memory); is(capacity, Number)
	--: returns(Writer)
	return setmetatable({ memory = memory, bytes = memory.Bytes(capacity), room = capacity, at = 0 }, Writer)
end

function Writer:need(count)
	--: is(count, Number)
	--: returns()
	if self.at + count <= self.room then return end
	local new_capacity = math.max(self.room * 2, self.at + count)
	if new_capacity > 2 * MAX_TOTAL_BYTES then fail() end
	local bytes = self.memory.Bytes(new_capacity)
	bytes:copy(0, self.bytes, 0, self.at)
	self.bytes, self.room = bytes, new_capacity
end
-- `need` comes before the others.
function Writer:byte(value)
	--: is(value, Number)
	--: returns()
	self.bytes:set(self.at, value)
	self.at = self.at + 1
end
function Writer:short(value)
	--: is(value, Number)
	--: returns()
	self:byte(band(rshift(value, 8), 255))
	self:byte(band(value, 255))
end
function Writer:text(text)
	--: is(text, String)
	--: returns()
	self.bytes:write_string(self.at, text)
	self.at = self.at + #text
end

local function u16(value)
	--: is(value, Number)
	--: returns(String)
	return string.char(math.floor(value / 256) % 256, value % 256)
end

-- first_x: The xMin of each glyph, by its ID.
--: Outlines = { glyf = String, loca = String, first_x = memories.Int32s, count = Number }

-- Section 5.2: the sign of what follows from the flag.
local function signed(flag, value)
	--: is(flag, Number); is(value, Number)
	--: returns(Number)
	return band(flag, 1) == 1 and value or -value
end

-- Section 5.1. The table that it makes repeats no flags, so it's larger than the original, and its offsets are always long.
local function reconstruct_outlines(memory, transformed_table)
	--: is(memory, memories.Memory); is(transformed_table, String)
	--: returns(Outlines)
	local view = memory.view(transformed_table)
	local head = new_reader(view, 0, #transformed_table)
	head:short()
	local options, glyph_count = head:short(), head:short()
	head:short()
	local sizes, next_stream_offset = {}, 36 --: is(sizes, List(Number))
	for i = 1, 7 do sizes[i] = head:long() end
	local function next_stream(size)
		--: is(size, Number)
		--: returns(Reader)
		next_stream_offset = next_stream_offset + size
		return new_reader(view, next_stream_offset - size, size)
	end
	local contours, points, flags, coordinates, components = next_stream(sizes[1] or 0), next_stream(sizes[2] or 0), next_stream(sizes[3] or 0), next_stream(sizes[4] or 0), next_stream(sizes[5] or 0)
	local bitmap_size = 4 * math.floor((glyph_count + 31) / 32)
	local bitmap, boxes, instructions = next_stream(bitmap_size), next_stream((sizes[6] or 0) - bitmap_size), next_stream(sizes[7] or 0)
	local overlaps = band(options, 1) == 1 and next_stream(math.floor((glyph_count + 7) / 8)) or nil

	local glyf, loca, first_x = new_writer(memory, #transformed_table * 2 + 64), new_writer(memory, 4 * glyph_count + 4), memory.Int32s(math.max(1, glyph_count))
	local xs, ys, is_on_curve, point_capacity = memory.Int32s(256), memory.Int32s(256), memory.Bytes(256), 256
	local function bit_of(stream, glyph)
		--: is(stream, Reader); is(glyph, Number)
		--: returns(Boolean)
		return band(rshift(stream.view:get(stream.at + rshift(glyph, 3)), 7 - band(glyph, 7)), 1) == 1
	end
	local function pad_glyph()
		--: returns()
		glyf:need(3)
		while glyf.at % 4 ~= 0 do glyf:byte(0) end
	end
	local function write_offset()
		--: returns()
		loca:short(math.floor(glyf.at / 65536))
		loca:short(glyf.at % 65536)
	end

	for glyph = 0, glyph_count - 1 do
		write_offset()
		local contour_count, has_box = contours:signed(), bit_of(bitmap, glyph)
		if contour_count == 0 then
			if has_box then fail() end
		elseif contour_count < 0 then
			if contour_count ~= -1 or not has_box then fail() end
			glyf:need(10)
			glyf:short(65535)
			for i = 1, 4 do
				local side = boxes:signed()
				if i == 1 then first_x:set(glyph, side) end
				glyf:short(side)
			end
			local has_instructions, more = false, true
			while more do
				local component_flags = components:short()
				-- Flags of the glyf table: ARG_1_AND_2_ARE_WORDS, WE_HAVE_A_SCALE, WE_HAVE_AN_X_AND_Y_SCALE, WE_HAVE_A_TWO_BY_TWO,
				-- MORE_COMPONENTS, WE_HAVE_INSTRUCTIONS
				local size = 2 + (band(component_flags, 1) ~= 0 and 4 or 2) + (band(component_flags, 8) ~= 0 and 2 or band(component_flags, 64) ~= 0 and 4 or band(component_flags, 128) ~= 0 and 8 or 0)
				glyf:need(2 + size)
				glyf:short(component_flags)
				glyf:text(components:text(size))
				has_instructions, more = has_instructions or band(component_flags, 256) ~= 0, band(component_flags, 32) ~= 0
			end
			if has_instructions then
				local size = coordinates:packed_short()
				glyf:need(2 + size)
				glyf:short(size)
				glyf:text(instructions:text(size))
			end
			pad_glyph()
		else
			local start, point_count = glyf.at, 0
			glyf:need(12 + 2 * contour_count)
			glyf:short(contour_count)
			glyf.at = start + 10
			for _ = 1, contour_count do
				point_count = point_count + points:packed_short()
				if point_count > 65536 or point_count == 0 then fail() end
				glyf:short(point_count - 1)
			end
			if point_count > point_capacity then
				point_capacity = 65536
				xs, ys, is_on_curve = memory.Int32s(point_capacity), memory.Int32s(point_capacity), memory.Bytes(point_capacity)
			end
			local x, y, left, top, right, bottom = 0, 0, 32767, 32767, -32768, -32768
			for i = 0, point_count - 1 do
				local flag = flags:byte()
				local triplet_code, dx, dy = band(flag, 127), 0, 0
				if triplet_code < 10 then dy = signed(triplet_code, coordinates:byte() + rshift(triplet_code, 1) * 256)
				elseif triplet_code < 20 then dx = signed(triplet_code, coordinates:byte() + rshift(triplet_code - 10, 1) * 256)
				else
					local first_byte = coordinates:byte()
					local dx_, dy_ = 0, 0
					if triplet_code < 84 then
						local base = triplet_code - 20
						dx_, dy_ = 1 + band(base, 48) + rshift(first_byte, 4), 1 + band(base, 12) * 4 + band(first_byte, 15)
					elseif triplet_code < 120 then
						local base = triplet_code - 84
						dx_, dy_ = 1 + math.floor(base / 12) * 256 + first_byte, 1 + rshift(base % 12, 2) * 256 + coordinates:byte()
					elseif triplet_code < 124 then
						local second_byte = coordinates:byte()
						dx_, dy_ = first_byte * 16 + rshift(second_byte, 4), band(second_byte, 15) * 256 + coordinates:byte()
					else dx_, dy_ = first_byte * 256 + coordinates:byte(), coordinates:short() end
					dx, dy = signed(triplet_code, dx_), signed(rshift(triplet_code, 1), dy_)
				end
				xs:set(i, dx)
				ys:set(i, dy)
				is_on_curve:set(i, flag < 128 and 1 or 0)
				x, y = x + dx, y + dy
				left, right, top, bottom = math.min(left, x), math.max(right, x), math.min(top, y), math.max(bottom, y)
			end
			local size = coordinates:packed_short()
			glyf:need(2 + size + 5 * point_count)
			glyf:short(size)
			glyf:text(instructions:text(size))
			local has_overlap = overlaps ~= nil and bit_of(overlaps, glyph)
			-- Flags of the glyf table: ON_CURVE_POINT 1, X_SHORT_VECTOR 2, Y_SHORT_VECTOR 4, X_IS_SAME_OR_POSITIVE_X_SHORT_VECTOR 16, the
			-- same for y 32, OVERLAP_SIMPLE 64
			for i = 0, point_count - 1 do
				local dx, dy = xs:get(i), ys:get(i)
				local flag = is_on_curve:get(i) + (dx == 0 and 16 or dx > 0 and dx < 256 and 18 or dx < 0 and dx > -256 and 2 or 0) + (dy == 0 and 32 or dy > 0 and dy < 256 and 36 or dy < 0 and dy > -256 and 4 or 0)
				glyf:byte(i == 0 and has_overlap and flag + 64 or flag)
			end
			for _, coordinate_deltas in ipairs({ xs, ys }) do
				for i = 0, point_count - 1 do
					local value = coordinate_deltas:get(i)
					if value > -256 and value < 256 then if value ~= 0 then glyf:byte(math.abs(value)) end else glyf:short(value) end
				end
			end
			if has_box then left, top, right, bottom = boxes:signed(), boxes:signed(), boxes:signed(), boxes:signed() end
			first_x:set(glyph, left)
			local stop = glyf.at
			glyf.at = start + 2
			for _, side in ipairs({ left, top, right, bottom }) do glyf:short(side) end
			glyf.at = stop
			pad_glyph()
		end
	end
	write_offset()
	return { glyf = glyf.bytes:text(0, glyf.at), loca = loca.bytes:text(0, loca.at), first_x = first_x, count = glyph_count }
end

-- Section 5.4. metric_count: numberOfHMetrics of the hhea table, the number of glyphs with a width of their own.
local function reconstruct_metrics(memory, table_, reconstructed_outlines, metric_count)
	--: is(memory, memories.Memory); is(table_, String); is(reconstructed_outlines, Outlines); is(metric_count, Number)
	--: returns(String)
	local metrics_reader = new_reader(memory.view(table_), 0, #table_)
	local flags, glyph_count = metrics_reader:byte(), reconstructed_outlines.count
	if flags == 0 or flags > 3 or metric_count < 1 or metric_count > glyph_count then fail() end
	local widths, metrics_table = {}, new_writer(memory, 2 * metric_count + 2 * glyph_count) --: is(widths, List(Number))
	for i = 1, metric_count do widths[i] = metrics_reader:short() end
	for glyph = 0, glyph_count - 1 do
		local width = widths[glyph + 1]
		if width then metrics_table:short(width) end
		metrics_table:short(band(flags, width and 1 or 2) ~= 0 and reconstructed_outlines.first_x:get(glyph) or metrics_reader:short())
	end
	return metrics_table.bytes:text(0, metrics_table.at)
end

-- version: The version of the transform. size: The number of bytes in the decompressed data.
--: Entry = { tag = String, version = Number, size = Number }

-- Returns the bytes of the font file, or nil and an error message.
function M.unpack_woff2(bytes, brotli, memory)
	--: is(bytes, View); is(brotli, create_brotli.brotli); is(memory, memories.Memory)
	--: returns(Optional(String), Optional(String))
	local worked, value_or_why = pcall(function()
		local header = new_reader(bytes, 0, bytes:size())
		header:long()
		local flavor = header:text(4)
		header:long()
		local table_count = header:short()
		if table_count == 0 or table_count > MAX_TABLES then fail() end
		header.at = 20
		local compressed_size = header:long()
		header.at = HEADER_BYTES
		local entries, total_size = {}, 0 --: is(entries, List(Entry))
		for i = 1, table_count do
			local flags = header:byte()
			local number, version = band(flags, 63), rshift(flags, 6)
			local tag = number == OTHER_TAG and header:text(4) or TAGS[number + 1] or ""
			local size = header:packed_long()
			local is_outline = tag == "glyf" or tag == "loca"
			if is_outline and version == NO_TRANSFORM then version = 0
			elseif is_outline and version == 0 or tag == "hmtx" and version == 1 then
				version, size = 1, header:packed_long()
				if tag == "loca" and size ~= 0 then fail() end
			elseif version ~= 0 then fail() end
			total_size = total_size + size
			if total_size > MAX_TOTAL_BYTES then error("it's too large", 0) end
			entries[i] = { tag = tag, version = version, size = size }
		end
		-- Each a font, with the numbers of its tables from 1 on.
		local table_indices_by_font = {} --: is(table_indices_by_font, List(List(Number)))
		if flavor == "ttcf" then
			header:long()
			local fonts = header:packed_short()
			if fonts == 0 or fonts > MAX_FONTS then fail() end
			for i = 1, fonts do
				local list, font_table_count = {}, header:packed_short() --: is(list, List(Number))
				header:long()
				for k = 1, font_table_count do list[k] = header:packed_short() + 1 end
				table_indices_by_font[i] = list
			end
		else
			local list = {} --: is(list, List(Number))
			for i = 1, table_count do list[i] = i end
			table_indices_by_font[1] = list
		end
		local content, error_message = brotli.decompress(header:text(compressed_size), total_size)
		if not content then error(error_message or DAMAGED, 0) end
		if #content ~= total_size then fail() end
		local contents, next_position = {}, 1 --: is(contents, List(String))
		for i, one in ipairs(entries) do
			contents[i] = content:sub(next_position, next_position + one.size - 1)
			next_position = next_position + one.size
		end

		local outlines_by_table_index = {} --: is(outlines_by_table_index, Map(Number, Outlines))
		local fonts = {} --: is(fonts, List(Map(String, String)))
		for i, list in ipairs(table_indices_by_font) do
			local tables, font_outlines, changed_metrics, changed_offsets = {}, nil, nil, false --: is(tables, Map(String, String)); is(font_outlines, Optional(Outlines)); is(changed_metrics, Optional(String))
			for _, k in ipairs(list) do
				local entry, text = entries[k], contents[k]
				if not entry or not text then return fail() end
				if entry.version == 1 then
					if entry.tag == "glyf" then
						font_outlines = outlines_by_table_index[k] or reconstruct_outlines(memory, text)
						outlines_by_table_index[k] = font_outlines
					elseif entry.tag == "hmtx" then changed_metrics = text else changed_offsets = true end
				else tables[entry.tag] = text end
			end
			local used_outlines = font_outlines
			if (used_outlines ~= nil) ~= changed_offsets or changed_metrics and not used_outlines then fail() end
			if used_outlines then
				tables.glyf, tables.loca = used_outlines.glyf, used_outlines.loca
				local head = tables.head
				if not head or #head < 54 then return fail() end
				-- indexToLocFormat
				tables.head = head:sub(1, 50) .. u16(1) .. head:sub(53)
				if changed_metrics then
					local high_byte, low_byte = (tables.hhea or ""):byte(35, 36)
					if not high_byte or not low_byte then return fail() end
					tables.hmtx = reconstruct_metrics(memory, changed_metrics, used_outlines, high_byte * 256 + low_byte)
				end
			end
			fonts[i] = tables
		end
		local first_font = fonts[1]
		if flavor == "ttcf" or not first_font then return font_file.serialize_collection(fonts) end
		return font_file.serialize_font(first_font)
	end)
	if not worked then return nil, value_or_why end
	return value_or_why, nil
end

return M
