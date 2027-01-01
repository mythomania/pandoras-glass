-- Selects the metadata for a cropped image: without outdated values such as dimensions, and without anything that may still show what was
-- cropped off (docs/metadata.md). Works as an allowlist: only copies what is known to be harmless.
local byte_functions = require("image.metadata.bytes")
local exif_edits = require("image.metadata.exif_edits")
local metadata_blocks = require("image.metadata.metadata_blocks")
local ai_generator_metadata = require("image.metadata.ai_generator_metadata")
local hash = require("web.hash")
local iptc = require("image.metadata.iptc")
local png_chunks = require("draw.png_chunk")
local image_metadata = require("image.metadata.image_metadata")
local tiff_structure = require("image.metadata.tiff")
local tag_labels = require("image.metadata.tag_labels")
local xmp_metadata = require("image.metadata.xmp")

local M = {}

--: local Chunk = png_chunks.PngChunk
-- name: The keyword of a "text", otherwise empty. bytes: For "iptc", Photoshop image resources.
--: MetadataPartType = OneOf("exif", "xmp", "iptc", "text")
--: MetadataPart = { block_type = MetadataPartType, name = String, bytes = String }

-- ImageMagick also writes EXIF values as separate texts.
local STALE_TEXT_NAMES = { "^exif:Orientation$", "^exif:Pixel[XY]Dimension$", "^exif:Image[WL]%a+$", "^exif:SubjectArea$", "^date:", "^png:", "^tiff:Orientation$" }
local PICTURE_TEXT_NAMES = { "^exif:Thumbnail", "^exif:MakerNote$", "^Thumb::" }
-- Smaller unknown parts are dropped without a message, because they're too small for a recognizable image.
local MAX_UNREPORTED_BYTES = 1000
-- The limit for the content of a JPEG segment after its identifier (T.81, B.1.1.4).
local MAX_SEGMENT_DATA_BYTES = 65535 - 2 - 40

-- What the message for the user calls the blocks that are never copied.
local REMOVED_BLOCK_LABELS = { extended_xmp = "large XMP data", thumbnail = "thumbnail", other_images = "other images", content_credentials = "Content Credentials", photoshop_layers = "Photoshop layers", trailing_data = "data after the image" }
--: is(REMOVED_BLOCK_LABELS, Map(String, String))

local function matches_any_pattern(name, patterns)
	--: is(name, String); is(patterns, List(String))
	--: returns(Boolean)
	for _, pattern in ipairs(patterns) do if name:find(pattern) then return true end end
	return false
end

-- Keywords are Latin-1 (11.3.3.2), of 1 to 79 bytes.
local function png_keyword_from_name(name)
	--: is(name, String)
	--: returns(String)
	local latin1 = name:gsub("([\194\195])([\128-\191])", function(first, second)
		--: is(first, String); is(second, String)
		return string.char((second:byte() or 0) + (first == "\195" and 64 or 0))
	end)
	return latin1:sub(1, 79)
end

local function create_text_chunk(name, text)
	--: is(name, String); is(text, String)
	--: returns(Chunk)
	if text:find("[\128-\255]") then return { chunk_type = "iTXt", data = png_keyword_from_name(name) .. "\0\0\0\0\0" .. text } end
	return { chunk_type = "tEXt", data = png_keyword_from_name(name) .. "\0" .. text }
end

-- Removes images in Base64, which are inputs of some ComfyUI nodes. JSON stays valid.
local function remove_encoded_pictures(name, text)
	--: is(name, String); is(text, String)
	--: returns(String)
	if name ~= "chara" and name ~= "ccv3" then return byte_functions.remove_encoded_data(text) end
	local content = hash.bytes_from_base64(text)
	local cleaned_content = byte_functions.remove_encoded_data(content)
	return cleaned_content == content and text or hash.base64_from_bytes(cleaned_content)
end

-- create_orientation_part(orientation): Returns EXIF metadata that only contains this orientation.
function M.create_orientation_part(orientation)
	--: is(orientation, Number)
	--: returns(MetadataPart)
	return { block_type = "exif", name = "", bytes = tiff_structure.create_orientation_exif(orientation) }
end

