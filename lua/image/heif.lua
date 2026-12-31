-- What a HEIC or AVIF file says of a picture beside its bytes, and FFmpeg 9.1 leaves out: it forgets the colors and the cut of
-- a picture made of tiles (mov_read_colr and mov_read_clap in libavformat/mov.c only know tracks), prefers the colors in the
-- bytes, and doesn't keep the order of turning and mirroring.
--
--   heif(read) -> properties_of, or nil if the file has no such pictures, or is a film, too. read(offset, count) -> String,
--     which may be shorter
--   properties_of(id) -> what is said of the item with this number, or nil if nothing is
--
-- By ISO/IEC 14496-12 (boxes, `colr`, `clap`) and 23008-12 (`ipco`, `ipma`, `irot`, `imir`).

-- The most bytes of the box with everything about the pictures.
local MAX_META_BYTES = 2 ^ 24

-- left, top, right, bottom: how much of it isn't shown, as it's stored. way: how it's turned, as EXIF counts it: from 1 to 8.
-- colors: the primaries, the curve and the matrix by the numbers of ITU-T H.273. is_full: black is 0, and not 16 of 255
--: HeifColors = { primaries = Number, transfer_characteristics = Number, matrix = Number, is_full_range = Boolean }
--: HeifImageProperties = { left = Number, top = Number, right = Number, bottom = Number, exif_orientation = Number, heif_colors = Optional(HeifColors) }
--: HeifPropertyBox = { box_type = String, content_position = Number, end_position = Number }
--   from, to: its content, as places in the String: the first and the last byte

-- Which edges of the stored picture are left and at the top.
local ORIENTATIONS_BY_EDGES = { ["left top"] = 1, ["right top"] = 2, ["right bottom"] = 3, ["left bottom"] = 4, ["top left"] = 5, ["bottom left"] = 6,
	["bottom right"] = 7, ["top right"] = 8 }

-- A whole number of `size` bytes, or 0 where the file ends before.
local function read_unsigned_integer(s, position, byte_count)
	--: is(s, String)
	--: is(position, Number)
	--: is(byte_count, Number)
	--: returns(Number)
	local value = 0
	for i = position, position + byte_count - 1 do value = value * 256 + (s:byte(i) or 0) end
	return value
end

local function read_signed_integer(s, position)
	--: is(s, String)
	--: is(position, Number)
	--: returns(Number)
	local value = read_unsigned_integer(s, position, 4)
	return value >= 2 ^ 31 and value - 2 ^ 32 or value
end

