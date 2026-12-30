-- Decompression of Brotli data, without a C library. RFC 7932.
--
--   brotli(memory, dictionary) -> { decoder, decompress }. memory: bind.memory. dictionary() -> the static dictionary of the format (data/brotli/dictionary.bin.gz, unpacked), or nil; asked once, when data first needs it
--   decoder(most) -> d, as inflate's: d:push(data, emit) -> true, or nil and why: calls emit(chunk) for each decoded chunk; d:finish() -> true, or nil and why when the data ended early.
--     most: bytes that it decodes; more is an error
--   decompress(data, most) -> the whole of it decoded, or nil and why
local bit = require("bit")
local memories = require("bind.memory")

--: local Bytes = memories.Bytes
local band, bor, bxor, lshift, rshift = bit.band, bit.bor, bit.bxor, bit.lshift, bit.rshift

local CHUNK = 65536
-- A prefix code takes STRIDE numbers of `codes`: for the next ROOT bits of the input, symbol * 16 + length of its code, or LONG for a longer one; from COUNTS on how many codes there are of each length; from
-- SYMBOLS on the symbols, in the order of their codes. No alphabet has more than MOST_SYMBOLS.
local ROOT, LONG, COUNTS, SYMBOLS, MOST_SYMBOLS, STRIDE = 9, 15, 512, 528, 704, 1232
-- The first prefix codes: one for what is needed at once, then the one for types and the one for counts of literals, commands and distances. After them those for the data.
local FIRST_CODE = 7
-- The categories of blocks.
local LITERAL, COMMAND, DISTANCE = 0, 1, 2
-- Section 3.5: the order in which the lengths of the codes for code lengths come.
local ORDER = { 1, 2, 3, 4, 0, 5, 17, 6, 16, 7, 8, 9, 10, 11, 12, 13, 14, 15 }
-- Section 5, for each 64 of the symbols of commands: the first code of the length to insert, and of the length to copy.
local INSERT_FROM, COPY_FROM = { 0, 0, 0, 0, 8, 8, 0, 16, 8, 16, 16 }, { 0, 8, 0, 8, 0, 8, 16, 0, 16, 8, 16 }
-- The numbers of extra bits of the codes for lengths to insert, lengths to copy, and counts of blocks.
local INSERT_BITS = { 0, 0, 0, 0, 0, 0, 1, 1, 2, 2, 3, 3, 4, 4, 5, 5, 6, 7, 8, 9, 10, 12, 14, 24 }
local COPY_BITS = { 0, 0, 0, 0, 0, 0, 0, 0, 1, 1, 2, 2, 3, 3, 4, 4, 5, 5, 6, 7, 8, 9, 10, 24 }
local COUNT_BITS = { 2, 2, 2, 2, 3, 3, 3, 3, 4, 4, 4, 4, 5, 5, 5, 5, 6, 6, 7, 8, 9, 10, 11, 12, 13, 24 }
-- Section 4: for each of the first 16 codes of a distance, which of the last distances it means, and what is added.
local LAST, ADDED = { 0, 1, 2, 3, 0, 0, 0, 0, 0, 0, 1, 1, 1, 1, 1, 1 }, { 0, 0, 0, 0, -1, 1, -2, 2, -3, 3, -1, 1, -2, 2, -3, 3 }
-- Section 7.1: Lut0 for ASCII.
local AFTER = {
	0, 0, 0, 0, 0, 0, 0, 0, 0, 4, 4, 0, 0, 4, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
	8, 12, 16, 12, 12, 20, 12, 16, 24, 28, 12, 12, 32, 12, 36, 12, 44, 44, 44, 44, 44, 44, 44, 44, 44, 44, 32, 32, 24, 40, 28, 12,
	12, 48, 52, 52, 52, 48, 52, 52, 52, 48, 52, 52, 52, 52, 52, 48, 52, 52, 52, 52, 52, 48, 52, 52, 52, 52, 52, 24, 12, 28, 12, 12,
	12, 56, 60, 60, 60, 56, 60, 60, 60, 56, 60, 60, 60, 60, 60, 56, 60, 60, 60, 60, 60, 56, 60, 60, 60, 60, 60, 24, 12, 28, 12, 0,
}
-- Appendix A: how many bits the number of a word has, for each length from 0 on.
local WORD_BITS = { 0, 0, 0, 0, 10, 10, 11, 11, 10, 10, 10, 10, 10, 9, 9, 8, 7, 7, 8, 7, 7, 6, 6, 5, 5 }
-- Appendix B: what can be before and after a word; and for each transform what is before it, what is done with it, and what is after it.
-- Done: 0: nothing. 1 to 9: so many bytes are missing at its end. FIRST, ALL: FermentFirst, FermentAll. 12 and more: 1 and more bytes are missing at its start.
local PARTS = { " ", ", ", " of the ", " of ", "s ", ".", " and ", " in ", "\"", " to ", "\">", "\n", ". ", "]", " for ", " a ", " that ", "'", " with ", " from ", " by ", "(", ". The ", " on ", " as ", " is ", "ing ", "\n\t", ":", "ed ", "=\"", " at ", "ly ", ",", "='", ".com/", ". This ", " not ", "er ", "al ", "ful ", "ive ", "less ", "est ", "ize ", "\194\160", "ous ", " the ", "e ", "" }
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
local FIRST, ALL = 10, 11
local DAMAGED = "brotli: the data is damaged"

