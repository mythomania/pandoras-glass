-- Encodes a PNG file (PNG, third edition) a few rows at a time, so that a large image is never in memory as a whole.
-- draw.png_encoder encodes one that is.
local bit = require("bit")
local create_deflate = require("deflate")
local memories = require("bind.memory")
local png_chunks = require("draw.png_chunk")

local band, rshift = bit.band, bit.rshift

-- output_bits_per_channel: 8 or 16. is_gray: only the red values are written.
-- chunks: written before the pixels. The colors are sRGB, unless one of these says something else.
--: PngRowEncoderOptions = {
--:   width = Number, height = Number, output_bits_per_channel = Number, is_gray = Boolean,
--:   has_alpha = Boolean, chunks = List(png_chunks.PngChunk),
--: }
-- Gets the index of a row within this call of encode_rows, and writes red, green, blue and alpha of each of its pixels
-- into the memory: from 0 to 255 or 65535, not premultiplied.
--: PixelRowReader = Function({ Number, memories.Int32s }, {})
-- encode_rows(read_row, count, pause): the next `count` rows, from top to bottom. pause: called after each row.
-- finish_file(): the bytes of the file. Call it once, after all rows.
--: PngRowEncoder = { encode_rows = Function({ PixelRowReader, Number, Function({}, {}) }, {}), finish_file = Function({}, { String }) }
--: PngRowEncoders = { create_row_encoder = Function({ PngRowEncoderOptions }, { PngRowEncoder }) }

local COMPRESSED_PART_BYTES = 16384
local FILTER_TYPE_SUB = 1

return function(memory)
	--: is(memory, memories.Memory)
	--: returns(PngRowEncoders)
	local deflate_chunk, chunk_encoder = create_deflate(memory).deflate_chunk, png_chunks.create_encoder(memory)
	return { create_row_encoder = function(options)
		local width, is_gray, has_alpha, has_16_bits = options.width, options.is_gray, options.has_alpha, options.output_bits_per_channel == 16
		-- 11.2.1: the color type is 0 for gray and 2 for colors, plus 4 with alpha.
		local color_type = (is_gray and 0 or 2) + (has_alpha and 4 or 0)
		local header = png_chunks.encode_u32(width) .. png_chunks.encode_u32(options.height)
			.. string.char(options.output_bits_per_channel, color_type) .. "\0\0\0"
		local parts = {
			png_chunks.SIGNATURE, chunk_encoder.encode_chunk("IHDR", header),
			png_chunks.encode_leading_chunks(chunk_encoder, options.chunks),
		}
		--: is(parts, List(String))
		local pending_bytes, pending_count, byte_sum, sum_of_sums = memory.Bytes(COMPRESSED_PART_BYTES), 0, 1, 0
		-- The header of the zlib stream is only in the first IDAT chunk.
		local stream_header = "\120\1"
		local function flush(is_last)
			--: is(is_last, Boolean)
			--: returns()
			byte_sum, sum_of_sums = png_chunks.update_adler32(byte_sum, sum_of_sums, pending_bytes, pending_count)
			local checksum = is_last and png_chunks.encode_adler32(byte_sum, sum_of_sums) or ""
			local compressed = deflate_chunk(pending_bytes:text(0, pending_count), is_last)
			parts[#parts + 1] = chunk_encoder.encode_chunk("IDAT", stream_header .. compressed .. checksum)
			stream_header, pending_count = "", 0
		end
		local function append_byte(value)
			--: is(value, Number)
			--: returns()
			if pending_count == COMPRESSED_PART_BYTES then flush(false) end
			pending_bytes:set(pending_count, value)
			pending_count = pending_count + 1
		end
		local row, filtered_row, previous_pixel = memory.Int32s(width * 4), memory.Bytes(width * 8), memory.Int32s(4)
		-- Writes each byte of the row as its difference to the previous pixel (9.2), which compresses photographs and flat graphics
		-- better. Returns their count.
		local function filter_row()
			--: returns(Number)
			local last_color_channel, count = is_gray and 0 or 2, 0
			for channel = 0, 3 do previous_pixel:set(channel, 0) end
			for x = 0, width - 1 do
				for channel = 0, 3 do
					if channel <= last_color_channel or channel == 3 and has_alpha then
						local value, previous = row:get(x * 4 + channel), previous_pixel:get(channel)
						if has_16_bits then
							filtered_row:set(count, band(rshift(value, 8) - rshift(previous, 8), 255))
							count = count + 1
						end
						filtered_row:set(count, band(value - previous, 255))
						count = count + 1
						previous_pixel:set(channel, value)
					end
				end
			end
			return count
		end
		return { encode_rows = function(read_row, count, pause)
			for y = 0, count - 1 do
				read_row(y, row)
				append_byte(FILTER_TYPE_SUB)
				for index = 0, filter_row() - 1 do append_byte(filtered_row:get(index)) end
				pause()
			end
		end, finish_file = function()
			flush(true)
			return table.concat(parts) .. chunk_encoder.encode_chunk("IEND", "")
		end }
	end }
end
