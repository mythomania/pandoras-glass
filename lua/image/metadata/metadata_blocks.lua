-- The metadata that was found in a file, as blocks of the standards that define it, before anybody has looked at what they mean.
--
--   new(format) -> Found
--   add(found, kind, name, bytes): kind: "exif" (as TIFF, without the "Exif" before it), "xmp" (a packet), "iptc" (IIM), "icc", "text" (name: its keyword; bytes: UTF-8), or "other": something that isn't
--     read any further, of which only the size counts
--   fail(found, what, why): a part that can't be read
--   attempt_part(found, what, f): runs f, and lists its error
--   profile(found, name, value): a text "Raw profile type NAME", as ImageMagick writes other metadata into PNG
--   raw_profile(name, bytes) -> the value of such a text
--   resources(found, bytes): the resources of Photoshop, one of which is IPTC
local byte_functions = require("image.metadata.bytes")

local M = {}

--: MetadataBlock = { block_type = String, name = String, bytes = String, byte_count = Number }
--: MetadataProblem = { part_name = String, error_message = String }
-- is_lossless: the pixels are those that were saved, so there can be data in their lowest bits. bits: for each color, if known
--: FoundMetadata = { format_name = String, width = Optional(Number), height = Optional(Number), bits_per_channel = Optional(Number), is_lossless = Boolean, is_animated = Boolean, blocks = List(MetadataBlock), problems = List(MetadataProblem) }

-- For a whole file: how many blocks, and how many bytes of decompressed text.
M.MAX_BLOCKS, M.MAX_TEXT_BYTES = 5000, 16 * 2 ^ 20

function M.create_found_metadata(format_name)
	--: is(format_name, String)
	--: returns(FoundMetadata)
	return { format_name = format_name, width = nil, height = nil, bits_per_channel = nil, is_lossless = false, is_animated = false, blocks = {}, problems = {} }
end

function M.add_block(found_metadata, block_type, name, bytes)
	--: is(found_metadata, FoundMetadata); is(block_type, String); is(name, String); is(bytes, String)
	--: returns()
	if #found_metadata.blocks >= M.MAX_BLOCKS then error("it has too many parts", 0) end
	if block_type == "iptc" then bytes = bytes:gsub("%z+$", "") end
	-- Some programs write the same metadata in two places, or the same comment for every frame of a GIF.
	for _, block in ipairs((block_type == "iptc" or block_type == "xmp" or block_type == "exif" or block_type == "text") and found_metadata.blocks or {}) do if block.block_type == block_type and block.bytes == bytes and (block_type ~= "text" or block.name == name) then return end end
	found_metadata.blocks[#found_metadata.blocks + 1] = { block_type = block_type, name = name, bytes = block_type == "other" and "" or bytes, byte_count = #bytes }
end

function M.add_problem(found_metadata, part_name, error_message)
	--: is(found_metadata, FoundMetadata); is(part_name, String); is(error_message, String)
	--: returns()
	if #found_metadata.problems < 100 then found_metadata.problems[#found_metadata.problems + 1] = { part_name = part_name, error_message = error_message } end
end

function M.attempt_part(found_metadata, part_name, read_part)
	--: is(found_metadata, FoundMetadata); is(part_name, String); is(read_part, Function({}, {}))
	--: returns()
	local ok, error_message = pcall(function()
		read_part()
	end)
	if not ok then M.add_problem(found_metadata, part_name, error_message) end
end

local IPTC_RESOURCE_ID = 0x0404
local RESOURCE_NAMES = { [0x0409] = "Thumbnail (Photoshop)", [0x040C] = "Thumbnail (Photoshop)" } --: is(RESOURCE_NAMES, Map(Number, String))

function M.add_photoshop_resources(found_metadata, s)
	--: is(found_metadata, FoundMetadata); is(s, String)
	--: returns()
	local position = 1
	while position + 11 <= #s and s:sub(position, position + 3) == "8BIM" do
		local id, name_length = byte_functions.read_unsigned_integer(s, position + 4, 2, false), byte_functions.read_unsigned_integer(s, position + 6, 1, false)
		-- The name with its length, and the data, are padded to an even size.
		local size_position = position + 6 + name_length + 1 + (name_length + 1) % 2
		local size = byte_functions.read_unsigned_integer(s, size_position, 4, false)
		local data = byte_functions.read_byte_range(s, size_position + 4, size)
		if id == IPTC_RESOURCE_ID then M.add_block(found_metadata, "iptc", "IPTC", data) else M.add_block(found_metadata, "other", RESOURCE_NAMES[id] or ("Photoshop resource %d"):format(id), data) end
		position = size_position + 4 + size + size % 2
	end
end

function M.add_raw_profile(found_metadata, name, value)
	--: is(found_metadata, FoundMetadata); is(name, String); is(value, String)
	--: returns()
	local profile_type, digits = value:match("^%s*(%S+)%s+%d+%s+(.*)$")
	if not profile_type or not digits then error("it isn't written as expected", 0) end
	digits = digits:gsub("%s+", "")
	if digits:find("%X") then error("it isn't written as expected", 0) end
	local data = digits:gsub("%x%x", function(hex_byte)
		--: is(hex_byte, String)
		return string.char(tonumber(hex_byte, 16) or 0)
	end)
	-- "APP1" can be EXIF or XMP.
	local exif, xmp = data:match("^Exif%z%z(.*)$"), data:match("^http://ns%.adobe%.com/xap/1%.0/%z(.*)$")
	if exif then M.add_block(found_metadata, "exif", "EXIF", exif)
	elseif xmp then M.add_block(found_metadata, "xmp", "XMP", xmp)
	elseif name == "exif" then M.add_block(found_metadata, "exif", "EXIF", data)
	elseif name == "xmp" then M.add_block(found_metadata, "xmp", "XMP", data)
	elseif name == "iptc" or name == "8bim" then
		if data:sub(1, 4) == "8BIM" then M.add_photoshop_resources(found_metadata, data) else M.add_block(found_metadata, "iptc", "IPTC", data) end
	elseif name == "icc" or name == "icm" then M.add_block(found_metadata, "icc", "Color profile", data)
	else M.add_block(found_metadata, "other", "Raw profile type " .. name, data) end
end

function M.serialize_raw_profile(name, bytes)
	--: is(name, String); is(bytes, String)
	--: returns(String)
	local digits = bytes:gsub(".", function(byte)
		--: is(byte, String)
		return ("%02x"):format(byte:byte() or 0)
	end)
	local lines = digits:gsub(("."):rep(72), "%0\n")
	return "\n" .. name .. "\n" .. ("%8d"):format(#bytes) .. "\n" .. lines .. "\n"
end

return M
