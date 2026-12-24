-- Decompression of zlib and gzip data, and CRC-32, without a C library. RFC 1950, 1951, 1952.
--
--   inflate(memory) -> { decoder, crc32, decompress }. memory: makes memory of zeros, by size
--   decoder() -> d: d:push(data, emit) -> true, or nil and why: calls emit(chunk) for each decoded chunk;
--     d:finish() -> true, or nil and why when the data ended early. Gzip members may follow each other.
--   decompress(data) -> the whole of it decoded, or nil and why
--   crc32(crc, data) -> crc (0 to start) continued over data
--
--: Bytes = { size = Method({}, { Number }), get = Method({ Number }, { Number }), set = Method({ Number, Number }, {}),
--:     copy = Method({ Number, Bytes, Number, Number }, {}), text = Method({ Number, Number }, { String }) }
--: Numbers = { size = Method({}, { Number }), get = Method({ Number }, { Number }), set = Method({ Number, Number }, {}) }
--: Memory = { Bytes = Function({ Number }, { Bytes }), UInt16s = Function({ Number }, { Numbers }),
--:     Int32s = Function({ Number }, { Numbers }) }
local bit = require("bit")
local band, bor, bxor, lshift, rshift = bit.band, bit.bor, bit.bxor, bit.lshift, bit.rshift

-- How far back a match can reach, how much is decoded before it is emitted, and the longest match.
local WINDOW, CHUNK, LONGEST = 32768, 65536, 258
-- The order in which a block gives the lengths of the codes for code lengths.
local ORDER = { 16, 17, 18, 0, 8, 7, 9, 6, 10, 5, 11, 4, 12, 3, 13, 2, 14, 1, 15 }
-- Flags in the header of a gzip member.
local HAS_CRC, HAS_EXTRA, HAS_NAME, HAS_COMMENT = 2, 4, 8, 16
local NEXT = ""

