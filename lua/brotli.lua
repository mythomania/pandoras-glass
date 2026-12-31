-- Decompresses Brotli data (RFC 7932) without a C library. The section numbers in this file are those of the RFC.
--
-- brotli(memory, load_dictionary) -> { decoder, decompress }
--   memory: bind.memory
--   load_dictionary(): Returns the static dictionary of the format (data/brotli/dictionary.bin.gz, decompressed), or nil if it isn't
--     available. Called when data first needs it. If it returned the dictionary, it isn't called again.
-- decoder(max_size): Returns a decoder for data that arrives in chunks. More than max_size decoded bytes are an error.
--   push(data, emit): Decodes the next chunk and calls emit(chunk) with the results. Returns true, or nil and an error message.
--   finish(): Has to be called after the last chunk. Returns true, or nil and an error message if the data is incomplete or something
--     follows it.
-- decompress(data, max_size): Returns the decoded data, or nil and an error message.
local bit = require("bit")
local memories = require("bind.memory")

--: local Bytes = memories.Bytes
local band, bor, bxor, lshift, rshift = bit.band, bit.bor, bit.bxor, bit.lshift, bit.rshift

local CHUNK_SIZE = 65536
-- `codes` contains the tables of all prefix codes, each in a slot of CODE_STRIDE numbers:
--   From 0: By the next ROOT_BITS bits of the input, symbol * 16 + length of its code, or LONG_CODE_MARK if the code is longer.
--   From COUNTS_OFFSET: By length, the number of codes that have it.
--   From SYMBOLS_OFFSET: The symbols in the order of their codes. MAX_SYMBOLS is the size of the largest alphabet.
local ROOT_BITS, LONG_CODE_MARK, COUNTS_OFFSET, SYMBOLS_OFFSET, MAX_SYMBOLS, CODE_STRIDE = 9, 15, 512, 528, 704, 1232
-- Slot 0 is for codes that are only needed while a header is read. Slots 1 to 6 have the codes for block types and block counts of
-- literals, commands and distances. The codes for the data follow.
local FIRST_DATA_CODE_SLOT = 7
-- The categories of blocks.
local LITERAL, COMMAND, DISTANCE = 0, 1, 2
-- The order in which the lengths of the codes for code lengths are stored (section 3.5).
local CODE_LENGTH_ORDER = { 1, 2, 3, 4, 0, 5, 17, 6, 16, 7, 8, 9, 10, 11, 12, 13, 14, 15 }
-- For each group of 64 command symbols, the first insert length code and the first copy length code (section 5).
local INSERT_CODE_BASES, COPY_CODE_BASES = { 0, 0, 0, 0, 8, 8, 0, 16, 8, 16, 16 }, { 0, 8, 0, 8, 0, 8, 16, 0, 16, 8, 16 }
-- The numbers of extra bits, by insert length code, copy length code and block count code.
local INSERT_EXTRA_BITS = { 0, 0, 0, 0, 0, 0, 1, 1, 2, 2, 3, 3, 4, 4, 5, 5, 6, 7, 8, 9, 10, 12, 14, 24 }
local COPY_EXTRA_BITS = { 0, 0, 0, 0, 0, 0, 0, 0, 1, 1, 2, 2, 3, 3, 4, 4, 5, 5, 6, 7, 8, 9, 10, 24 }
local BLOCK_COUNT_EXTRA_BITS = { 2, 2, 2, 2, 3, 3, 3, 3, 4, 4, 4, 4, 5, 5, 5, 5, 6, 6, 7, 8, 9, 10, 11, 12, 13, 24 }
-- For the first 16 distance codes: which of the last distances to use, and what to add to it (section 4).
local RING_INDICES, RING_DELTAS = { 0, 1, 2, 3, 0, 0, 0, 0, 0, 0, 1, 1, 1, 1, 1, 1 }, { 0, 0, 0, 0, -1, 1, -2, 2, -3, 3, -1, 1, -2, 2, -3, 3 }
-- Lut0 of section 7.1, for ASCII characters.
local UTF8_CONTEXT_LOOKUP = {
	0, 0, 0, 0, 0, 0, 0, 0, 0, 4, 4, 0, 0, 4, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
	8, 12, 16, 12, 12, 20, 12, 16, 24, 28, 12, 12, 32, 12, 36, 12, 44, 44, 44, 44, 44, 44, 44, 44, 44, 44, 32, 32, 24, 40, 28, 12,
	12, 48, 52, 52, 52, 48, 52, 52, 52, 48, 52, 52, 52, 52, 52, 48, 52, 52, 52, 52, 52, 48, 52, 52, 52, 52, 52, 24, 12, 28, 12, 12,
	12, 56, 60, 60, 60, 56, 60, 60, 60, 56, 60, 60, 60, 60, 60, 56, 60, 60, 60, 60, 60, 56, 60, 60, 60, 60, 60, 24, 12, 28, 12, 0,
}
-- By word length, from 0: the number of bits of a word's index in the dictionary (appendix A).
local WORD_INDEX_BITS = { 0, 0, 0, 0, 10, 10, 11, 11, 10, 10, 10, 10, 10, 9, 9, 8, 7, 7, 8, 7, 7, 6, 6, 5, 5 }
-- Appendix B. TRANSFORMS has three numbers for each transform: the index of the prefix in AFFIXES, the operation, and the index of the
-- suffix. Operations: 0: Identity. 1 to 9: OmitLast1 to OmitLast9. 10: FermentFirst. 11: FermentAll. From 12: OmitFirst1 and so on.
local AFFIXES = { " ", ", ", " of the ", " of ", "s ", ".", " and ", " in ", "\"", " to ", "\">", "\n", ". ", "]", " for ", " a ", " that ", "'", " with ", " from ", " by ", "(", ". The ", " on ", " as ", " is ", "ing ", "\n\t", ":", "ed ", "=\"", " at ", "ly ", ",", "='", ".com/", ". This ", " not ", "er ", "al ", "ful ", "ive ", "less ", "est ", "ize ", "\194\160", "ous ", " the ", "e ", "" }
local TRANSFORMS = {
	50, 0, 50, 50, 0, 1, 1, 0, 1, 50, 12, 50, 50, 10, 1, 50, 0, 48, 1, 0, 50, 5, 0, 1, 50, 0, 4, 50, 10, 50, 50, 0, 7, 50, 13, 50, 50, 1, 50, 2, 0, 1,
	50, 0, 2, 1, 10, 1, 50, 0, 8, 50, 0, 10, 49, 0, 1, 50, 0, 9, 50, 0, 6, 50, 0, 11, 50, 0, 12, 50, 3, 50, 50, 0, 14, 50, 0, 15, 50, 14, 50, 50, 2, 50,
	50, 0, 16, 50, 0, 17, 1, 10, 50, 50, 0, 13, 6, 0, 50, 1, 0, 2, 50, 15, 50, 50, 0, 19, 50, 0, 18, 50, 0, 20, 50, 0, 21, 50, 16, 50, 50, 17, 50,
	48, 0, 50, 50, 4, 50, 50, 0, 23, 50, 11, 50, 50, 0, 24, 50, 0, 25, 50, 0, 26, 50, 7, 50, 50, 1, 27, 50, 0, 28, 50, 0, 29, 1, 0, 13, 50, 0, 30,
	50, 20, 50, 50, 18, 50, 50, 6, 50, 50, 0, 22, 50, 10, 2, 50, 8, 50, 50, 0, 32, 50, 0, 33, 48, 0, 4, 50, 5, 50, 50, 9, 50, 1, 10, 2, 50, 10, 9,
	6, 0, 22, 50, 11, 1, 50, 10, 11, 50, 0, 31, 1, 0, 6, 36, 0, 50, 48, 0, 3, 50, 10, 18, 50, 0, 37, 50, 0, 34, 6, 0, 1, 50, 10, 22, 50, 10, 6,
	50, 0, 38, 1, 0, 31, 50, 0, 39, 1, 11, 1, 50, 0, 40, 1, 11, 50, 50, 0, 35, 50, 11, 9, 50, 10, 13, 1, 0, 22, 50, 0, 41, 1, 10, 13, 50, 0, 42,
	50, 0, 43, 50, 11, 18, 50, 0, 44, 1, 10, 6, 50, 11, 11, 1, 0, 35, 50, 10, 34, 50, 0, 45, 50, 11, 6, 46, 0, 50, 1, 0, 34, 50, 10, 31, 50, 11, 31,
	50, 0, 47, 50, 11, 2, 50, 10, 35, 1, 10, 34, 1, 11, 31, 1, 11, 2, 50, 11, 34, 50, 11, 22, 50, 11, 13, 1, 11, 6, 50, 11, 35, 1, 11, 13, 1, 10, 31,
	1, 11, 35, 1, 10, 35
}
local FERMENT_FIRST, FERMENT_ALL = 10, 11
local DAMAGED_MESSAGE = "brotli: the data is damaged"

