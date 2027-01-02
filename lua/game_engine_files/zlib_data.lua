-- Zlib streams (RFC 1950) in files from strangers, which can be small and decompress to a lot.
local create_deflate = require("deflate")
local create_inflate = require("inflate")
local memories = require("bind.memory")
local png_chunks = require("draw.png_chunk")

local PART_BYTES = 65536

-- Both raise an error if it doesn't work, and call pause() at least every few milliseconds.
-- decompress_beginning(data, byte_count): Returns at least byte_count bytes, unless the data ends before. data: can be incomplete.
-- decompress_zlib_data(data, max_byte_count, pause), compress_zlib_data(data, pause)
--: ZlibDataCodec = { decompress_beginning = Function({ String, Number }, { String }), decompress_zlib_data = Function({ String, Number, Function({}, {}) }, { String }), compress_zlib_data = Function({ String, Function({}, {}) }, { String }) }
return function(memory)
	--: is(memory, memories.Memory)
	--: returns(ZlibDataCodec)
	local inflate, deflate = create_inflate(memory), create_deflate(memory)
	return { decompress_beginning = function(data, byte_count)
		local decoder, parts, decoded_byte_count = inflate.create_decoder(), {}, 0
		--: is(parts, List(String))
		for first_index = 1, #data, 256 do
			if decoded_byte_count >= byte_count then break end
			local is_decoded, error_message = decoder:push(data:sub(first_index, first_index + 255), function(part) parts[#parts + 1], decoded_byte_count = part, decoded_byte_count + #part end)
			if not is_decoded then error(error_message or "the compressed data is damaged", 0) end
		end
		return table.concat(parts)
	end, decompress_zlib_data = function(data, max_byte_count, pause)
		local first_byte, second_byte = data:byte(1, 2)
		-- Section 2.2. `inflate` also accepts gzip.
		if not first_byte or not second_byte or first_byte % 16 ~= 8 or (first_byte * 256 + second_byte) % 31 ~= 0 then error("it isn't compressed with zlib", 0) end
		local decoder, parts, byte_count = inflate.create_decoder(), {}, 0
		--: is(parts, List(String))
		-- One input byte can become up to about 1000 bytes.
		for first_index = 1, #data, 4096 do
			local is_decoded, error_message = decoder:push(data:sub(first_index, first_index + 4095), function(part)
				byte_count = byte_count + #part
				if byte_count > max_byte_count then error(("it decompresses to more than %.0f bytes"):format(max_byte_count), 0) end
				parts[#parts + 1] = part
			end)
			if not is_decoded then error(error_message or "the compressed data is damaged", 0) end
			pause()
		end
		local is_complete, error_message = decoder:finish()
		if not is_complete then error(error_message or "the compressed data is damaged", 0) end
		return table.concat(parts)
	end, compress_zlib_data = function(data, pause)
		local parts, bytes = { "\120\156" }, memory.view(data) --: is(parts, List(String))
		local byte_sum, sum_of_sums = 1, 0
		for first_index = 1, math.max(1, #data), PART_BYTES do
			local part = data:sub(first_index, first_index + PART_BYTES - 1)
			parts[#parts + 1] = deflate.deflate_chunk(part, first_index + PART_BYTES > #data)
			byte_sum, sum_of_sums = png_chunks.update_adler32(byte_sum, sum_of_sums, bytes, first_index - 1, #part)
			pause()
		end
		parts[#parts + 1] = png_chunks.encode_adler32(byte_sum, sum_of_sums)
		return table.concat(parts)
	end }
end