return function(memory)
	--: is(memory, Memory)
	local new_bytes, new_shorts, new_integers = memory.Bytes, memory.UInt16s, memory.Int32s
	local inflate = {}

	-- The base and the number of extra bits for each symbol of a length and of a distance.
	local length_base, length_extra, distance_base, distance_extra = new_shorts(32), new_bytes(32), new_shorts(32), new_bytes(32)
	do
		local base = 3
		for symbol = 0, 27 do
			local extra = symbol < 8 and 0 or rshift(symbol, 2) - 1
			length_base:set(symbol, base)
			length_extra:set(symbol, extra)
			base = base + lshift(1, extra)
		end
		length_base:set(28, LONGEST)
		base = 1
		for symbol = 0, 29 do
			local extra = symbol < 4 and 0 or rshift(symbol, 1) - 1
			distance_base:set(symbol, base)
			distance_extra:set(symbol, extra)
			base = base + lshift(1, extra)
		end
	end

	local crc_table = new_integers(256)
	for byte = 0, 255 do
		local value = byte
		for _ = 1, 8 do
			value = band(value, 1) ~= 0 and bxor(rshift(value, 1), 0xEDB88320) or rshift(value, 1)
		end
		crc_table:set(byte, bit.tobit(value))
	end

	function inflate.crc32(crc, data)
		--: is(crc, Number); is(data, String)
		local value = bit.bnot(crc)
		for index = 1, #data do
			value = bxor(rshift(value, 8), crc_table:get(band(bxor(value, data:byte(index) or 0), 255)))
		end
		return bit.bnot(value) % 2 ^ 32
	end

	-- Fills codes, a table by the next `width` bits of the input: symbol * 16 + length of its code, or 0 for no symbol.
	-- lengths: of the code of each symbol, count of them from `from`. Returns width, or nil if they are no code.
	local function build(codes, lengths, from, count)
		--: is(codes, Numbers); is(lengths, Bytes); is(from, Number); is(count, Number)
		local counts, next_code = {}, {}
		--: is(counts, List(Number)); is(next_code, List(Number))
		for length = 1, 15 do
			counts[length] = 0
		end
		for index = from, from + count - 1 do
			local length = lengths:get(index)
			if length > 0 then
				counts[length] = (counts[length] or 0) + 1
			end
		end
		local code, width, left, used = 0, 0, 1, 0
		for length = 1, 15 do
			local here = counts[length] or 0
			next_code[length] = code
			code = (code + here) * 2
			left = left * 2 - here
			if left < 0 then
				return nil
			end
			used = used + here
			if here > 0 then
				width = length
			end
		end
		-- An incomplete one is allowed if it has a single symbol, or none.
		if left > 0 and (used > 1 or width > 1) then
			return nil
		end
		local size = lshift(1, width)
		for index = 0, size - 1 do
			codes:set(index, 0)
		end
		for symbol = 0, count - 1 do
			local length = lengths:get(from + symbol)
			if length > 0 then
				local rest, reversed = next_code[length] or 0, 0
				next_code[length] = rest + 1
				for _ = 1, length do
					reversed = bor(lshift(reversed, 1), band(rest, 1))
					rest = rshift(rest, 1)
				end
				for index = reversed, size - 1, lshift(1, length) do
					codes:set(index, symbol * 16 + length)
				end
			end
		end
		return width
	end

	local fixed_lengths = new_bytes(320)
	for symbol = 0, 287 do
		fixed_lengths:set(symbol, symbol < 144 and 8 or symbol < 256 and 9 or symbol < 280 and 7 or 8)
	end
	for symbol = 288, 319 do
		fixed_lengths:set(symbol, 5)
	end

	-- input, at: what was given, and the next byte of it. hold, bits: bits that were taken from it and not used yet, fewer
	-- than 8 between steps, so that whole bytes start at `at`.
	-- out, filled, sent: the last decoded bytes, how many they are, and how many of them were emitted. total: of all.
	-- step: what comes next: "header", "block", "stored", "codes", "trailer". is_gzip, sum, sum_high: what is checked.
	-- lengths: of codes. literals, distances: codes, with their widths. stored: bytes left of a stored block
	local Decoder = {}
	Decoder.__index = Decoder

	function inflate.decoder()
		return setmetatable({ input = "", at = 1, hold = 0, bits = 0, out = new_bytes(CHUNK + WINDOW + LONGEST), filled = 0,
			sent = 0, total = 0, step = "header", is_gzip = false, is_last = false, sum = 0, sum_high = 0, stored = 0,
			lengths = new_bytes(320), literals = new_shorts(32768), distances = new_shorts(32768),
			literal_width = 0, distance_width = 0, ended = false, trouble = "" }, Decoder)
	end

	-- The next count bits, at most 16, or nil if the input ends before.
	function Decoder:take(count)
		--: is(count, Number)
		local hold, bits = self.hold, self.bits
		while bits < count do
			local byte = self.input:byte(self.at)
			if not byte then
				self.hold, self.bits = hold, bits
				return nil
			end
			hold = bor(hold, lshift(byte, bits))
			bits = bits + 8
			self.at = self.at + 1
		end
		self.hold, self.bits = rshift(hold, count), bits - count
		return band(hold, lshift(1, count) - 1)
	end

	-- Emits what is decoded, and keeps what a match can reach.
	function Decoder:flush(emit)
		--: is(emit, Function({ String }, {}))
		local count = self.filled - self.sent
		if count > 0 then
			local out = self.out
			if self.is_gzip then
				local sum = self.sum
				for index = self.sent, self.filled - 1 do
					sum = bxor(rshift(sum, 8), crc_table:get(band(bxor(sum, out:get(index)), 255)))
				end
				self.sum = sum
			else
				local low, high = self.sum, self.sum_high
				local index = self.sent
				while index < self.filled do
					-- As many as can't exceed 2^53.
					local last = math.min(index + 65536, self.filled)
					for at = index, last - 1 do
						low = low + out:get(at)
						high = high + low
					end
					low, high, index = low % 65521, high % 65521, last
				end
				self.sum, self.sum_high = low, high
			end
			self.total = (self.total + count) % 2 ^ 32
			emit(out:text(self.sent, count))
		end
		if self.filled > WINDOW then
			self.out:copy(0, self.out, self.filled - WINDOW, WINDOW)
			self.filled = WINDOW
		end
		self.sent = self.filled
	end

	-- What each step does. NEXT: go on with the next; nil: more input is needed, and it starts again; or why it failed.

	function Decoder:header()
		local start = self.at
		local first, second = self:take(8), self:take(8)
		if not first or not second then
			return nil
		end
		self.filled, self.sent, self.total, self.is_last = 0, 0, 0, false
		if first ~= 31 or second ~= 139 then
			if band(first, 15) ~= 8 or rshift(first, 4) > 7 or (first * 256 + second) % 31 ~= 0 then
				return "incorrect header check"
			elseif band(second, 32) ~= 0 then
				return "needs a dictionary"
			end
			self.is_gzip, self.sum, self.sum_high, self.step = false, 1, 0, "block"
			return NEXT
		end
		local method, flags = self:take(8), self:take(8)
		if not method or not flags then
			return nil
		elseif method ~= 8 then
			return "unknown compression method"
		elseif flags >= 32 then
			return "unknown header flags set"
		end
		-- The time, and two bytes about the program and the system. All whole bytes, so `bits` is 0.
		local at = self.at + 6
		if band(flags, HAS_EXTRA) ~= 0 then
			local low, high = self.input:byte(at, at + 1)
			if not low or not high then
				return nil
			end
			at = at + 2 + low + high * 256
		end
		for _, flag in ipairs({ HAS_NAME, HAS_COMMENT }) do
			if band(flags, flag) ~= 0 then
				local zero = self.input:find("\0", at, true)
				if not zero then
					return nil
				end
				at = zero + 1
			end
		end
		if band(flags, HAS_CRC) ~= 0 then
			local low, high = self.input:byte(at, at + 1)
			if not low or not high then
				return nil
			elseif low + high * 256 ~= inflate.crc32(0, self.input:sub(start, at - 1)) % 65536 then
				return "header crc mismatch"
			end
			at = at + 2
		end
		if at > #self.input + 1 then
			return nil
		end
		self.at, self.is_gzip, self.sum, self.step = at, true, -1, "block"
		return NEXT
	end

	function Decoder:block()
		local last, kind = self:take(1), self:take(2)
		if not last or not kind then
			return nil
		end
		self.is_last = last == 1
		if kind == 0 then
			self:take(self.bits % 8)
			local count, inverted = self:take(16), self:take(16)
			if not count or not inverted then
				return nil
			elseif count + inverted ~= 65535 then
				return "invalid stored block lengths"
			end
			self.stored, self.step = count, "stored"
			return NEXT
		elseif kind == 1 then
			self.literal_width = build(self.literals, fixed_lengths, 0, 288) or 0
			self.distance_width = build(self.distances, fixed_lengths, 288, 32) or 0
			self.step = "codes"
			return NEXT
		elseif kind == 3 then
			return "invalid block type"
		end
		local literals, distances, codes = self:take(5), self:take(5), self:take(4)
		if not literals or not distances or not codes then
			return nil
		end
		literals, distances = literals + 257, distances + 1
		if literals > 286 or distances > 30 then
			return "too many length or distance symbols"
		end
		local lengths = self.lengths
		for index, symbol in ipairs(ORDER) do
			local length = index > codes + 4 and 0 or self:take(3)
			if not length then
				return nil
			end
			lengths:set(symbol, length)
		end
		local width = build(self.literals, lengths, 0, 19)
		if not width or width == 0 then
			return "invalid code lengths set"
		end
		local index, previous = 0, 0
		while index < literals + distances do
			-- The code can be shorter than what is left.
			local hold, bits = self.hold, self.bits
			while bits < width do
				local byte = self.input:byte(self.at)
				if not byte then
					break
				end
				hold = bor(hold, lshift(byte, bits))
				bits = bits + 8
				self.at = self.at + 1
			end
			local entry = self.literals:get(band(hold, lshift(1, width) - 1))
			local length, symbol = band(entry, 15), rshift(entry, 4)
			if length > bits or entry == 0 and bits < width then
				return nil
			elseif entry == 0 then
				return "invalid code lengths set"
			end
			self.hold, self.bits = rshift(hold, length), bits - length
			local count = 1
			if symbol < 16 then
				previous = symbol
			else
				if symbol == 16 and index == 0 then
					return "invalid bit length repeat"
				end
				local more = self:take(symbol == 16 and 2 or symbol == 17 and 3 or 7)
				if not more then
					return nil
				end
				count = more + (symbol == 18 and 11 or 3)
				if symbol ~= 16 then
					previous = 0
				end
				if index + count > literals + distances then
					return "invalid bit length repeat"
				end
			end
			for _ = 1, count do
				lengths:set(index, previous)
				index = index + 1
			end
		end
		if lengths:get(256) == 0 then
			return "invalid code -- missing end-of-block"
		end
		local literal_width = build(self.literals, lengths, 0, literals)
		if not literal_width then
			return "invalid literal/lengths set"
		end
		local distance_width = build(self.distances, lengths, literals, distances)
		if not distance_width then
			return "invalid distances set"
		end
		self.literal_width, self.distance_width, self.step = literal_width, distance_width, "codes"
		return NEXT
	end

	function Decoder:copy_stored(emit)
		--: is(emit, Function({ String }, {}))
		local input, out = self.input, self.out
		while self.stored > 0 do
			local count = math.min(self.stored, #input - self.at + 1, WINDOW)
			if count == 0 then
				return nil
			end
			local from, to = self.at, self.filled
			for index = 0, count - 1 do
				out:set(to + index, input:byte(from + index) or 0)
			end
			self.at, self.filled, self.stored = from + count, to + count, self.stored - count
			if self.filled >= CHUNK then
				self:flush(emit)
			end
		end
		self.step = self.is_last and "trailer" or "block"
		return NEXT
	end

	function Decoder:codes(emit)
		--: is(emit, Function({ String }, {}))
		local input, out, literals, distances = self.input, self.out, self.literals, self.distances
		local literal_mask, distance_mask = lshift(1, self.literal_width) - 1, lshift(1, self.distance_width) - 1
		local at, hold, bits, filled = self.at, self.hold, self.bits, self.filled
		local size = #input
		local result
		--: is(result, Optional(String))
		local is_done = false
		while true do
			if filled >= CHUNK then
				self.filled = filled
				self:flush(emit)
				filled = self.filled
			end
			-- Where to start again, if the input ends inside of this symbol.
			local start_at, start_hold, start_bits = at, hold, bits
			while bits <= 24 and at <= size do
				hold = bor(hold, lshift(input:byte(at) or 0, bits))
				bits = bits + 8
				at = at + 1
			end
			local entry = literals:get(band(hold, literal_mask))
			local length, symbol = band(entry, 15), rshift(entry, 4)
			if entry == 0 or length > bits then
				if entry == 0 and bits >= 15 then
					result = "invalid literal/length code"
				end
				at, hold, bits = start_at, start_hold, start_bits
				break
			end
			hold, bits = rshift(hold, length), bits - length
			if symbol < 256 then
				out:set(filled, symbol)
				filled = filled + 1
			elseif symbol == 256 then
				is_done = true
				break
			elseif symbol > 285 then
				result = "invalid literal/length code"
				break
			else
				local extra = length_extra:get(symbol - 257)
				local count = length_base:get(symbol - 257) + band(hold, lshift(1, extra) - 1)
				hold, bits = rshift(hold, extra), bits - extra
				while bits >= 0 and bits <= 24 and at <= size do
					hold = bor(hold, lshift(input:byte(at) or 0, bits))
					bits = bits + 8
					at = at + 1
				end
				local far = distances:get(band(hold, distance_mask))
				local far_length, far_symbol = band(far, 15), rshift(far, 4)
				if far == 0 or far_length > bits then
					if far == 0 and bits >= 15 then
						result = "invalid distance code"
					end
					at, hold, bits = start_at, start_hold, start_bits
					break
				elseif far_symbol > 29 then
					result = "invalid distance code"
					break
				end
				hold, bits = rshift(hold, far_length), bits - far_length
				while bits <= 24 and at <= size do
					hold = bor(hold, lshift(input:byte(at) or 0, bits))
					bits = bits + 8
					at = at + 1
				end
				local far_extra = distance_extra:get(far_symbol)
				if far_extra > bits then
					at, hold, bits = start_at, start_hold, start_bits
					break
				end
				local distance = distance_base:get(far_symbol) + band(hold, lshift(1, far_extra) - 1)
				hold, bits = rshift(hold, far_extra), bits - far_extra
				if distance > filled then
					result = "invalid distance too far back"
					break
				end
				for index = filled, filled + count - 1 do
					out:set(index, out:get(index - distance))
				end
				filled = filled + count
			end
		end
		local spare = rshift(bits, 3)
		self.at, self.hold, self.bits, self.filled = at - spare, band(hold, lshift(1, bits - spare * 8) - 1), bits - spare * 8, filled
		if result then
			return result
		elseif not is_done then
			return nil
		end
		self.step = self.is_last and "trailer" or "block"
		return NEXT
	end

	-- Four bytes, the lowest first, or the highest.
	function Decoder:four(is_high_first)
		--: is(is_high_first, Boolean)
		local one, two, three, four = self:take(8), self:take(8), self:take(8), self:take(8)
		if not one or not two or not three or not four then
			return nil
		elseif is_high_first then
			one, two, three, four = four, three, two, one
		end
		return one + two * 2 ^ 8 + three * 2 ^ 16 + four * 2 ^ 24
	end

	function Decoder:trailer(emit)
		--: is(emit, Function({ String }, {}))
		self:take(self.bits % 8)
		local sum = self:four(not self.is_gzip)
		local total = not self.is_gzip and 0 or self:four(false)
		if not sum or not total then
			return nil
		end
		self:flush(emit)
		local found = self.is_gzip and bit.bnot(self.sum) % 2 ^ 32 or self.sum_high * 65536 + self.sum
		if sum ~= found then
			return "incorrect data check"
		elseif self.is_gzip and total ~= self.total then
			return "incorrect length check"
		end
		self.step, self.ended = "header", true
		return NEXT
	end

	function Decoder:push(data, emit)
		--: is(data, String); is(emit, Function({ String }, {}))
		if self.trouble ~= "" then
			return nil, self.trouble
		end
		self.input = self.input:sub(self.at) .. data
		self.at = 1
		while self.at <= #self.input or self.bits > 0 or not self.ended do
			local step, at, hold, bits = self.step, self.at, self.hold, self.bits
			if step == "header" and at <= #self.input then
				self.ended = false
			end
			local went
			--: is(went, Optional(String))
			if step == "header" then
				went = self:header()
			elseif step == "block" then
				went = self:block()
			elseif step == "stored" then
				went = self:copy_stored(emit)
			elseif step == "codes" then
				went = self:codes(emit)
			else
				went = self:trailer(emit)
			end
			if went == nil then
				if step ~= "stored" and step ~= "codes" then
					self.at, self.hold, self.bits = at, hold, bits
				end
				break
			elseif went ~= NEXT then
				self.trouble = "inflate: " .. went
				return nil, self.trouble
			end
		end
		if self.step == "codes" or self.step == "stored" then
			self:flush(emit)
		end
		return true
	end

	function Decoder:finish()
		if self.trouble ~= "" then
			return nil, self.trouble
		elseif not self.ended or self.at <= #self.input then
			return nil, "compressed data is truncated"
		end
		return true
	end

	function inflate.decompress(data)
		--: is(data, String)
		local decoder = inflate.decoder()
		local parts = {}
		--: is(parts, List(String))
		local ok, why = decoder:push(data, function(part)
			parts[#parts + 1] = part
		end)
		if ok then
			ok, why = decoder:finish()
		end
		if not ok then
			return nil, why
		end
		return table.concat(parts)
	end

	return inflate
end
