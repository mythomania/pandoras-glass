-- Metadata in the lowest bits of an image's pixels ("stealth pnginfo"), as an extension of sd-webui and NovelAI write it: column by column, from the top left, either 1 bit in the alpha of each pixel, or 3 bits in red, green and blue.
-- First come 15 bytes that say which of these it is and whether the content is compressed with gzip, then its length in bits as 32 bits, then the content. The highest bit of each byte comes first.
--
--   read(picture, inflate, told): told(hidden, why): hidden is nil if there is nothing. why: what is there can't be read
--   Hidden: text (UTF-8). is_alpha. bits: how many there are, with those before the content
--   size_of(picture) -> width and height as stored in the file, as `clear` counts pixels
--   clear(px, w, h, way, hidden): clears the bits in a whole image (0xAARRGGBB, not premultiplied), w x h as it's seen
local bit = require("bit")
local byte_functions = require("image.metadata.bytes")
local image_orientation = require("image.orientation")
local metadata_blocks = require("image.metadata.metadata_blocks")
local memories = require("bind.memory")
local pictures = require("image.image")

local band, ceil, floor, max, min, rshift = bit.band, math.ceil, math.floor, math.max, math.min, bit.rshift

local M = {}

--: PixelMetadata = { text = String, is_in_alpha = Boolean, bit_count = Number }
--: StealthFormat = { uses_alpha = Boolean, is_compressed = Boolean }

local FORMATS_BY_SIGNATURE = {
	stealth_pnginfo = { uses_alpha = true, is_compressed = false }, stealth_pngcomp = { uses_alpha = true, is_compressed = true },
	stealth_rgbinfo = { uses_alpha = false, is_compressed = false }, stealth_rgbcomp = { uses_alpha = false, is_compressed = true },
} --: is(FORMATS_BY_SIGNATURE, Map(String, StealthFormat))
local SIGNATURE_BYTES = 15
local HEADER_BITS = (SIGNATURE_BYTES + 4) * 8

local function get_stored_size(picture)
	--: is(picture, pictures.OpenImage)
	--: returns(Number, Number)
	local has_swapped_axes = (picture.exif_orientation or 1) > 4
	return has_swapped_axes and picture.height or picture.width, has_swapped_axes and picture.width or picture.height
end
M.size_of = get_stored_size

-- The part of the seen image that these columns of the stored one are in.
local function rectangle_from_stored_columns(picture, column_count)
	--: is(picture, pictures.OpenImage); is(column_count, Number)
	--: returns(pictures.ImageRectangle)
	local w, h = get_stored_size(picture)
	local first_offset, column_step, row_step = image_orientation.spread(picture.exif_orientation or 1, w, h)
	local last_offset, width = first_offset + (column_count - 1) * column_step + (h - 1) * row_step, picture.width
	local x, y, to_x, to_y = first_offset % width, floor(first_offset / width), last_offset % width, floor(last_offset / width)
	return { x = min(x, to_x), y = min(y, to_y), width = math.abs(to_x - x) + 1, height = math.abs(to_y - y) + 1 }
end

-- count bytes from so many bits on, of an image that has the first `columns` columns as they're stored.
local function read_hidden_bytes(image, orientation, column_count, height, is_in_alpha, start_bit, byte_count)
	--: is(image, pictures.Image); is(orientation, Number); is(column_count, Number); is(height, Number); is(is_in_alpha, Boolean); is(start_bit, Number); is(byte_count, Number)
	--: returns(String)
	local px, parts = image.px, {} --: is(parts, List(String))
	local first_offset, column_step, row_step = image_orientation.spread(orientation, column_count, height)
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

function M.read_pixel_metadata(picture, inflate, callback)
	--: is(picture, pictures.OpenImage); is(inflate, byte_functions.Inflate); is(callback, Function({ Optional(PixelMetadata), Optional(String) }, {}))
	--: returns()
	local w, h = get_stored_size(picture)
	local orientation = picture.exif_orientation or 1
	local function count_columns(bit_count, is_in_alpha)
		--: is(bit_count, Number); is(is_in_alpha, Boolean)
		--: returns(Number)
		return ceil((is_in_alpha and bit_count or ceil(bit_count / 3)) / h)
	end
	local function read_columns(column_count, continuation)
		--: is(column_count, Number); is(continuation, Function({ pictures.Image }, {}))
		--: returns()
		local part = rectangle_from_stored_columns(picture, column_count)
		local read_options = { crop_rectangle = part, output_size = { width = part.width, height = part.height }, should_keep_stored_colors = true } --: is(read_options, pictures.ImageReadOptions)
		picture:read(read_options, function(image, error_message)
			if image then continuation(image) else callback(nil, error_message or "the image can't be decoded") end
		end)
	end
	local header_columns = min(w, count_columns(HEADER_BITS, true))
	if w * h * 3 < HEADER_BITS then return callback(nil, nil) end
	read_columns(header_columns, function(image)
		local stealth_format, is_in_alpha = nil, true --: is(stealth_format, Optional(StealthFormat))
		for _, is_alpha_tried in ipairs({ true, false }) do
			if not stealth_format and (not is_alpha_tried or picture.has_alpha) and count_columns(HEADER_BITS, is_alpha_tried) <= header_columns and (is_alpha_tried and w * h or w * h * 3) >= HEADER_BITS then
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

function M.clear_pixel_metadata(px, w, h, orientation, pixel_metadata)
	--: is(px, memories.UInt32s); is(w, Number); is(h, Number); is(orientation, Number); is(pixel_metadata, PixelMetadata)
	--: returns()
	local width, height = orientation > 4 and h or w, orientation > 4 and w or h
	local first_offset, column_step, row_step = image_orientation.spread(orientation, width, height)
	local count = pixel_metadata.is_in_alpha and width * height or min(width * height, ceil(pixel_metadata.bit_count / 3))
	for i = 0, count - 1 do
		local offset = first_offset + floor(i / height) * column_step + i % height * row_step
		local color = px:get(offset)
		if pixel_metadata.is_in_alpha then
			local alpha = floor(color / 2 ^ 24)
			-- What was opaque or transparent before the bits were written is so again.
			alpha = alpha >= 254 and 255 or alpha <= 1 and 0 or alpha - alpha % 2
			px:set(offset, alpha * 2 ^ 24 + color % 2 ^ 24)
		else
			px:set(offset, color - color % 2 - (floor(color / 256) % 2) * 256 - (floor(color / 65536) % 2) * 65536)
		end
	end
end

return M
