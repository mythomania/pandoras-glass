-- Encodes a text as a QR code (ISO/IEC 18004). Only uses byte mode and error correction level L, which restores 7 % of the codewords: a
-- screen has no dirt, and fewer modules can be drawn larger.
local bit = require("bit")

local M = {}

local band, bxor, lshift, rshift = bit.band, bit.bxor, bit.lshift, bit.rshift

-- The values of each version for level L (tables 1, 9 and E.1).
-- correction_codeword_count: For each block.
-- alignment_positions: The row and column coordinates of the centers of the alignment patterns.
--: QrVersion = { codeword_count = Number, correction_codeword_count = Number, block_count = Number, alignment_positions = List(Number) }
local VERSIONS = {
	{ codeword_count = 26, correction_codeword_count = 7, block_count = 1, alignment_positions = {} }, { codeword_count = 44, correction_codeword_count = 10, block_count = 1, alignment_positions = { 6, 18 } },
	{ codeword_count = 70, correction_codeword_count = 15, block_count = 1, alignment_positions = { 6, 22 } }, { codeword_count = 100, correction_codeword_count = 20, block_count = 1, alignment_positions = { 6, 26 } },
	{ codeword_count = 134, correction_codeword_count = 26, block_count = 1, alignment_positions = { 6, 30 } }, { codeword_count = 172, correction_codeword_count = 18, block_count = 2, alignment_positions = { 6, 34 } },
	{ codeword_count = 196, correction_codeword_count = 20, block_count = 2, alignment_positions = { 6, 22, 38 } }, { codeword_count = 242, correction_codeword_count = 24, block_count = 2, alignment_positions = { 6, 24, 42 } },
	{ codeword_count = 292, correction_codeword_count = 30, block_count = 2, alignment_positions = { 6, 26, 46 } }, { codeword_count = 346, correction_codeword_count = 18, block_count = 4, alignment_positions = { 6, 28, 50 } },
	{ codeword_count = 404, correction_codeword_count = 20, block_count = 4, alignment_positions = { 6, 30, 54 } },
}
--: is(VERSIONS, List(QrVersion))

-- The powers of 2 in the Galois field GF(256) with the polynomial x^8 + x^4 + x^3 + x^2 + 1, and their inverse.
local POWERS_OF_TWO, LOGARITHMS = {}, {}
--: is(POWERS_OF_TWO, Map(Number, Number))
--: is(LOGARITHMS, Map(Number, Number))
do
	local power = 1
	for exponent = 0, 254 do
		POWERS_OF_TWO[exponent], LOGARITHMS[power] = power, exponent
		power = lshift(power, 1)
		if power > 255 then power = bxor(power, 0x11d) end
	end
end

local function multiply_in_field(factor, other_factor)
	--: is(factor, Number)
	--: is(other_factor, Number)
	--: returns(Number)
	if factor == 0 or other_factor == 0 then return 0 end
	return POWERS_OF_TWO[((LOGARITHMS[factor] or 0) + (LOGARITHMS[other_factor] or 0)) % 255] or 0
end

-- Returns the Reed-Solomon codewords of a block: the remainder of dividing it by the generator polynomial (x - 1)(x - 2)(x - 4)…
local function correction_codewords_of_block(block, codeword_count)
	--: is(block, List(Number))
	--: is(codeword_count, Number)
	--: returns(List(Number))
	local divisor, remainder = { 1 }, {}
	--: is(divisor, List(Number))
	--: is(remainder, List(Number))
	for exponent = 0, codeword_count - 1 do
		divisor[exponent + 2] = 0
		for index = exponent + 2, 2, -1 do divisor[index] = bxor(divisor[index] or 0, multiply_in_field(divisor[index - 1] or 0, POWERS_OF_TWO[exponent] or 0)) end
	end
	for index = 1, codeword_count do remainder[index] = 0 end
	for _, byte in ipairs(block) do
		local factor = bxor(byte, remainder[1] or 0)
		for index = 1, codeword_count do remainder[index] = bxor(index < codeword_count and remainder[index + 1] or 0, multiply_in_field(divisor[index + 1] or 0, factor)) end
	end
	return remainder
end

