-- Metadata in TIFF files, where it's in tags beside those that describe the pixels.
--
--   read(bytes, found), without(bytes, way): as a Container (metadata.containers). NEEDED: the numbers of the tags that `without` keeps
local byte_functions = require("image.metadata.bytes")
local metadata_blocks = require("image.metadata.metadata_blocks")
local tiff_structure = require("image.metadata.tiff")

local M = {}

-- What a reader needs for the pixels (TIFF 6.0, and the supplements for Adobe Photoshop and for JPEG), with pixel density and orientation.
local IMAGE_TAGS = {} --: is(IMAGE_TAGS, Set(Number))
for _, tag_number in ipairs({ 254, 255, 256, 257, 258, 259, 262, 263, 264, 265, 266, 273, 274, 277, 278, 279, 280, 281, 282, 283, 284, 290, 291, 292, 293, 296, 297, 301, 317, 318, 319, 320, 321, 322, 323, 324, 325, 332, 334, 336, 338, 339, 340, 341, 342, 347,
	512, 513, 514, 515, 517, 518, 519, 520, 521, 529, 530, 531, 532, 34675 }) do IMAGE_TAGS[tag_number] = true end
M.IMAGE_TAGS = IMAGE_TAGS
local XMP, IPTC, PHOTOSHOP, COLOR_PROFILE, PHOTOSHOP_LAYERS = 700, 33723, 34377, 34675, 37724

function M.read_metadata(s, found_metadata)
	--: is(s, String); is(found_metadata, metadata_blocks.FoundMetadata)
	--: returns()
	found_metadata.is_lossless = true
	metadata_blocks.add_block(found_metadata, "exif", "EXIF", s)
	local tiff = tiff_structure.parse_tiff(s, true)
	local function find_first_number(tag_number)
		--: is(tag_number, Number)
		--: returns(Optional(Number))
		local tag = tiff_structure.find_tag(tiff, "Image", tag_number)
		return tag and tiff_structure.read_numbers(tiff, tag)[1] or nil
	end
	found_metadata.width, found_metadata.height, found_metadata.bits_per_channel = find_first_number(256), find_first_number(257), find_first_number(258)
	-- Compressed as JPEG.
	local compression = find_first_number(259)
	if compression == 6 or compression == 7 then found_metadata.is_lossless = false end
	for _, directory in ipairs(tiff.directories) do
		for _, tag in ipairs(directory.tags) do
			metadata_blocks.attempt_part(found_metadata, "Tag " .. tag.tag_number, function()
				local tag_number = tag.tag_number
				if tag_number == XMP then metadata_blocks.add_block(found_metadata, "xmp", "XMP", byte_functions.read_byte_range(s, tag.value_position, tag.byte_count))
				elseif tag_number == IPTC then metadata_blocks.add_block(found_metadata, "iptc", "IPTC", byte_functions.read_byte_range(s, tag.value_position, tag.byte_count))
				elseif tag_number == PHOTOSHOP then metadata_blocks.add_photoshop_resources(found_metadata, byte_functions.read_byte_range(s, tag.value_position, tag.byte_count))
				elseif tag_number == PHOTOSHOP_LAYERS then metadata_blocks.add_block(found_metadata, "other", "Photoshop layers", byte_functions.read_byte_range(s, tag.value_position, tag.byte_count))
				elseif tag_number == COLOR_PROFILE and directory.name == "Image" then metadata_blocks.add_block(found_metadata, "icc", "Color profile", byte_functions.read_byte_range(s, tag.value_position, tag.byte_count)) end
			end)
		end
	end
end

function M.remove_metadata(s)
	--: is(s, String)
	--: returns(String)
	local tiff = tiff_structure.parse_tiff(s, true)
	if tiff.structure_errors[1] then error(tiff.structure_errors[1], 0) end
	return byte_functions.apply_patches(s, tiff_structure.create_removal_patches(tiff, function(_, tag) return not IMAGE_TAGS[tag.tag_number] end))
end

return M
