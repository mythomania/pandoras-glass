-- Writes JPEG files (ITU-T T.81) from blocks of numbers that are already divided by the quantization tables: sequential, in one scan, with Huffman tables for just what is in them.
--
--   jpeg_writing(memory) -> Writing; memory: bind.memory
--     file(what, replay, pause) -> its bytes. replay(sink, pause): sends all of the image; it's called twice, with the same result
--       What: width, height, bits. components: as in the file, in the order of the scan. quantizers: DQT segments. density, head, colors: segments for the beginning, or ""
--       Sink(which, symbol, value, size): a symbol of table `which`, and `size` more bits
--     blocks(sink, bits) -> add(i, values, from): the next block of component i: 64 numbers, from values[from] on. values: nil: a block without anything in it
--     recorder() -> sink, replay: keeps what the sink gets
--     kept(jpeg, has_adobe, has_profile) -> density, colors: the segments of another file that say how large a pixel is and what the colors mean
--     segment(marker, data) -> bytes
local bit = require("bit")
local in_jpeg = require("picture.metadata.in_jpeg")
local memories = require("bind.memory")

local band, bor, lshift, rshift = bit.band, bit.bor, bit.lshift, bit.rshift
local floor, min = math.floor, math.min

local SOF0, SOF1, DHT, SOS, DQT, APP0, APP2, APP14 = 0xC0, 0xC1, 0xC4, 0xDA, 0xDB, 0xE0, 0xE2, 0xEE
-- How many symbols are kept together.
local TOGETHER = 2 ^ 18

--: Component = { id = Number, across = Number, down = Number, quantizer = Number }
--: What = { width = Number, height = Number, bits = Number, components = List(Component), quantizers = List(String), density = String, head = String, colors = String }
--: Sink = Function({ Number, Number, Number, Number }, {})
--: Replay = Function({ Sink, Function({}, {}) }, {})
--: Add = Function({ Number, Optional(memories.Int16s), Number }, {})
--: From = { bytes = String, segments = List(in_jpeg.Segment) }
--: Writing = { file = Function({ What, Replay, Function({}, {}) }, { String }), blocks = Function({ Sink, Number }, { Add }), recorder = Function({}, { Sink, Replay }), kept = Function({ From, Boolean, Boolean }, { String, String }), segment = Function({ Number, String }, { String }) }
-- lengths, codes: by symbol.
--: Codes = { counts = String, symbols = String, lengths = memories.Int32s, codes = memories.Int32s }