local function range_starts_from_bits(extra_bits, range_start)
	--: is(extra_bits, List(Number)); is(range_start, Number)
	--: returns(List(Number))
	local range_starts = {} --: is(range_starts, List(Number))
	for index, bit_count in ipairs(extra_bits) do
		range_starts[index] = range_start
		range_start = range_start + lshift(1, bit_count)
	end
	return range_starts
end
local INSERT_LENGTH_STARTS, COPY_LENGTH_STARTS, BLOCK_COUNT_STARTS = range_starts_from_bits(INSERT_EXTRA_BITS, 0), range_starts_from_bits(COPY_EXTRA_BITS, 2), range_starts_from_bits(BLOCK_COUNT_EXTRA_BITS, 1)

local WORD_OFFSETS = {} --: is(WORD_OFFSETS, List(Number))
local DICTIONARY_SIZE = 0
for index, bits in ipairs(WORD_INDEX_BITS) do
	WORD_OFFSETS[index] = DICTIONARY_SIZE
	if bits > 0 then DICTIONARY_SIZE = DICTIONARY_SIZE + (index - 1) * lshift(1, bits) end
end

-- Lut1 of section 7.1.
local function second_byte_utf8_context(byte)
	--: is(byte, Number)
	--: returns(Number)
	if byte >= 97 and byte <= 122 then return 3 end
	if byte >= 48 and byte <= 57 or byte >= 65 and byte <= 90 or byte >= 224 then return 2 end
	return byte > 32 and byte < 127 and 1 or 0
end
-- Lut2 of section 7.1.
local function signed_context(byte)
	--: is(byte, Number)
	--: returns(Number)
	return byte == 0 and 0 or byte < 16 and 1 or byte < 64 and 2 or byte < 128 and 3 or byte < 192 and 4 or byte < 240 and 5 or byte < 255 and 6 or 7
end

