-- Creates the tables of a font that contains only one glyph of another font. The tables with all glyphs are almost all of a large font (29
-- of 31 MB in Noto Sans CJK), and a text needs few of them. HarfBuzz reads the new tables like those of any font, with all of its checks.
--
-- Returns a function for the tables of a face (text.font_file), or nil if the font has to be read as a whole. The function takes a glyph
-- ID, and returns tables by tag in which this glyph has the ID 0. It returns nil if the glyph needs something that isn't supported here.
--
-- The formats are specified in the chapters glyf, loca, gvar, CBLC, CBDT and CFF2 of OpenType, and in Adobe Technical Note #5176 (CFF).
local font_file = require("text.font_file")

local floor = math.floor
local char, concat = string.char, table.concat
local read_big_endian_number = font_file.read_big_endian_number

--: local Table = font_file.FontTable
--: local Tables = font_file.FontTablesByTag
--: TableBytesByTag = Map(String, String)
-- Adds the tables for the glyph. Returns false if that isn't possible.
--: GlyphTableWriter = Function({ Number, TableBytesByTag }, { Boolean })

local function serialize_uint16(value) return char(floor(value / 256) % 256, value % 256) end
local function serialize_uint32(value) return serialize_uint16(floor(value / 65536)) .. serialize_uint16(value % 65536) end

-- Returns nil if the table ends before.
local function read_table_number(font_table, offset, byte_count)
	--: is(font_table, Table)
	--: returns(Optional(Number))
	local bytes = font_table:read_range(offset, byte_count)
	return bytes and read_big_endian_number(bytes, 0, byte_count)
end

-- Returns two consecutive numbers of byte_count bytes each, or nil if the table ends before.
local function read_number_pair(font_table, offset, byte_count)
	--: is(font_table, Table)
	local bytes = font_table:read_range(offset, 2 * byte_count)
	if not bytes then return nil end
	return read_big_endian_number(bytes, 0, byte_count), read_big_endian_number(bytes, byte_count, byte_count)
end

local function read_table_bytes(font_table, offset, byte_count)
	--: is(font_table, Table)
	--: returns(Optional(String))
	local bytes = font_table:read_range(offset, byte_count)
	return bytes and bytes:text(0, byte_count)
end

-- glyf ------------------------------------------------------------------------

-- The flags of a component.
local ARGUMENTS_ARE_WORDS, HAS_SCALE, HAS_MORE_COMPONENTS, HAS_X_AND_Y_SCALE, HAS_TWO_BY_TWO = 0x1, 0x8, 0x20, 0x40, 0x80
-- How many glyphs a composite glyph can consist of, with those of its components.
local MAX_COMPOSITE_GLYPHS = 64

local function has_flag(flags, flag) return floor(flags / flag) % 2 == 1 end