-- Returns the data and error correction codewords of the text, interleaved in the order in which they are drawn.
local function create_codewords(text, version, data_codeword_count, has_16_bit_length)
	--: is(text, String)
	--: is(version, QrVersion)
	--: is(data_codeword_count, Number)
	--: is(has_16_bit_length, Boolean)
	--: returns(List(Number))
	local data_codewords, partial_codeword, bit_count = {}, 0, 0
	--: is(data_codewords, List(Number))
	local function append_bits(value, value_bit_count)
		--: is(value, Number)
		--: is(value_bit_count, Number)
		--: returns()
		for bit_index = value_bit_count - 1, 0, -1 do
			partial_codeword, bit_count = partial_codeword * 2 + band(rshift(value, bit_index), 1), bit_count + 1
			if bit_count == 8 then
				data_codewords[#data_codewords + 1] = partial_codeword
				partial_codeword, bit_count = 0, 0
			end
		end
	end
	append_bits(4, 4)
	append_bits(#text, has_16_bit_length and 16 or 8)
	for position = 1, #text do append_bits(text:byte(position) or 0, 8) end
	append_bits(0, 4)
	local is_first_padding_codeword = true
	while #data_codewords < data_codeword_count do
		data_codewords[#data_codewords + 1] = is_first_padding_codeword and 0xec or 0x11
		is_first_padding_codeword = not is_first_padding_codeword
	end
	-- If the data codewords can't be distributed evenly, the last blocks have one more.
	local blocks, correction_blocks, index = {}, {}, 0
	--: is(blocks, List(List(Number)))
	--: is(correction_blocks, List(List(Number)))
	local min_block_length = math.floor(data_codeword_count / version.block_count)
	local short_block_count = version.block_count - data_codeword_count % version.block_count
	for block_index = 1, version.block_count do
		local block = {}
		--: is(block, List(Number))
		for codeword_index = 1, min_block_length + (block_index > short_block_count and 1 or 0) do block[codeword_index] = data_codewords[index + codeword_index] or 0 end
		index = index + #block
		blocks[block_index], correction_blocks[block_index] = block, correction_codewords_of_block(block, version.correction_codeword_count)
	end
	local interleaved_codewords = {}
	--: is(interleaved_codewords, List(Number))
	for _, block_group in ipairs({ blocks, correction_blocks }) do
		for codeword_index = 1, min_block_length + version.correction_codeword_count do
			for _, block in ipairs(block_group) do interleaved_codewords[#interleaved_codewords + 1] = block[codeword_index] end
		end
	end
	return interleaved_codewords
end

-- Returns the value followed by the remainder of its division, as in the format and version information.
local function append_bch_remainder(value, divisor, remainder_bit_count)
	--: is(value, Number)
	--: is(divisor, Number)
	--: is(remainder_bit_count, Number)
	--: returns(Number)
	local remainder = value
	for _ = 1, remainder_bit_count do remainder = bxor(lshift(remainder, 1), rshift(remainder, remainder_bit_count - 1) * divisor) end
	return lshift(value, remainder_bit_count) + remainder
end

-- The mask patterns (section 7.8.2), which prevent large areas of one color. Each returns 0 for the modules that it inverts.
local MASKS = {
	function(x, y) return (x + y) % 2 end, function(_, y) return y % 2 end, function(x) return x % 3 end,
	function(x, y) return (x + y) % 3 end, function(x, y) return (math.floor(x / 3) + math.floor(y / 2)) % 2 end,
	function(x, y) return x * y % 2 + x * y % 3 end, function(x, y) return (x * y % 2 + x * y % 3) % 2 end,
	function(x, y) return ((x + y) % 2 + x * y % 3) % 2 end,
}
--: is(MASKS, List(Function({ Number, Number }, { Number })))

-- Returns the penalty score of a masked symbol (section 7.8.3). The mask with the lowest score is used.
local function calculate_penalty(modules, size)
	--: is(modules, List(Number))
	--: is(size, Number)
	--: returns(Number)
	local points, dark = 0, 0
	for direction = 0, 1 do
		local step, line_step = direction == 0 and 1 or size, direction == 0 and size or 1
		for line = 0, size - 1 do
			local run_length, previous_module, recent_modules = 0, -1, 0
			for module_index = 0, size - 1 do
				local module_value = modules[line * line_step + module_index * step + 1] or 0
				if module_value == previous_module then
					run_length = run_length + 1
					points = points + (run_length == 5 and 3 or run_length > 5 and 1 or 0)
				else
					run_length, previous_module = 1, module_value
				end
				recent_modules = band(recent_modules * 2 + module_value, 0x7ff)
				if module_index >= 10 and (recent_modules == 0x5d or recent_modules == 0x5d0) then points = points + 40 end
			end
		end
	end
	for y = 0, size - 1 do
		for x = 0, size - 1 do
			local index = y * size + x + 1
			local module_value = modules[index] or 0
			dark = dark + module_value
			if x > 0 and y > 0 and module_value == modules[index - 1] and module_value == modules[index - size] and module_value == modules[index - size - 1] then points = points + 3 end
		end
	end
	return points + 10 * math.floor(math.abs(dark * 20 - size * size * 10) / (size * size))
end

-- size: The number of modules on each side, without the quiet zone: the caller has to leave 4 light modules around the symbol.
-- modules: Line by line, 1 for dark and 0 for light.
--: QrCode = { size = Number, modules = List(Number) }

local function create_symbol(symbol_codewords, version, version_number)
	--: is(symbol_codewords, List(Number))
	--: is(version, QrVersion)
	--: is(version_number, Number)
	--: returns(QrCode)
	local size = 17 + 4 * version_number
	local modules, is_function_module = {}, {}
	--: is(modules, List(Number))
	--: is(is_function_module, List(Boolean))
	for index = 1, size * size do modules[index], is_function_module[index] = 0, false end
	local function set_function_module(x, y, is_dark)
		--: is(x, Number)
		--: is(y, Number)
		--: is(is_dark, Boolean)
		--: returns()
		if x < 0 or y < 0 or x >= size or y >= size then return end
		modules[y * size + x + 1], is_function_module[y * size + x + 1] = is_dark and 1 or 0, true
	end
	for position = 0, size - 1 do
		set_function_module(position, 6, position % 2 == 0)
		set_function_module(6, position, position % 2 == 0)
	end
	-- Draws a finder pattern (radius 4, with its separator) or an alignment pattern (radius 2).
	local function draw_square_pattern(center_x, center_y, radius)
		--: is(center_x, Number)
		--: is(center_y, Number)
		--: is(radius, Number)
		--: returns()
		for y = -radius, radius do
			for x = -radius, radius do
				local distance = math.max(math.abs(x), math.abs(y))
				set_function_module(center_x + x, center_y + y, distance ~= radius - 2 + (radius == 2 and 1 or 0) and distance ~= 4)
			end
		end
	end
	draw_square_pattern(3, 3, 4) draw_square_pattern(size - 4, 3, 4) draw_square_pattern(3, size - 4, 4)
	local alignment_positions = version.alignment_positions
	for i, x in ipairs(alignment_positions) do
		for j, y in ipairs(alignment_positions) do
			if not (i == 1 and j == 1 or i == 1 and j == #alignment_positions or i == #alignment_positions and j == 1) then draw_square_pattern(x, y, 2) end
		end
	end
	if version_number >= 7 then
		local version_information = append_bch_remainder(version_number, 0x1f25, 12)
		for bit_index = 0, 17 do
			local long_position, short_position, is_dark = size - 11 + bit_index % 3, math.floor(bit_index / 3), band(rshift(version_information, bit_index), 1) == 1
			set_function_module(long_position, short_position, is_dark)
			set_function_module(short_position, long_position, is_dark)
		end
	end
	-- Draws both copies of the format information, which contains the error correction level and the mask.
	local function draw_format_information(mask_index)
		--: is(mask_index, Number)
		--: returns()
		local format_information = bxor(append_bch_remainder(8 + mask_index, 0x537, 10), 0x5412)
		for bit_index = 0, 14 do
			local is_dark = band(rshift(format_information, bit_index), 1) == 1
			set_function_module(8, bit_index < 6 and bit_index or bit_index < 8 and bit_index + 1 or size - 15 + bit_index, is_dark)
			set_function_module(bit_index < 8 and size - 1 - bit_index or bit_index < 9 and 7 or 14 - bit_index, 8, is_dark)
		end
		set_function_module(8, size - 8, true)
	end
	draw_format_information(0)
	-- Fills pairs of columns from the right, alternately upwards and downwards. Remaining modules stay light.
	local bit_index, is_up = 0, true
	local right_column = size - 1
	while right_column > 0 do
		if right_column == 6 then right_column = 5 end
		for row_index = 0, size - 1 do
			local y = is_up and size - 1 - row_index or row_index
			for x = right_column, right_column - 1, -1 do
				if not is_function_module[y * size + x + 1] then
					modules[y * size + x + 1] = band(rshift(symbol_codewords[rshift(bit_index, 3) + 1] or 0, 7 - bit_index % 8), 1)
					bit_index = bit_index + 1
				end
			end
		end
		right_column, is_up = right_column - 2, not is_up
	end
	local function apply_mask(mask)
		--: is(mask, Function({ Number, Number }, { Number }))
		--: returns()
		for y = 0, size - 1 do
			for x = 0, size - 1 do
				local index = y * size + x + 1
				if not is_function_module[index] and mask(x, y) == 0 then modules[index] = 1 - (modules[index] or 0) end
			end
		end
	end
	local best_mask_index, min_penalty = 1, math.huge
	for mask_index, mask in ipairs(MASKS) do
		apply_mask(mask)
		draw_format_information(mask_index - 1)
		local mask_penalty = calculate_penalty(modules, size)
		if mask_penalty < min_penalty then best_mask_index, min_penalty = mask_index, mask_penalty end
		apply_mask(mask)
	end
	for mask_index, mask in ipairs(MASKS) do
		if mask_index == best_mask_index then apply_mask(mask) end
	end
	draw_format_information(best_mask_index - 1)
	return { size = size, modules = modules }
end

-- Returns the smallest QR code for the text. Raises an error if it has more than 321 bytes, which is enough for the invitation links of
-- web.server.
function M.encode(text)
	--: is(text, String)
	--: returns(QrCode)
	for version_number, version in ipairs(VERSIONS) do
		local data_codeword_count, has_16_bit_length = version.codeword_count - version.correction_codeword_count * version.block_count, version_number >= 10
		if #text + (has_16_bit_length and 3 or 2) <= data_codeword_count then return create_symbol(create_codewords(text, version, data_codeword_count, has_16_bit_length), version, version_number) end
	end
	error("too long for a QR code: " .. #text .. " bytes", 0)
end

return M
