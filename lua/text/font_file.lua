-- Font files (TrueType, OpenType and collections), read a table or a part of one at a time.
--
-- A file can change while it is open. Bytes that were read stay the same, but two reads can return parts of different versions.
local memory = require("bind.memory")

local M = {}

--: local View = memory.View
-- bytes(offset, byte_count): Returns fewer bytes at the end of the file, and nil if it can't be read.
--: FontFile = { read_at = Method({ Number, Number }, { Optional(View), Optional(String) }),
--:     size = Method({}, { Optional(Number), Optional(String) }), close = Method({}, {}) }

-- Returns nil if the view ends before.
local function read_big_endian_number(view, offset, byte_count)
	--: is(view, View); is(offset, Number); is(byte_count, Number)
	--: returns(Optional(Number))
	if offset < 0 or offset + byte_count > view:size() then return nil end
	local value = 0
	for i = offset, offset + byte_count - 1 do value = value * 256 + view:get(i) end
	return value
end
M.read_big_endian_number = read_big_endian_number

local FontTable = {}
FontTable.__index = FontTable

-- Returns nil unless the table has all of these bytes.
function FontTable:read_range(first_byte_offset, byte_count)
	--: is(first_byte_offset, Number); is(byte_count, Number)
	--: returns(Optional(View))
	if first_byte_offset < 0 or byte_count < 0 or first_byte_offset + byte_count > self.size then return nil end
	local bytes = (self.file:read_at(self.file_offset + first_byte_offset, byte_count))
	return bytes and bytes:size() == byte_count and bytes or nil
end

-- Reads the table the first time only. Returns fewer bytes if the file ends before, and nil if it can't be read.
function FontTable:read_all_bytes()
	--: returns(Optional(View))
	local whole_table = self.cached_bytes or (self.file:read_at(self.file_offset, self.size))
	self.cached_bytes = whole_table
	return whole_table
end

local function new_table(file, file_offset, size)
	--: is(file, FontFile); is(file_offset, Number); is(size, Number)
	--: returns(FontTable)
	return setmetatable({ file = file, file_offset = file_offset, size = size, cached_bytes = nil }, FontTable)
end

--: FontTablesByTag = Map(String, FontTable)

-- Returns where the table directory of each face begins in the file.
local function read_face_offsets(file)
	--: is(file, FontFile)
	local header = file:read_at(0, 12)
	if not header or header:size() < 12 then return {} end
	local signature = header:text(0, 4)
	if signature == "\0\1\0\0" or signature == "OTTO" or signature == "true" then return { 0 } end
	local face_count = signature == "ttcf" and read_big_endian_number(header, 8, 4)
	if not face_count or face_count >= 10000 then return {} end
	local offset_bytes = file:read_at(12, 4 * face_count)
	local offsets = {}
	for i = 1, face_count do
		local offset = offset_bytes and read_big_endian_number(offset_bytes, 4 * i - 4, 4)
		if not offset then return {} end
		offsets[i] = offset
	end
	return offsets
end

-- Returns the tables of each face. Returns an empty list for a file that isn't a font.
function M.list_face_tables(file)
	--: is(file, FontFile)
	--: returns(List(FontTablesByTag))
	local file_size = file:size() or 0
	local tables_by_face, table_by_range = {}, {}
	--: is(tables_by_face, List(FontTablesByTag))
	--: is(table_by_range, Map(String, FontTable))
	for i, start in ipairs(read_face_offsets(file)) do
		local header = file:read_at(start, 12)
		local table_count = header and read_big_endian_number(header, 4, 2) or 0
		local table_directory = file:read_at(start + 12, 16 * table_count)
		local tables = {}
		for k = 0, table_count - 1 do
			local file_offset, size = table_directory and read_big_endian_number(table_directory, 16 * k + 8, 4), table_directory and read_big_endian_number(table_directory, 16 * k + 12, 4)
			if table_directory and file_offset and size then
				local tag = table_directory:text(16 * k, 4)
				-- A damaged directory can contain sizes that there isn't enough memory for.
				size = math.max(0, math.min(size, file_size - file_offset))
				-- The faces of a collection share most tables.
				local range_key = file_offset .. ":" .. size
				local font_table = table_by_range[range_key] or new_table(file, file_offset, size)
				table_by_range[range_key] = font_table
				tables[tag] = tables[tag] or font_table
			end
		end
		tables_by_face[i] = tables
	end
	return tables_by_face
end

local function serialize_uint16(value) return string.char(math.floor(value / 256) % 256, value % 256) end
local function serialize_uint32(value) return serialize_uint16(math.floor(value / 65536)) .. serialize_uint16(value % 65536) end

-- Returns a table directory, and the offset after the contents. offset_by_content: Where each content already is in the file; new ones are
-- added.
-- contents: What follows the directories. next_offset: Where the next one begins.
local function serialize_table_directory(tables, offset_by_content, contents, next_offset)
	--: is(tables, Map(String, String)); is(offset_by_content, Map(String, Number)); is(contents, List(String)); is(next_offset, Number)
	--: returns(String, Number)
	local tags = {}
	for tag in pairs(tables) do tags[#tags + 1] = tag end
	table.sort(tags)
	local directory = {} --: is(directory, List(String))
	for i, tag in ipairs(tags) do
		local bytes = tables[tag] or ""
		local table_offset = offset_by_content[bytes]
		if not table_offset then
			table_offset = next_offset
			offset_by_content[bytes] = next_offset
			contents[#contents + 1] = bytes .. ("\0"):rep(-#bytes % 4)
			next_offset = next_offset + #bytes + -#bytes % 4
		end
		-- HarfBuzz ignores the checksum.
		directory[i] = tag .. serialize_uint32(0) .. serialize_uint32(table_offset) .. serialize_uint32(#bytes)
	end
	return "\0\1\0\0" .. serialize_uint16(#tags) .. ("\0"):rep(6) .. table.concat(directory), next_offset
end

local function get_directory_size(tables)
	--: is(tables, Map(String, String))
	--: returns(Number)
	local size = 12
	for _ in pairs(tables) do size = size + 16 end
	return size
end

-- Returns a font file with these tables, by tag.
function M.serialize_font(tables)
	--: is(tables, Map(String, String))
	--: returns(String)
	local contents = {} --: is(contents, List(String))
	local directory = serialize_table_directory(tables, {}, contents, get_directory_size(tables))
	return directory .. table.concat(contents)
end

-- Returns a font collection. Each font is given by its tables. Fonts share tables with equal content.
function M.serialize_collection(fonts)
	--: is(fonts, List(Map(String, String)))
	--: returns(String)
	local directory_offset, offset_by_content, contents, directory_offsets, directories = 12 + 4 * #fonts, {}, {}, {}, {} --: is(offset_by_content, Map(String, Number)); is(contents, List(String)); is(directory_offsets, List(String)); is(directories, List(String))
	local next_offset = directory_offset
	for _, tables in ipairs(fonts) do next_offset = next_offset + get_directory_size(tables) end
	for i, tables in ipairs(fonts) do
		directory_offsets[i] = serialize_uint32(directory_offset)
		directories[i], next_offset = serialize_table_directory(tables, offset_by_content, contents, next_offset)
		directory_offset = directory_offset + get_directory_size(tables)
	end
	return "ttcf" .. serialize_uint32(65536) .. serialize_uint32(#fonts) .. table.concat(directory_offsets) .. table.concat(directories) .. table.concat(contents)
end

return M
