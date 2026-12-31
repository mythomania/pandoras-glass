-- Metadata in GIF (89a): comments and extensions of applications.
--
--   read(bytes, found), without(bytes, way): as a Container (metadata.containers)
local byte_functions = require("image.metadata.bytes")
local metadata_blocks = require("image.metadata.metadata_blocks")

local M = {}

local read_unsigned_integer = byte_functions.read_unsigned_integer
local EXTENSION, IMAGE, TRAILER = 0x21, 0x2C, 0x3B
local COMMENT, APPLICATION = 0xFE, 0xFF
-- How often it repeats, and its color profile.
local KEPT_APPLICATION_IDS = { ["NETSCAPE2.0"] = true, ["ANIMEXTS1.0"] = true, ICCRGBG1012 = true } --: is(KEPT_APPLICATION_IDS, Set(String))
-- After an XMP packet, which isn't divided into blocks, come 256 bytes that lead any reader of blocks to the end.
local XMP_TRAILER_BYTES = 258

-- kind: an extension's label, or 0 for what isn't one. data: where its blocks begin.
--: GifPart = { extension_label = Number, start_position = Number, data_position = Number, end_position = Number }

local function split_parts(s, on_error)
	--: is(s, String); is(on_error, Optional(Function({ String }, {})))
	--: returns(List(GifPart), Number)
	local parts = {} --: is(parts, List(GifPart))
	local flags = read_unsigned_integer(s, 11, 1, true)
	local position = 14 + (flags >= 128 and 3 * 2 ^ (flags % 8 + 1) or 0)
	parts[1] = { extension_label = 0, start_position = 1, data_position = 1, end_position = position - 1 }
	local function find_position_after_blocks(block_position)
		--: is(block_position, Number)
		--: returns(Number)
		while true do
			local size = read_unsigned_integer(s, block_position, 1, true)
			block_position = block_position + 1 + size
			if size == 0 then return block_position end
		end
	end
	local worked, error_message = pcall(function()
		while true do
			local block_type = read_unsigned_integer(s, position, 1, true)
			if block_type == TRAILER then
				parts[#parts + 1] = { extension_label = 0, start_position = position, data_position = position, end_position = position }
				position = position + 1
				return
			elseif block_type == EXTENSION then
				local next_position = find_position_after_blocks(position + 2)
				parts[#parts + 1] = { extension_label = read_unsigned_integer(s, position + 1, 1, true), start_position = position, data_position = position + 2, end_position = next_position - 1 }
				position = next_position
			elseif block_type == IMAGE then
				local image_flags = read_unsigned_integer(s, position + 9, 1, true)
				local next_position = find_position_after_blocks(position + 10 + (image_flags >= 128 and 3 * 2 ^ (image_flags % 8 + 1) or 0) + 1)
				parts[#parts + 1] = { extension_label = 0, start_position = position, data_position = position, end_position = next_position - 1 }
				position = next_position
			else error("there is something unknown in it", 0) end
		end
	end)
	if not worked then
		if not on_error then error(error_message, 0) end
		on_error(error_message)
		position = #s + 1
	end
	return parts, position
end

local function join_blocks(s, position)
	--: is(s, String); is(position, Number)
	--: returns(String)
	local parts = {} --: is(parts, List(String))
	while true do
		local size = read_unsigned_integer(s, position, 1, true)
		if size == 0 then return table.concat(parts) end
		parts[#parts + 1] = s:sub(position + 1, position + size)
		position = position + 1 + size
	end
end

function M.read_metadata(s, found_metadata)
	--: is(s, String); is(found_metadata, metadata_blocks.FoundMetadata)
	--: returns()
	found_metadata.width, found_metadata.height = read_unsigned_integer(s, 7, 2, true), read_unsigned_integer(s, 9, 2, true)
	local parts, end_position = split_parts(s, function(error_message) metadata_blocks.add_problem(found_metadata, "File", error_message) end)
	for _, part in ipairs(parts) do
		if part.extension_label == COMMENT then metadata_blocks.add_block(found_metadata, "text", "Comment", byte_functions.utf8_from_utf8_or_latin1(join_blocks(s, part.data_position)))
		elseif part.extension_label == APPLICATION then
			local application_id = s:sub(part.data_position + 1, part.data_position + 11)
			if application_id == "XMP DataXMP" then metadata_blocks.add_block(found_metadata, "xmp", "XMP", s:sub(part.data_position + 12, part.end_position - XMP_TRAILER_BYTES))
			elseif application_id == "ICCRGBG1012" then metadata_blocks.add_block(found_metadata, "icc", "Color profile", join_blocks(s, part.data_position + 12))
			elseif not KEPT_APPLICATION_IDS[application_id] then metadata_blocks.add_block(found_metadata, "other", "Extension " .. byte_functions.utf8_from_utf8_or_latin1((application_id:gsub("%c", "?"))), s:sub(part.data_position, part.end_position)) end
		end
	end
	if end_position <= #s then metadata_blocks.add_block(found_metadata, "other", "Data after the image", s:sub(end_position)) end
end

function M.remove_metadata(s)
	--: is(s, String)
	--: returns(String)
	local parts = {} --: is(parts, List(String))
	for _, part in ipairs((split_parts(s, nil))) do
		if part.extension_label == COMMENT or part.extension_label == APPLICATION and not KEPT_APPLICATION_IDS[s:sub(part.data_position + 1, part.data_position + 11)] then continue end
		parts[#parts + 1] = s:sub(part.start_position, part.end_position)
	end
	return table.concat(parts)
end

return M
