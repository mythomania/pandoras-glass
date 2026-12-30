-- Compression to gzip data, without a C library. RFC 1951, 1952.
--
--   deflate(memory) -> { gzip, pack }. memory: bind.memory
--   pack(data, is_last) -> a part of what is inside of gzip and ZIP. The parts of something are put one after the other, so nobody has to wait for all of it
--   gzip(data) -> data that lua/inflate.lua and any browser decode. All of it is one block, so it's for texts and not for films
local inflates = require("inflate")
local memories = require("bind.memory")

--: local Integers = memories.Int32s

local floor, max, min = math.floor, math.max, math.min

-- How far back a match can reach, and how long it is (RFC 1951, section 3.2.5).
local WINDOW, SHORTEST, LONGEST = 32768, 3, 258
-- So many earlier places that may begin with the same three bytes are tried, and one that long is taken at once.
local TRIED, ENOUGH = 64, 64
-- The symbol of the end, how many there are of bytes and lengths, of distances, and of lengths of codes.
local END, SYMBOLS, FAR_SYMBOLS, SAID_SYMBOLS = 256, 286, 30, 19
-- How long a code may be: of the first two, and of the last.
local LONGEST_CODE, LONGEST_SAID = 15, 7
-- The order in which a block gives the lengths of the codes for code lengths.
local ORDER = { 16, 17, 18, 0, 8, 7, 9, 6, 10, 5, 11, 4, 12, 3, 13, 2, 14, 1, 15 }

--: Node = { count = Number, symbol = Number, one = Optional(Node), other = Optional(Node) }