-- Returns the outline with new glyph IDs for its components, or nil if it ends early.
local function renumber_components(outline, get_new_glyph_id)
	--: is(outline, String)
	--: is(get_new_glyph_id, Function({ Number }, { Number }))
	--: returns(Optional(String))
	local first_byte = outline:byte(1)
	if not first_byte or first_byte < 128 then return outline end -- not a composite
	local parts, position, copied_position = {}, 11, 1
	while true do
		local f1, f2, g1, g2 = outline:byte(position, position + 3)
		if not (f1 and f2 and g1 and g2) then return nil end
		local flags = f1 * 256 + f2
		parts[#parts + 1] = outline:sub(copied_position, position + 1) .. serialize_uint16(get_new_glyph_id(g1 * 256 + g2))
		copied_position = position + 4
		if not has_flag(flags, HAS_MORE_COMPONENTS) then break end
		position = copied_position + (has_flag(flags, ARGUMENTS_ARE_WORDS) and 4 or 2)
			+ (has_flag(flags, HAS_SCALE) and 2 or has_flag(flags, HAS_X_AND_Y_SCALE) and 4 or has_flag(flags, HAS_TWO_BY_TWO) and 8 or 0)
	end
	parts[#parts + 1] = outline:sub(copied_position)
	return concat(parts)
end

-- Returns the concatenated items, and their offsets, with one more for the end.
local function pack_items(items)
	--: is(items, List(String))
	--: returns(String, String)
	local offsets, total_bytes = { serialize_uint32(0) }, 0
	for _, item in ipairs(items) do
		total_bytes = total_bytes + #item
		offsets[#offsets + 1] = serialize_uint32(total_bytes)
	end
	return concat(items), concat(offsets)
end

local function create_glyf_writer(tables, glyph_count)
	--: is(tables, Tables)
	--: is(glyph_count, Number)
	--: returns(Optional(GlyphTableWriter))
	local glyf, loca, head, hhea, hmtx = tables.glyf, tables.loca, tables.head, tables.hhea, tables.hmtx
	if not (glyf and loca and head and hhea and hmtx) then return nil end
	local head_bytes, hhea_bytes = read_table_bytes(head, 0, 54), read_table_bytes(hhea, 0, 36)
	local loca_format, metric_count = read_table_number(head, 50, 2), read_table_number(hhea, 34, 2)
	if not (head_bytes and hhea_bytes and loca_format and metric_count) or metric_count == 0 then return nil end
	local loca_entry_bytes = loca_format == 0 and 2 or 4
	if loca.size < (glyph_count + 1) * loca_entry_bytes then return nil end

	-- gvar contains the deltas of the points.
	local gvar = tables.gvar
	local axis_count, shared_tuples, shared_tuple_count, has_long_offsets, data_offset = 0, "", 0, false, 0
	if gvar then
		local gvar_header = gvar:read_range(0, 20)
		if not gvar_header then return nil end
		axis_count, shared_tuple_count = read_big_endian_number(gvar_header, 4, 2) or 0, read_big_endian_number(gvar_header, 6, 2) or 0
		local tuple_bytes = read_table_bytes(gvar, read_big_endian_number(gvar_header, 8, 4) or 0, shared_tuple_count * axis_count * 2)
		if read_big_endian_number(gvar_header, 0, 2) ~= 1 or read_big_endian_number(gvar_header, 12, 2) ~= glyph_count or not tuple_bytes then return nil end
		shared_tuples, has_long_offsets, data_offset = tuple_bytes, has_flag(read_big_endian_number(gvar_header, 14, 2) or 0, 1), read_big_endian_number(gvar_header, 16, 4) or 0
	end

	-- Returns "" if the range is empty or not within the table.
	local function read_item(font_table, start_offset, end_offset, base_offset)
		--: is(font_table, Table)
		--: returns(Optional(String))
		if start_offset >= end_offset or base_offset + end_offset > font_table.size then return "" end
		return read_table_bytes(font_table, base_offset + start_offset, end_offset - start_offset)
	end

	return function(glyph_id, table_bytes_by_tag)
		--: is(table_bytes_by_tag, TableBytesByTag)
		if glyph_id >= glyph_count then return false end
		-- Glyph i of the new font is old_glyph_ids[i + 1] in the old one.
		local old_glyph_ids, new_glyph_id_by_old = { glyph_id }, { [glyph_id] = 0 }
		local function get_new_glyph_id(old_glyph_id)
			local new_glyph_id = new_glyph_id_by_old[old_glyph_id]
			if not new_glyph_id then
				new_glyph_id = #old_glyph_ids
				old_glyph_ids[new_glyph_id + 1], new_glyph_id_by_old[old_glyph_id] = old_glyph_id, new_glyph_id
			end
			return new_glyph_id
		end
		local outlines, metric_records, variation_records = {}, {}, {}
		local record_index = 1
		while true do
			local old_glyph_id = old_glyph_ids[record_index]
			if not old_glyph_id then break end
			if record_index > MAX_COMPOSITE_GLYPHS or old_glyph_id >= glyph_count then return false end
			local start_offset, end_offset = read_number_pair(loca, old_glyph_id * loca_entry_bytes, loca_entry_bytes)
			if not start_offset or not end_offset then return false end
			local offset_unit = loca_entry_bytes == 2 and 2 or 1
			local original_outline = read_item(glyf, start_offset * offset_unit, end_offset * offset_unit, 0)
			local outline = original_outline and renumber_components(original_outline, get_new_glyph_id)
			if not outline then return false end
			outlines[record_index] = outline
			-- Glyphs without a width of their own have the last width, but a side bearing of their own.
			local metric_record = read_table_bytes(hmtx, 4 * math.min(old_glyph_id, metric_count - 1), 4)
			if metric_record and old_glyph_id >= metric_count then
				local bearing = read_table_bytes(hmtx, 4 * metric_count + 2 * (old_glyph_id - metric_count), 2)
				metric_record = bearing and metric_record:sub(1, 2) .. bearing
			end
			if not metric_record then return false end
			metric_records[record_index] = metric_record
			if gvar then
				local offset_bytes = has_long_offsets and 4 or 2
				local first_stored_offset, end_stored_offset = read_number_pair(gvar, 20 + old_glyph_id * offset_bytes, offset_bytes)
				if not first_stored_offset or not end_stored_offset then return false end
				local variation_record = read_item(gvar, first_stored_offset * (has_long_offsets and 1 or 2), end_stored_offset * (has_long_offsets and 1 or 2), data_offset)
				if not variation_record then return false end
				variation_records[record_index] = variation_record
			end
			record_index = record_index + 1
		end
		table_bytes_by_tag.glyf, table_bytes_by_tag.loca = pack_items(outlines)
		-- HarfBuzz treats an empty table as a missing one.
		if table_bytes_by_tag.glyf == "" then table_bytes_by_tag.glyf = "\0" end
		table_bytes_by_tag.head = head_bytes:sub(1, 50) .. serialize_uint16(1) .. head_bytes:sub(53)
		table_bytes_by_tag.hhea = hhea_bytes:sub(1, 34) .. serialize_uint16(#old_glyph_ids)
		table_bytes_by_tag.hmtx = concat(metric_records)
		if gvar then
			local data, offsets = pack_items(variation_records)
			local shared_tuples_offset = 20 + #offsets
			table_bytes_by_tag.gvar = concat({ serialize_uint16(1), serialize_uint16(0), serialize_uint16(axis_count), serialize_uint16(shared_tuple_count), serialize_uint32(shared_tuples_offset), serialize_uint16(#old_glyph_ids), serialize_uint16(1),
				serialize_uint32(shared_tuples_offset + #shared_tuples), offsets, shared_tuples, data })
		end
		table_bytes_by_tag.maxp = serialize_uint16(#old_glyph_ids)
		return true
	end
end

-- CFF and CFF2 ----------------------------------------------------------------

-- Operators in dictionaries. Those of two bytes are 256 plus the second byte.
local CHAR_STRINGS_OPERATOR, PRIVATE_OPERATOR, SUBRS_OPERATOR, VSINDEX_OPERATOR, BLEND_OPERATOR, VSTORE_OPERATOR = 17, 18, 19, 22, 23, 24
local CHARSTRING_TYPE_OPERATOR, FD_ARRAY_OPERATOR, FD_SELECT_OPERATOR = 256 + 6, 256 + 36, 256 + 37

-- Returns the operands of each operator, or nil if this isn't a dictionary. Real numbers and blended values are missing from the operands.
local function parse_dictionary(bytes)
	--: is(bytes, String)
	--: returns(Optional(Map(Number, Map(Number, Number))))
	local operands_by_operator, operands, operand_count = {}, {}, 0
	--: is(operands_by_operator, Map(Number, Map(Number, Number)))
	--: is(operands, Map(Number, Number))
	local position = 1
	while position <= #bytes do
		local b, b1, b2, b3, b4 = bytes:byte(position, position + 4)
		if not b then return nil end
		if b == BLEND_OPERATOR then
			operands, operand_count = {}, 0
			position = position + 1
		elseif b <= 27 then
			if b == 12 then
				if not b1 then return nil end
				b, position = 256 + b1, position + 1
			end
			operands_by_operator[b] = operands
			operands, operand_count = {}, 0
			position = position + 1
		elseif b == 30 then
			-- Digits of four bits each. The value 15 ends them.
			local last_position = bytes:find("[\15\31\47\63\79\95\111\127\143\159\175\191\207\223\239\240-\255]", position + 1)
			if not last_position then return nil end
			operand_count, position = operand_count + 1, last_position + 1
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
			operand_count = operand_count + 1
			operands[operand_count] = value
			position = position + length
		end
	end
	return operands_by_operator
end

-- Always takes five bytes, so that the size of a dictionary doesn't depend on its values.
local function serialize_dictionary_integer(value) return char(29) .. serialize_uint32(value) end

-- An INDEX, which is a list of byte strings. offsets_offset: Where its list of offsets is. data_offset: What these offsets are relative to.
--: CFFIndex = { start_offset = Number, item_count = Number, offset_byte_count = Number, offsets_offset = Number, data_offset = Number, end_offset = Number }
-- count_bytes: How many bytes the item count has: 2 in CFF, 4 in CFF2.
local function read_index(font_table, start_offset, count_bytes)
	--: is(font_table, Table)
	--: is(start_offset, Number); is(count_bytes, Number)
	--: returns(Optional(CFFIndex))
	local item_count = read_table_number(font_table, start_offset, count_bytes)
	if not item_count then return nil end
	local offsets_offset = start_offset + count_bytes + 1
	if item_count == 0 then
		return { start_offset = start_offset, item_count = 0, offset_byte_count = 1, offsets_offset = offsets_offset, data_offset = offsets_offset, end_offset = start_offset + count_bytes }
	end
	local offset_byte_count = read_table_number(font_table, start_offset + count_bytes, 1)
	if not offset_byte_count or offset_byte_count < 1 or offset_byte_count > 4 then return nil end
	-- Offsets are relative to the byte before the items.
	local data_offset = offsets_offset + (item_count + 1) * offset_byte_count - 1
	local data_byte_count = read_table_number(font_table, offsets_offset + item_count * offset_byte_count, offset_byte_count)
	if not data_byte_count then return nil end
	return { start_offset = start_offset, item_count = item_count, offset_byte_count = offset_byte_count, offsets_offset = offsets_offset, data_offset = data_offset, end_offset = data_offset + data_byte_count }
end

local function read_index_item(font_table, cff_index, item_index)
	--: is(font_table, Table)
	--: is(cff_index, CFFIndex)
	--: returns(Optional(String))
	if item_index >= cff_index.item_count then return nil end
	local item_start, item_end = read_number_pair(font_table, cff_index.offsets_offset + item_index * cff_index.offset_byte_count, cff_index.offset_byte_count)
	if not item_start or not item_end or item_start < 1 or item_start > item_end then return nil end
	return read_table_bytes(font_table, cff_index.data_offset + item_start, item_end - item_start)
end

-- Returns an INDEX with a single item.
local function serialize_single_item_index(item, count_bytes)
	--: is(item, String)
	--: returns(String)
	return (count_bytes == 4 and serialize_uint32(1) or serialize_uint16(1)) .. char(4) .. serialize_uint32(1) .. serialize_uint32(#item + 1) .. item
end

-- Returns a function that returns the number of the font dictionary that a glyph uses, or nil if the format isn't supported.
local function create_font_dictionary_selector(font_table, offset, glyph_count)
	--: is(font_table, Table)
	--: is(offset, Number); is(glyph_count, Number)
	--: returns(Optional(Function({ Number }, { Optional(Number) })))
	local format = read_table_number(font_table, offset, 1)
	if format == 0 then
		return function(glyph_id) return read_table_number(font_table, offset + 1 + glyph_id, 1) end
	elseif format ~= 3 then
		return nil
	end
	local range_count = read_table_number(font_table, offset + 1, 2)
	local bytes = range_count and range_count > 0 and font_table:read_range(offset + 3, 3 * range_count + 2)
	if not range_count or not bytes or read_big_endian_number(bytes, 0, 2) ~= 0 or read_big_endian_number(bytes, 3 * range_count, 2) ~= glyph_count then return nil end
	return function(glyph_id)
		local low, high = 0, range_count - 1
		while low < high do
			local middle = floor((low + high + 1) / 2)
			if (read_big_endian_number(bytes, 3 * middle, 2) or 0) <= glyph_id then low = middle else high = middle - 1 end
		end
		return read_big_endian_number(bytes, 3 * low + 2, 1)
	end
end

-- Returns the private dictionary of a font dictionary and its local subroutines, which have to be placed directly after it. Returns nil if
-- they can't be read.
local function read_private_dictionary(font_table, font_dictionary, count_bytes)
	--: is(font_table, Table)
	--: is(font_dictionary, Map(Number, Map(Number, Number)))
	local size_and_offset = font_dictionary[PRIVATE_OPERATOR]
	local size, dictionary_offset = size_and_offset and size_and_offset[1], size_and_offset and size_and_offset[2]
	if not size or not dictionary_offset then return nil end
	local bytes = read_table_bytes(font_table, dictionary_offset, size)
	local private_dictionary = bytes and parse_dictionary(bytes)
	if not private_dictionary then return nil end
	local serialized_dictionary = ""
	local vsindex_operands, subrs_operands = private_dictionary[VSINDEX_OPERATOR], private_dictionary[SUBRS_OPERATOR]
	if vsindex_operands then
		local variation_data_index = vsindex_operands[1]
		if not variation_data_index then return nil end
		serialized_dictionary = serialize_dictionary_integer(variation_data_index) .. char(VSINDEX_OPERATOR)
	end
	if not subrs_operands then return serialized_dictionary, "" end
	local offset = subrs_operands[1]
	local subroutine_index = offset and read_index(font_table, dictionary_offset + offset, count_bytes)
	local subroutines = subroutine_index and read_table_bytes(font_table, subroutine_index.start_offset, subroutine_index.end_offset - subroutine_index.start_offset)
	if not subroutines then return nil end
	return serialized_dictionary .. serialize_dictionary_integer(#serialized_dictionary + 6) .. char(SUBRS_OPERATOR), subroutines
end

-- With more bytes of subroutines than this, copying them for each glyph isn't worthwhile.
local MAX_SUBROUTINE_BYTES = 65536

-- Font dictionaries contain almost only subroutines, so everything before the glyph is created once for each of them.
local function create_cff_writer(font_table, glyph_count, is_cff2)
	--: is(font_table, Table)
	--: is(is_cff2, Boolean)
	--: is(glyph_count, Number)
	--: returns(Optional(GlyphTableWriter))
	local count_bytes = is_cff2 and 4 or 2
	local header_size = read_table_number(font_table, 2, 1)
	if not header_size or read_table_number(font_table, 0, 1) ~= (is_cff2 and 2 or 1) then return nil end
	local top_bytes, global_subroutines_offset
	if is_cff2 then
		local top_size = read_table_number(font_table, 3, 2)
		if not top_size then return nil end
		top_bytes, global_subroutines_offset = read_table_bytes(font_table, header_size, top_size), header_size + top_size
	else
		local name_index = read_index(font_table, header_size, 2)
		local top_dictionary_index = name_index and read_index(font_table, name_index.end_offset, 2)
		local string_index = top_dictionary_index and read_index(font_table, top_dictionary_index.end_offset, 2)
		if not top_dictionary_index or not string_index then return nil end
		top_bytes, global_subroutines_offset = read_index_item(font_table, top_dictionary_index, 0), string_index.end_offset
	end
	local top_dictionary = top_bytes and parse_dictionary(top_bytes)
	local global_subroutine_index = read_index(font_table, global_subroutines_offset, count_bytes)
	local global_subroutines = global_subroutine_index and read_table_bytes(font_table, global_subroutine_index.start_offset, global_subroutine_index.end_offset - global_subroutine_index.start_offset)
	if not top_dictionary or not global_subroutines or #global_subroutines > MAX_SUBROUTINE_BYTES then return nil end
	local char_strings_operands = top_dictionary[CHAR_STRINGS_OPERATOR]
	local char_strings_index = char_strings_operands and char_strings_operands[1] and read_index(font_table, char_strings_operands[1], count_bytes)
	if not char_strings_index or char_strings_index.item_count ~= glyph_count or top_dictionary[CHARSTRING_TYPE_OPERATOR] then return nil end

	local variation_store = ""
	local vstore_operands = top_dictionary[VSTORE_OPERATOR]
	if vstore_operands then
		local store_offset = vstore_operands[1]
		local size = store_offset and read_table_number(font_table, store_offset, 2)
		local bytes = store_offset and size and read_table_bytes(font_table, store_offset, size + 2)
		if not bytes then return nil end
		variation_store = bytes
	end

	local fd_array_operands, fd_select_operands = top_dictionary[FD_ARRAY_OPERATOR], top_dictionary[FD_SELECT_OPERATOR]
	local font_dictionary_index = fd_array_operands and fd_array_operands[1] and read_index(font_table, fd_array_operands[1], count_bytes)
	local get_font_dictionary_number = fd_select_operands and fd_select_operands[1] and create_font_dictionary_selector(font_table, fd_select_operands[1], glyph_count)
	if (fd_array_operands and not font_dictionary_index) or (fd_select_operands and not get_font_dictionary_number) or (is_cff2 and not font_dictionary_index) then return nil end

	local function serialize_tables_before_glyph(font_dictionary_number)
		--: is(font_dictionary_number, Number)
		--: returns(Optional(String))
		local font_dictionary = top_dictionary
		if font_dictionary_index then
			local bytes = read_index_item(font_table, font_dictionary_index, font_dictionary_number)
			local parsed_dictionary = bytes and parse_dictionary(bytes)
			if not parsed_dictionary then return nil end
			font_dictionary = parsed_dictionary
		end
		local private_dictionary, subroutines = read_private_dictionary(font_table, font_dictionary, count_bytes)
		if not private_dictionary or not subroutines or #subroutines > MAX_SUBROUTINE_BYTES then return nil end
		if is_cff2 then
			-- Header, top dictionary, global subroutines, variation store, font dictionary, private dictionary, and its subroutines.
			local top_size = 6 + 7 + (vstore_operands and 6 or 0)
			local store_offset = 5 + top_size + #global_subroutines
			local font_dictionaries_offset = store_offset + #variation_store
			local private_offset = font_dictionaries_offset + #serialize_single_item_index(serialize_dictionary_integer(0) .. serialize_dictionary_integer(0) .. char(PRIVATE_OPERATOR), 4)
			local char_strings_offset = private_offset + #private_dictionary + #subroutines
			return concat({ char(2, 0, 5), serialize_uint16(top_size), serialize_dictionary_integer(char_strings_offset), char(CHAR_STRINGS_OPERATOR),
				serialize_dictionary_integer(font_dictionaries_offset), char(12, FD_ARRAY_OPERATOR - 256), vstore_operands and serialize_dictionary_integer(store_offset) .. char(VSTORE_OPERATOR) or "", global_subroutines, variation_store,
				serialize_single_item_index(serialize_dictionary_integer(#private_dictionary) .. serialize_dictionary_integer(private_offset) .. char(PRIVATE_OPERATOR), 4), private_dictionary, subroutines })
		end
		-- Header, names, top dictionary, strings, global subroutines, private dictionary, and its subroutines. The new font has no font
		-- dictionaries, even if the old one has.
		local serialized_names, empty_string_index = serialize_single_item_index("A", 2), serialize_uint16(0)
		local private_offset = 4 + #serialized_names + #serialize_single_item_index(serialize_dictionary_integer(0) .. serialize_dictionary_integer(0) .. serialize_dictionary_integer(0) .. char(0, 0), 2) + #empty_string_index + #global_subroutines
		local char_strings_offset = private_offset + #private_dictionary + #subroutines
		return concat({ char(1, 0, 4, 4), serialized_names,
			serialize_single_item_index(serialize_dictionary_integer(char_strings_offset) .. char(CHAR_STRINGS_OPERATOR) .. serialize_dictionary_integer(#private_dictionary) .. serialize_dictionary_integer(private_offset) .. char(PRIVATE_OPERATOR), 2),
			empty_string_index, global_subroutines, private_dictionary, subroutines })
	end

	local start_by_font_dictionary = {}
	--: is(start_by_font_dictionary, Map(Number, String))
	return function(glyph_id, table_bytes_by_tag)
		--: is(table_bytes_by_tag, TableBytesByTag)
		local font_dictionary_number = 0
		if get_font_dictionary_number then
			local selected_number = get_font_dictionary_number(glyph_id)
			if not selected_number then return false end
			font_dictionary_number = selected_number
		end
		local char_string = read_index_item(font_table, char_strings_index, glyph_id)
		local start = start_by_font_dictionary[font_dictionary_number] or serialize_tables_before_glyph(font_dictionary_number)
		if not char_string or not start then return false end
		start_by_font_dictionary[font_dictionary_number] = start
		table_bytes_by_tag[is_cff2 and "CFF2" or "CFF "] = start .. serialize_single_item_index(char_string, count_bytes)
		table_bytes_by_tag.maxp = serialize_uint16(1)
		return true
	end
end

-- CBLC and CBDT ----------------------------------------------------------------

-- The size of a BitmapSize record.
local BITMAP_SIZE_RECORD_BYTES = 48

local function create_bitmap_writer(cblc, cbdt)
	--: is(cblc, Table)
	--: is(cbdt, Table)
	--: returns(Optional(GlyphTableWriter))
	local cblc_bytes = cblc:read_all_bytes()
	local cbdt_header = read_table_bytes(cbdt, 0, 4)
	local strike_count = cblc_bytes and read_big_endian_number(cblc_bytes, 4, 4)
	if not cblc_bytes or not cbdt_header or not strike_count or 8 + strike_count * BITMAP_SIZE_RECORD_BYTES > cblc_bytes:size() then return nil end

	-- Finds a glyph in the strike whose record is at record_offset. Returns nil if the strike doesn't contain it. The second result is true
	-- if the format isn't supported.
	--: BitmapLocation = { index_format = Number, image_format = Number, image_offset = Number, byte_count = Number, glyph_metrics = String }
	local function find_bitmap(record_offset, glyph_id)
		--: is(record_offset, Number); is(glyph_id, Number)
		--: returns(Optional(BitmapLocation), Optional(Boolean))
		local subtable_array_offset, subtable_count = read_big_endian_number(cblc_bytes, record_offset, 4) or 0, read_big_endian_number(cblc_bytes, record_offset + 8, 4) or 0
		for subtable_index = 0, subtable_count - 1 do
			local first_glyph_id, last_glyph_id = read_big_endian_number(cblc_bytes, subtable_array_offset + 8 * subtable_index, 2), read_big_endian_number(cblc_bytes, subtable_array_offset + 8 * subtable_index + 2, 2)
			local subtable_relative_offset = read_big_endian_number(cblc_bytes, subtable_array_offset + 8 * subtable_index + 4, 4)
			if not (first_glyph_id and last_glyph_id and subtable_relative_offset) then return nil, true end
			if glyph_id >= first_glyph_id and glyph_id <= last_glyph_id then
				local subtable_offset = subtable_array_offset + subtable_relative_offset
				local index_format, image_format, image_data_offset = read_big_endian_number(cblc_bytes, subtable_offset, 2), read_big_endian_number(cblc_bytes, subtable_offset + 2, 2), read_big_endian_number(cblc_bytes, subtable_offset + 4, 4)
				if not (index_format and image_format and image_data_offset) then return nil, true end
				local glyph_index = glyph_id - first_glyph_id
				if index_format == 1 or index_format == 3 then
					local offset_byte_count = index_format == 1 and 4 or 2
					local start_offset, end_offset = read_big_endian_number(cblc_bytes, subtable_offset + 8 + glyph_index * offset_byte_count, offset_byte_count), read_big_endian_number(cblc_bytes, subtable_offset + 8 + (glyph_index + 1) * offset_byte_count, offset_byte_count)
					if not (start_offset and end_offset) then return nil, true end
					if end_offset <= start_offset then return nil end
					return { index_format = 1, image_format = image_format, image_offset = image_data_offset + start_offset, byte_count = end_offset - start_offset, glyph_metrics = "" }
				elseif index_format == 2 and subtable_offset + 20 <= cblc_bytes:size() then
					local image_byte_count = read_big_endian_number(cblc_bytes, subtable_offset + 8, 4) or 0
					return { index_format = 2, image_format = image_format, image_offset = image_data_offset + glyph_index * image_byte_count, byte_count = image_byte_count, glyph_metrics = cblc_bytes:text(subtable_offset + 12, 8) }
				end
				return nil, true
			end
		end
		return nil
	end

	return function(glyph_id, table_bytes_by_tag)
		--: is(table_bytes_by_tag, TableBytesByTag)
		local size_records, index_subtables, images = {}, {}, { cbdt_header }
		local subtable_offset, image_offset = 8 + strike_count * BITMAP_SIZE_RECORD_BYTES, #cbdt_header
		for strike_index = 0, strike_count - 1 do
			local record_offset = 8 + strike_index * BITMAP_SIZE_RECORD_BYTES
			local location, is_unsupported = find_bitmap(record_offset, glyph_id)
			if is_unsupported then return false end
			local index_subtable = ""
			if location then
				local image = read_table_bytes(cbdt, location.image_offset, location.byte_count)
				if not image then return false end
				index_subtable = serialize_uint16(0) .. serialize_uint16(0) .. serialize_uint32(8) .. serialize_uint16(location.index_format) .. serialize_uint16(location.image_format) .. serialize_uint32(image_offset)
					.. (location.index_format == 1 and serialize_uint32(0) .. serialize_uint32(location.byte_count) or serialize_uint32(location.byte_count) .. location.glyph_metrics)
				images[#images + 1] = image
				image_offset = image_offset + #image
			end
			size_records[#size_records + 1] = serialize_uint32(subtable_offset) .. serialize_uint32(#index_subtable) .. serialize_uint32(location and 1 or 0) .. cblc_bytes:text(record_offset + 12, 28) .. serialize_uint32(0)
				.. cblc_bytes:text(record_offset + 44, 4)
			index_subtables[#index_subtables + 1] = index_subtable
			subtable_offset = subtable_offset + #index_subtable
		end
		table_bytes_by_tag.CBLC = cblc_bytes:text(0, 8) .. concat(size_records) .. concat(index_subtables)
		table_bytes_by_tag.CBDT = concat(images)
		table_bytes_by_tag.maxp = table_bytes_by_tag.maxp or serialize_uint16(1)
		return true
	end
end

-- A face ------------------------------------------------------------------------

local function create_glyph_table_builder(tables)
	--: is(tables, Tables)
	--: returns(Optional(Function({ Number }, { Optional(TableBytesByTag) })))
	local glyph_count = tables.maxp and read_table_number(tables.maxp, 4, 2)
	local version = tables.maxp and read_table_bytes(tables.maxp, 0, 4)
	if not glyph_count or not version then return nil end
	-- The layers of a color glyph are glyphs. sbix and the tables for more than 65,535 glyphs aren't supported here.
	if tables.COLR or tables.sbix or tables.VARC or tables.GLYF or tables.LOCA then return nil end
	-- Without HVAR, HarfBuzz reads the width of each glyph from gvar.
	if tables.gvar and not tables.HVAR then return nil end
	local glyf, cff, cff2 = tables.glyf, tables["CFF "], tables.CFF2
	if (glyf and 1 or 0) + (cff and 1 or 0) + (cff2 and 1 or 0) > 1 then return nil end

	local table_writers = {}
	--: is(table_writers, List(GlyphTableWriter))
	if glyf then
		table_writers[#table_writers + 1] = create_glyf_writer(tables, glyph_count)
	elseif cff then
		table_writers[#table_writers + 1] = create_cff_writer(cff, glyph_count, false)
	elseif cff2 then
		table_writers[#table_writers + 1] = create_cff_writer(cff2, glyph_count, true)
	end
	if glyf or cff or cff2 then
		if #table_writers == 0 then return nil end
	end
	local cblc, cbdt = tables.CBLC, tables.CBDT
	if cblc and cbdt then
		local write_bitmap_tables = create_bitmap_writer(cblc, cbdt)
		if not write_bitmap_tables then return nil end
		table_writers[#table_writers + 1] = write_bitmap_tables
	end
	if #table_writers == 0 then return nil end

	return function(glyph_id)
		if glyph_id >= glyph_count then return nil end
		local table_bytes_by_tag = {}
		--: is(table_bytes_by_tag, TableBytesByTag)
		for _, write_tables in ipairs(table_writers) do
			if not write_tables(glyph_id, table_bytes_by_tag) then return nil end
		end
		-- Version 0.5 contains only the number of glyphs. HarfBuzz accepts it for all kinds of outlines.
		table_bytes_by_tag.maxp = "\0\0\80\0" .. (table_bytes_by_tag.maxp or serialize_uint16(1))
		return table_bytes_by_tag
	end
end

return create_glyph_table_builder
