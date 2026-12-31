-- Decodes PNG files (PNG, third edition) for the program's own resources. Samples of 16 bits are rounded to 8. Chunks about color spaces
-- (gAMA, cHRM, sRGB, iCCP, ...) are ignored: samples are taken as they are stored.
local bit = require("bit")
local inflate = require("inflate")
local memories = require("bind.memory")
local pixel_images = require("draw.pixel_image")

local band, bor, rshift, lshift = bit.band, bit.bor, bit.rshift, bit.lshift
local floor, abs = math.floor, math.abs

-- For files whose reader doesn't set a limit.
local MAX_PIXELS = 2 ^ 24

local SIGNATURE = "\137PNG\r\n\26\n"

--: local Bytes = memories.Bytes
--: local Pixels = memories.UInt32s

-- decode(data, max_pixels): returns nil and an error message if the file is invalid or has more pixels than allowed. Nothing is allocated
-- for the pixels of such a file. max_pixels: nil: 2^24.
--: PngDecoder = {
--:   decode = Function({ String, Optional(Number) }, { Optional(pixel_images.PixelImage), Optional(String) }),
--: }
-- Samples per pixel and allowed bit depths by color type.
--: ColorType = { channels = Number, bit_depths = Map(Number, Boolean) }
local COLOR_TYPES = {
	[0] = { channels = 1, bit_depths = { [1] = true, [2] = true, [4] = true, [8] = true, [16] = true } },
	[2] = { channels = 3, bit_depths = { [8] = true, [16] = true } },
	[3] = { channels = 1, bit_depths = { [1] = true, [2] = true, [4] = true, [8] = true } },
	[4] = { channels = 2, bit_depths = { [8] = true, [16] = true } },
	[6] = { channels = 4, bit_depths = { [8] = true, [16] = true } },
}
--: is(COLOR_TYPES, Map(Number, ColorType))

-- The first column, the first row, and the distances between columns and between rows of a pass.
--: InterlacePassLayout = { Number, Number, Number, Number }
local ADAM7 = {
	{ 0, 0, 8, 8 }, { 4, 0, 8, 8 }, { 0, 4, 4, 8 }, { 2, 0, 4, 4 },
	{ 0, 2, 2, 4 }, { 1, 0, 2, 2 }, { 0, 1, 1, 2 },
}
--: is(ADAM7, List(InterlacePassLayout))
local NOT_INTERLACED = { { 0, 0, 1, 1 } }
--: is(NOT_INTERLACED, List(InterlacePassLayout))

-- row_bytes: without the byte of the filter type.
--: InterlacePass = { width = Number, height = Number, row_bytes = Number, layout = InterlacePassLayout }
-- unpacked_size_bytes: of the rows of all passes, with their filter types.
--: ImageHeader = {
--:   width = Number, height = Number, bit_depth = Number, color_type = Number, bits_per_pixel = Number,
--:   passes = List(InterlacePass), unpacked_size_bytes = Number,
--: }
-- transparent_gray, transparent_red, transparent_green, transparent_blue: the sample values that stand for transparent; -1: none.
--: SampleFormat = {
--:   color_type = Number, bit_depth = Number, transparent_gray = Number, transparent_red = Number, transparent_green = Number,
--:   transparent_blue = Number, palette = Pixels, palette_size = Number,
--: }

-- Returns nil if the data ends before.
local function read_u16(data, position)
	--: is(data, String)
	--: returns(Optional(Number))
	local high, low = data:byte(position, position + 1)
	return high and low and high * 256 + low
end
local function read_u32(data, position)
	local high, low = read_u16(data, position), read_u16(data, position + 2)
	return high and low and high * 65536 + low
end

-- Equals sample / 257, rounded.
local function round_to_8_bits(sample)
	return rshift(sample * 255 + 32895, 16)
end

-- The components are 8 bits. Each product is divided by 255 with rounding.
local function premultiplied_argb_from_rgba(red, green, blue, alpha)
	if alpha == 255 then return bor(0xff000000, lshift(red, 16), lshift(green, 8), blue) end
	if alpha == 0 then return 0 end
	red = red * alpha + 128
	green = green * alpha + 128
	blue = blue * alpha + 128
	red = rshift(red + rshift(red, 8), 8)
	green = rshift(green + rshift(green, 8), 8)
	blue = rshift(blue + rshift(blue, 8), 8)
	return bor(lshift(alpha, 24), lshift(red, 16), lshift(green, 8), blue)
