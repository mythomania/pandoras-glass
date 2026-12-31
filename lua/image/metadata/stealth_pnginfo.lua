-- Reads and clears metadata in the least significant bits of an image's pixels ("stealth pnginfo"), as an extension of sd-webui and NovelAI
-- write it: column by column from the top left, with either 1 bit in the alpha of each pixel or 3 bits in its red, green and blue.
-- The data starts with 15 bytes that identify the channels and whether the content is compressed with gzip. Then follow the length of the
-- content in bits (32 bits) and the content. Bytes start with their most significant bit.
local bit = require("bit")
local byte_functions = require("image.metadata.bytes")
local image_orientation = require("image.orientation")
local metadata_blocks = require("image.metadata.metadata_blocks")
local memories = require("bind.memory")
local image_reader = require("image.image_reader")

local band, ceil, floor, max, min, rshift = bit.band, math.ceil, math.floor, math.max, math.min, bit.rshift

local M = {}

-- text: UTF-8. bit_count: The number of bits used, including those before the content.
--: PixelMetadata = { text = String, is_in_alpha = Boolean, bit_count = Number }
--: StealthFormat = { uses_alpha = Boolean, is_compressed = Boolean }

local FORMATS_BY_SIGNATURE = {
	stealth_pnginfo = { uses_alpha = true, is_compressed = false }, stealth_pngcomp = { uses_alpha = true, is_compressed = true },
	stealth_rgbinfo = { uses_alpha = false, is_compressed = false }, stealth_rgbcomp = { uses_alpha = false, is_compressed = true },
} --: is(FORMATS_BY_SIGNATURE, Map(String, StealthFormat))
local SIGNATURE_BYTES = 15
local HEADER_BITS = (SIGNATURE_BYTES + 4) * 8

local function get_stored_size(image)
	--: is(image, image_reader.OpenImage)
	--: returns(Number, Number)
	local has_swapped_axes = (image.exif_orientation or 1) > 4
	return has_swapped_axes and image.height or image.width, has_swapped_axes and image.width or image.height
end

-- Returns the part of the displayed image that contains these columns of the stored image.
local function rectangle_from_stored_columns(image, column_count)
	--: is(image, image_reader.OpenImage); is(column_count, Number)
	--: returns(image_orientation.ImageRectangle)
	local w, h = get_stored_size(image)
	local first_offset, column_step, row_step = image_orientation.get_pixel_steps(image.exif_orientation or 1, w, h)
	local last_offset, width = first_offset + (column_count - 1) * column_step + (h - 1) * row_step, image.width
	local x, y, to_x, to_y = first_offset % width, floor(first_offset / width), last_offset % width, floor(last_offset / width)
	return { x = min(x, to_x), y = min(y, to_y), width = math.abs(to_x - x) + 1, height = math.abs(to_y - y) + 1 }
end

-- Reads byte_count bytes from start_bit on. The image has the first column_count columns of the stored image.
local function read_hidden_bytes(image, orientation, column_count, height, is_in_alpha, start_bit, byte_count)
	--: is(image, image_reader.Image); is(orientation, Number); is(column_count, Number); is(height, Number); is(is_in_alpha, Boolean); is(start_bit, Number); is(byte_count, Number)
	--: returns(String)
	local px, parts = image.pixels, {} --: is(parts, List(String))
	local first_offset, column_step, row_step = image_orientation.get_pixel_steps(orientation, column_count, height)
	for i = 0, byte_count - 1 do
		local value = 0
		for bit_index = start_bit + i * 8, start_bit + i * 8 + 7 do
			local pixel = is_in_alpha and bit_index or floor(bit_index / 3)
			local color = px:get(first_offset + floor(pixel / height) * column_step + pixel % height * row_step)
			value = value * 2 + band(rshift(color, is_in_alpha and 24 or 16 - bit_index % 3 * 8), 1)
		end
		parts[i + 1] = string.char(value)
	end
	return table.concat(parts)
end

