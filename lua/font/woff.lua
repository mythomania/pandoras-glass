-- Unpacks WOFF 1.0 files (https://www.w3.org/TR/WOFF/), in which each table of a font is compressed with zlib.
local font_file = require("text.font_file")
local inflate = require("inflate")
local memories = require("bind.memory")

local M = {}

local HEADER_BYTES, ENTRY_BYTES = 44, 20
-- Limits for the size of all tables together, in bytes, and for their number.
local MAX_TOTAL_BYTES, MAX_TABLES = 2 ^ 28, 4096

-- Returns the bytes of the font file, or nil and an error message.
function M.unpack_woff(bytes, inflater)
	--: is(bytes, memories.View); is(inflater, inflate.inflate)
	--: returns(Optional(String), Optional(String))
	local read_number = font_file.read_big_endian_number
	local table_count = read_number(bytes, 12, 2)
	if not table_count or table_count == 0 or table_count > MAX_TABLES then return nil, "it's damaged" end
	local tables, total_size = {}, 0 --: is(tables, Map(String, String))
	for i = 0, table_count - 1 do
		local entry_offset = HEADER_BYTES + i * ENTRY_BYTES
		local table_offset, compressed_size, size = read_number(bytes, entry_offset + 4, 4), read_number(bytes, entry_offset + 8, 4), read_number(bytes, entry_offset + 12, 4)
		if not table_offset or not compressed_size or not size or table_offset + compressed_size > bytes:size() or compressed_size > size then return nil, "it's damaged" end
		total_size = total_size + size
		if total_size > MAX_TOTAL_BYTES then return nil, "it's too large" end
		local content = bytes:text(table_offset, compressed_size)
		if compressed_size < size then
			local decompressed_content = inflater.decompress(content, size)
			if not decompressed_content or #decompressed_content ~= size then return nil, "it's damaged" end
			content = decompressed_content
		end
		tables[bytes:text(entry_offset, 4)] = content
	end
	return font_file.serialize_font(tables), nil
end

return M