end

-- Reverses the filters of the rows in place. offset: of the first row's filter type. bytes_per_pixel: at least 1. Returns an error message
-- if a filter type is unknown.
local function unfilter(bytes, offset, row_count, row_bytes, bytes_per_pixel)
	--: is(bytes, Bytes)
	--: returns(Optional(String))
	for row = 1, row_count do
		local filter_type = bytes:get(offset)
		-- The row's first byte, the first byte after its first complete pixel, and the last byte.
		local first_offset, second_pixel_offset, last_offset = offset + 1, offset + 1 + bytes_per_pixel, offset + row_bytes
		-- The distance to the byte above.
		local row_distance = row > 1 and row_bytes + 1 or 0
		if filter_type == 1 then
			for index = second_pixel_offset, last_offset do bytes:set(index, band(bytes:get(index) + bytes:get(index - bytes_per_pixel), 255)) end
		elseif filter_type == 2 then
			if row_distance > 0 then
				for index = first_offset, last_offset do bytes:set(index, band(bytes:get(index) + bytes:get(index - row_distance), 255)) end
			end
		elseif filter_type == 3 then
			if row_distance > 0 then
				for index = first_offset, second_pixel_offset - 1 do bytes:set(index, band(bytes:get(index) + rshift(bytes:get(index - row_distance), 1), 255)) end
				for index = second_pixel_offset, last_offset do bytes:set(index, band(bytes:get(index) + rshift(bytes:get(index - bytes_per_pixel) + bytes:get(index - row_distance), 1), 255)) end
			else
				for index = second_pixel_offset, last_offset do bytes:set(index, band(bytes:get(index) + rshift(bytes:get(index - bytes_per_pixel), 1), 255)) end
			end
		elseif filter_type == 4 then
			if row_distance > 0 then
				for index = first_offset, second_pixel_offset - 1 do bytes:set(index, band(bytes:get(index) + bytes:get(index - row_distance), 255)) end
				for index = second_pixel_offset, last_offset do
					local left, above, above_left = bytes:get(index - bytes_per_pixel), bytes:get(index - row_distance), bytes:get(index - row_distance - bytes_per_pixel)
					local left_distance, above_distance, above_left_distance = abs(above - above_left), abs(left - above_left), abs(left + above - above_left - above_left)
					local predicted = above_left
					if left_distance <= above_distance and left_distance <= above_left_distance then predicted = left elseif above_distance <= above_left_distance then predicted = above end
					bytes:set(index, band(bytes:get(index) + predicted, 255))
				end
			else
				-- With the row above all zero, Paeth predicts the left byte.
				for index = second_pixel_offset, last_offset do bytes:set(index, band(bytes:get(index) + bytes:get(index - bytes_per_pixel), 255)) end
			end
		elseif filter_type ~= 0 then
			return "unknown filter type " .. filter_type
		end
		offset = offset + row_bytes + 1
	end
	return nil
end

local function read_sample16(row_data, offset)
	--: is(row_data, Bytes)
	--: returns(Number)
	return row_data:get(offset) * 256 + row_data:get(offset + 1)
end