local function two(n) return string.char(floor(n / 256), n % 256) end
--: is_function(two, { Number }, { String })
local function segment(marker, data)
	--: is(marker, Number); is(data, String)
	return "\255" .. string.char(marker) .. two(#data + 2) .. data
end
--: is_function(segment, { Number, String }, { String })

return function(memory)
	--: is(memory, memories.Memory)

	-- Annex K.2, for the symbols that occur. No code has only ones, as 256 is a symbol that is never written.
	local function codes_of(counts)
		--: is(counts, memories.Int32s)
		local left, sizes, others, by_length = memory.Doubles(257), memory.Int32s(257), memory.Int32s(257), memory.Int32s(258)
		for i = 0, 255 do left:set(i, counts:get(i)) end
		left:set(256, 1)
		for i = 0, 256 do others:set(i, -1) end
		while true do
			local one, other = -1, -1
			for i = 0, 256 do
				local n = left:get(i)
				if n > 0 then
					if one < 0 or n <= left:get(one) then one, other = i, one elseif other < 0 or n <= left:get(other) then other = i end
				end
			end
			if other < 0 then break end
			left:set(one, left:get(one) + left:get(other))
			left:set(other, 0)
			sizes:set(one, sizes:get(one) + 1)
			while others:get(one) >= 0 do
				one = others:get(one)
				sizes:set(one, sizes:get(one) + 1)
			end
			others:set(one, other)
			sizes:set(other, sizes:get(other) + 1)
			while others:get(other) >= 0 do
				other = others:get(other)
				sizes:set(other, sizes:get(other) + 1)
			end
		end
		for i = 0, 256 do
			local size = sizes:get(i)
			if size > 0 then by_length:set(size, by_length:get(size) + 1) end
		end
		local function add(length, n) by_length:set(length, by_length:get(length) + n) end
		--: is_function(add, { Number, Number }, {})
		for i = 257, 17, -1 do
			while by_length:get(i) > 0 do
				local j = i - 2
				while by_length:get(j) == 0 do j = j - 1 end
				add(i, -2) add(i - 1, 1) add(j + 1, 2) add(j, -1)
			end
		end
		local longest = 16
		while longest > 1 and by_length:get(longest) == 0 do longest = longest - 1 end
		add(longest, -1)
		local lengths, codes, symbols, said = memory.Int32s(256), memory.Int32s(256), {}, {} --: is(symbols, List(String)); is(said, List(String))
		local ordered = {} --: is(ordered, List(Number))
		for size = 1, 257 do
			for symbol = 0, 255 do if sizes:get(symbol) == size then ordered[#ordered + 1] = symbol end end
		end
		local code, k = 0, 1
		for length = 1, 16 do
			said[length] = string.char(by_length:get(length))
			for _ = 1, by_length:get(length) do
				local symbol = ordered[k] or 0
				symbols[k] = string.char(symbol)
				lengths:set(symbol, length)
				codes:set(symbol, code)
				code, k = code + 1, k + 1
			end
			code = code * 2
		end
		return { counts = table.concat(said), symbols = table.concat(symbols), lengths = lengths, codes = codes }
	end
	--: is_function(codes_of, { memories.Int32s }, { Codes })

	local function blocks(sink, bits)
		--: is(sink, Sink); is(bits, Number)
		local last, most = memory.Int32s(4), bits + 3
		-- Tables 0 and 1 are for brightness, 2 and 3 for colors.
		local function value(which, zeros, v)
			--: is(which, Number); is(zeros, Number); is(v, Number)
			local size, rest = 0, v < 0 and -v or v
			while rest > 0 do size, rest = size + 1, rshift(rest, 1) end
			if size > most then error("the picture is damaged", 0) end
			sink(which, zeros * 16 + size, v < 0 and v + lshift(1, size) - 1 or v, size)
		end
		return function(i, values, from)
			local which = i == 1 and 0 or 2
			if not values then
				-- The brightness of the one before it, as A.2.4 recommends.
				sink(which, 0, 0, 0)
				return sink(which + 1, 0, 0, 0)
			end
			local first, zeros = values:get(from), 0
			value(which, 0, first - last:get(i - 1))
			last:set(i - 1, first)
			for k = 1, 63 do
				local one = values:get(from + k)
				if one == 0 then zeros = zeros + 1 else
					while zeros > 15 do
						sink(which + 1, 240, 0, 0)
						zeros = zeros - 16
					end
					value(which + 1, zeros, one)
					zeros = 0
				end
			end
			if zeros > 0 then sink(which + 1, 0, 0, 0) end
		end
	end
	--: is_function(blocks, { Sink, Number }, { Add })

	local function recorder()
		-- Each: the size (4 bits), the table (2), the symbol (8) and the value (16).
		local parts, count, now = {}, TOGETHER, memory.Int32s(1) --: is(parts, List(memories.Int32s))
		return function(which, symbol, value, size)
			if count == TOGETHER then
				now, count = memory.Int32s(TOGETHER), 0
				parts[#parts + 1] = now
			end
			now:set(count, bor(lshift(size, 26), lshift(which, 24), lshift(symbol, 16), value))
			count = count + 1
		end, function(sink, pause)
			for i, part in ipairs(parts) do
				for k = 0, (i == #parts and count or TOGETHER) - 1 do
					local one = part:get(k)
					sink(band(rshift(one, 24), 3), band(rshift(one, 16), 255), band(one, 65535), rshift(one, 26))
					if k % 8192 == 8191 then pause() end
				end
			end
		end
	end
	--: is_function(recorder, {}, { Sink, Replay })

	local function file(what, replay, pause)
		--: is(what, What); is(replay, Replay); is(pause, Function({}, {}))
		local components = what.components
		local counts, codes = {}, {} --: is(counts, List(memories.Int32s)); is(codes, List(Codes))
		for i = 1, 4 do counts[i] = memory.Int32s(256) end
		replay(function(which, one)
			local its = counts[which + 1]
			if its then its:set(one, its:get(one) + 1) end
		end, pause)
		for i, one in ipairs(counts) do if i <= 2 or #components > 1 then codes[i] = codes_of(one) end end

		local PART = 65536
		local out, bytes, size, kept, kept_bits = {}, memory.Bytes(PART + 16), 0, 0, 0 --: is(out, List(String))
		local function put(value, length)
			--: is(value, Number); is(length, Number)
			kept, kept_bits = bor(lshift(kept, length), value), kept_bits + length
			while kept_bits >= 8 do
				local one = band(rshift(kept, kept_bits - 8), 255)
				bytes:set(size, one)
				size, kept_bits = size + 1, kept_bits - 8
				if one == 255 then
					bytes:set(size, 0)
					size = size + 1
				end
			end
			if size >= PART then out[#out + 1], size = bytes:text(0, size), 0 end
		end
		replay(function(which, one, value, length)
			local its = codes[which + 1]
			if its then put(its.codes:get(one), its.lengths:get(one)) end
			if length > 0 then put(value, length) end
		end, pause)
		if kept_bits > 0 then put(lshift(1, 8 - kept_bits) - 1, 8 - kept_bits) end
		out[#out + 1] = bytes:text(0, size)

		local frame, scan_head, tables = string.char(what.bits) .. two(what.height) .. two(what.width) .. string.char(#components), string.char(#components), ""
		for i, one in ipairs(components) do
			frame = frame .. string.char(one.id, one.across * 16 + one.down, one.quantizer)
			scan_head = scan_head .. string.char(one.id, i == 1 and 0 or 17)
		end
		for i, one in ipairs(codes) do
			tables = tables .. string.char(floor((i - 1) / 2) + (i - 1) % 2 * 16) .. one.counts .. one.symbols
		end
		-- Baseline only has 8 bits, and tables of 8 bits (B.2.2).
		local is_baseline = what.bits == 8
		for _, one in ipairs(what.quantizers) do if (one:byte(5) or 0) >= 16 then is_baseline = false end end
		return "\255\216" .. what.density .. what.head .. what.colors .. table.concat(what.quantizers) .. segment(is_baseline and SOF0 or SOF1, frame) .. segment(DHT, tables)
			.. segment(SOS, scan_head .. "\0\63\0") .. table.concat(out) .. "\255\217"
	end
	--: is_function(file, { What, Replay, Function({}, {}) }, { String })

	local function kept(jpeg, has_adobe, has_profile)
		--: is(jpeg, From); is(has_adobe, Boolean); is(has_profile, Boolean)
		local s, density, colors = jpeg.bytes, "", ""
		for _, one in ipairs(jpeg.segments) do
			local marker, from, size = one.marker, one.from, one.to - one.from + 1
			-- The last two bytes are the size of a thumbnail.
			if marker == APP0 and density == "" and s:sub(from, from + 4) == "JFIF\0" and size >= 14 then density = segment(APP0, s:sub(from, from + 11) .. "\0\0")
			elseif marker == APP14 and has_adobe and s:sub(from, from + 4) == "Adobe" and size >= 12 then colors = colors .. segment(APP14, s:sub(from, from + 11))
			elseif marker == APP2 and has_profile and s:sub(from, from + 11) == "ICC_PROFILE\0" then colors = colors .. segment(APP2, s:sub(from, one.to)) end
		end
		return density, colors
	end
	--: is_function(kept, { From, Boolean, Boolean }, { String, String })

	return { file = file, blocks = blocks, recorder = recorder, kept = kept, segment = segment }
end