-- filter_for_cropped_image(metadata, w, h, orientation): Returns the parts to copy, and a message for the user about what was left out
-- because it may contain an image or is damaged, or nil.
--   w, h: The size of the cropped image as it's stored.
--   orientation: The EXIF orientation of the cropped image if it's a JPEG. nil for other formats, whose pixels are stored upright.
function M.filter_for_cropped_image(metadata, w, h, orientation)
	--: is(metadata, image_metadata.ImageMetadata); is(w, Number); is(h, Number); is(orientation, Optional(Number))
	--: returns(List(MetadataPart), Optional(String))
	local parts, text_names, removed_contents, is_content_removed, damaged_names = {}, {}, {}, {}, {} --: is(parts, List(MetadataPart)); is(text_names, Set(String)); is(removed_contents, List(String)); is(is_content_removed, Set(String)); is(damaged_names, List(String))
	local function report_removed(content)
		--: is(content, String)
		if not is_content_removed[content] then removed_contents[#removed_contents + 1], is_content_removed[content] = content, true end
	end
	--: is(report_removed, exif_edits.ReportRemovedContent)
	local needs_orientation = orientation ~= nil and orientation ~= 1
	local function add_part(block_type, name, part_bytes)
		--: is(block_type, MetadataPartType); is(name, String); is(part_bytes, String)
		--: returns()
		if orientation and #part_bytes > MAX_SEGMENT_DATA_BYTES then return report_removed("large metadata") end
		if block_type == "exif" then needs_orientation = false end
		parts[#parts + 1] = { block_type = block_type, name = name, bytes = part_bytes }
	end
	local function add_text(name, text)
		--: is(name, String); is(text, String)
		--: returns()
		text_names[name] = true
		if matches_any_pattern(name, STALE_TEXT_NAMES) or name == "" then return end
		if matches_any_pattern(name, PICTURE_TEXT_NAMES) then return report_removed(name:find("Maker") and "maker note" or "thumbnail") end
		local cleaned_text = remove_encoded_pictures(name, text)
		if cleaned_text ~= text then report_removed("images in texts") end
		if cleaned_text ~= "" then add_part("text", name, cleaned_text) end
	end
	for _, block in ipairs(metadata.found_metadata.blocks) do
		local error_message = nil --: is(error_message, Optional(String))
		if block.block_type == "exif" then
			local worked, new = pcall(function() return exif_edits.crop_exif(block.bytes, metadata.found_metadata.format_name == "TIFF", w, h, orientation or 1, report_removed) end)
			if not worked then error_message = new elseif new then add_part("exif", "", new) end
		elseif block.block_type == "xmp" then
			local worked, new = pcall(function() return xmp_metadata.crop_xmp(block.bytes, w, h, report_removed) end)
			if not worked then error_message = new elseif new then add_part("xmp", "", new) end
		elseif block.block_type == "iptc" then
			local worked, new = pcall(function() return iptc.remove_pictures(block.bytes, report_removed) end)
			if not worked then error_message = new
			elseif new and new ~= "" then
				add_part("iptc", "", "8BIM\4\4\0\0" .. byte_functions.bytes_from_unsigned_integer(#new, 4, false) .. new .. (#new % 2 == 1 and "\0" or ""))
			end
		elseif block.block_type == "text" then add_text(block.name, block.bytes)
		elseif block.block_type == "other" then
			if block.byte_count > MAX_UNREPORTED_BYTES then report_removed("unknown data") end
		elseif REMOVED_BLOCK_LABELS[block.block_type] then report_removed(REMOVED_BLOCK_LABELS[block.block_type] or "") end
		if error_message then damaged_names[#damaged_names + 1] = block.name end
	end
	-- Report unreadable parts, because they aren't copied.
	for _, problem in ipairs(metadata.container and metadata.found_metadata.problems or {}) do if problem.problem_source == "metadata" and #damaged_names == 0 then damaged_names[1] = "damaged metadata" end end
	-- Cropping destroys metadata hidden in the pixels, so it's written as text.
	local pixel_metadata = metadata.pixel_metadata
	if pixel_metadata then
		for name, text in pairs(ai_generator_metadata.fields_from_text(pixel_metadata.text) or { parameters = pixel_metadata.text }) do if not text_names[name] then add_text(name, text) end end
	end
	if needs_orientation then parts[#parts + 1] = M.create_orientation_part(orientation or 1) end
	local messages = {} --: is(messages, List(String))
	if not metadata.container then messages[1] = "Metadata of this format isn't copied." end
	if #removed_contents > 0 then messages[#messages + 1] = tag_labels.join_in_lines("Removed (could show the cropped area): ", removed_contents) end
	if #damaged_names > 0 then messages[#messages + 1] = tag_labels.join_in_lines("Removed (damaged): ", damaged_names) end
	return parts, #messages > 0 and table.concat(messages, "\n") or nil
end

-- png_chunks_from_parts(parts): Returns the chunks in the form that draw.png_encoder writes.
function M.png_chunks_from_parts(parts)
	--: is(parts, List(MetadataPart))
	--: returns(List(Chunk))
	local chunks = {} --: is(chunks, List(Chunk))
	for i, part in ipairs(parts) do
		chunks[i] = part.block_type == "exif" and { chunk_type = "eXIf", data = part.bytes } or part.block_type == "xmp" and { chunk_type = "iTXt", data = "XML:com.adobe.xmp\0\0\0\0\0" .. part.bytes }
			or part.block_type == "iptc" and { chunk_type = "tEXt", data = "Raw profile type iptc\0" .. metadata_blocks.serialize_raw_profile("iptc", part.bytes) } or create_text_chunk(part.name, part.bytes)
	end
	return chunks
end

function M.jpeg_segments_from_parts(parts)
	--: is(parts, List(MetadataPart))
	--: returns(String)
	local segments = {} --: is(segments, List(String))
	for i, part in ipairs(parts) do
		-- JPEG comments have no names.
		local marker, data = "\254", part.bytes
		if part.block_type == "exif" then marker, data = "\225", "Exif\0\0" .. data
		elseif part.block_type == "xmp" then marker, data = "\225", "http://ns.adobe.com/xap/1.0/\0" .. data
		elseif part.block_type == "iptc" then marker, data = "\237", "Photoshop 3.0\0" .. data end
		segments[i] = "\255" .. marker .. byte_functions.bytes_from_unsigned_integer(#data + 2, 2, false) .. data
	end
	return table.concat(segments)
end

return M