-- offset: where the row's samples begin. Writes its pixels to pixel_index, pixel_index + step, ... Returns an error message if an index is
-- outside of the palette.
local function convert_row(sample_format, row_data, offset, pixel_count, pixels, pixel_index, step)
	--: is(sample_format, SampleFormat)
	--: is(row_data, Bytes)
	--: is(pixels, Pixels)
	--: returns(Optional(String))
	local color_type, bit_depth = sample_format.color_type, sample_format.bit_depth
	if color_type == 6 then
		if bit_depth == 8 then
			for index = 0, pixel_count - 1 do
				local sample_offset = offset + index * 4
				pixels:set(pixel_index, premultiplied_argb_from_rgba(row_data:get(sample_offset), row_data:get(sample_offset + 1), row_data:get(sample_offset + 2), row_data:get(sample_offset + 3)))
				pixel_index = pixel_index + step
			end
		else
			for index = 0, pixel_count - 1 do
				local sample_offset = offset + index * 8
				pixels:set(pixel_index, premultiplied_argb_from_rgba(round_to_8_bits(read_sample16(row_data, sample_offset)), round_to_8_bits(read_sample16(row_data, sample_offset + 2)), round_to_8_bits(read_sample16(row_data, sample_offset + 4)),
					round_to_8_bits(read_sample16(row_data, sample_offset + 6))))
				pixel_index = pixel_index + step
			end
		end
	elseif color_type == 2 then
		local transparent_red, transparent_green, transparent_blue = sample_format.transparent_red, sample_format.transparent_green, sample_format.transparent_blue
		if bit_depth == 8 then
			for index = 0, pixel_count - 1 do
				local sample_offset = offset + index * 3
				local red, green, blue = row_data:get(sample_offset), row_data:get(sample_offset + 1), row_data:get(sample_offset + 2)
				pixels:set(pixel_index, (red == transparent_red and green == transparent_green and blue == transparent_blue) and 0 or bor(0xff000000, lshift(red, 16), lshift(green, 8), blue))
				pixel_index = pixel_index + step
			end
		else
			for index = 0, pixel_count - 1 do
				local sample_offset = offset + index * 6
				local red, green, blue = read_sample16(row_data, sample_offset), read_sample16(row_data, sample_offset + 2), read_sample16(row_data, sample_offset + 4)
				pixels:set(pixel_index, (red == transparent_red and green == transparent_green and blue == transparent_blue) and 0
					or bor(0xff000000, lshift(round_to_8_bits(red), 16), lshift(round_to_8_bits(green), 8), round_to_8_bits(blue)))
				pixel_index = pixel_index + step
			end
		end
	elseif color_type == 4 then
		if bit_depth == 8 then
			for index = 0, pixel_count - 1 do
				local value = row_data:get(offset + index * 2)
				pixels:set(pixel_index, premultiplied_argb_from_rgba(value, value, value, row_data:get(offset + index * 2 + 1)))
				pixel_index = pixel_index + step
			end
		else
			for index = 0, pixel_count - 1 do
				local value = round_to_8_bits(read_sample16(row_data, offset + index * 4))
				pixels:set(pixel_index, premultiplied_argb_from_rgba(value, value, value, round_to_8_bits(read_sample16(row_data, offset + index * 4 + 2))))
				pixel_index = pixel_index + step
			end
		end
	elseif color_type == 0 then
		local transparent_gray = sample_format.transparent_gray
		if bit_depth == 16 then
			for index = 0, pixel_count - 1 do
				local value = read_sample16(row_data, offset + index * 2)
				pixels:set(pixel_index, value == transparent_gray and 0 or 0xff000000 + round_to_8_bits(value) * 0x10101)
				pixel_index = pixel_index + step
			end
		else
			-- Sub-byte samples are packed from the high bits of each byte.
			local mask, scale = lshift(1, bit_depth) - 1, 255 / (lshift(1, bit_depth) - 1)
			for index = 0, pixel_count - 1 do
				local bit_offset = index * bit_depth
				local value = band(rshift(row_data:get(offset + rshift(bit_offset, 3)), 8 - bit_depth - band(bit_offset, 7)), mask)
				pixels:set(pixel_index, value == transparent_gray and 0 or 0xff000000 + value * scale * 0x10101)
				pixel_index = pixel_index + step
			end
		end
	else
		local palette, palette_size = sample_format.palette, sample_format.palette_size
		local mask = lshift(1, bit_depth) - 1
		for index = 0, pixel_count - 1 do
			local bit_offset = index * bit_depth
			local value = band(rshift(row_data:get(offset + rshift(bit_offset, 3)), 8 - bit_depth - band(bit_offset, 7)), mask)
			if value >= palette_size then return "palette index out of range" end
			pixels:set(pixel_index, palette:get(value))
			pixel_index = pixel_index + step
		end
	end
	return nil
end

local function fail(error_message)
	return nil, "PNG: " .. error_message
end

