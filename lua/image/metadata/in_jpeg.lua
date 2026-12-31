-- Reads and removes the metadata of JPEG files (ITU-T T.81): segments before the image data, and data after its end.
local byte_functions = require("image.metadata.bytes")
local metadata_blocks = require("image.metadata.metadata_blocks")
local tiff_structure = require("image.metadata.tiff")

local M = {}

local read_unsigned_integer = byte_functions.read_unsigned_integer
local SOS, EOI, COM, APP0, APP15 = 0xDA, 0xD9, 0xFE, 0xE0, 0xEF
local EXIF, XMP, EXTENDED_XMP, ICC, PHOTOSHOP = "Exif\0", "http://ns.adobe.com/xap/1.0/\0", "http://ns.adobe.com/xmp/extension/\0", "ICC_PROFILE\0", "Photoshop 3.0\0"
-- Extended XMP can contain whole images.
local MAX_EXTENDED_XMP_BYTES = 16 * 2 ^ 20

-- marker_position: Position of the marker. end_position: Last byte of the segment. For SOS, this includes the image data after it.
--: JpegSegment = { marker = Number, marker_position = Number, data_position = Number, end_position = Number }

-- Returns the segments up to and including EOI, and the position after them. Without on_error, raises an error if the file is truncated.
local function read_segments(s, on_error)
	--: is(s, String); is(on_error, Optional(Function({ String }, {})))
	--: returns(List(JpegSegment), Number)
	local segments, position = {}, 3 --: is(segments, List(JpegSegment))
	local function fail(error_message)
		--: is(error_message, String)
		--: returns(List(JpegSegment), Number)
		if not on_error then error(error_message, 0) end
		on_error(error_message)
		return segments, #s + 1
	end
	while true do
		-- Any number of 0xFF bytes can precede a marker.
		position = s:match("^\255*()\255[^\255]", position) or position
		if position + 1 > #s then return fail("the file is truncated") end
		if s:byte(position) ~= 0xFF then return fail("a JPEG marker is missing") end
		local marker = s:byte(position + 1) or 0
		if marker == EOI then
			segments[#segments + 1] = { marker = marker, marker_position = position, data_position = position + 2, end_position = position + 1 }
			return segments, position + 2
		elseif marker == 1 or marker >= 0xD0 and marker <= 0xD7 then
			position = position + 2
		else
			local size = position + 3 <= #s and read_unsigned_integer(s, position + 2, 2, false) or 0
			local end_position = position + 1 + size
			if size < 2 or end_position > #s then return fail("the file is truncated") end
			if marker == SOS then
				local next_marker_position = s:find("\255[^%z\255\208-\215]", end_position + 1)
				if not next_marker_position then return fail("the image data is truncated") end
				end_position = next_marker_position - 1
			end
			segments[#segments + 1] = { marker = marker, marker_position = position, data_position = position + 4, end_position = end_position }
			position = end_position + 1
		end
	end
end

-- list_segments(s): Returns all segments up to the end of the image. Raises an error if the file is truncated.
function M.list_segments(s)
	--: is(s, String)
	--: returns(List(JpegSegment))
	return (read_segments(s, nil))
end

-- is_frame_marker(marker): Returns whether this marker starts a frame (SOF), whose header has the size of the image.
function M.is_frame_marker(marker)
	--: is(marker, Number)
	--: returns(Boolean)
	return marker >= 0xC0 and marker <= 0xCF and marker ~= 0xC4 and marker ~= 0xC8 and marker ~= 0xCC
end

local function identify_segment(marker, data)
	--: is(marker, Number); is(data, String)
	--: returns(metadata_blocks.MetadataBlockType, String)
	local segment_name = "APP" .. marker - APP0
	if data:sub(1, 4) == "MPF\0" then return "other_images", "Other images (MPF)" end
	if data:sub(1, 5) == "JFXX\0" then return "thumbnail", "Thumbnail (JFIF)" end
	if marker == 0xEB and data:sub(1, 2) == "JP" then return "content_credentials", "Content Credentials (C2PA)" end
	local identifier = data:match("^([%w%p ]+)%z")
	return "other", identifier and #identifier < 60 and segment_name .. " (" .. identifier .. ")" or segment_name
end

function M.read_metadata(s, found_metadata)
	--: is(s, String); is(found_metadata, metadata_blocks.FoundMetadata)
	--: returns()
	local segments, end_position = read_segments(s, function(error_message) metadata_blocks.add_problem(found_metadata, "File", error_message) end)
	local extended_xmp_parts, extended_xmp_sizes, profile_parts, resource_parts = {}, {}, {}, {}
	--: is(extended_xmp_parts, Map(String, List(byte_functions.BytePatch))); is(extended_xmp_sizes, Map(String, Number)); is(profile_parts, List(String)); is(resource_parts, List(String))
	for _, segment in ipairs(segments) do
		local marker = segment.marker
		if M.is_frame_marker(marker) and not found_metadata.width then
			metadata_blocks.attempt_part(found_metadata, "Dimensions", function() found_metadata.bits_per_channel, found_metadata.height, found_metadata.width = read_unsigned_integer(s, segment.data_position, 1, false), read_unsigned_integer(s, segment.data_position + 1, 2, false), read_unsigned_integer(s, segment.data_position + 3, 2, false) end)
		end
		if marker ~= COM and (marker < APP0 or marker > APP15) then continue end
		local data = s:sub(segment.data_position, segment.end_position)
		metadata_blocks.attempt_part(found_metadata, "Segment at " .. segment.marker_position - 1, function()
			if marker == COM then metadata_blocks.add_block(found_metadata, "text", "Comment", byte_functions.utf8_from_utf8_or_latin1((data:gsub("%z+$", ""))))
			elseif marker == APP0 and data:sub(1, 5) == "JFIF\0" then
				if #data > 14 then metadata_blocks.add_block(found_metadata, "thumbnail", "Thumbnail (JFIF)", data:sub(15)) end
			elseif marker == 0xE1 and data:sub(1, #EXIF) == EXIF then metadata_blocks.add_block(found_metadata, "exif", "EXIF", data:sub(#EXIF + 2))
			elseif marker == 0xE1 and data:sub(1, #XMP) == XMP then metadata_blocks.add_block(found_metadata, "xmp", "XMP", data:sub(#XMP + 1))
			elseif marker == 0xE1 and data:sub(1, #EXTENDED_XMP) == EXTENDED_XMP then
				-- The ID that all parts of one packet have in common, the size of the packet, and the offset of this part in it.
				local id, size, offset = data:sub(#EXTENDED_XMP + 1, #EXTENDED_XMP + 32), read_unsigned_integer(data, #EXTENDED_XMP + 33, 4, false), read_unsigned_integer(data, #EXTENDED_XMP + 37, 4, false)
				local parts = extended_xmp_parts[id] or {} --: is(parts, List(byte_functions.BytePatch))
				parts[#parts + 1] = { start_position = offset + 1, replacement_bytes = data:sub(#EXTENDED_XMP + 41) }
				extended_xmp_parts[id], extended_xmp_sizes[id] = parts, size
			elseif marker == 0xE2 and data:sub(1, #ICC) == ICC then profile_parts[read_unsigned_integer(data, #ICC + 1, 1, false)] = data:sub(#ICC + 3)
			elseif marker == 0xED and data:sub(1, #PHOTOSHOP) == PHOTOSHOP then resource_parts[#resource_parts + 1] = data:sub(#PHOTOSHOP + 1)
			elseif marker == 0xEE and data:sub(1, 5) == "Adobe" then return
			else
				local block_type, name = identify_segment(marker, data)
				metadata_blocks.add_block(found_metadata, block_type, name, data)
			end
		end)
	end
	for id, parts in pairs(extended_xmp_parts) do
		metadata_blocks.attempt_part(found_metadata, "Extended XMP", function()
			local size, next_position, xmp_parts = extended_xmp_sizes[id] or 0, 1, {} --: is(xmp_parts, List(String))
			if size > MAX_EXTENDED_XMP_BYTES then error("it's larger than 16 MiB", 0) end
			table.sort(parts, function(a, b) return a.start_position < b.start_position end)
			for _, part in ipairs(parts) do
				if part.start_position ~= next_position then error("a part is missing", 0) end
				xmp_parts[#xmp_parts + 1] = part.replacement_bytes
				next_position = next_position + #part.replacement_bytes
			end
			if next_position ~= size + 1 then error("a part is missing", 0) end
			metadata_blocks.add_block(found_metadata, "extended_xmp", "Extended XMP", table.concat(xmp_parts))
		end)
	end
	if next(profile_parts) then metadata_blocks.attempt_color_profile(found_metadata, function() return table.concat(profile_parts) end) end
	-- Resources can be spread over several segments.
	if #resource_parts > 0 then metadata_blocks.attempt_part(found_metadata, "Photoshop resources", function() metadata_blocks.add_photoshop_resources(found_metadata, table.concat(resource_parts)) end) end
	if end_position <= #s then metadata_blocks.add_block(found_metadata, "trailing_data", "Data after the image", s:sub(end_position)) end
end

function M.remove_metadata(s, orientation)
	--: is(s, String); is(orientation, Number)
	--: returns(String)
	local parts, is_orientation_written = { "\255\216" }, orientation == 1 --: is(parts, List(String)); is(is_orientation_written, Boolean)
	local function write_orientation()
		if is_orientation_written then return end
		is_orientation_written = true
		local exif = EXIF .. "\0" .. tiff_structure.create_orientation_exif(orientation)
		parts[#parts + 1] = "\255\225" .. byte_functions.bytes_from_unsigned_integer(#exif + 2, 2, false) .. exif
	end
	for _, segment in ipairs((read_segments(s, nil))) do
		local marker, data = segment.marker, s:sub(segment.data_position, segment.data_position + 15)
		if marker == APP0 and data:sub(1, 5) == "JFIF\0" then
			-- The last two bytes are the size of a thumbnail.
			parts[#parts + 1] = "\255\224\0\16" .. byte_functions.read_byte_range(s, segment.data_position, 12) .. "\0\0"
			write_orientation()
			continue
		end
		local is_kept = marker == 0xE2 and data:sub(1, #ICC) == ICC or marker == 0xEE and data:sub(1, 5) == "Adobe" or marker ~= COM and (marker < APP0 or marker > APP15)
		if is_kept then
			write_orientation()
			parts[#parts + 1] = s:sub(segment.marker_position, segment.end_position)
		end
	end
	return table.concat(parts)
end

return M