local function starts_of(bits, first)
	--: is(bits, List(Number)); is(first, Number)
	--: returns(List(Number))
	local out = {} --: is(out, List(Number))
	for i, count in ipairs(bits) do
		out[i] = first
		first = first + lshift(1, count)
	end
	return out
end
local INSERT_START, COPY_START, COUNT_START = starts_of(INSERT_BITS, 0), starts_of(COPY_BITS, 2), starts_of(COUNT_BITS, 1)

local WORDS_AT = {} --: is(WORDS_AT, List(Number))
local DICTIONARY_SIZE = 0
for i, bits in ipairs(WORD_BITS) do
	WORDS_AT[i] = DICTIONARY_SIZE
	if bits > 0 then DICTIONARY_SIZE = DICTIONARY_SIZE + (i - 1) * lshift(1, bits) end
end

-- Lut1 and Lut2 of section 7.1.
local function kind_of(byte)
	--: is(byte, Number)
	--: returns(Number)
	if byte >= 97 and byte <= 122 then return 3 end
	if byte >= 48 and byte <= 57 or byte >= 65 and byte <= 90 or byte >= 224 then return 2 end
	return byte > 32 and byte < 127 and 1 or 0
end
local function size_of(byte)
	--: is(byte, Number)
	--: returns(Number)
	return byte == 0 and 0 or byte < 16 and 1 or byte < 64 and 2 or byte < 128 and 3 or byte < 192 and 4 or byte < 240 and 5 or byte < 255 and 6 or 7
end

