-- Changes EXIF so that it fits a cropped image.
local byte_functions = require("image.metadata.bytes")
local exif_tags = require("image.metadata.exif_tags")
local in_tiff = require("image.metadata.in_tiff")
local tiff_structure = require("image.metadata.tiff")

local M = {}

-- Called with a description of each content that is left out because it may contain an image.
--: ReportRemovedContent = Function({ String }, {})

local WIDTH_TAGS, HEIGHT_TAGS = { [256] = true, [40962] = true }, { [257] = true, [40963] = true } --: is(WIDTH_TAGS, Set(Number)); is(HEIGHT_TAGS, Set(Number))
-- Which directories can contain which others. This also prevents cycles in damaged files.
local CHILD_DIRECTORY_NAMES = { Image = { [34665] = "Exif", [34853] = "GPS" }, Exif = { [40965] = "Interoperability" } } --: is(CHILD_DIRECTORY_NAMES, Map(String, Map(Number, String)))
-- Outdated after cropping: the position of the subject. Handled as separate blocks: XMP, IPTC and Photoshop data. Offsets of image data:
-- strips, tiles, JPEG. Pointers to other directories are written again.
local REMOVED_TAGS = { [37396] = true, [41492] = true, [700] = true, [33723] = true, [34377] = true, [34675] = true, [273] = true, [279] = true, [324] = true, [325] = true, [513] = true, [514] = true, [34665] = true, [34853] = true, [40965] = true } --: is(REMOVED_TAGS, Set(Number))
local PICTURE_TAGS = { [330] = "other images", [37724] = "Photoshop layers", [37500] = "maker note", [50740] = "maker note" } --: is(PICTURE_TAGS, Map(Number, String))
-- Larger values are only kept if they are text.
local MAX_UNCHECKED_BYTES = 1000

local function is_harmless(tiff, directory_name, tag)
	--: is(tiff, tiff_structure.Tiff); is(directory_name, String); is(tag, tiff_structure.TiffTag)
	--: returns(Boolean)
	if tag.byte_count <= MAX_UNCHECKED_BYTES then return true end
	if exif_tags.get_tag_label(directory_name, tag.tag_number) == "Tag " .. tag.tag_number then return false end
	local text = exif_tags.is_text_tag(directory_name, tag) and exif_tags.format_tag_value(tiff, directory_name, tag)
	return text and not text:find("[%z\1-\8\14-\31]") and not byte_functions.has_encoded_data(text) or false
end