-- Returns the type and the data of the chunk, and the position of the next one; or nil and an error message.
local function read_chunk(data, position, crc32)
	--: is(data, String)
	--: is(crc32, Function({ Number, String }, { Number }))
	--: returns(Optional(String), String, Number)
	local length = read_u32(data, position)
	if not length or length > 0x7fffffff or position + 11 + length > #data then return nil, "truncated chunk", position end
	local content = data:sub(position + 4, position + 7 + length)
	local chunk_type = content:sub(1, 4)
	if crc32(0, content) ~= read_u32(data, position + 8 + length) then return nil, "CRC mismatch in " .. chunk_type .. " chunk", position end
	return chunk_type, content:sub(5), position + 12 + length
end

local function read_header(body, max_pixels)
	--: is(body, String)
	--: is(max_pixels, Number)
	--: returns(Optional(ImageHeader), Optional(String))
	local width, height = read_u32(body, 1), read_u32(body, 5)
	local bit_depth, color_type_number, compression, filter, interlace = body:byte(9, 13)
	if not (width and height and bit_depth and color_type_number and compression and filter and interlace) or #body > 13 then
		return nil, "bad IHDR length"
	end
	if width == 0 or height == 0 or width > 0x7fffffff or height > 0x7fffffff then return nil, "bad dimensions" end
	if width * height > max_pixels then return nil, ("image too large (%dx%d)"):format(width, height) end
	local color_type_info = COLOR_TYPES[color_type_number]
	if not color_type_info then return nil, "bad color type " .. color_type_number end
	if not color_type_info.bit_depths[bit_depth] then
		return nil, ("bad bit depth %d for color type %d"):format(bit_depth, color_type_number)
	end
	if compression ~= 0 then return nil, "unknown compression method" end
	if filter ~= 0 then return nil, "unknown filter method" end
	if interlace > 1 then return nil, "unknown interlace method" end
	local bits_per_pixel = color_type_info.channels * bit_depth
	local passes, unpacked_size_bytes = {}, 0
	--: is(passes, List(InterlacePass))
	for _, pass_layout in ipairs(interlace == 1 and ADAM7 or NOT_INTERLACED) do
		local pass_width = floor((width - pass_layout[1] + pass_layout[3] - 1) / pass_layout[3])
		local pass_height = floor((height - pass_layout[2] + pass_layout[4] - 1) / pass_layout[4])
		if pass_width > 0 and pass_height > 0 then
			local row_bytes = floor((pass_width * bits_per_pixel + 7) / 8)
			passes[#passes + 1] = { width = pass_width, height = pass_height, row_bytes = row_bytes, layout = pass_layout }
			unpacked_size_bytes = unpacked_size_bytes + pass_height * (1 + row_bytes)
		end
	end
	return { width = width, height = height, bit_depth = bit_depth, color_type = color_type_number, bits_per_pixel = bits_per_pixel, passes = passes, unpacked_size_bytes = unpacked_size_bytes }
end

return function(memory, zlib)
	--: is(memory, memories.Memory)
	--: is(zlib, inflate.inflate)
	--: returns(PngDecoder)
	-- alpha: for the first colors. The others are opaque.
	local function create_palette(colors, alpha)
		--: is(colors, String)
		--: is(alpha, String)
		--: returns(Pixels)
		local palette, index = memory.UInt32s(256), 0
		local red, green, blue = colors:byte(1, 3)
		while red and green and blue do
			palette:set(index, premultiplied_argb_from_rgba(red, green, blue, alpha:byte(index + 1) or 255))
			index = index + 1
			red, green, blue = colors:byte(3 * index + 1, 3 * index + 3)
		end
		return palette
	end

	local function decode(data, max_pixels)
		--: is(data, String)
		--: is(max_pixels, Optional(Number))
		--: returns(Optional(pixel_images.PixelImage), Optional(String))
		if data:sub(1, 8) ~= SIGNATURE then return fail("not a PNG file") end
		local header, colors, transparency = nil, nil, nil
		--: is(header, Optional(ImageHeader))
		-- The rows of all passes, and how many of their bytes have been unpacked so far.
		local rows, unpacked_count = nil, 0
		--: is(rows, Optional(Bytes))
		local decoder = zlib.create_decoder()
		local chunk_type, chunk_data, position, previous_type = nil, nil, 9, nil
		while chunk_type ~= "IEND" do
			previous_type = chunk_type
			chunk_type, chunk_data, position = read_chunk(data, position, zlib.crc32)
			if not chunk_type then return fail(chunk_data) end
			if chunk_type == "IHDR" then
				if header then return fail("duplicate IHDR") end
				local new_header, error_message = read_header(chunk_data, max_pixels or MAX_PIXELS)
				if error_message then return fail(error_message) end
				header = new_header
			elseif not header then
				return fail("missing IHDR")
			elseif chunk_type == "PLTE" then
				local length = #chunk_data
				if colors then return fail("duplicate PLTE") end
				if rows then return fail("PLTE after IDAT") end
				if header.color_type == 0 or header.color_type == 4 then return fail("PLTE in a grayscale image") end
				if length == 0 or length % 3 ~= 0 or length > 768 then return fail("bad PLTE length") end
				if header.color_type == 3 and length / 3 > lshift(1, header.bit_depth) then
					return fail("PLTE larger than the bit depth allows")
				end
				colors = chunk_data
			elseif chunk_type == "tRNS" then
				if transparency then return fail("duplicate tRNS") end
				if rows then return fail("tRNS after IDAT") end
				if header.color_type == 3 then
					if not colors then return fail("tRNS before PLTE") end
					if #chunk_data > #colors / 3 then return fail("tRNS longer than PLTE") end
				elseif header.color_type == 0 or header.color_type == 2 then
					if #chunk_data ~= (header.color_type == 0 and 2 or 6) then return fail("bad tRNS length") end
				else
					return fail("tRNS in an image with an alpha channel")
				end
				transparency = chunk_data
			elseif chunk_type == "IDAT" then
				if rows and previous_type ~= "IDAT" then return fail("IDAT chunks not consecutive") end
				if header.color_type == 3 and not colors then return fail("missing PLTE") end
				local target, size = rows or memory.Bytes(header.unpacked_size_bytes), header.unpacked_size_bytes
				rows = target
				if unpacked_count < size then
					local _, error_message = decoder:push(chunk_data, function(unpacked)
						local length = math.min(#unpacked, size - unpacked_count)
						if length > 0 then
							target:write_string(unpacked_count, length < #unpacked and unpacked:sub(1, length) or unpacked)
							unpacked_count = unpacked_count + length
						end
					end)
					if error_message then return fail(error_message) end
				end
			-- Bit 5 of the first byte is clear in a critical chunk.
			elseif chunk_type ~= "IEND" and chunk_type:find("^[%z\1-\31\64-\95\128-\159\192-\223]") then
				return fail("unknown critical chunk " .. chunk_type)
			end
		end
		if not (header and rows) then return fail("no image data") end
		if unpacked_count < header.unpacked_size_bytes then return fail("image data is truncated") end

		local transparent_samples = header.color_type ~= 3 and transparency or ""
		local sample_format = { color_type = header.color_type, bit_depth = header.bit_depth, transparent_gray = read_u16(transparent_samples, 1) or -1, transparent_red = read_u16(transparent_samples, 1) or -1,
			transparent_green = read_u16(transparent_samples, 3) or -1, transparent_blue = read_u16(transparent_samples, 5) or -1,
			palette = create_palette(colors or "", header.color_type == 3 and transparency or ""), palette_size = #(colors or "") / 3 }
		--: is(sample_format, SampleFormat)
		local bytes_per_pixel = math.max(1, rshift(header.bits_per_pixel, 3))
		local pixels = memory.UInt32s(header.width * header.height)
		local row_offset = 0
		for _, pass in ipairs(header.passes) do
			local error_message = unfilter(rows, row_offset, pass.height, pass.row_bytes, bytes_per_pixel)
			if error_message then return fail(error_message) end
			local pass_layout = pass.layout
			for y = 0, pass.height - 1 do
				error_message = convert_row(sample_format, rows, row_offset + 1, pass.width, pixels, (pass_layout[2] + y * pass_layout[4]) * header.width + pass_layout[1], pass_layout[3])
				if error_message then return fail(error_message) end
				row_offset = row_offset + pass.row_bytes + 1
			end
		end
		return { width = header.width, height = header.height, pixels = pixels }
	end

	return { decode = decode }
end
