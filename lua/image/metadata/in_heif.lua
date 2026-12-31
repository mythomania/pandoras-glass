-- Reads and removes the metadata of HEIC and AVIF files (ISO/IEC 14496-12 and 23008-12): items that aren't images, and boxes that don't
-- belong to the image.
local byte_functions = require("image.metadata.bytes")
local metadata_blocks = require("image.metadata.metadata_blocks")

local M = {}

local read_unsigned_integer, read_byte_range = byte_functions.read_unsigned_integer, byte_functions.read_byte_range
local MAX_BOXES, MAX_ITEMS = 10000, 10000
-- Valid EXIF and XMP without content, which replace the old ones. The first 4 bytes of EXIF are the offset of the TIFF header after them.
local EMPTY_EXIF, EMPTY_XMP = "\0\0\0\0MM\0*\0\0\0\8\0\0\0\0\0\0", '<x:xmpmeta xmlns:x="adobe:ns:meta/"/>'
-- The type of a top-level uuid box with Content Credentials.
local C2PA_BOX_UUID = "\216\254\195\214\27\14\72\60\146\151\88\40\135\126\196\129"

--: HeifBox = { box_type = String, start_position = Number, content_position = Number, end_position = Number }
--: ItemExtent = { start_position = Number, byte_count = Number }
--: MetadataItem = { item_id = Number, item_type = String, content_type = String, extents = List(ItemExtent) }