-- read_pixel_metadata(source_image, inflate, callback): Calls callback(pixel_metadata, error_message). pixel_metadata is nil if there is
-- none.
-- error_message: Why metadata that exists can't be read.
function M.read_pixel_metadata(source_image, inflate, callback)
	--: is(source_image, image_reader.OpenImage); is(inflate, byte_functions.Inflate); is(callback, Function({ Optional(PixelMetadata), Optional(String) }, {}))
	--: returns()
	local w, h = get_stored_size(source_image)
	local orientation = source_image.exif_orientation or 1
	local function count_columns(bit_count, is_in_alpha)
		--: is(bit_count, Number); is(is_in_alpha, Boolean)
		--: returns(Number)
		return ceil((is_in_alpha and bit_count or ceil(bit_count / 3)) / h)
	end
	local function read_columns(column_count, continuation)
		--: is(column_count, Number); is(continuation, Function({ image_reader.Image }, {}))
		--: returns()
		local part = rectangle_from_stored_columns(source_image, column_count)
		local read_options = { crop_rectangle = part, output_size = { width = part.width, height = part.height }, should_keep_stored_colors = true } --: is(read_options, image_reader.ImageReadOptions)
		source_image:read(read_options, function(image, error_message)
			if image then continuation(image) else callback(nil, error_message or "the image can't be decoded") end
		end)
	end
	local header_columns = min(w, count_columns(HEADER_BITS, true))
	if w * h * 3 < HEADER_BITS then return callback(nil, nil) end
	read_columns(header_columns, function(image)
		local stealth_format, is_in_alpha = nil, true --: is(stealth_format, Optional(StealthFormat))
		for _, is_alpha_tried in ipairs({ true, false }) do
			if not stealth_format and (not is_alpha_tried or source_image.has_alpha) and count_columns(HEADER_BITS, is_alpha_tried) <= header_columns and (is_alpha_tried and w * h or w * h * 3) >= HEADER_BITS then
				local candidate = FORMATS_BY_SIGNATURE[read_hidden_bytes(image, orientation, header_columns, h, is_alpha_tried, 0, SIGNATURE_BYTES)]
				if candidate and candidate.uses_alpha == is_alpha_tried then stealth_format, is_in_alpha = candidate, is_alpha_tried end
			end
		end
		if not stealth_format then return callback(nil, nil) end
		local is_compressed = stealth_format.is_compressed
		local content_bits = byte_functions.read_unsigned_integer(read_hidden_bytes(image, orientation, header_columns, h, is_in_alpha, SIGNATURE_BYTES * 8, 4), 1, 4, false)
		local total_bits = HEADER_BITS + content_bits
		if content_bits % 8 ~= 0 or content_bits / 8 > metadata_blocks.MAX_TEXT_BYTES or total_bits > w * h * (is_in_alpha and 1 or 3) then return callback(nil, "its length is invalid") end
		read_columns(max(1, count_columns(total_bits, is_in_alpha)), function(full_image)
			local worked, text_or_why = pcall(function()
				local content = read_hidden_bytes(full_image, orientation, count_columns(total_bits, is_in_alpha), h, is_in_alpha, HEADER_BITS, content_bits / 8)
				return byte_functions.utf8_from_utf8_or_latin1(is_compressed and inflate(content, metadata_blocks.MAX_TEXT_BYTES) or content)
			end)
			if not worked then return callback(nil, text_or_why) end
			callback({ text = text_or_why, is_in_alpha = is_in_alpha, bit_count = total_bits }, nil)
		end)
	end)
end

-- clear_pixel_metadata(px, w, h, orientation, pixel_metadata): Clears the bits in a whole image (0xAARRGGBB, not premultiplied) of the
-- displayed size w x h.
function M.clear_pixel_metadata(px, w, h, orientation, pixel_metadata)
	--: is(px, memories.UInt32s); is(w, Number); is(h, Number); is(orientation, Number); is(pixel_metadata, PixelMetadata)
	--: returns()
	local width, height = orientation > 4 and h or w, orientation > 4 and w or h
	local first_offset, column_step, row_step = image_orientation.get_pixel_steps(orientation, width, height)
	local count = pixel_metadata.is_in_alpha and width * height or min(width * height, ceil(pixel_metadata.bit_count / 3))
	for i = 0, count - 1 do
		local offset = first_offset + floor(i / height) * column_step + i % height * row_step
		local color = px:get(offset)
		if pixel_metadata.is_in_alpha then
			local alpha = floor(color / 2 ^ 24)
			-- Pixels that were fully opaque or transparent before the bits were written are so again.
			alpha = alpha >= 254 and 255 or alpha <= 1 and 0 or alpha - alpha % 2
			px:set(offset, alpha * 2 ^ 24 + color % 2 ^ 24)
		else
			px:set(offset, color - color % 2 - (floor(color / 256) % 2) * 256 - (floor(color / 65536) % 2) * 65536)
		end
	end
end

return M