return function(memory)
	--: is(memory, memories.Memory)
	local integers, crc32 = memory.Int32s, inflates(memory).crc32

	-- The symbol of each length and each distance, and by symbol, from where it counts and in how many bits.
	local length_symbols, length_base, length_extra = integers(LONGEST + 1), integers(SYMBOLS), integers(SYMBOLS)
	-- Above 256, a symbol has at least 128 distances: they are looked up by 128.
	local far_symbols, far_base, far_extra = integers(257 + WINDOW / 128), integers(FAR_SYMBOLS), integers(FAR_SYMBOLS)
	local function far_symbol(distance)
		--: is(distance, Number)
		--: returns(Number)
		return far_symbols:get(distance <= 256 and distance or 257 + floor((distance - 1) / 128))
	end
	do
		local base = SHORTEST
		for symbol = 257, 284 do
			local extra = symbol < 265 and 0 or floor((symbol - 261) / 4)
			length_base:set(symbol, base)
			length_extra:set(symbol, extra)
			for length = base, base + 2 ^ extra - 1 do length_symbols:set(length, symbol) end
			base = base + 2 ^ extra
		end
		length_base:set(285, LONGEST)
		length_symbols:set(LONGEST, 285)
		base = 1
		for symbol = 0, FAR_SYMBOLS - 1 do
			local extra = symbol < 4 and 0 or floor(symbol / 2) - 1
			far_base:set(symbol, base)
			far_extra:set(symbol, extra)
			local last = base + 2 ^ extra - 1
			for distance = base, min(last, 256) do far_symbols:set(distance, symbol) end
			if base > 256 then
				for part = floor(base / 128), floor((last - 1) / 128) do far_symbols:set(257 + part, symbol) end
			end
			base = last + 1
		end
	end

	-- How long the code of each symbol is, by how often it comes; 0 for one that doesn't (Huffman).
	local function sizes_of(counts, size, longest)
		--: is(counts, Integers); is(size, Number); is(longest, Number)
		--: returns(Integers)
		local sizes, scale = integers(size), 1
		while true do
			local leaves, joined, leaf, node = {}, {}, 1, 1
			--: is(leaves, List(Node)); is(joined, List(Node))
			for symbol = 0, size - 1 do
				local count = counts:get(symbol)
				if count > 0 then leaves[#leaves + 1] = { count = math.ceil(count / scale), symbol = symbol, one = nil, other = nil } end
			end
			table.sort(leaves, function(a, b)
				if a.count ~= b.count then return a.count < b.count end
				return a.symbol < b.symbol
			end)
			local function least()
				--: returns(Node)
				local a, b = leaves[leaf], joined[node]
				if a and (not b or a.count <= b.count) then
					leaf = leaf + 1
					return a
				end
				node = node + 1
				return b or error("nothing is left to join", 0)
			end
			for _ = 2, #leaves do
				local one, other = least(), least()
				joined[#joined + 1] = { count = one.count + other.count, symbol = 0, one = one, other = other }
			end
			local deepest = 0
			local function go(at, depth)
				--: is(at, Node); is(depth, Number)
				--: returns()
				local one, other = at.one, at.other
				if one and other then
					go(one, depth + 1)
					go(other, depth + 1)
				else
					sizes:set(at.symbol, depth)
					deepest = max(deepest, depth)
				end
			end
			local top, only = joined[#joined], leaves[1]
			if top then go(top, 0) elseif only then sizes:set(only.symbol, 1) end
			if deepest <= longest then return sizes end
			-- Counts that are closer to each other have shorter codes, a little worse than the best.
			scale = scale * 2
		end
	end

	-- The codes that belong to these sizes, the first bit lowest, as they are written (section 3.2.2).
	local function codes_of(sizes, size)
		--: is(sizes, Integers); is(size, Number)
		--: returns(Integers)
		local codes, code = integers(size), 0
		for length = 1, LONGEST_CODE do
			code = code * 2
			for symbol = 0, size - 1 do
				if sizes:get(symbol) == length then
					local from, turned = code, 0
					for _ = 1, length do
						turned = turned * 2 + from % 2
						from = floor(from / 2)
					end
					codes:set(symbol, turned)
					code = code + 1
				end
			end
		end
		return codes
	end

	local function used(sizes, size)
		--: is(sizes, Integers); is(size, Number)
		--: returns(Number)
		for symbol = size - 1, 0, -1 do
			if sizes:get(symbol) > 0 then return symbol + 1 end
		end
		return 0
	end

	local function pack(data, is_last)
		--: is(data, String); is(is_last, Boolean)
		--: returns(String)
		local size = #data
		-- What is written, one after another: the length of a match and how far back it is, or 0 and a byte.
		local pieces, lengths, values = 0, integers(size + 1), integers(size + 1)
		local counts, far_counts = integers(SYMBOLS), integers(FAR_SYMBOLS)
		-- By three bytes, the newest place where they are, from 1, and for each place the one before.
		local newest, before = integers(WINDOW), integers(size + 1)
		local function count(all, symbol)
			--: is(all, Integers); is(symbol, Number)
			--: returns()
			all:set(symbol, all:get(symbol) + 1)
		end
		local function byte(at)
			--: is(at, Number)
			--: returns(Number)
			return data:byte(at) or 0
		end
		local function remember(at)
			--: is(at, Number)
			--: returns()
			if at > size - 2 then return end
			local key = (byte(at) * 1024 + byte(at + 1) * 32 + byte(at + 2)) % WINDOW
			before:set(at, newest:get(key))
			newest:set(key, at)
		end
		local function longest_at(at)
			--: is(at, Number)
			--: returns(Number, Number)
			local most, best, distance = min(LONGEST, size - at + 1), 0, 0
			if most < SHORTEST then return 0, 0 end
			local other = before:get(at)
			for _ = 1, TRIED do
				if other == 0 or at - other > WINDOW then break end
				if byte(other + best) == byte(at + best) then
					local length = 0
					while length < most and byte(other + length) == byte(at + length) do length = length + 1 end
					if length > best then
						best, distance = length, at - other
						if best >= min(most, ENOUGH) then break end
					end
				end
				other = before:get(other)
			end
			return best, distance
		end
		local at, length, distance = 1, 0, 0
		remember(1)
		while at <= size do
			-- If the next place has a longer one, this byte is written as it is.
			local next_length, next_distance = 0, 0
			remember(at + 1)
			if length < ENOUGH then next_length, next_distance = longest_at(at + 1) end
			if length >= SHORTEST and length >= next_length then
				lengths:set(pieces, length)
				values:set(pieces, distance)
				count(counts, length_symbols:get(length))
				count(far_counts, far_symbol(distance))
				for i = at + 2, at + length do remember(i) end
				at = at + length
				length, distance = longest_at(at)
			else
				values:set(pieces, byte(at))
				count(counts, byte(at))
				at, length, distance = at + 1, next_length, next_distance
			end
			pieces = pieces + 1
		end
		count(counts, END)
		-- At least one distance has to have a code.
		if used(far_counts, FAR_SYMBOLS) == 0 then count(far_counts, 0) end
		local sizes, far_sizes = sizes_of(counts, SYMBOLS, LONGEST_CODE), sizes_of(far_counts, FAR_SYMBOLS, LONGEST_CODE)

		-- The sizes of all codes, one after another. Those that repeat are said once, with how often (section 3.2.7).
		local all, said, repeats, said_counts = {}, {}, {}, integers(SAID_SYMBOLS)
		--: is(all, List(Number)); is(said, List(Number)); is(repeats, List(Number))
		local last, last_far = used(sizes, SYMBOLS), used(far_sizes, FAR_SYMBOLS)
		for symbol = 0, last - 1 do all[#all + 1] = sizes:get(symbol) end
		for symbol = 0, last_far - 1 do all[#all + 1] = far_sizes:get(symbol) end
		local function say(symbol, more)
			--: is(symbol, Number); is(more, Number)
			--: returns()
			said[#said + 1], repeats[#repeats + 1] = symbol, more
			count(said_counts, symbol)
		end
		local i = 1
		while i <= #all do
			local value, run = all[i] or 0, 1
			while all[i + run] == value do run = run + 1 end
			if value == 0 and run >= 3 then
				run = min(run, 138)
				if run < 11 then say(17, run - 3) else say(18, run - 11) end
			elseif value > 0 and run >= 4 then
				run = min(run, 7)
				say(value, 0)
				say(16, run - 4)
			else
				run = 1
				say(value, 0)
			end
			i = i + run
		end
		local said_sizes = sizes_of(said_counts, SAID_SYMBOLS, LONGEST_SAID)
		local said_codes, last_said = codes_of(said_sizes, SAID_SYMBOLS), 4
		for k, symbol in ipairs(ORDER) do
			if said_sizes:get(symbol) > 0 then last_said = max(last_said, k) end
		end

		local out, held, bits = {}, 0, 0
		--: is(out, List(String))
		local function put(value, width)
			--: is(value, Number); is(width, Number)
			--: returns()
			held, bits = held + value * 2 ^ bits, bits + width
			while bits >= 8 do
				out[#out + 1] = string.char(held % 256)
				held, bits = floor(held / 256), bits - 8
			end
		end
		put(is_last and 1 or 0, 1)
		put(2, 2)
		put(last - 257, 5)
		put(last_far - 1, 5)
		put(last_said - 4, 4)
		for k, symbol in ipairs(ORDER) do
			if k <= last_said then put(said_sizes:get(symbol), 3) end
		end
		for k, symbol in ipairs(said) do
			put(said_codes:get(symbol), said_sizes:get(symbol))
			put(repeats[k] or 0, symbol == 16 and 2 or symbol == 17 and 3 or symbol == 18 and 7 or 0)
		end
		local codes, far_codes = codes_of(sizes, SYMBOLS), codes_of(far_sizes, FAR_SYMBOLS)
		for piece = 0, pieces - 1 do
			local many, value = lengths:get(piece), values:get(piece)
			if many == 0 then
				put(codes:get(value), sizes:get(value))
			else
				local symbol, far = length_symbols:get(many), far_symbol(value)
				put(codes:get(symbol), sizes:get(symbol))
				put(many - length_base:get(symbol), length_extra:get(symbol))
				put(far_codes:get(far), far_sizes:get(far))
				put(value - far_base:get(far), far_extra:get(far))
			end
		end
		put(codes:get(END), sizes:get(END))
		-- An empty block of bytes as they are begins at a whole byte, and so does what comes after it (section 3.2.4).
		if not is_last then put(0, 3) end
		if bits > 0 then put(0, 8 - bits) end
		return table.concat(out) .. (is_last and "" or "\0\0\255\255")
	end

	local function gzip(data)
		--: is(data, String)
		--: returns(String)
		local function four(value)
			--: is(value, Number)
			--: returns(String)
			return string.char(value % 256, floor(value / 256) % 256, floor(value / 65536) % 256, floor(value / 16777216) % 256)
		end
		return "\31\139\8\0\0\0\0\0\0\255" .. pack(data, true) .. four(crc32(0, data)) .. four(#data)
	end

	return { gzip = gzip, pack = pack }
end