-- Section 8: FermentFirst and FermentAll.
local function fermented(word, is_whole)
	--: is(word, String); is(is_whole, Boolean)
	--: returns(String)
	local out, at = {}, 1 --: is(out, List(String))
	while at <= #word do
		local first = word:byte(at) or 0
		local size = first < 192 and 1 or first < 224 and 2 or 3
		local own = word:sub(at, at + size - 1)
		if size == 1 then own = own:gsub("%l", string.upper)
		elseif #own == size then own = own:sub(1, size - 1) .. string.char(bxor(own:byte(size) or 0, size == 2 and 32 or 5)) end
		out[#out + 1], at = own, at + size
		if not is_whole then break end
	end
	return table.concat(out) .. word:sub(at)
end

local function transformed(word, number)
	--: is(word, String); is(number, Number)
	--: returns(Optional(String))
	local before, done, after = TRANSFORMS[number * 3 + 1], TRANSFORMS[number * 3 + 2], TRANSFORMS[number * 3 + 3]
	if not before or not done or not after then return nil end
	if done == FIRST or done == ALL then word = fermented(word, done == ALL)
	elseif done > ALL then word = word:sub(done - ALL + 1)
	elseif done > 0 then word = word:sub(1, math.max(0, #word - done)) end
	return (PARTS[before] or "") .. word .. (PARTS[after] or "")
end

return function(memory, dictionary)
	--: is(memory, memories.Memory); is(dictionary, Function({}, { Optional(String) }))
	local brotli, known = {}, nil --: is(known, Optional(String))
	-- What the last byte, and the one before it, add to the context of a literal: 256 numbers for each mode of section 7.1.
	local of_last, of_second = memory.Bytes(1024), memory.Bytes(1024)
	for byte = 0, 255 do
		of_last:set(byte, band(byte, 63))
		of_last:set(256 + byte, rshift(byte, 2))
		of_last:set(512 + byte, AFTER[byte + 1] or (byte < 192 and 0 or 2) + band(byte, 1))
		of_second:set(512 + byte, kind_of(byte))
		of_last:set(768 + byte, size_of(byte) * 8)
		of_second:set(768 + byte, size_of(byte))
	end

	-- The symbol that comes next in `hold`, whose code is longer than ROOT, and how many bits it has. The code starts at `from`.
	local function long_symbol(codes, from, hold)
		--: is(codes, memories.UInt16s); is(from, Number); is(hold, Number)
		--: returns(Number, Number)
		local code, first, index = 0, 0, 0
		for length = 1, 15 do
			code = code * 2 + band(rshift(hold, length - 1), 1)
			local count = codes:get(from + COUNTS + length)
			if code - first < count then return codes:get(from + SYMBOLS + index + code - first), length end
			index, first = index + count, (first + count) * 2
		end
		return 0, 15
	end

	-- input, at: what was given, and the next byte of it. hold, bits: bits that were taken from it and not used yet. Zeros follow the end of the input: a step that has used one of them starts again with more input.
	-- out, filled, sent: the last decoded bytes, how many they are, and how many of them were emitted. gone: how many came before them. window: how far back a copy can reach. most: of all.
	-- step: what comes next. is_last: the last meta-block has begun. left: bytes that it still makes, or that are skipped.
	-- codes: prefix codes. commands_at, distances_at: where the ones for these start. lengths: of codes. map, distance_map: context maps, as numbers of codes. modes: of the contexts of each type of literals.
	-- block_left, block_type, block_before, block_types: for each category, what is left of its block, its type, the type before, and how many types there are. postfix, direct: of section 4. ring: the last four distances.
	-- insert, copy: what is left of a command. distance: of its copy. is_implicit: it's the last one
	local Decoder = {}
	Decoder.__index = Decoder

	function brotli.decoder(most)
		--: is(most, Number)
		--: returns(Decoder)
		local ring = memory.Int32s(4)
		for i, distance in ipairs({ 4, 11, 15, 16 }) do ring:set(i - 1, distance) end
		return setmetatable({ input = "", at = 1, hold = 0, bits = 0, out = memory.Bytes(1), room = 1, filled = 0, sent = 0, gone = 0, window = 0, most = most, step = "start", is_last = false, left = 0,
			codes = memory.UInt16s(FIRST_CODE * STRIDE), commands_at = 0, distances_at = 0, lengths = memory.Bytes(MOST_SYMBOLS), map = memory.Bytes(1), distance_map = memory.Bytes(1), modes = memory.Bytes(256),
			block_left = memory.Int32s(3), block_type = memory.Int32s(3), block_before = memory.Int32s(3), block_types = memory.Int32s(3), postfix = 0, direct = 0, ring = ring, insert = 0, copy = 0, distance = 0,
			is_implicit = false, trouble = "" }, Decoder)
	end

	function Decoder:fill()
		local hold, bits, at, input = self.hold, self.bits, self.at, self.input
		while bits <= 24 do
			hold = bor(hold, lshift(input:byte(at) or 0, bits))
			bits, at = bits + 8, at + 1
		end
		self.hold, self.bits, self.at = hold, bits, at
	end

	-- The next count bits, at most 24.
	function Decoder:take(count)
		--: is(count, Number)
		--: returns(Number)
		self:fill()
		local hold = self.hold
		self.hold, self.bits = rshift(hold, count), self.bits - count
		return band(hold, lshift(1, count) - 1)
	end

	function Decoder:symbol(slot)
		--: is(slot, Number)
		--: returns(Number)
		self:fill()
		local codes, hold = self.codes, self.hold
		local entry = codes:get(slot * STRIDE + band(hold, 511))
		local symbol, length = rshift(entry, 4), band(entry, 15)
		if length == LONG then symbol, length = long_symbol(codes, slot * STRIDE, hold) end
		self.hold, self.bits = rshift(hold, length), self.bits - length
		return symbol
	end

	-- Whether it used more than there is.
	function Decoder:is_short() return (self.at - 1) * 8 - self.bits > #self.input * 8 end

	-- Leaves less than 8 bits, so that whole bytes start at `at`.
	function Decoder:give_back()
		local spare = rshift(self.bits, 3)
		local bits = self.bits - spare * 8
		self.at, self.bits, self.hold = self.at - spare, bits, band(self.hold, lshift(1, bits) - 1)
	end

	-- Makes a prefix code of the lengths of its symbols' codes, which have to fill it. The only symbol of a code takes no bits.
	function Decoder:build(slot, count)
		--: is(slot, Number); is(count, Number)
		local codes, lengths, from = self.codes, self.lengths, slot * STRIDE
		codes:fill(from, SYMBOLS, 0)
		local used, only = 0, 0
		for symbol = 0, count - 1 do
			local length = lengths:get(symbol)
			if length > 0 then
				used, only = used + 1, symbol
				codes:set(from + COUNTS + length, codes:get(from + COUNTS + length) + 1)
			end
		end
		if used == 1 then return codes:fill(from, lshift(1, ROOT), only * 16) end
		local next_code, next_index, code, index = {}, {}, 0, 0 --: is(next_code, List(Number)); is(next_index, List(Number))
		for length = 1, 15 do
			next_code[length], next_index[length] = code, index
			local own = codes:get(from + COUNTS + length)
			code, index = (code + own) * 2, index + own
		end
		for symbol = 0, count - 1 do
			local length = lengths:get(symbol)
			if length > 0 then
				local own, place = next_code[length] or 0, next_index[length] or 0
				next_code[length], next_index[length] = own + 1, place + 1
				codes:set(from + SYMBOLS + place, symbol)
				local width = math.min(length, ROOT)
				local rest, reversed = rshift(own, length - width), 0
				for _ = 1, width do
					reversed = bor(lshift(reversed, 1), band(rest, 1))
					rest = rshift(rest, 1)
				end
				local entry = length > ROOT and LONG or symbol * 16 + length
				for i = from + reversed, from + 511, lshift(1, width) do codes:set(i, entry) end
			end
		end
	end

	-- Reads a prefix code (section 3) with so many symbols. False: it's damaged.
	function Decoder:read_code(slot, count)
		--: is(slot, Number); is(count, Number)
		--: returns(Boolean)
		local lengths, skipped = self.lengths, self:take(2)
		lengths:fill(0, MOST_SYMBOLS, 0)
		if skipped == 1 then
			local how_many, width = self:take(2) + 1, 0
			while lshift(1, width) < count do width = width + 1 end
			local symbols = {} --: is(symbols, List(Number))
			for i = 1, how_many do
				local symbol = self:take(width)
				if symbol >= count or lengths:get(symbol) > 0 then return false end
				symbols[i] = symbol
				lengths:set(symbol, 1)
			end
			local is_deep = how_many == 4 and self:take(1) == 1
			for i, symbol in ipairs(symbols) do
				if how_many == 3 then lengths:set(symbol, i == 1 and 1 or 2)
				elseif how_many == 4 then lengths:set(symbol, is_deep and math.min(i, 3) or 2) end
			end
			self:build(slot, count)
			return true
		end
		local space, used = 32, 0
		for i = skipped + 1, #ORDER do
			local next_bits, length, size = 0, 0, 2
			self:fill()
			next_bits = band(self.hold, 15)
			local low = band(next_bits, 3)
			if low == 1 then length = 4 elseif low == 2 then length = 3
			elseif next_bits == 7 then length, size = 1, 4 elseif next_bits == 15 then length, size = 5, 4
			elseif low == 3 then length, size = 2, 3 end
			self:take(size)
			if length > 0 then
				lengths:set(ORDER[i] or 0, length)
				space, used = space - rshift(32, length), used + 1
				if space <= 0 then break end
			end
		end
		if space ~= 0 and used ~= 1 then return false end
		self:build(0, 18)
		lengths:fill(0, 18, 0)
		local index, previous, repeated, of = 0, 8, 0, 0
		space = 32768
		while index < count and space > 0 do
			local symbol = self:symbol(0)
			if symbol < 16 then
				lengths:set(index, symbol)
				index, repeated = index + 1, 0
				if symbol > 0 then previous, space = symbol, space - rshift(32768, symbol) end
			else
				local own, extra = symbol == 16 and previous or 0, symbol - 14
				if own ~= of then repeated, of = 0, own end
				local before = repeated
				if repeated > 0 then repeated = lshift(repeated - 2, extra) end
				repeated = repeated + self:take(extra) + 3
				local more = repeated - before
				if index + more > count then return false end
				lengths:fill(index, more, own)
				index = index + more
				if own > 0 then space = space - lshift(more, 15 - own) end
			end
		end
		if space ~= 0 then return false end
		self:build(slot, count)
		return true
	end

	-- 1 to 256, as section 9.2 has it for NBLTYPESL.
	function Decoder:small_number()
		if self:take(1) == 0 then return 1 end
		local extra = self:take(3)
		return 1 + lshift(1, extra) + self:take(extra)
	end

	-- A number whose code has so many extra bits, and a start.
	function Decoder:extended(starts, extra, code)
		--: is(starts, List(Number)); is(extra, List(Number)); is(code, Number)
		--: returns(Number)
		return (starts[code + 1] or 0) + self:take(extra[code + 1] or 0)
	end

	-- Section 7.3. Nil: it's damaged.
	function Decoder:read_map(size, trees)
		--: is(size, Number); is(trees, Number)
		local map = memory.Bytes(size)
		if trees == 1 then return map end
		local longest = self:take(1) == 1 and self:take(4) + 1 or 0
		if not self:read_code(0, trees + longest) then return nil end
		local index = 0
		while index < size do
			local symbol = self:symbol(0)
			if symbol > longest then
				map:set(index, symbol - longest)
				index = index + 1
			else
				index = index + (symbol == 0 and 1 or lshift(1, symbol) + self:take(symbol))
				if index > size then return nil end
			end
		end
		if self:take(1) == 1 then
			local order = {} --: is(order, List(Number))
			for i = 1, 256 do order[i] = i - 1 end
			for i = 0, size - 1 do
				local place = map:get(i)
				if place > 0 then table.insert(order, 1, table.remove(order, place + 1) or 0) end
				map:set(i, order[1] or 0)
			end
		end
		return map
	end

	-- What the steps do. True: go on; false: it's damaged. If the input ended in it, the step starts again, so it only changes what it sets anew.

	function Decoder:start()
		local bits = 16
		if self:take(1) == 1 then
			local more = self:take(3)
			if more > 0 then bits = 17 + more else
				more = self:take(3)
				if more == 1 then return false end
				bits = more == 0 and 17 or 8 + more
			end
		end
		self.window, self.step = lshift(1, bits) - 16, "header"
		return true
	end

	-- To the next whole byte, over zeros.
	function Decoder:align() return self:take(self.bits % 8) == 0 end

	function Decoder:header()
		self.is_last = self:take(1) == 1
		if self.is_last and self:take(1) == 1 then
			self.step = "over"
			return self:align()
		end
		local nibbles = self:take(2) + 4
		if nibbles == 7 then
			if self:take(1) == 1 then return false end
			local count, left = self:take(2), 0
			for i = 1, count do
				local byte = self:take(8)
				if i > 1 and i == count and byte == 0 then return false end
				left = left + lshift(byte, 8 * i - 8)
			end
			self.left, self.step = count > 0 and left + 1 or 0, "skipped"
			return self:align()
		end
		local size = 1
		for i = 1, nibbles do
			local nibble = self:take(4)
			if i > 4 and i == nibbles and nibble == 0 then return false end
			size = size + lshift(nibble, 4 * i - 4)
		end
		self.left = size
		if not self.is_last and self:take(1) == 1 then
			self.step = "stored"
			return self:align()
		end
		for category = LITERAL, DISTANCE do
			local types = self:small_number()
			self.block_types:set(category, types)
			self.block_type:set(category, 0)
			self.block_before:set(category, 1)
			self.block_left:set(category, 2 ^ 24)
			if types > 1 then
				local slot = 1 + 2 * category
				if not self:read_code(slot, types + 2) or not self:read_code(slot + 1, #COUNT_BITS) then return false end
				self.block_left:set(category, self:extended(COUNT_START, COUNT_BITS, self:symbol(slot + 1)))
			end
		end
		self.postfix = self:take(2)
		self.direct = lshift(self:take(4), self.postfix)
		local literal_types, command_types, distance_types = self.block_types:get(LITERAL), self.block_types:get(COMMAND), self.block_types:get(DISTANCE)
		for i = 0, literal_types - 1 do self.modes:set(i, self:take(2)) end
		local literal_trees = self:small_number()
		local map = self:read_map(64 * literal_types, literal_trees)
		if not map then return false end
		local distance_trees = self:small_number()
		local distance_map = self:read_map(4 * distance_types, distance_trees)
		if not distance_map then return false end
		self.map, self.distance_map = map, distance_map
		local commands_at = FIRST_CODE + literal_trees
		local distances_at = commands_at + command_types
		local size_needed = (distances_at + distance_trees) * STRIDE
		if self.codes:size() < size_needed then
			local more = memory.UInt16s(size_needed)
			more:copy(0, self.codes, 0, self.codes:size())
			self.codes = more
		end
		self.commands_at, self.distances_at = commands_at, distances_at
		for i = FIRST_CODE, commands_at - 1 do if not self:read_code(i, 256) then return false end end
		for i = commands_at, distances_at - 1 do if not self:read_code(i, 704) then return false end end
		for i = distances_at, distances_at + distance_trees - 1 do if not self:read_code(i, 16 + self.direct + lshift(48, self.postfix)) then return false end end
		self.step = "command"
		return true
	end

	-- Section 6: the next block of this category.
	function Decoder:switch(category)
		--: is(category, Number)
		--: returns()
		local symbol, own, types = self:symbol(1 + 2 * category), self.block_type:get(category), self.block_types:get(category)
		local count = self:extended(COUNT_START, COUNT_BITS, self:symbol(2 + 2 * category))
		if self:is_short() then return end
		local new = symbol == 0 and self.block_before:get(category) or symbol == 1 and (own + 1) % types or symbol - 2
		self.block_before:set(category, own)
		self.block_type:set(category, new)
		self.block_left:set(category, count)
	end

	function Decoder:flush(emit)
		--: is(emit, Function({ String }, {}))
		--: returns()
		if self.filled > self.sent then emit(self.out:text(self.sent, self.filled - self.sent)) end
		self.sent = self.filled
	end

	-- Makes sure that so many more bytes fit, at most CHUNK. It grows as it's needed, as few streams fill the window that they ask for.
	function Decoder:make_room(count, emit)
		--: is(count, Number); is(emit, Function({ String }, {}))
		--: returns()
		local full = 2 * self.window + CHUNK
		while self.filled + count > self.room do
			if self.room < full then
				local room = math.min(full, math.max(2 * self.room, 2 * CHUNK))
				local out = memory.Bytes(room)
				out:copy(0, self.out, 0, self.filled)
				self.out, self.room = out, room
			else
				self:flush(emit)
				local away = self.filled - self.window
				self.out:copy(0, self.out, away, self.window)
				self.gone, self.filled, self.sent = self.gone + away, self.window, self.window
			end
		end
	end

	function Decoder:put(text, emit)
		--: is(text, String); is(emit, Function({ String }, {}))
		--: returns()
		self:make_room(#text, emit)
		self.out:write_string(self.filled, text)
		self.filled = self.filled + #text
	end

	function Decoder:stored(emit)
		--: is(emit, Function({ String }, {}))
		--: returns()
		while self.left > 0 and self.at <= #self.input do
			local text = self.input:sub(self.at, self.at + math.min(self.left, CHUNK) - 1)
			self:put(text, emit)
			self.at, self.left = self.at + #text, self.left - #text
		end
	end

	-- Section 5.
	function Decoder:command()
		local symbol = self:symbol(self.commands_at + self.block_type:get(COMMAND))
		local cell = rshift(symbol, 6) + 1
		local insert = self:extended(INSERT_START, INSERT_BITS, (INSERT_FROM[cell] or 0) + band(rshift(symbol, 3), 7))
		self.copy = self:extended(COPY_START, COPY_BITS, (COPY_FROM[cell] or 0) + band(symbol, 7))
		self.insert, self.is_implicit = insert, symbol < 128
		if self:is_short() then return true end
		self.block_left:set(COMMAND, self.block_left:get(COMMAND) - 1)
		self.step = "literals"
		return insert <= self.left
	end

	-- As many literals as there are in this block and in the input.
	function Decoder:literals(emit)
		--: is(emit, Function({ String }, {}))
		--: returns(Boolean)
		local block_left, own = self.block_left, self.block_type:get(LITERAL)
		local count = math.min(self.insert, block_left:get(LITERAL), CHUNK)
		self:make_room(count, emit)
		local input, codes, map, out, from = self.input, self.codes, self.map, self.out, self.filled
		local at, hold, bits, filled = self.at, self.hold, self.bits, from
		local mode, map_at, size = self.modes:get(own) * 256, own * 64, #input * 8
		local last, second = filled > 0 and out:get(filled - 1) or 0, filled > 1 and out:get(filled - 2) or 0
		for _ = 1, count do
			local start_at, start_hold, start_bits = at, hold, bits
			while bits <= 24 do
				hold = bor(hold, lshift(input:byte(at) or 0, bits))
				bits, at = bits + 8, at + 1
			end
			local code = (FIRST_CODE + map:get(map_at + bor(of_last:get(mode + last), of_second:get(mode + second)))) * STRIDE
			local entry = codes:get(code + band(hold, 511))
			local symbol, length = rshift(entry, 4), band(entry, 15)
			if length == LONG then symbol, length = long_symbol(codes, code, hold) end
			hold, bits = rshift(hold, length), bits - length
			if (at - 1) * 8 - bits > size then
				at, hold, bits = start_at, start_hold, start_bits
				break
			end
			out:set(filled, symbol)
			filled, second, last = filled + 1, last, symbol
		end
		local done = filled - from
		self.at, self.hold, self.bits, self.filled = at, hold, bits, filled
		self.insert, self.left = self.insert - done, self.left - done
		block_left:set(LITERAL, block_left:get(LITERAL) - done)
		return done == count
	end

	function Decoder:from_dictionary(distance, emit)
		--: is(distance, Number); is(emit, Function({ String }, {}))
		local bits, start, words = WORD_BITS[self.copy + 1] or 0, WORDS_AT[self.copy + 1] or 0, known
		if bits == 0 then return DAMAGED end
		if not words then
			words = dictionary()
			known = words
		end
		if not words or #words ~= DICTIONARY_SIZE then return "brotli: its dictionary is missing" end
		local at = start + band(distance, lshift(1, bits) - 1) * self.copy
		local word = transformed(words:sub(at + 1, at + self.copy), rshift(distance, bits))
		if not word or #word > self.left then return DAMAGED end
		self:put(word, emit)
		self.left, self.step = self.left - #word, "command"
		return ""
	end

	-- Section 4. "" or what is wrong.
	function Decoder:read_distance(emit)
		--: is(emit, Function({ String }, {}))
		local ring, code, distance = self.ring, 0, self.ring:get(0)
		if not self.is_implicit then
			local context = math.min(self.copy, 5) - 2
			code = self:symbol(self.distances_at + self.distance_map:get(4 * self.block_type:get(DISTANCE) + context))
			local direct, postfix = self.direct, self.postfix
			if code < 16 then distance = ring:get(LAST[code + 1] or 0) + (ADDED[code + 1] or 0)
			elseif code < 16 + direct then distance = code - 15
			else
				local above = code - direct - 16
				local high, extra = rshift(above, postfix), 1 + rshift(above, postfix + 1)
				distance = lshift(lshift(2 + band(high, 1), extra) - 4 + self:take(extra), postfix) + band(above, lshift(1, postfix) - 1) + direct + 1
			end
			if self:is_short() then return "" end
			self.block_left:set(DISTANCE, self.block_left:get(DISTANCE) - 1)
		end
		if distance <= 0 then return DAMAGED end
		local farthest = math.min(self.window, self.gone + self.filled)
		if distance > farthest then return self:from_dictionary(distance - farthest - 1, emit) end
		if self.copy > self.left then return DAMAGED end
		if code ~= 0 then
			for i = 3, 1, -1 do ring:set(i, ring:get(i - 1)) end
			ring:set(0, distance)
		end
		self.distance, self.step = distance, "copy"
		return ""
	end

	function Decoder:copy_back(emit)
		--: is(emit, Function({ String }, {}))
		--: returns()
		while self.copy > 0 do
			local count = math.min(self.copy, CHUNK)
			self:make_room(count, emit)
			local out, filled, distance = self.out, self.filled, self.distance
			for i = filled, filled + count - 1 do out:set(i, out:get(i - distance)) end
			self.filled, self.copy, self.left = filled + count, self.copy - count, self.left - count
		end
		self.step = "command"
	end

	-- One step. "" or what is wrong; nil: more input is needed.
	function Decoder:go(emit)
		--: is(emit, Function({ String }, {}))
		local step, at, hold, bits = self.step, self.at, self.hold, self.bits
		local why = ""
		if step == "command" or step == "literals" and self.insert == 0 then
			if self.filled - self.sent >= CHUNK then self:flush(emit) end
			if self.left == 0 then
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
			self:give_back()
			if step == "stored" then self:stored(emit) else
				local count = math.min(self.left, #self.input - self.at + 1)
				self.at, self.left = self.at + count, self.left - count
			end
			if self.left > 0 then return nil end
			self.step = self.is_last and "over" or "header"
			return ""
		end
		local category = step == "command" and COMMAND or step == "literals" and LITERAL or step == "distance" and not self.is_implicit and DISTANCE or -1
		if category >= 0 and self.block_left:get(category) == 0 then self:switch(category)
		elseif step == "literals" then return self:literals(emit) and "" or nil
		elseif step == "command" then why = self:command() and "" or DAMAGED
		elseif step == "distance" then why = self:read_distance(emit)
		elseif step == "start" then why = self:start() and "" or DAMAGED
		elseif step == "header" then
			why = self:header() and "" or DAMAGED
			if why == "" and self.step ~= "skipped" and self.gone + self.filled + self.left > self.most and not self:is_short() then return "brotli: the data is too large" end
		else
			self.step = "over"
			why = self:align() and "" or DAMAGED
		end
		if self:is_short() then
			self.step, self.at, self.hold, self.bits = step, at, hold, bits
			return nil
		end
		return why
	end

	function Decoder:push(data, emit)
		--: is(data, String); is(emit, Function({ String }, {}))
		if self.trouble ~= "" then return nil, self.trouble end
		self:give_back()
		self.input, self.at = self.input:sub(self.at) .. data, 1
		while self.step ~= "over" do
			local went = self:go(emit)
			if not went then break end
			if went ~= "" then
				self.trouble = went
				return nil, went
			end
		end
		self:give_back()
		self:flush(emit)
		return true
	end

	function Decoder:finish()
		if self.trouble ~= "" then return nil, self.trouble end
		if self.step ~= "over" then return nil, "compressed data is truncated" end
		if self.at <= #self.input then return nil, "brotli: something follows the data" end
		return true
	end

	function brotli.decompress(data, most)
		--: is(data, String); is(most, Number)
		local decoder, parts = brotli.decoder(most), {} --: is(parts, List(String))
		local ok, why = decoder:push(data, function(part) parts[#parts + 1] = part end)
		if ok then ok, why = decoder:finish() end
		if not ok then return nil, why end
		return table.concat(parts)
	end

	return brotli
end