-- FermentFirst and FermentAll of section 8. Converts the first or all ASCII letters to upper case, and inverts bits in the last byte of
-- other characters.
local function ferment(word, is_all)
	--: is(word, String); is(is_all, Boolean)
	--: returns(String)
	local parts, position = {}, 1 --: is(parts, List(String))
	while position <= #word do
		local first_byte = word:byte(position) or 0
		local character_size = first_byte < 192 and 1 or first_byte < 224 and 2 or 3
		local character = word:sub(position, position + character_size - 1)
		if character_size == 1 then character = character:gsub("%l", string.upper)
		elseif #character == character_size then character = character:sub(1, character_size - 1) .. string.char(bxor(character:byte(character_size) or 0, character_size == 2 and 32 or 5)) end
		parts[#parts + 1], position = character, position + character_size
		if not is_all then break end
	end
	return table.concat(parts) .. word:sub(position)
end

local function transform_word(word, transform_index)
	--: is(word, String); is(transform_index, Number)
	--: returns(Optional(String))
	local prefix_index, operation, suffix_index = TRANSFORMS[transform_index * 3 + 1], TRANSFORMS[transform_index * 3 + 2], TRANSFORMS[transform_index * 3 + 3]
	if not prefix_index or not operation or not suffix_index then return nil end
	if operation == FERMENT_FIRST or operation == FERMENT_ALL then word = ferment(word, operation == FERMENT_ALL)
	elseif operation > FERMENT_ALL then word = word:sub(operation - FERMENT_ALL + 1)
	elseif operation > 0 then word = word:sub(1, math.max(0, #word - operation)) end
	return (AFFIXES[prefix_index] or "") .. word .. (AFFIXES[suffix_index] or "")
end

return function(memory, load_dictionary)
	--: is(memory, memories.Memory); is(load_dictionary, Function({}, { Optional(String) }))
	local brotli, dictionary_cache = {}, nil --: is(dictionary_cache, Optional(String))
	-- For each context mode of section 7.1, 256 numbers: what the last byte and the byte before it contribute to the context ID of a
	-- literal.
	local last_byte_contexts, second_byte_contexts = memory.Bytes(1024), memory.Bytes(1024)
	for byte = 0, 255 do
		last_byte_contexts:set(byte, band(byte, 63))
		last_byte_contexts:set(256 + byte, rshift(byte, 2))
		last_byte_contexts:set(512 + byte, UTF8_CONTEXT_LOOKUP[byte + 1] or (byte < 192 and 0 or 2) + band(byte, 1))
		second_byte_contexts:set(512 + byte, second_byte_utf8_context(byte))
		last_byte_contexts:set(768 + byte, signed_context(byte) * 8)
		second_byte_contexts:set(768 + byte, signed_context(byte))
	end

	-- Returns the next symbol in bit_buffer if its code is longer than ROOT_BITS, and the length of the code.
	local function find_long_symbol(codes, code_offset, bit_buffer)
		--: is(codes, memories.UInt16s); is(code_offset, Number); is(bit_buffer, Number)
		--: returns(Number, Number)
		local code, first_code, symbol_index = 0, 0, 0
		for length = 1, 15 do
			code = code * 2 + band(rshift(bit_buffer, length - 1), 1)
			local count = codes:get(code_offset + COUNTS_OFFSET + length)
			if code - first_code < count then return codes:get(code_offset + SYMBOLS_OFFSET + symbol_index + code - first_code), length end
			symbol_index, first_code = symbol_index + count, (first_code + count) * 2
		end
		return 0, 15
	end

	-- Fields of a decoder:
	--   input, input_position: The input that was received, and the position of its next byte.
	--   bit_buffer, bit_count: Bits that were taken from the input but not used yet. After the end of the input, zeros are added. A step
	--     that has used any of them is repeated when there is more input.
	--   output, output_size: The last decoded bytes. emitted_size of them were passed to emit. discarded_size bytes were before them.
	--   window_size: The maximum distance of a copy.
	--   step: What to decode next: "start", "header", "stored", "skipped", "command", "literals", "distance", "copy", "ending" or "over".
	--   is_last: Whether the current meta-block is the last one.
	--   remaining_block_bytes: How many bytes of the current meta-block still have to be decoded or skipped.
	--   command_code_slot, distance_code_slot: The first slots of these codes. Those for literals start at FIRST_DATA_CODE_SLOT.
	--   code_lengths: By symbol, for the code that is being read.
	--   literal_context_map, distance_context_map: Numbers of codes (section 7.3). literal_context_modes: By block type.
	--   block_remaining_counts, block_types, previous_block_types, block_type_counts: By category.
	--   distance_postfix_bits, direct_distance_code_count, last_distances: See section 4.
	--   remaining_insert_count, remaining_copy_count, copy_distance: Of the current command.
	--   uses_last_distance: The command contains no distance and uses the last one.
	local Decoder = {}
	Decoder.__index = Decoder

	function brotli.create_decoder(max_size)
		--: is(max_size, Number)
		--: returns(Decoder)
		local last_distances = memory.Int32s(4)
		for index, distance in ipairs({ 4, 11, 15, 16 }) do last_distances:set(index - 1, distance) end
		return setmetatable({ input = "", input_position = 1, bit_buffer = 0, bit_count = 0, output = memory.Bytes(1), output_capacity = 1, output_size = 0, emitted_size = 0, discarded_size = 0, window_size = 0, max_size = max_size, step = "start", is_last = false, remaining_block_bytes = 0,
			codes = memory.UInt16s(FIRST_DATA_CODE_SLOT * CODE_STRIDE), command_code_slot = 0, distance_code_slot = 0, code_lengths = memory.Bytes(MAX_SYMBOLS), literal_context_map = memory.Bytes(1), distance_context_map = memory.Bytes(1), literal_context_modes = memory.Bytes(256),
			block_remaining_counts = memory.Int32s(3), block_types = memory.Int32s(3), previous_block_types = memory.Int32s(3), block_type_counts = memory.Int32s(3), distance_postfix_bits = 0, direct_distance_code_count = 0, last_distances = last_distances, remaining_insert_count = 0, remaining_copy_count = 0, copy_distance = 0,
			uses_last_distance = false, error_message = "" }, Decoder)
	end

	function Decoder:fill_bit_buffer()
		--: returns()
		local bit_buffer, bit_count, input_position, input = self.bit_buffer, self.bit_count, self.input_position, self.input
		while bit_count <= 24 do
			bit_buffer = bor(bit_buffer, lshift(input:byte(input_position) or 0, bit_count))
			bit_count, input_position = bit_count + 8, input_position + 1
		end
		self.bit_buffer, self.bit_count, self.input_position = bit_buffer, bit_count, input_position
	end

	-- Returns the next bits of the input, at most 24.
	function Decoder:read_bits(count)
		--: is(count, Number)
		--: returns(Number)
		self:fill_bit_buffer()
		local bit_buffer = self.bit_buffer
		self.bit_buffer, self.bit_count = rshift(bit_buffer, count), self.bit_count - count
		return band(bit_buffer, lshift(1, count) - 1)
	end

	function Decoder:read_symbol(code_slot)
		--: is(code_slot, Number)
		--: returns(Number)
		self:fill_bit_buffer()
		local codes, bit_buffer = self.codes, self.bit_buffer
		local entry = codes:get(code_slot * CODE_STRIDE + band(bit_buffer, 511))
		local symbol, length = rshift(entry, 4), band(entry, 15)
		if length == LONG_CODE_MARK then symbol, length = find_long_symbol(codes, code_slot * CODE_STRIDE, bit_buffer) end
		self.bit_buffer, self.bit_count = rshift(bit_buffer, length), self.bit_count - length
		return symbol
	end

	-- Returns whether bits after the end of the input were used.
	function Decoder:is_input_exhausted()
		--: returns(Boolean)
		return (self.input_position - 1) * 8 - self.bit_count > #self.input * 8
	end

	-- Returns whole bytes from bit_buffer to the input. After that, input_position is the next byte that wasn't used at all.
	function Decoder:return_unused_bytes()
		--: returns()
		local unused_byte_count = rshift(self.bit_count, 3)
		local bit_count = self.bit_count - unused_byte_count * 8
		self.input_position, self.bit_count, self.bit_buffer = self.input_position - unused_byte_count, bit_count, band(self.bit_buffer, lshift(1, bit_count) - 1)
	end

	-- Builds the tables of a prefix code from code_lengths. The lengths have to form a complete code. A code with a single symbol uses no
	-- bits.
	function Decoder:build_code(code_slot, symbol_count)
		--: is(code_slot, Number); is(symbol_count, Number)
		--: returns()
		local codes, code_lengths, code_offset = self.codes, self.code_lengths, code_slot * CODE_STRIDE
		codes:fill(code_offset, SYMBOLS_OFFSET, 0)
		local used_symbol_count, only_symbol = 0, 0
		for symbol = 0, symbol_count - 1 do
			local length = code_lengths:get(symbol)
			if length > 0 then
				used_symbol_count, only_symbol = used_symbol_count + 1, symbol
				codes:set(code_offset + COUNTS_OFFSET + length, codes:get(code_offset + COUNTS_OFFSET + length) + 1)
			end
		end
		if used_symbol_count == 1 then
			codes:fill(code_offset, lshift(1, ROOT_BITS), only_symbol * 16)
			return
		end
		local next_code, next_index, code, index = {}, {}, 0, 0 --: is(next_code, List(Number)); is(next_index, List(Number))
		for length = 1, 15 do
			next_code[length], next_index[length] = code, index
			local length_count = codes:get(code_offset + COUNTS_OFFSET + length)
			code, index = (code + length_count) * 2, index + length_count
		end
		for symbol = 0, symbol_count - 1 do
			local length = code_lengths:get(symbol)
			if length > 0 then
				local symbol_code, symbol_index = next_code[length] or 0, next_index[length] or 0
				next_code[length], next_index[length] = symbol_code + 1, symbol_index + 1
				codes:set(code_offset + SYMBOLS_OFFSET + symbol_index, symbol)
				local width = math.min(length, ROOT_BITS)
				local remaining_code, reversed_code = rshift(symbol_code, length - width), 0
				for _ = 1, width do
					reversed_code = bor(lshift(reversed_code, 1), band(remaining_code, 1))
					remaining_code = rshift(remaining_code, 1)
				end
				local entry = length > ROOT_BITS and LONG_CODE_MARK or symbol * 16 + length
				for table_index = code_offset + reversed_code, code_offset + 511, lshift(1, width) do codes:set(table_index, entry) end
			end
		end
	end

	-- Reads a prefix code (section 3) for an alphabet of this size. Returns false if the data is invalid.
	function Decoder:read_code(code_slot, symbol_count)
		--: is(code_slot, Number); is(symbol_count, Number)
		--: returns(Boolean)
		local code_lengths, skipped_length_count = self.code_lengths, self:read_bits(2)
		code_lengths:fill(0, MAX_SYMBOLS, 0)
		if skipped_length_count == 1 then
			local simple_symbol_count, width = self:read_bits(2) + 1, 0
			while lshift(1, width) < symbol_count do width = width + 1 end
			local symbols = {} --: is(symbols, List(Number))
			for index = 1, simple_symbol_count do
				local symbol = self:read_bits(width)
				if symbol >= symbol_count or code_lengths:get(symbol) > 0 then return false end
				symbols[index] = symbol
				code_lengths:set(symbol, 1)
			end
			local is_deep = simple_symbol_count == 4 and self:read_bits(1) == 1
			for index, symbol in ipairs(symbols) do
				if simple_symbol_count == 3 then code_lengths:set(symbol, index == 1 and 1 or 2)
				elseif simple_symbol_count == 4 then code_lengths:set(symbol, is_deep and math.min(index, 3) or 2) end
			end
			self:build_code(code_slot, symbol_count)
			return true
		end
		local remaining_code_space, used_symbol_count = 32, 0
		for order_index = skipped_length_count + 1, #CODE_LENGTH_ORDER do
			local next_bits, length, bit_count = 0, 0, 2
			self:fill_bit_buffer()
			next_bits = band(self.bit_buffer, 15)
			local low_bits = band(next_bits, 3)
			if low_bits == 1 then length = 4 elseif low_bits == 2 then length = 3
			elseif next_bits == 7 then length, bit_count = 1, 4 elseif next_bits == 15 then length, bit_count = 5, 4
			elseif low_bits == 3 then length, bit_count = 2, 3 end
			self:read_bits(bit_count)
			if length > 0 then
				code_lengths:set(CODE_LENGTH_ORDER[order_index] or 0, length)
				remaining_code_space, used_symbol_count = remaining_code_space - rshift(32, length), used_symbol_count + 1
				if remaining_code_space <= 0 then break end
			end
		end
		if remaining_code_space ~= 0 and used_symbol_count ~= 1 then return false end
		self:build_code(0, 18)
		code_lengths:fill(0, 18, 0)
		local index, previous_length, repeat_count, repeated_length = 0, 8, 0, 0
		remaining_code_space = 32768
		while index < symbol_count and remaining_code_space > 0 do
			local symbol = self:read_symbol(0)
			if symbol < 16 then
				code_lengths:set(index, symbol)
				index, repeat_count = index + 1, 0
				if symbol > 0 then previous_length, remaining_code_space = symbol, remaining_code_space - rshift(32768, symbol) end
			else
				local length, extra_bits = symbol == 16 and previous_length or 0, symbol - 14
				if length ~= repeated_length then repeat_count, repeated_length = 0, length end
				local previous_repeat_count = repeat_count
				if repeat_count > 0 then repeat_count = lshift(repeat_count - 2, extra_bits) end
				repeat_count = repeat_count + self:read_bits(extra_bits) + 3
				local added_count = repeat_count - previous_repeat_count
				if index + added_count > symbol_count then return false end
				code_lengths:fill(index, added_count, length)
				index = index + added_count
				if length > 0 then remaining_code_space = remaining_code_space - lshift(added_count, 15 - length) end
			end
		end
		if remaining_code_space ~= 0 then return false end
		self:build_code(code_slot, symbol_count)
		return true
	end

	-- Returns the number of block types or prefix codes, 1 to 256, encoded like NBLTYPESL in section 9.2.
	function Decoder:read_type_count()
		--: returns(Number)
		if self:read_bits(1) == 0 then return 1 end
		local extra_bits = self:read_bits(3)
		return 1 + lshift(1, extra_bits) + self:read_bits(extra_bits)
	end

	-- Returns the number for a code that stands for a range: the start of the range plus the value of the extra bits.
	function Decoder:read_ranged_value(range_starts, extra_bits, code)
		--: is(range_starts, List(Number)); is(extra_bits, List(Number)); is(code, Number)
		--: returns(Number)
		return (range_starts[code + 1] or 0) + self:read_bits(extra_bits[code + 1] or 0)
	end

	-- Reads a context map (section 7.3). Returns nil if the data is invalid.
	function Decoder:read_context_map(size, tree_count)
		--: is(size, Number); is(tree_count, Number)
		--: returns(Optional(memories.Bytes))
		local context_map = memory.Bytes(size)
		if tree_count == 1 then return context_map end
		local max_run_length_code = self:read_bits(1) == 1 and self:read_bits(4) + 1 or 0
		if not self:read_code(0, tree_count + max_run_length_code) then return nil end
		local index = 0
		while index < size do
			local symbol = self:read_symbol(0)
			if symbol > max_run_length_code then
				context_map:set(index, symbol - max_run_length_code)
				index = index + 1
			else
				index = index + (symbol == 0 and 1 or lshift(1, symbol) + self:read_bits(symbol))
				if index > size then return nil end
			end
		end
		if self:read_bits(1) == 1 then
			local move_to_front_list = {} --: is(move_to_front_list, List(Number))
			for tree_index = 1, 256 do move_to_front_list[tree_index] = tree_index - 1 end
			for map_index = 0, size - 1 do
				local list_index = context_map:get(map_index)
				if list_index > 0 then table.insert(move_to_front_list, 1, table.remove(move_to_front_list, list_index + 1) or 0) end
				context_map:set(map_index, move_to_front_list[1] or 0)
			end
		end
		return context_map
	end

	-- The functions for the steps. If the input ends within a step, the step is repeated from its start with more input. So before that is
	-- checked, a step may only change fields that it sets again. Functions that return false have found invalid data.
	function Decoder:read_stream_header()
		--: returns(Boolean)
		local window_bits = 16
		if self:read_bits(1) == 1 then
			local window_code = self:read_bits(3)
			if window_code > 0 then window_bits = 17 + window_code else
				window_code = self:read_bits(3)
				if window_code == 1 then return false end
				window_bits = window_code == 0 and 17 or 8 + window_code
			end
		end
		self.window_size, self.step = lshift(1, window_bits) - 16, "header"
		return true
	end

	-- Returns false if the skipped bits aren't zeros.
	function Decoder:skip_to_byte_boundary()
		--: returns(Boolean)
		return self:read_bits(self.bit_count % 8) == 0
	end

	function Decoder:read_meta_block_header()
		--: returns(Boolean)
		self.is_last = self:read_bits(1) == 1
		if self.is_last and self:read_bits(1) == 1 then
			self.step = "over"
			return self:skip_to_byte_boundary()
		end
		local nibble_count = self:read_bits(2) + 4
		if nibble_count == 7 then
			if self:read_bits(1) == 1 then return false end
			local byte_count, skipped_size = self:read_bits(2), 0
			for index = 1, byte_count do
				local byte = self:read_bits(8)
				if index > 1 and index == byte_count and byte == 0 then return false end
				skipped_size = skipped_size + lshift(byte, 8 * index - 8)
			end
			self.remaining_block_bytes, self.step = byte_count > 0 and skipped_size + 1 or 0, "skipped"
			return self:skip_to_byte_boundary()
		end
		local meta_block_size = 1
		for index = 1, nibble_count do
			local nibble = self:read_bits(4)
			if index > 4 and index == nibble_count and nibble == 0 then return false end
			meta_block_size = meta_block_size + lshift(nibble, 4 * index - 4)
		end
		self.remaining_block_bytes = meta_block_size
		if not self.is_last and self:read_bits(1) == 1 then
			self.step = "stored"
			return self:skip_to_byte_boundary()
		end
		for category = LITERAL, DISTANCE do
			local type_count = self:read_type_count()
			self.block_type_counts:set(category, type_count)
			self.block_types:set(category, 0)
			self.previous_block_types:set(category, 1)
			self.block_remaining_counts:set(category, 2 ^ 24)
			if type_count > 1 then
				local code_slot = 1 + 2 * category
				if not self:read_code(code_slot, type_count + 2) or not self:read_code(code_slot + 1, #BLOCK_COUNT_EXTRA_BITS) then return false end
				self.block_remaining_counts:set(category, self:read_ranged_value(BLOCK_COUNT_STARTS, BLOCK_COUNT_EXTRA_BITS, self:read_symbol(code_slot + 1)))
			end
		end
		self.distance_postfix_bits = self:read_bits(2)
		self.direct_distance_code_count = lshift(self:read_bits(4), self.distance_postfix_bits)
		local literal_type_count, command_type_count, distance_type_count = self.block_type_counts:get(LITERAL), self.block_type_counts:get(COMMAND), self.block_type_counts:get(DISTANCE)
		for type_index = 0, literal_type_count - 1 do self.literal_context_modes:set(type_index, self:read_bits(2)) end
		local literal_tree_count = self:read_type_count()
		local literal_context_map = self:read_context_map(64 * literal_type_count, literal_tree_count)
		if not literal_context_map then return false end
		local distance_tree_count = self:read_type_count()
		local distance_context_map = self:read_context_map(4 * distance_type_count, distance_tree_count)
		if not distance_context_map then return false end
		self.literal_context_map, self.distance_context_map = literal_context_map, distance_context_map
		local command_code_slot = FIRST_DATA_CODE_SLOT + literal_tree_count
		local distance_code_slot = command_code_slot + command_type_count
		local size_needed = (distance_code_slot + distance_tree_count) * CODE_STRIDE
		if self.codes:size() < size_needed then
			local larger_codes = memory.UInt16s(size_needed)
			larger_codes:copy(0, self.codes, 0, self.codes:size())
			self.codes = larger_codes
		end
		self.command_code_slot, self.distance_code_slot = command_code_slot, distance_code_slot
		for code_slot = FIRST_DATA_CODE_SLOT, command_code_slot - 1 do if not self:read_code(code_slot, 256) then return false end end
		for code_slot = command_code_slot, distance_code_slot - 1 do if not self:read_code(code_slot, 704) then return false end end
		for code_slot = distance_code_slot, distance_code_slot + distance_tree_count - 1 do if not self:read_code(code_slot, 16 + self.direct_distance_code_count + lshift(48, self.distance_postfix_bits)) then return false end end
		self.step = "command"
		return true
	end

	-- Reads the type and the count of the next block of a category (section 6).
	function Decoder:switch_block(category)
		--: is(category, Number)
		--: returns()
		local symbol, current_type, type_count = self:read_symbol(1 + 2 * category), self.block_types:get(category), self.block_type_counts:get(category)
		local count = self:read_ranged_value(BLOCK_COUNT_STARTS, BLOCK_COUNT_EXTRA_BITS, self:read_symbol(2 + 2 * category))
		if self:is_input_exhausted() then return end
		local new_type = symbol == 0 and self.previous_block_types:get(category) or symbol == 1 and (current_type + 1) % type_count or symbol - 2
		self.previous_block_types:set(category, current_type)
		self.block_types:set(category, new_type)
		self.block_remaining_counts:set(category, count)
	end

	function Decoder:flush(emit)
		--: is(emit, Function({ String }, {}))
		--: returns()
		if self.output_size > self.emitted_size then emit(self.output:text(self.emitted_size, self.output_size - self.emitted_size)) end
		self.emitted_size = self.output_size
	end

	-- Makes room for byte_count more bytes, at most CHUNK_SIZE. The buffer starts small, because most streams don't fill the window that they
	-- declare.
	function Decoder:reserve_output(byte_count, emit)
		--: is(byte_count, Number); is(emit, Function({ String }, {}))
		--: returns()
		local max_capacity = 2 * self.window_size + CHUNK_SIZE
		while self.output_size + byte_count > self.output_capacity do
			if self.output_capacity < max_capacity then
				local new_capacity = math.min(max_capacity, math.max(2 * self.output_capacity, 2 * CHUNK_SIZE))
				local new_output = memory.Bytes(new_capacity)
				new_output:copy(0, self.output, 0, self.output_size)
				self.output, self.output_capacity = new_output, new_capacity
			else
				self:flush(emit)
				local discarded_count = self.output_size - self.window_size
				self.output:copy(0, self.output, discarded_count, self.window_size)
				self.discarded_size, self.output_size, self.emitted_size = self.discarded_size + discarded_count, self.window_size, self.window_size
			end
		end
	end

	function Decoder:write_text(text, emit)
		--: is(text, String); is(emit, Function({ String }, {}))
		--: returns()
		self:reserve_output(#text, emit)
		self.output:write_string(self.output_size, text)
		self.output_size = self.output_size + #text
	end

	function Decoder:copy_uncompressed(emit)
		--: is(emit, Function({ String }, {}))
		--: returns()
		while self.remaining_block_bytes > 0 and self.input_position <= #self.input do
			local text = self.input:sub(self.input_position, self.input_position + math.min(self.remaining_block_bytes, CHUNK_SIZE) - 1)
			self:write_text(text, emit)
			self.input_position, self.remaining_block_bytes = self.input_position + #text, self.remaining_block_bytes - #text
		end
	end

	-- See section 5.
	function Decoder:read_command()
		--: returns(Boolean)
		local symbol = self:read_symbol(self.command_code_slot + self.block_types:get(COMMAND))
		local cell_index = rshift(symbol, 6) + 1
		local insert_count = self:read_ranged_value(INSERT_LENGTH_STARTS, INSERT_EXTRA_BITS, (INSERT_CODE_BASES[cell_index] or 0) + band(rshift(symbol, 3), 7))
		self.remaining_copy_count = self:read_ranged_value(COPY_LENGTH_STARTS, COPY_EXTRA_BITS, (COPY_CODE_BASES[cell_index] or 0) + band(symbol, 7))
		self.remaining_insert_count, self.uses_last_distance = insert_count, symbol < 128
		if self:is_input_exhausted() then return true end
		self.block_remaining_counts:set(COMMAND, self.block_remaining_counts:get(COMMAND) - 1)
		self.step = "literals"
		return insert_count <= self.remaining_block_bytes
	end

	-- Decodes the literals of a command, up to the end of the block or CHUNK_SIZE. Returns false if the input ended first.
	function Decoder:read_literals(emit)
		--: is(emit, Function({ String }, {}))
		--: returns(Boolean)
		local block_remaining_counts, literal_block_type = self.block_remaining_counts, self.block_types:get(LITERAL)
		local literal_count = math.min(self.remaining_insert_count, block_remaining_counts:get(LITERAL), CHUNK_SIZE)
		self:reserve_output(literal_count, emit)
		local input, codes, literal_context_map, output, start_output_size = self.input, self.codes, self.literal_context_map, self.output, self.output_size
		local input_position, bit_buffer, bit_count, output_size = self.input_position, self.bit_buffer, self.bit_count, start_output_size
		local context_mode_offset, context_map_offset, input_bit_count = self.literal_context_modes:get(literal_block_type) * 256, literal_block_type * 64, #input * 8
		local last_byte, second_last_byte = output_size > 0 and output:get(output_size - 1) or 0, output_size > 1 and output:get(output_size - 2) or 0
		for _ = 1, literal_count do
			local saved_position, saved_bit_buffer, saved_bit_count = input_position, bit_buffer, bit_count
			while bit_count <= 24 do
				bit_buffer = bor(bit_buffer, lshift(input:byte(input_position) or 0, bit_count))
				bit_count, input_position = bit_count + 8, input_position + 1
			end
			local code_offset = (FIRST_DATA_CODE_SLOT + literal_context_map:get(context_map_offset + bor(last_byte_contexts:get(context_mode_offset + last_byte), second_byte_contexts:get(context_mode_offset + second_last_byte)))) * CODE_STRIDE
			local entry = codes:get(code_offset + band(bit_buffer, 511))
			local symbol, length = rshift(entry, 4), band(entry, 15)
			if length == LONG_CODE_MARK then symbol, length = find_long_symbol(codes, code_offset, bit_buffer) end
			bit_buffer, bit_count = rshift(bit_buffer, length), bit_count - length
			if (input_position - 1) * 8 - bit_count > input_bit_count then
				input_position, bit_buffer, bit_count = saved_position, saved_bit_buffer, saved_bit_count
				break
			end
			output:set(output_size, symbol)
			output_size, second_last_byte, last_byte = output_size + 1, last_byte, symbol
		end
		local decoded_count = output_size - start_output_size
		self.input_position, self.bit_buffer, self.bit_count, self.output_size = input_position, bit_buffer, bit_count, output_size
		self.remaining_insert_count, self.remaining_block_bytes = self.remaining_insert_count - decoded_count, self.remaining_block_bytes - decoded_count
		block_remaining_counts:set(LITERAL, block_remaining_counts:get(LITERAL) - decoded_count)
		return decoded_count == literal_count
	end

	function Decoder:copy_from_dictionary(word_reference, emit)
		--: is(word_reference, Number); is(emit, Function({ String }, {}))
		--: returns(String)
		local word_index_bits, length_offset, dictionary_text = WORD_INDEX_BITS[self.remaining_copy_count + 1] or 0, WORD_OFFSETS[self.remaining_copy_count + 1] or 0, dictionary_cache
		if word_index_bits == 0 then return DAMAGED_MESSAGE end
		if not dictionary_text then
			dictionary_text = load_dictionary()
			dictionary_cache = dictionary_text
		end
		if not dictionary_text or #dictionary_text ~= DICTIONARY_SIZE then return "brotli: its dictionary is missing" end
		local word_offset = length_offset + band(word_reference, lshift(1, word_index_bits) - 1) * self.remaining_copy_count
		local word = transform_word(dictionary_text:sub(word_offset + 1, word_offset + self.remaining_copy_count), rshift(word_reference, word_index_bits))
		if not word or #word > self.remaining_block_bytes then return DAMAGED_MESSAGE end
		self:write_text(word, emit)
		self.remaining_block_bytes, self.step = self.remaining_block_bytes - #word, "command"
		return ""
	end

	-- See section 4. Returns "" or an error message.
	function Decoder:read_distance(emit)
		--: is(emit, Function({ String }, {}))
		--: returns(String)
		local last_distances, distance_code, distance = self.last_distances, 0, self.last_distances:get(0)
		if not self.uses_last_distance then
			local context = math.min(self.remaining_copy_count, 5) - 2
			distance_code = self:read_symbol(self.distance_code_slot + self.distance_context_map:get(4 * self.block_types:get(DISTANCE) + context))
			local direct_code_count, postfix_bits = self.direct_distance_code_count, self.distance_postfix_bits
			if distance_code < 16 then distance = last_distances:get(RING_INDICES[distance_code + 1] or 0) + (RING_DELTAS[distance_code + 1] or 0)
			elseif distance_code < 16 + direct_code_count then distance = distance_code - 15
			else
				local extra_code = distance_code - direct_code_count - 16
				local high_bits, extra_bits = rshift(extra_code, postfix_bits), 1 + rshift(extra_code, postfix_bits + 1)
				distance = lshift(lshift(2 + band(high_bits, 1), extra_bits) - 4 + self:read_bits(extra_bits), postfix_bits) + band(extra_code, lshift(1, postfix_bits) - 1) + direct_code_count + 1
			end
			if self:is_input_exhausted() then return "" end
			self.block_remaining_counts:set(DISTANCE, self.block_remaining_counts:get(DISTANCE) - 1)
		end
		if distance <= 0 then return DAMAGED_MESSAGE end
		local max_distance = math.min(self.window_size, self.discarded_size + self.output_size)
		if distance > max_distance then return self:copy_from_dictionary(distance - max_distance - 1, emit) end
		if self.remaining_copy_count > self.remaining_block_bytes then return DAMAGED_MESSAGE end
		if distance_code ~= 0 then
			for index = 3, 1, -1 do last_distances:set(index, last_distances:get(index - 1)) end
			last_distances:set(0, distance)
		end
		self.copy_distance, self.step = distance, "copy"
		return ""
	end

	function Decoder:copy_back(emit)
		--: is(emit, Function({ String }, {}))
		--: returns()
		while self.remaining_copy_count > 0 do
			local byte_count = math.min(self.remaining_copy_count, CHUNK_SIZE)
			self:reserve_output(byte_count, emit)
			local output, output_size, distance = self.output, self.output_size, self.copy_distance
			for output_index = output_size, output_size + byte_count - 1 do output:set(output_index, output:get(output_index - distance)) end
			self.output_size, self.remaining_copy_count, self.remaining_block_bytes = output_size + byte_count, self.remaining_copy_count - byte_count, self.remaining_block_bytes - byte_count
		end
		self.step = "command"
	end

	-- Runs one step. Returns "" on success, an error message, or nil if more input is needed.
	function Decoder:run_next_step(emit)
		--: is(emit, Function({ String }, {}))
		--: returns(Optional(String))
		local step, saved_position, saved_bit_buffer, saved_bit_count = self.step, self.input_position, self.bit_buffer, self.bit_count
		local error_message = ""
		if step == "command" or step == "literals" and self.remaining_insert_count == 0 then
			if self.output_size - self.emitted_size >= CHUNK_SIZE then self:flush(emit) end
			if self.remaining_block_bytes == 0 then
				self.step = self.is_last and "ending" or "header"
				return ""
			end
			if step == "literals" then
				self.step = "distance"
				return ""
			end
		end
		if step == "copy" then
			self:copy_back(emit)
			return ""
		elseif step == "stored" or step == "skipped" then
			self:return_unused_bytes()
			if step == "stored" then self:copy_uncompressed(emit) else
				local skipped_count = math.min(self.remaining_block_bytes, #self.input - self.input_position + 1)
				self.input_position, self.remaining_block_bytes = self.input_position + skipped_count, self.remaining_block_bytes - skipped_count
			end
			if self.remaining_block_bytes > 0 then return nil end
			self.step = self.is_last and "over" or "header"
			return ""
		end
		local category = step == "command" and COMMAND or step == "literals" and LITERAL or step == "distance" and not self.uses_last_distance and DISTANCE or -1
		if category >= 0 and self.block_remaining_counts:get(category) == 0 then self:switch_block(category)
		elseif step == "literals" then return self:read_literals(emit) and "" or nil
		elseif step == "command" then error_message = self:read_command() and "" or DAMAGED_MESSAGE
		elseif step == "distance" then error_message = self:read_distance(emit)
		elseif step == "start" then error_message = self:read_stream_header() and "" or DAMAGED_MESSAGE
		elseif step == "header" then
			error_message = self:read_meta_block_header() and "" or DAMAGED_MESSAGE
			if error_message == "" and self.step ~= "skipped" and self.discarded_size + self.output_size + self.remaining_block_bytes > self.max_size and not self:is_input_exhausted() then return "brotli: the data is too large" end
		else
			self.step = "over"
			error_message = self:skip_to_byte_boundary() and "" or DAMAGED_MESSAGE
		end
		if self:is_input_exhausted() then
			self.step, self.input_position, self.bit_buffer, self.bit_count = step, saved_position, saved_bit_buffer, saved_bit_count
			return nil
		end
		return error_message
	end

	function Decoder:push(data, emit)
		--: is(data, String); is(emit, Function({ String }, {}))
		--: returns(Optional(Boolean), Optional(String))
		if self.error_message ~= "" then return nil, self.error_message end
		self:return_unused_bytes()
		self.input, self.input_position = self.input:sub(self.input_position) .. data, 1
		while self.step ~= "over" do
			local error_message = self:run_next_step(emit)
			if not error_message then break end
			if error_message ~= "" then
				self.error_message = error_message
				return nil, error_message
			end
		end
		self:return_unused_bytes()
		self:flush(emit)
		return true
	end

	function Decoder:finish()
		--: returns(Optional(Boolean), Optional(String))
		if self.error_message ~= "" then return nil, self.error_message end
		if self.step ~= "over" then return nil, "compressed data is truncated" end
		if self.input_position <= #self.input then return nil, "brotli: something follows the data" end
		return true
	end

	function brotli.decompress(data, max_size)
		--: is(data, String); is(max_size, Number)
		local decoder, parts = brotli.create_decoder(max_size), {} --: is(parts, List(String))
		local is_ok, error_message = decoder:push(data, function(chunk) parts[#parts + 1] = chunk end)
		if is_ok then is_ok, error_message = decoder:finish() end
		if not is_ok then return nil, error_message end
		return table.concat(parts)
	end

	return brotli
end