local function list_boxes(s, position, end_position)
	--: is(s, String)
	--: is(position, Number)
	--: is(end_position, Number)
	--: returns(List(HeifPropertyBox))
	local boxes = {}
	--: is(boxes, List(HeifPropertyBox))
	while position + 7 <= end_position do
		local size, header_size = read_unsigned_integer(s, position, 4), 8
		if size == 1 then size, header_size = read_unsigned_integer(s, position + 8, 8), 16 end
		if size == 0 then size = end_position - position + 1 end
		if size < header_size or position + size - 1 > end_position then break end
		boxes[#boxes + 1] = { box_type = s:sub(position + 4, position + 7), content_position = position + header_size, end_position = position + size - 1 }
		position = position + size
	end
	return boxes
end

local function find_box(boxes, box_type)
	--: is(boxes, List(HeifPropertyBox))
	--: is(box_type, String)
	--: returns(Optional(HeifPropertyBox))
	for _, box in ipairs(boxes) do
		if box.box_type == box_type then return box end
	end
	return nil
end

return function(read)
	--: is(read, Function({ Number, Number }, { String }))
	local offset, meta_content = 0, nil
	--: is(meta_content, Optional(String))
	-- The boxes of the whole file. There are few, but a broken file can have any number.
	for _ = 1, 1000 do
		local header = read(offset, 16)
		if #header < 8 then break end
		local size, header_size, box_type = read_unsigned_integer(header, 1, 4), 8, header:sub(5, 8)
		if size == 1 then size, header_size = read_unsigned_integer(header, 9, 8), 16 end
		if box_type == "moov" then return nil end
		if box_type == "meta" and not meta_content then
			if size > MAX_META_BYTES then return nil end
			meta_content = read(offset + header_size, (size == 0 and MAX_META_BYTES or size) - header_size)
		end
		if size < header_size then break end
		offset = offset + size
	end
	if not meta_content then return nil end
	local meta_bytes = meta_content
	--: is(meta_bytes, String)
	-- After its version and flags.
	local item_properties_box = find_box(list_boxes(meta_bytes, 5, #meta_bytes), "iprp")
	if not item_properties_box then return nil end
	local item_property_boxes = list_boxes(meta_bytes, item_properties_box.content_position, item_properties_box.end_position)
	local property_container_box = find_box(item_property_boxes, "ipco")
	if not property_container_box then return nil end
	local property_boxes = list_boxes(meta_bytes, property_container_box.content_position, property_container_box.end_position)

	-- Which properties an item has, in the order in which they are meant.
	local function list_item_properties(item_id)
		--: is(item_id, Number)
		--: returns(List(HeifPropertyBox))
		local boxes = {}
		--: is(boxes, List(HeifPropertyBox))
		for _, box in ipairs(item_property_boxes) do
			if box.box_type == "ipma" then
				local item_id_size, association_size = read_unsigned_integer(meta_bytes, box.content_position, 1) < 1 and 2 or 4, read_unsigned_integer(meta_bytes, box.content_position + 3, 1) % 2 + 1
				local position = box.content_position + 8
				for _ = 1, read_unsigned_integer(meta_bytes, box.content_position + 4, 4) do
					if position > box.end_position then break end
					local associated_item_id, association_count = read_unsigned_integer(meta_bytes, position, item_id_size), read_unsigned_integer(meta_bytes, position + item_id_size, 1)
					position = position + item_id_size + 1
					for i = 0, associated_item_id == item_id and association_count - 1 or -1 do
						-- The first bit says whether whoever doesn't know the property has to leave the picture alone.
						local property_box = property_boxes[read_unsigned_integer(meta_bytes, position + i * association_size, association_size) % 2 ^ (association_size * 8 - 1)]
						if property_box then boxes[#boxes + 1] = property_box end
					end
					position = position + association_count * association_size
				end
			end
		end
		return boxes
	end

	return function(item_id)
		--: is(item_id, Number)
		local item_boxes = list_item_properties(item_id)
		if #item_boxes == 0 then return nil end
		local image_properties = { left = 0, top = 0, right = 0, bottom = 0, exif_orientation = 1, heif_colors = nil }
		--: is(image_properties, HeifImageProperties)
		local w, h = 0, 0
		-- Which edge of the stored picture is now on each side.
		local left, top, right, bottom = "left", "top", "right", "bottom"
		local cropped_pixels = { left = 0, top = 0, right = 0, bottom = 0 }
		--: is(cropped_pixels, Map(String, Number))
		for _, box in ipairs(item_boxes) do
			local content_position = box.content_position
			if box.box_type == "ispe" and w == 0 then
				w, h = read_unsigned_integer(meta_bytes, content_position + 4, 4), read_unsigned_integer(meta_bytes, content_position + 8, 4)
			elseif box.box_type == "irot" then
				-- By a quarter against the clock, up to three times.
				for _ = 1, read_unsigned_integer(meta_bytes, content_position, 1) % 4 do
					left, top, right, bottom, w, h = top, right, bottom, left, h, w
				end
			elseif box.box_type == "imir" then
				if read_unsigned_integer(meta_bytes, content_position, 1) % 2 == 1 then left, right = right, left else top, bottom = bottom, top end
			elseif box.box_type == "clap" then
				local width, wide_by, height, high_by = read_signed_integer(meta_bytes, content_position), read_signed_integer(meta_bytes, content_position + 4), read_signed_integer(meta_bytes, content_position + 8), read_signed_integer(meta_bytes, content_position + 12)
				local x, x_by, y, y_by = read_signed_integer(meta_bytes, content_position + 16), read_signed_integer(meta_bytes, content_position + 20), read_signed_integer(meta_bytes, content_position + 24), read_signed_integer(meta_bytes, content_position + 28)
				if width > 0 and wide_by > 0 and height > 0 and high_by > 0 and x_by > 0 and y_by > 0 then
					-- x and y: how far the middle of what is shown is from the middle of the picture.
					local a, b = (w - width / wide_by) / 2 + x / x_by, (h - height / high_by) / 2 + y / y_by
					local c, d = w - width / wide_by - a, h - height / high_by - b
					-- More than there is isn't cut, as FFmpeg does it, too.
					if a >= 0 and b >= 0 and c >= 0 and d >= 0 then
						a, b, c, d = math.floor(a), math.floor(b), math.floor(c), math.floor(d)
						cropped_pixels[left], cropped_pixels[top] = (cropped_pixels[left] or 0) + a, (cropped_pixels[top] or 0) + b
						cropped_pixels[right], cropped_pixels[bottom] = (cropped_pixels[right] or 0) + c, (cropped_pixels[bottom] or 0) + d
						w, h = w - a - c, h - b - d
					end
				end
			elseif box.box_type == "colr" and meta_bytes:sub(content_position, content_position + 3) == "nclx" and box.end_position - content_position >= 10 then
				image_properties.heif_colors = { primaries = read_unsigned_integer(meta_bytes, content_position + 4, 2), transfer_characteristics = read_unsigned_integer(meta_bytes, content_position + 6, 2), matrix = read_unsigned_integer(meta_bytes, content_position + 8, 2),
					is_full_range = read_unsigned_integer(meta_bytes, content_position + 10, 1) >= 128 }
			end
		end
		image_properties.left, image_properties.top, image_properties.right, image_properties.bottom = cropped_pixels.left or 0, cropped_pixels.top or 0, cropped_pixels.right or 0, cropped_pixels.bottom or 0
		image_properties.exif_orientation = ORIENTATIONS_BY_EDGES[left .. " " .. top] or 1
		return image_properties
	end
end
