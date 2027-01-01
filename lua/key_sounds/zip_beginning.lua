-- Finds the first folder of a ZIP from its first bytes, without reading the central directory: listing an archive with 20,000 entries takes a second.
--
--   zip_beginning.find_first_folder(first_bytes) -> name of the first top-level folder, or nil if these bytes don't contain one. Files before it are skipped as long as they are within these bytes
--
-- Local file headers: PKWARE APPNOTE.TXT 6.3.10, section 4.3.7. The result is only a hint, as the central directory at the end of the ZIP is authoritative.
local parts = require("files.formats.zip_parts")

local M = {}

-- The fixed part of a local file header, before the file name.
local LOCAL_HEADER_BYTES = 30

function M.find_first_folder(first_bytes)
	--: is(first_bytes, String)
	--: returns(Optional(String))
	local function read_integer(position, byte_count)
		--: is(position, Number); is(byte_count, Number)
		--: returns(Number)
		local value = 0
		for byte_offset = byte_count - 1, 0, -1 do value = value * 256 + (first_bytes:byte(position + byte_offset) or 0) end
		return value
	end
	local header_position = 1
	while first_bytes:sub(header_position, header_position + 3) == parts.LOCAL_FILE_HEADER_SIGNATURE do
		local name_bytes = read_integer(header_position + 26, 2)
		local path = first_bytes:sub(header_position + LOCAL_HEADER_BYTES, header_position + LOCAL_HEADER_BYTES + name_bytes - 1)
		if #path < name_bytes then return nil end
		local folder = path:match("^([^/]+)/")
		-- Added by macOS.
		if folder and folder ~= "__MACOSX" then return folder end
		-- The size is in a data descriptor after the content, so the position of the next header isn't known.
		if math.floor(read_integer(header_position + 6, 2) / parts.HAS_DATA_DESCRIPTOR) % 2 == 1 then return nil end
		header_position = header_position + LOCAL_HEADER_BYTES + name_bytes + read_integer(header_position + 28, 2) + read_integer(header_position + 18, 4)
	end
	return nil
end

return M