local function read_boxes(s, start_position, end_position)
	--: is(s, String); is(start_position, Number); is(end_position, Number)
	--: returns(List(HeifBox))
	local boxes, position = {}, start_position --: is(boxes, List(HeifBox))
	while position + 7 <= end_position do
		local size, header_size = read_unsigned_integer(s, position, 4, false), 8
		if size == 1 then size, header_size = read_unsigned_integer(s, position + 8, 8, false), 16 elseif size == 0 then size = end_position - position + 1 end
		if size < header_size or position + size - 1 > end_position or #boxes >= MAX_BOXES then error("the file is damaged, or ends too early", 0) end
		boxes[#boxes + 1] = { box_type = s:sub(position + 4, position + 7), start_position = position, content_position = position + header_size, end_position = position + size - 1 }
		position = position + size
	end
	return boxes
end

local function find_box(boxes, box_type)
	--: is(boxes, List(HeifBox)); is(box_type, String)
	--: returns(Optional(HeifBox))
	for _, box in ipairs(boxes) do if box.box_type == box_type then return box end end
	return nil
end

-- Lists the items that aren't images or parts of an image.
local function list_metadata_items(s, meta_box)
	--: is(s, String); is(meta_box, HeifBox)
	--: returns(List(MetadataItem))
	local child_boxes = read_boxes(s, meta_box.content_position + 4, meta_box.end_position)
	local item_info_box, item_location_box, item_data_box = find_box(child_boxes, "iinf"), find_box(child_boxes, "iloc"), find_box(child_boxes, "idat")
	local items, items_by_id = {}, {} --: is(items, List(MetadataItem)); is(items_by_id, Map(Number, MetadataItem))
	if not item_info_box or not item_location_box then return items end
	for _, box in ipairs(read_boxes(s, item_info_box.content_position + (read_unsigned_integer(s, item_info_box.content_position, 1, false) == 0 and 6 or 8), item_info_box.end_position)) do
		local version = read_unsigned_integer(s, box.content_position, 1, false)
		if box.box_type ~= "infe" or version < 2 then continue end
		local id_size = version == 2 and 2 or 4
		local type_position = box.content_position + 4 + id_size + 2
		local content_type = read_byte_range(s, type_position, 4) == "mime" and s:sub(type_position + 4, box.end_position):match("^%Z*%z(%Z*)") or ""
		local item = { item_id = read_unsigned_integer(s, box.content_position + 4, id_size, false), item_type = s:sub(type_position, type_position + 3), content_type = content_type, extents = {} } --: is(item, MetadataItem)
		if item.item_type == "Exif" or item.item_type == "mime" then items[#items + 1], items_by_id[item.item_id] = item, item end
	end
	local version, sizes, position = read_unsigned_integer(s, item_location_box.content_position, 1, false), read_unsigned_integer(s, item_location_box.content_position + 4, 2, false), item_location_box.content_position + 6
	local offset_size, length_size, base_size, index_size = math.floor(sizes / 4096), math.floor(sizes / 256) % 16, math.floor(sizes / 16) % 16, version > 0 and sizes % 16 or 0
	if offset_size > 8 or length_size > 8 or base_size > 8 or index_size > 8 then error("the list of its parts is damaged", 0) end
	local function read_next_integer(byte_count)
		--: is(byte_count, Number)
		--: returns(Number)
		if position + byte_count - 1 > item_location_box.end_position then error("the list of its parts is damaged", 0) end
		position = position + byte_count
		return byte_count == 0 and 0 or read_unsigned_integer(s, position - byte_count, byte_count, false)
	end
	local item_count = read_next_integer(version < 2 and 2 or 4)
	if item_count > MAX_ITEMS then error("it has too many parts", 0) end
	for _ = 1, item_count do
		local item = items_by_id[read_next_integer(version < 2 and 2 or 4)]
		local construction_method = version > 0 and read_next_integer(2) % 16 or 0
		read_next_integer(2)
		local base_offset, extent_count = read_next_integer(base_size), read_next_integer(2)
		for _ = 1, extent_count do
			read_next_integer(index_size)
			local offset, length = read_next_integer(offset_size), read_next_integer(length_size)
			if item then
				-- 0: Offsets count from the start of the file. 1: They count from the start of the idat box.
				local start_position = construction_method == 0 and base_offset + offset + 1 or construction_method == 1 and item_data_box and item_data_box.content_position + base_offset + offset or 0
				if start_position < 1 or start_position + length - 1 > #s then error("a part is outside of the file", 0) end
				item.extents[#item.extents + 1] = { start_position = start_position, byte_count = length > 0 and length or #s - start_position + 1 }
			end
		end
	end
	return items
end

local function read_item(s, item)
	--: is(s, String); is(item, MetadataItem)
	--: returns(String)
	local parts = {} --: is(parts, List(String))
	for i, extent in ipairs(item.extents) do parts[i] = read_byte_range(s, extent.start_position, extent.byte_count) end
	return table.concat(parts)
end

-- Top-level boxes that belong to the image. Phones add others, such as the video of a motion photo.
local IMAGE_BOX_TYPES = { ftyp = true, styp = true, meta = true, mdat = true, idat = true, moov = true, moof = true, free = true, skip = true, wide = true } --: is(IMAGE_BOX_TYPES, Set(String))
local function is_foreign_box(box)
	--: is(box, HeifBox)
	--: returns(Boolean)
	return not IMAGE_BOX_TYPES[box.box_type]
end

local function read_dimensions_and_profile(s, meta_box, found_metadata)
	--: is(s, String); is(meta_box, HeifBox); is(found_metadata, metadata_blocks.FoundMetadata)
	--: returns()
	local item_properties_box = find_box(read_boxes(s, meta_box.content_position + 4, meta_box.end_position), "iprp")
	local property_container_box = item_properties_box and find_box(read_boxes(s, item_properties_box.content_position, item_properties_box.end_position), "ipco")
	local w, h = 0, 0
	for _, box in ipairs(property_container_box and read_boxes(s, property_container_box.content_position, property_container_box.end_position) or {}) do
		if box.box_type == "ispe" then
			local width, height = read_unsigned_integer(s, box.content_position + 4, 4, false), read_unsigned_integer(s, box.content_position + 8, 4, false)
			if width * height > w * h then w, h = width, height end
		elseif box.box_type == "colr" and s:sub(box.content_position, box.content_position + 3) == "prof" then metadata_blocks.add_block(found_metadata, "icc", "Color profile", s:sub(box.content_position + 4, box.end_position)) end
	end
	if w > 0 then found_metadata.width, found_metadata.height = w, h end
end

function M.read_metadata(s, found_metadata)
	--: is(s, String); is(found_metadata, metadata_blocks.FoundMetadata)
	--: returns()
	local boxes = read_boxes(s, 1, #s)
	local meta_box = find_box(boxes, "meta")
	for _, box in ipairs(boxes) do
		if box.box_type == "uuid" and s:sub(box.content_position, box.content_position + 15) == C2PA_BOX_UUID then metadata_blocks.add_block(found_metadata, "content_credentials", "Content Credentials (C2PA)", s:sub(box.content_position, box.end_position))
		elseif is_foreign_box(box) then metadata_blocks.add_block(found_metadata, "other", "Box " .. byte_functions.utf8_from_utf8_or_latin1(box.box_type), s:sub(box.content_position, box.end_position)) end
	end
	if not meta_box then return end
	metadata_blocks.attempt_part(found_metadata, "Dimensions", function() read_dimensions_and_profile(s, meta_box, found_metadata) end)
	for _, item in ipairs(list_metadata_items(s, meta_box)) do
		metadata_blocks.attempt_part(found_metadata, item.item_type, function()
			local data = read_item(s, item)
			if item.item_type == "Exif" then
				if data:sub(1, #EMPTY_EXIF) ~= EMPTY_EXIF then metadata_blocks.add_block(found_metadata, "exif", "EXIF", data:sub(5 + read_unsigned_integer(data, 1, 4, false))) end
			elseif item.content_type == "application/rdf+xml" then
				if data:sub(1, #EMPTY_XMP) ~= EMPTY_XMP then metadata_blocks.add_block(found_metadata, "xmp", "XMP", data) end
			elseif data:find("[^ ]") then metadata_blocks.add_block(found_metadata, "other", "Item " .. byte_functions.utf8_from_utf8_or_latin1(item.content_type ~= "" and item.content_type or item.item_type), data) end
		end)
	end
end

-- remove_metadata(s): Returns the file with its metadata overwritten in place, because the offsets of all other items count from the start
-- of the file.
function M.remove_metadata(s)
	--: is(s, String)
	--: returns(String)
	local boxes, patches = read_boxes(s, 1, #s), {} --: is(patches, List(byte_functions.BytePatch))
	for _, box in ipairs(boxes) do
		if is_foreign_box(box) then
			patches[#patches + 1] = { start_position = box.start_position + 4, replacement_bytes = "free" }
			patches[#patches + 1] = { start_position = box.content_position, replacement_bytes = ("\0"):rep(box.end_position - box.content_position + 1) }
		end
	end
	local meta_box = find_box(boxes, "meta")
	for _, item in ipairs(meta_box and list_metadata_items(s, meta_box) or {}) do
		local replacement = item.item_type == "Exif" and EMPTY_EXIF or item.content_type == "application/rdf+xml" and EMPTY_XMP or ""
		local byte_count, position, filler = 0, 1, item.item_type == "Exif" and "\0" or " "
		for _, extent in ipairs(item.extents) do byte_count = byte_count + extent.byte_count end
		replacement = replacement:sub(1, byte_count) .. filler:rep(byte_count - #replacement)
		for _, extent in ipairs(item.extents) do
			patches[#patches + 1] = { start_position = extent.start_position, replacement_bytes = replacement:sub(position, position + extent.byte_count - 1) }
			position = position + extent.byte_count
		end
	end
	return byte_functions.apply_patches(s, patches)
end

return M
