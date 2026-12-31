-- Collects the metadata of a file as blocks of the standards that define it, without interpreting them.
local byte_functions = require("image.metadata.bytes")

local M = {}

-- "other_images" are further images in the same file, "trailing_data" is what follows the end of the image, and "other" is anything
-- unknown.
--: MetadataBlockType = OneOf("exif", "xmp", "extended_xmp", "iptc", "icc", "text", "thumbnail", "other_images", "content_credentials", "photoshop_layers", "trailing_data", "other")
-- name: For the user. For "text", the keyword. bytes: Empty for the types from "thumbnail" on, which nothing reads. byte_count: The size in
-- the file.
--: MetadataBlock = { block_type = MetadataBlockType, name = String, bytes = String, byte_count = Number }
-- problem_source: What can't be read. "metadata" includes the file as a whole. part_name: For the user.
--: MetadataProblem = { problem_source = OneOf("metadata", "color_profile", "pixels"), part_name = String, error_message = String }
-- is_lossless: The file has the pixels exactly as they were saved, so there can be data in their lowest bits.
--: FoundMetadata = { format_name = String, width = Optional(Number), height = Optional(Number), bits_per_channel = Optional(Number), is_lossless = Boolean, is_animated = Boolean, blocks = List(MetadataBlock), problems = List(MetadataProblem) }

-- Limits for a whole file.
local MAX_BLOCKS = 5000
local READABLE_BLOCK_TYPES = { exif = true, xmp = true, extended_xmp = true, iptc = true, icc = true, text = true } --: is(READABLE_BLOCK_TYPES, Set(String))
M.MAX_TEXT_BYTES = 16 * 2 ^ 20

function M.create_found_metadata(format_name)
	--: is(format_name, String)
	--: returns(FoundMetadata)
	return { format_name = format_name, width = nil, height = nil, bits_per_channel = nil, is_lossless = false, is_animated = false, blocks = {}, problems = {} }
end

function M.add_block(found_metadata, block_type, name, bytes)
	--: is(found_metadata, FoundMetadata); is(block_type, MetadataBlockType); is(name, String); is(bytes, String)
	--: returns()
	if #found_metadata.blocks >= MAX_BLOCKS then error("it has too many parts", 0) end
	if block_type == "iptc" then bytes = bytes:gsub("%z+$", "") end
	-- Skip duplicates. Some programs write the same metadata in two places, or the same comment for each frame of a GIF.
	for _, block in ipairs((block_type == "iptc" or block_type == "xmp" or block_type == "extended_xmp" or block_type == "exif" or block_type == "text") and found_metadata.blocks or {}) do if block.block_type == block_type and block.bytes == bytes and (block_type ~= "text" or block.name == name) then return end end
	found_metadata.blocks[#found_metadata.blocks + 1] = { block_type = block_type, name = name, bytes = READABLE_BLOCK_TYPES[block_type] and bytes or "", byte_count = #bytes }
end

local function add_problem_from(found_metadata, problem)
	--: is(found_metadata, FoundMetadata); is(problem, MetadataProblem)
	--: returns()
	if #found_metadata.problems < 100 then found_metadata.problems[#found_metadata.problems + 1] = problem end
end

function M.add_problem(found_metadata, part_name, error_message)
	--: is(found_metadata, FoundMetadata); is(part_name, String); is(error_message, String)
	--: returns()
	add_problem_from(found_metadata, { problem_source = "metadata", part_name = part_name, error_message = error_message })
end

function M.add_pixel_problem(found_metadata, error_message)
	--: is(found_metadata, FoundMetadata); is(error_message, String)
	--: returns()
	add_problem_from(found_metadata, { problem_source = "pixels", part_name = "Metadata in the pixels", error_message = error_message })
end

-- attempt_part(found_metadata, part_name, read_part): Runs read_part(). If it raises an error, adds this to the problems.
function M.attempt_part(found_metadata, part_name, read_part)
	--: is(found_metadata, FoundMetadata); is(part_name, String); is(read_part, Function({}, {}))
	--: returns()
	local ok, error_message = pcall(function()
		read_part()
	end)
	if not ok then M.add_problem(found_metadata, part_name, error_message) end
end

-- attempt_color_profile(found_metadata, read_profile): Adds the ICC profile that read_profile() returns. If it raises an error, adds this
-- to the problems.
function M.attempt_color_profile(found_metadata, read_profile)
	--: is(found_metadata, FoundMetadata); is(read_profile, Function({}, { String }))
	--: returns()
	local ok, result = pcall(function() M.add_block(found_metadata, "icc", "Color profile", read_profile()) end)
	if not ok then add_problem_from(found_metadata, { problem_source = "color_profile", part_name = "Color profile", error_message = result }) end
end

local IPTC_RESOURCE_ID = 0x0404
local THUMBNAIL_RESOURCE_IDS = { [0x0409] = true, [0x040C] = true } --: is(THUMBNAIL_RESOURCE_IDS, Set(Number))

-- add_photoshop_resources(found_metadata, s): Adds the Photoshop image resources, one of which contains IPTC.
function M.add_photoshop_resources(found_metadata, s)
	--: is(found_metadata, FoundMetadata); is(s, String)
	--: returns()
	local position = 1
	while position + 11 <= #s and s:sub(position, position + 3) == "8BIM" do
		local id, name_length = byte_functions.read_unsigned_integer(s, position + 4, 2, false), byte_functions.read_unsigned_integer(s, position + 6, 1, false)
		-- The name (including its length byte) and the data are padded to an even size.
		local size_position = position + 6 + name_length + 1 + (name_length + 1) % 2
		local size = byte_functions.read_unsigned_integer(s, size_position, 4, false)
		local data = byte_functions.read_byte_range(s, size_position + 4, size)
		if id == IPTC_RESOURCE_ID then M.add_block(found_metadata, "iptc", "IPTC", data) elseif THUMBNAIL_RESOURCE_IDS[id] then M.add_block(found_metadata, "thumbnail", "Thumbnail (Photoshop)", data) else M.add_block(found_metadata, "other", ("Photoshop resource %d"):format(id), data) end
		position = size_position + 4 + size + size % 2
	end
end

-- add_raw_profile(found_metadata, name, value): Adds the metadata of a PNG text "Raw profile type NAME", which ImageMagick writes.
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

-- serialize_raw_profile(name, bytes): Returns the value of such a text.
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