-- Returns the bytes of a directory followed by those of its child directories, or "" if nothing of it is kept.
-- directory_offset: Its offset in the new EXIF.
local function copy_directory(tiff, directory_name, directory_offset, is_tiff_file, report_removed)
	--: is(tiff, tiff_structure.Tiff); is(directory_name, String); is(directory_offset, Number); is(is_tiff_file, Boolean); is(report_removed, ReportRemovedContent)
	--: returns(String)
	local directory = nil --: is(directory, Optional(tiff_structure.TiffDirectory))
	for _, candidate in ipairs(tiff.directories) do if candidate.name == directory_name and not directory then directory = candidate end end
	if not directory then return "" end
	local kept_tags, child_names = {}, CHILD_DIRECTORY_NAMES[directory_name] or {} --: is(kept_tags, List(tiff_structure.TiffTag)); is(child_names, Map(Number, String))
	for _, tag in ipairs(directory.tags) do
		local tag_number = tag.tag_number
		local child_name = child_names[tag_number]
		if child_name then
			if copy_directory(tiff, child_name, 0, is_tiff_file, function() end) ~= "" then kept_tags[#kept_tags + 1] = tag end
		elseif PICTURE_TAGS[tag_number] then report_removed(PICTURE_TAGS[tag_number] or "")
		elseif not REMOVED_TAGS[tag_number] and not (is_tiff_file and directory_name == "Image" and in_tiff.IMAGE_TAGS[tag_number]) then
			if is_harmless(tiff, directory_name, tag) then kept_tags[#kept_tags + 1] = tag else report_removed("unknown data") end
		end
	end
	if #kept_tags == 0 then return "" end
	local directory_parts, value_parts, next_offset = { byte_functions.bytes_from_unsigned_integer(#kept_tags, 2, tiff.is_little_endian) }, {}, directory_offset + 2 + #kept_tags * 12 + 4 --: is(directory_parts, List(String)); is(value_parts, List(String))
	for _, tag in ipairs(kept_tags) do
		local child_name, value_bytes = child_names[tag.tag_number], byte_functions.read_byte_range(tiff.bytes, tag.value_position, tag.byte_count)
		local number_and_type = byte_functions.read_byte_range(tiff.bytes, tag.entry_position, 4)
		if child_name then
			local child_bytes = copy_directory(tiff, child_name, next_offset, is_tiff_file, report_removed)
			directory_parts[#directory_parts + 1] = number_and_type:sub(1, 2) .. byte_functions.bytes_from_unsigned_integer(4, 2, tiff.is_little_endian) .. byte_functions.bytes_from_unsigned_integer(1, 4, tiff.is_little_endian) .. byte_functions.bytes_from_unsigned_integer(next_offset, 4, tiff.is_little_endian)
			value_parts[#value_parts + 1], next_offset = child_bytes, next_offset + #child_bytes
		else
			-- Drop anything that is hidden after the terminating zero.
			if tag.field_type == 2 then value_bytes = tiff_structure.read_text(tiff, tag) .. "\0" end
			directory_parts[#directory_parts + 1] = number_and_type .. byte_functions.bytes_from_unsigned_integer(tag.field_type == 2 and #value_bytes or tag.value_count, 4, tiff.is_little_endian)
			if #value_bytes <= 4 then directory_parts[#directory_parts + 1] = value_bytes .. ("\0"):rep(4 - #value_bytes)
			else
				value_bytes = value_bytes .. (#value_bytes % 2 == 1 and "\0" or "")
				directory_parts[#directory_parts + 1] = byte_functions.bytes_from_unsigned_integer(next_offset, 4, tiff.is_little_endian)
				value_parts[#value_parts + 1], next_offset = value_bytes, next_offset + #value_bytes
			end
		end
	end
	return table.concat(directory_parts) .. "\0\0\0\0" .. table.concat(value_parts)
end

-- crop_exif(s, is_tiff_file, w, h, orientation, report_removed): Returns the EXIF for a cropped image, or nil if it would be empty. Raises
-- an error if `s` can't be parsed.
-- The result is written from scratch with only the directories Image, Exif, GPS and Interoperability. Data that no tag points to is lost,
-- such as a preview that only the maker note refers to.
--   is_tiff_file: `s` is a whole TIFF file.
--   w, h: Size of the cropped image as it's stored.
--   orientation: EXIF orientation of the cropped image. 1 if the orientation is already applied to its pixels.
function M.crop_exif(s, is_tiff_file, w, h, orientation, report_removed)
	--: is(s, String); is(is_tiff_file, Boolean); is(w, Number); is(h, Number); is(orientation, Number); is(report_removed, ReportRemovedContent)
	--: returns(Optional(String))
	local old_tiff = tiff_structure.parse_tiff(s, is_tiff_file)
	for _, directory in ipairs(old_tiff.directories) do
		if directory.name == "Thumbnail" then report_removed("thumbnail") elseif directory.name:find("^Page ") or directory.name == "Other image" then report_removed("other images") end
	end
	local directory_bytes = copy_directory(old_tiff, "Image", 8, is_tiff_file, report_removed)
	if directory_bytes == "" then return nil end
	local tiff = tiff_structure.parse_tiff(s:sub(1, 4) .. byte_functions.bytes_from_unsigned_integer(8, 4, old_tiff.is_little_endian) .. directory_bytes, false)
	local patches = {} --: is(patches, List(byte_functions.BytePatch))
	for _, directory in ipairs(tiff.directories) do
		for _, tag in ipairs(directory.tags) do
			local tag_number, value_size = tag.tag_number, tag.field_type == 3 and 2 or 4
			local value = tag_number == tiff_structure.ORIENTATION_TAG and orientation or WIDTH_TAGS[tag_number] and w or HEIGHT_TAGS[tag_number] and h or nil
			if value and directory.name ~= "GPS" and tag.value_count == 1 and (tag.field_type == 3 or tag.field_type == 4) and value < 256 ^ value_size then patches[#patches + 1] = { start_position = tag.value_position, replacement_bytes = byte_functions.bytes_from_unsigned_integer(value, value_size, tiff.is_little_endian) } end
		end
	end
	return byte_functions.apply_patches(tiff.bytes, patches)
end

return M
