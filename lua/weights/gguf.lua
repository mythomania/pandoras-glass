-- The header of a GGUF file: its metadata key-value pairs and tensor infos, without the tensor data, which is nearly all of the file.
-- From the specification (github.com/ggml-org/ggml, docs/gguf.md) and the type tables of llama.cpp's gguf-py (constants.py). Versions 1 to 3,
-- in either byte order: the specification has no flag for it, so a file whose version is only right when its bytes are swapped is big-endian,
-- as gguf-py takes it.
--
--   gguf.read(size, need, told, is_brief): told(Header), or told(nil, why) for another format, a damaged or a truncated file. size: of the file, in bytes
--     need(at, count, give): give(the bytes from `at`, counted from 0; fewer or "" if they can't be read). It may give at once
--     is_brief: arrays of more than BRIEF items are counted and not kept, for who only wants the facts of many files
--   gguf.matches(begins) -> whether a file that begins like this is one
--   Header: pairs: in the file's order. by_key: the same by key. tensors: in the file's order. ends_at: how many bytes the file has if all tensor data is there
--   Value: type: as the specification names it ("uint32", "string", "array"); item_type: of an array's items. json: the value as JSON, "null" for an array that wasn't kept
--     text: of a string. number: of a number, rounded if it has more than 53 bits; json has all digits then, as a text. count: of an array
--     texts, numbers: the items of an array of strings or of numbers, as they are in the file. A tokenizer's vocabulary (tokenizer.ggml.tokens), scores,
--       token types and merges come this way, the tokens as their own bytes, which needn't be UTF-8
--   gguf.name_file_type(n) -> the name of a general.file_type, as llama.cpp's llama_ftype without "MOSTLY_": "Q4_K_M"
--
-- A file from a stranger: nothing is read beyond MOST bytes from the start, every length and count is compared with what is left of the file
-- before anything is made for it, and arrays nest at most DEEPEST deep.
local bytes = require("picture.metadata.bytes")
local json = require("web.json")
local tensors = require("weights.tensor")

local M = {}

--: Value = {
--:   type = String,
--:   item_type = Optional(String),
--:   json = String,
--:   text = Optional(String),
--:   number = Optional(Number),
--:   count = Optional(Number),
--:   texts = Optional(List(String)),
--:   numbers = Optional(List(Number)),
--: }
--: Pair = { key = String, value = Value }
--: Header = {
--:   version = Number,
--:   is_big_endian = Boolean,
--:   pairs = List(Pair),
--:   by_key = Map(String, Value),
--:   tensors = List(tensors.Tensor),
--:   ends_at = Number,
--: }

-- Bytes: of a header at most, and what is read first.
local MOST, FIRST = 2 ^ 26, 2 ^ 16
M.MOST = MOST
local DEEPEST = 4
local BRIEF = 64
-- Of one array. A vocabulary has up to a few hundred thousand.
local MOST_ITEMS = 2 ^ 22
-- GGML_MAX_DIMS is 4.
local MOST_DIMENSIONS = 8
-- From this many items on, an array's JSON has a line for each, indented as a value of the metadata is.
local LINES = 16

local MORE = "more of the file is needed"
local CUT, LARGE = "the file is truncated", ("the header is larger than %d MiB"):format(MOST / 2 ^ 20)

local floor, byte = math.floor, string.byte

local TYPES = { [0] = "uint8", "int8", "uint16", "int16", "uint32", "int32", "float32", "bool", "string", "array", "uint64", "int64", "float64" } --: is(TYPES, Map(Number, String))
-- Bytes of one value; a string and an array have at least their count.
local SIZES = { uint8 = 1, int8 = 1, uint16 = 2, int16 = 2, uint32 = 4, int32 = 4, float32 = 4, bool = 1, uint64 = 8, int64 = 8, float64 = 8 } --: is(SIZES, Map(String, Number))

-- ggml_type: the name, how many values are in a block, and the bytes of a block (GGML_QUANT_SIZES).
--: Kind = { name = String, block = Number, bytes = Number }
local KINDS = {} --: is(KINDS, Map(Number, Kind))
for id, name, block, size in ([[0 F32 1 4, 1 F16 1 2, 2 Q4_0 32 18, 3 Q4_1 32 20, 6 Q5_0 32 22, 7 Q5_1 32 24, 8 Q8_0 32 34, 9 Q8_1 32 36, 10 Q2_K 256 84, 11 Q3_K 256 110,
	12 Q4_K 256 144, 13 Q5_K 256 176, 14 Q6_K 256 210, 15 Q8_K 256 292, 16 IQ2_XXS 256 66, 17 IQ2_XS 256 74, 18 IQ3_XXS 256 98, 19 IQ1_S 256 50, 20 IQ4_NL 32 18,
	21 IQ3_S 256 110, 22 IQ2_S 256 82, 23 IQ4_XS 256 136, 24 I8 1 1, 25 I16 1 2, 26 I32 1 4, 27 I64 1 8, 28 F64 1 8, 29 IQ1_M 256 56, 30 BF16 1 2, 34 TQ1_0 256 54,
	35 TQ2_0 256 66, 39 MXFP4 32 17, 40 NVFP4 64 36, 41 Q1_0 128 18, 42 Q2_0 64 18, 43 F8_E4M3 1 1, 143 PTQ1_0 128 28]]):gmatch("(%d+) (%S+) (%d+) (%d+)") do
	KINDS[tonumber(id) or -1] = { name = name, block = tonumber(block) or 1, bytes = tonumber(size) or 0 }
end

local FILE_TYPES = {} --: is(FILE_TYPES, Map(Number, String))
for id, name in ([[0 F32, 1 F16, 2 Q4_0, 3 Q4_1, 4 Q4_1_SOME_F16, 7 Q8_0, 8 Q5_0, 9 Q5_1, 10 Q2_K, 11 Q3_K_S, 12 Q3_K_M, 13 Q3_K_L, 14 Q4_K_S, 15 Q4_K_M, 16 Q5_K_S,
	17 Q5_K_M, 18 Q6_K, 19 IQ2_XXS, 20 IQ2_XS, 21 Q2_K_S, 22 IQ3_XS, 23 IQ3_XXS, 24 IQ1_S, 25 IQ4_NL, 26 IQ3_S, 27 IQ3_M, 28 IQ2_S, 29 IQ2_M, 30 IQ4_XS, 31 IQ1_M,
	32 BF16, 36 TQ1_0, 37 TQ2_0, 38 MXFP4_MOE, 39 NVFP4, 40 Q1_0, 41 Q2_0, 42 F8_E4M3, 143 PTQ1_0]]):gmatch("(%d+) ([%w_]+)") do
	FILE_TYPES[tonumber(id) or -1] = name
end

function M.name_file_type(n)
	--: is(n, Number)
	return FILE_TYPES[n]
end
--: is_function(M.name_file_type, { Number }, { Optional(String) })

function M.matches(begins)
	--: is(begins, String)
	return begins:sub(1, 4) == "GGUF"
end
--: is_function(M.matches, { String }, { Boolean })

-- hi * 2^32 + lo in decimal, with all its digits.
local function write_decimal(hi, lo)
	--: is(hi, Number); is(lo, Number)
	if hi < 2 ^ 21 then return ("%.0f"):format(hi * 2 ^ 32 + lo) end
	local limbs, out = { floor(hi / 65536), hi % 65536, floor(lo / 65536), lo % 65536 }, {} --: is(limbs, List(Number)); is(out, List(String))
	while true do
		local rest, is_zero = 0, true
		for i, limb in ipairs(limbs) do
			local n = rest * 65536 + limb
			local left = floor(n / 10000)
			limbs[i], rest = left, n % 10000
			if left ~= 0 then is_zero = false end
		end
		table.insert(out, 1, is_zero and ("%d"):format(rest) or ("%04d"):format(rest))
		if is_zero then return table.concat(out) end
	end
end
--: is_function(write_decimal, { Number, Number }, { String })

-- A number that JSON can't have is a text.
local function write_fraction(n, is_single)
	--: is(n, Number); is(is_single, Boolean)
	if n ~= n then return '"NaN"' end
	if n == math.huge then return '"Infinity"' end
	if n == -math.huge then return '"-Infinity"' end
	if n == floor(n) and n > -2 ^ 53 and n < 2 ^ 53 then return ("%d"):format(n) end
	-- As few digits as give the same value again. For 32 bits that is within half of the step between two of them.
	if is_single then
		local _, exponent = math.frexp(n)
		for _, short in ipairs({ ("%.6g"):format(n), ("%.7g"):format(n), ("%.8g"):format(n) }) do
			local back = tonumber(short)
			if back and math.abs(back - n) < 2 ^ (exponent - 25) then return short end
		end
		return ("%.9g"):format(n)
	end
	for _, short in ipairs({ ("%.15g"):format(n), ("%.16g"):format(n) }) do if tonumber(short) == n then return short end end
	return ("%.17g"):format(n)
end
--: is_function(write_fraction, { Number, Boolean }, { String })

local function parse(s, size, is_brief, want)
	--: is(s, String); is(size, Number); is(is_brief, Boolean); is(want, Function({ Number }, {}))
	-- The next byte, counted from 1.
	local at = 1
	-- Where so many bytes begin, which are all there; the place moves behind them.
	local function take(count)
		--: is(count, Number)
		local from = at
		local last = from - 1 + count
		if last > size then error(CUT, 0) end
		if last > MOST then error(LARGE, 0) end
		if last > #s then
			want(last)
			error(MORE, 0)
		end
		at = from + count
		return from
	end
	--: is_function(take, { Number }, { Number })
	local function count_left() return size - (at - 1) end
	--: is_function(count_left, {}, { Number })

	if size < 8 then error("not a GGUF file", 0) end
	local first = take(8) + 4
	if s:sub(1, 4) ~= "GGUF" then error("not a GGUF file", 0) end
	local b0, b1, b2, b3 = byte(s, first) or 0, byte(s, first + 1) or 0, byte(s, first + 2) or 0, byte(s, first + 3) or 0
	local is_big = b0 == 0 and b1 == 0
	local version = is_big and b2 * 256 + b3 or b0 + b1 * 256 + b2 * 65536 + b3 * 16777216
	if version < 1 or version > 3 then error(("GGUF version %d isn't supported"):format(version), 0) end
	local is_wide = version >= 2

	local function read_u8() return byte(s, take(1)) or 0 end
	--: is_function(read_u8, {}, { Number })
	local function read_u16()
		local i = take(2)
		local a, b = byte(s, i) or 0, byte(s, i + 1) or 0
		return is_big and a * 256 + b or b * 256 + a
	end
	--: is_function(read_u16, {}, { Number })
	local function read_u32()
		local i = take(4)
		local a, b, c, d = byte(s, i) or 0, byte(s, i + 1) or 0, byte(s, i + 2) or 0, byte(s, i + 3) or 0
		if is_big then return a * 16777216 + b * 65536 + c * 256 + d end
		return d * 16777216 + c * 65536 + b * 256 + a
	end
	--: is_function(read_u32, {}, { Number })
	-- The upper and the lower 32 bits.
	local function read_halves()
		local one = read_u32()
		local other = read_u32()
		if is_big then return one, other end
		return other, one
	end
	--: is_function(read_halves, {}, { Number, Number })
	-- A length or a count: 32 bits in version 1, 64 since.
	local function read_count()
		if not is_wide then return read_u32() end
		local hi, lo = read_halves()
		return hi * 2 ^ 32 + lo
	end
	--: is_function(read_count, {}, { Number })
	local count_bytes = is_wide and 8 or 4
	local function read_text()
		local length = read_count()
		if length > count_left() then error(CUT, 0) end
		local from = take(length)
		return s:sub(from, from + length - 1)
	end
	--: is_function(read_text, {}, { String })

	-- A value that isn't an array: its JSON, and the number if it is one.
	local function read_plain(kind)
		--: is(kind, String)
		if kind == "uint8" then
			local n = read_u8()
			return ("%d"):format(n), n
		elseif kind == "int8" then
			local n = read_u8()
			if n >= 128 then n = n - 256 end
			return ("%d"):format(n), n
		elseif kind == "uint16" then
			local n = read_u16()
			return ("%d"):format(n), n
		elseif kind == "int16" then
			local n = read_u16()
			if n >= 32768 then n = n - 65536 end
			return ("%d"):format(n), n
		elseif kind == "uint32" then
			local n = read_u32()
			return ("%.0f"):format(n), n
		elseif kind == "int32" then
			local n = read_u32()
			if n >= 2 ^ 31 then n = n - 2 ^ 32 end
			return ("%.0f"):format(n), n
		elseif kind == "float32" then
			local bits = read_u32()
			local sign, exponent, rest = bits >= 2 ^ 31 and -1 or 1, floor(bits / 2 ^ 23) % 256, bits % 2 ^ 23
			local n = 0
			if exponent == 255 then n = rest == 0 and sign * math.huge or 0 / 0
			elseif exponent == 0 then n = sign * rest * 2 ^ -149
			else n = sign * (1 + rest / 2 ^ 23) * 2 ^ (exponent - 127) end
			return write_fraction(n, true), n
		elseif kind == "bool" then
			return read_u8() ~= 0 and "true" or "false", nil
		elseif kind == "uint64" then
			local hi, lo = read_halves()
			local digits = write_decimal(hi, lo)
			return hi < 2 ^ 21 and digits or '"' .. digits .. '"', hi * 2 ^ 32 + lo
		elseif kind == "int64" then
			local hi, lo = read_halves()
			if hi < 2 ^ 31 then
				local digits = write_decimal(hi, lo)
				return hi < 2 ^ 21 and digits or '"' .. digits .. '"', hi * 2 ^ 32 + lo
			end
			-- Two's complement.
			local low = (2 ^ 32 - lo) % 2 ^ 32
			local high = 2 ^ 32 - 1 - hi + (lo == 0 and 1 or 0)
			local digits = "-" .. write_decimal(high, low)
			return high < 2 ^ 21 and digits or '"' .. digits .. '"', -(high * 2 ^ 32 + low)
		elseif kind == "float64" then
			local hi, lo = read_halves()
			local sign, exponent, rest = hi >= 2 ^ 31 and -1 or 1, floor(hi / 2 ^ 20) % 2048, hi % 2 ^ 20 * 2 ^ 32 + lo
			local n = 0
			if exponent == 2047 then n = rest == 0 and sign * math.huge or 0 / 0
			elseif exponent == 0 then n = sign * rest * 2 ^ -1074
			else n = sign * (1 + rest / 2 ^ 52) * 2 ^ (exponent - 1023) end
			return write_fraction(n, false), n
		end
		return error("a value of an unknown type", 0)
	end
	--: is_function(read_plain, { String }, { String, Optional(Number) })

	local function read_type()
		local id = read_u32()
		return TYPES[id] or error(("a value of the unknown type %d"):format(id), 0)
	end
	--: is_function(read_type, {}, { String })

	local function read_value(kind, depth)
		--: is(kind, String); is(depth, Number)
		if kind == "string" then
			local own = read_text()
			local new = { type = kind, json = json.text(bytes.text(own)), text = own } --: is(new, Value)
			return new
		end
		if kind ~= "array" then
			local source, n = read_plain(kind)
			local new = { type = kind, json = source, number = n } --: is(new, Value)
			return new
		end
		if depth >= DEEPEST then error(("arrays nested deeper than %d"):format(DEEPEST), 0) end
		local item = read_type()
		local length = read_count()
		local least = SIZES[item] or item == "string" and count_bytes or 4 + count_bytes
		if length * least > count_left() then error(CUT, 0) end
		if length > MOST_ITEMS then error(("an array with more than %d items"):format(MOST_ITEMS), 0) end
		-- All of it has to be there before any of it is read, so that nothing is read twice.
		local begins = at
		take(length * least)
		at = begins
		local new = { type = kind, item_type = item, json = "null", count = length } --: is(new, Value)
		local size_of = SIZES[item]
		if is_brief and length > BRIEF then
			if size_of then take(length * size_of)
			elseif item == "string" then for _ = 1, length do read_text() end
			else for _ = 1, length do read_value(item, depth + 1) end end
			return new
		end
		local parts, texts, numbers = {}, {}, {} --: is(parts, List(String)); is(texts, List(String)); is(numbers, List(Number))
		for i = 1, length do
			if item == "string" then
				local own = read_text()
				texts[i], parts[i] = own, json.text(bytes.text(own))
			elseif item == "array" then
				parts[i] = read_value(item, depth + 1).json
			else
				local source, n = read_plain(item)
				parts[i] = source
				if n then numbers[i] = n end
			end
		end
		if item == "string" then new.texts = texts elseif size_of and item ~= "bool" then new.numbers = numbers end
		new.json = length >= LINES and "[\n      " .. table.concat(parts, ",\n      ") .. "\n    ]" or "[" .. table.concat(parts, ", ") .. "]"
		return new
	end
	--: is_function(read_value, { String, Number }, { Value })

	local tensor_count = read_count()
	local pair_count = read_count()
	if pair_count * (count_bytes + 5) > count_left() or tensor_count * (count_bytes + 16) > count_left() then error(CUT, 0) end
	local pairs_, by_key = {}, {} --: is(pairs_, List(Pair)); is(by_key, Map(String, Value))
	for i = 1, pair_count do
		local key = read_text()
		local own = read_value(read_type(), 0)
		pairs_[i], by_key[key] = { key = key, value = own }, own
	end
	local all, offsets, kinds = {}, {}, {} --: is(all, List(tensors.Tensor)); is(offsets, List(Number)); is(kinds, List(Optional(Kind)))
	for i = 1, tensor_count do
		local name = read_text()
		local dimensions = read_u32()
		if dimensions > MOST_DIMENSIONS then error(("a tensor with %.0f dimensions"):format(dimensions), 0) end
		local shape, parameters = {}, 1 --: is(shape, List(Number))
		for d = 1, dimensions do
			local n = read_count()
			shape[d], parameters = n, parameters * n
		end
		-- So that sums of them stay whole numbers.
		if parameters >= 2 ^ 50 then error("a tensor with more than 2^50 values", 0) end
		local id = read_u32()
		local _, lo = read_halves()
		local kind = KINDS[id]
		kinds[i], offsets[i] = kind, _ * 2 ^ 32 + lo
		all[i] = { name = bytes.text(name), type = kind and kind.name or ("type %.0f"):format(id), shape = shape, parameters = parameters, size_bytes = kind and math.ceil(parameters / kind.block) * kind.bytes or nil }
	end
	local aligned = by_key["general.alignment"]
	local alignment = aligned and aligned.number or 32
	if alignment < 8 or alignment > 2 ^ 20 or alignment % 8 ~= 0 then alignment = 32 end
	local data_at = math.ceil((at - 1) / alignment) * alignment
	local ends_at = data_at
	for i, one in ipairs(all) do
		local offset, own = offsets[i] or 0, one.size_bytes
		if own then ends_at = math.max(ends_at, data_at + offset + own) end
	end
	local header = { version = version, is_big_endian = is_big, pairs = pairs_, by_key = by_key, tensors = all, ends_at = ends_at } --: is(header, Header)
	return header
end
--: is_function(parse, { String, Number, Boolean, Function({ Number }, {}) }, { Header })

function M.read(size, need, told, is_brief)
	--: is(size, Number); is(need, tensors.Need); is(told, Function({ Optional(Header), Optional(String) }, {})); is(is_brief, Boolean)
	local s = ""
	local function go()
		local wanted = 0
		local header, why = attempt(function() return parse(s, size, is_brief, function(last) wanted = last end) end)
		if header then return told(header, nil) end
		if why ~= MORE then return told(nil, why or CUT) end
		-- Four times as much each time, so that all of it is read again only a few times.
		local target = math.min(size, MOST, math.max(wanted, #s * 4, FIRST))
		local missing = target - #s
		need(#s, missing, function(more)
			if #more < missing then return told(nil, CUT) end
			s = s .. more
			go()
		end)
	end
	--: is_function(go, {}, {})
	go()
end
--: is_function(M.read, { Number, tensors.Need, Function({ Optional(Header), Optional(String) }, {}), Boolean }, {})

return M
