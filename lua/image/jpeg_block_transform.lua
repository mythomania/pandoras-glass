-- Transforms and quantizes blocks of 8 x 8 samples for JPEG encoders (ITU-T T.81).
local memories = require("bind.memory")

local floor, max, min = math.floor, math.max, math.min

local M = {}

-- Annex K.1 and K.2, row by row.
local LUMA_QUANTIZATION = { 16, 11, 10, 16, 24, 40, 51, 61, 12, 12, 14, 19, 26, 58, 60, 55, 14, 13, 16, 24, 40, 57, 69, 56, 14, 17, 22, 29, 51, 87, 80, 62,
	18, 22, 37, 56, 68, 109, 103, 77, 24, 35, 55, 64, 81, 104, 113, 92, 49, 64, 78, 87, 103, 121, 120, 101, 72, 92, 95, 98, 112, 100, 103, 99 }
local CHROMA_QUANTIZATION = { 17, 18, 24, 47, 99, 99, 99, 99, 18, 21, 26, 66, 99, 99, 99, 99, 24, 26, 56, 99, 99, 99, 99, 99, 47, 66, 99, 99, 99, 99, 99, 99,
	99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99 }

-- create_quantization_tables(quality): Returns the luma and the chroma table of annex K, scaled for a quality from 1 to 100 in the same way
-- as in libjpeg. Each has 64 integers in zigzag order.
-- create_divisors(table_values): Converts such a table for transform_block.
-- transform_block(samples, first_offset, row_length, divisors, destination_offset, destination): Writes the 64 quantized coefficients of a
-- block in zigzag order. The samples are centered on 0.
--: JpegBlockTransform = { create_quantization_tables = Function({ Number }, { List(Number), List(Number) }), create_divisors = Function({ List(Number) }, { memories.Doubles }), transform_block = Function({ memories.Floats, Number, Number, memories.Doubles, Number, memories.Int16s }, {}) }

function M.create_block_transform(memory)
	--: is(memory, memories.Memory)
	--: returns(JpegBlockTransform)

	-- For each index in the zigzag order of figure 5, the index in a block.
	local block_index_by_zigzag_index = memory.Int32s(64)
	do
		local x, y, is_up = 0, 0, true
		for i = 0, 63 do
			block_index_by_zigzag_index:set(i, y * 8 + x)
			if is_up then
				if x == 7 then y, is_up = y + 1, false elseif y == 0 then x, is_up = x + 1, false else x, y = x + 1, y - 1 end
			else
				if y == 7 then x, is_up = x + 1, true elseif x == 0 then y, is_up = y + 1, true else x, y = x - 1, y + 1 end
			end
		end
	end
	-- The cosine transform of annex A.3.3 in one direction, by frequency and then by position.
	local cosines = memory.Doubles(64)
	for u = 0, 7 do
		for x = 0, 7 do cosines:set(u * 8 + x, (u == 0 and 0.5 ^ 0.5 or 1) / 2 * math.cos((2 * x + 1) * u * math.pi / 16)) end
	end
	local row_frequencies = memory.Doubles(64)

	local function scale_table(table_values, quality)
		--: is(table_values, List(Number)); is(quality, Number)
		--: returns(List(Number))
		local scale, scaled_values = quality < 50 and floor(5000 / quality) or 200 - quality * 2, {} --: is(scaled_values, List(Number))
		for i = 0, 63 do scaled_values[i + 1] = max(1, min(255, floor(((table_values[block_index_by_zigzag_index:get(i) + 1] or 0) * scale + 50) / 100))) end
		return scaled_values
	end

	local transform = { create_quantization_tables = function(quality) return scale_table(LUMA_QUANTIZATION, quality), scale_table(CHROMA_QUANTIZATION, quality) end, create_divisors = function(list)
		local divisors = memory.Doubles(64)
		for i, n in ipairs(list) do divisors:set(i - 1, n) end
		return divisors
	end, transform_block = function(samples, first_offset, row_length, divisors, destination_offset, destination)
		for i = 0, 7 do
			local row_offset = first_offset + i * row_length
			for u = 0, 7 do
				local sum = 0
				for k = 0, 7 do sum = sum + samples:get(row_offset + k) * cosines:get(u * 8 + k) end
				row_frequencies:set(i * 8 + u, sum)
			end
		end
		for i = 0, 63 do
			local block_index, sum = block_index_by_zigzag_index:get(i), 0
			local u = block_index % 8
			local v = (block_index - u) / 8
			for k = 0, 7 do sum = sum + row_frequencies:get(k * 8 + u) * cosines:get(v * 8 + k) end
			destination:set(destination_offset + i, floor(sum / divisors:get(i) + 0.5))
		end
	end } --: is(transform, JpegBlockTransform)
	return transform
end

return M
