-- Encodes values, records and changes for the tables of a store (object_store.store_database). This is the file format of the user's data:
-- what is written has to stay readable.
--
--   An integer is unsigned LEB128: groups of 7 bits, the lowest first, with 128 added to each byte except the last.
--   A value is a letter and its data: "s" text, "n" number in decimal digits, "t" true, "f" false, "l" number of the linked object, "c"
--     size and SHA-256 of a content, "-" null, "o" stored in the table `long`, "d" text as a difference from the version that replaced it.
--   A record has all statements about the single-valued fields of an object. Each consists of the numbers of the field, the source and the
--     change that wrote it, the number of differences between it and a complete value, the length of the value in bytes, and the value.
--   The addresses that a change wrote are grouped by object: 0 and the object's number, then field + 1, source and item of each statement.
local M = {}

local byte, char, floor, sub = string.byte, string.char, math.floor, string.sub

--: PlainPropertyValue = OneOf(String, Number, Boolean)
-- difference_count: the number of differences to apply to get from a complete value to this one
--: EncodedStatement = { field = Number, source = Number, written_by_change = Number, difference_count = Number, encoded_value = String }
-- item: the number of the object that is in a set, or 0 for a single value
--: StatementAddress = { object_number = Number, field = Number, source = Number, item = Number }

-- Shorter values are never stored as a difference.
local MIN_DIFFERENCE_SOURCE_BYTES = 64
local COMPARED_BLOCK_BYTES = 4096

M.ENCODED_NULL = "-"

-- n: an integer from 0 to 2^53
function M.encode_leb128(n)
	--: is(n, Number)
	--: returns(String)
	if n < 128 then return char(n) end
	-- Fast path: most numbers are small, and each stored value has several.
	if n < 16384 then return char(n % 128 + 128, floor(n / 128)) end
	local bytes = {}
	--: is(bytes, List(String))
	while n >= 128 do
		bytes[#bytes + 1] = char(n % 128 + 128)
		n = floor(n / 128)
	end
	bytes[#bytes + 1] = char(n)
	return table.concat(bytes)
end

-- Returns the number that begins at byte `start`, and the position after it. Throws if the data ends too early.
function M.decode_leb128(bytes, start)
	--: is(bytes, String)
	--: is(start, Number)
	--: returns(Number, Number)
	local n, scale = 0, 1
	while true do
		local b = byte(bytes, start)
		if not b then error("the stored data is incomplete", 0) end
		start = start + 1
		if b < 128 then return n + b * scale, start end
		n, scale = n + (b - 128) * scale, scale * 128
	end
end

local encode_leb128, decode_leb128 = M.encode_leb128, M.decode_leb128

-- Returns whether a text is valid UTF-8 (RFC 3629). Only valid text can be displayed, searched and exported.
local function is_utf8(text)
	--: is(text, String)
	--: returns(Boolean)
	local byte_index = string.find(text, "[\128-\255]")
	while byte_index do
		local byte_1, byte_2, byte_3, byte_4 = byte(text, byte_index, byte_index + 3)
		local function is_continuation_byte(value)
			--: is(value, Optional(Number))
			--: returns(Boolean)
			return value ~= nil and value >= 128 and value < 192
		end
		if not byte_1 or not byte_2 or not is_continuation_byte(byte_2) then return false end
		if byte_1 >= 194 and byte_1 < 224 then
			byte_index = byte_index + 2
		elseif byte_1 >= 224 and byte_1 < 240 and is_continuation_byte(byte_3) and not (byte_1 == 224 and byte_2 < 160) and not (byte_1 == 237 and byte_2 >= 160) then
			byte_index = byte_index + 3
		elseif byte_1 >= 240 and byte_1 < 245 and is_continuation_byte(byte_3) and is_continuation_byte(byte_4) and not (byte_1 == 240 and byte_2 < 144) and not (byte_1 == 244 and byte_2 >= 144) then
			byte_index = byte_index + 4
		else
			return false
		end
		byte_index = string.find(text, "[\128-\255]", byte_index)
	end
	return true
end

M.is_utf8 = is_utf8

-- Throws for text that isn't UTF-8, and for NaN and infinity.
function M.encode_value(value)
	--: is(value, PlainPropertyValue)
	--: returns(String)
	if type(value) == "string" then
		if not is_utf8(value) then error("not a text: it isn't UTF-8", 0) end
		return "s" .. value
	end
	if type(value) == "boolean" then return value and "t" or "f" end
	-- An export or another program couldn't represent them.
	if value ~= value or value == math.huge or value == -math.huge then error("not a number that can be kept", 0) end
	return "n" .. ("%.17g"):format(value)
end

function M.encode_link(object_number)
	--: is(object_number, Number)
	--: returns(String)
	return "l" .. encode_leb128(object_number)
end

-- hash: the 32 bytes of the SHA-256
function M.encode_content_reference(hash, size)
	--: is(hash, String)
	--: is(size, Number)
	--: returns(String)
	return "c" .. encode_leb128(size) .. hash
end

-- Returns the hash and the size in bytes, or nil and 0 if the value isn't a content.
function M.decode_content_reference(bytes)
	--: is(bytes, String)
	--: returns(Optional(String), Number)
	if sub(bytes, 1, 1) ~= "c" then return nil, 0 end
	local size, hash_start = decode_leb128(bytes, 2)
	return sub(bytes, hash_start), size
end

-- Returns nil for a link, a content and null.
function M.decode_plain_value(bytes)
	--: is(bytes, String)
	--: returns(Optional(PlainPropertyValue))
	local kind = sub(bytes, 1, 1)
	if kind == "s" then return sub(bytes, 2) end
	if kind == "n" then return tonumber(sub(bytes, 2)) end
	if kind == "t" then return true end
	if kind == "f" then return false end
	return nil
end

-- Returns the number of the linked object, or nil if the value isn't a link.
function M.decode_link(bytes)
	--: is(bytes, String)
	--: returns(Optional(Number))
	if sub(bytes, 1, 1) ~= "l" then return nil end
	return (decode_leb128(bytes, 2))
end

function M.decode_record(record)
	--: is(record, String)
	--: returns(List(EncodedStatement))
	local statements, start = {}, 1
	--: is(statements, List(EncodedStatement))
	while start <= #record do
		local field, source, made, steps, size
		field, start = decode_leb128(record, start)
		source, start = decode_leb128(record, start)
		made, start = decode_leb128(record, start)
		steps, start = decode_leb128(record, start)
		size, start = decode_leb128(record, start)
		statements[#statements + 1] = { field = field, source = source, written_by_change = made, difference_count = steps, encoded_value = sub(record, start, start + size - 1) }
		start = start + size
	end
	return statements
end

function M.encode_record(statements)
	--: is(statements, List(EncodedStatement))
	--: returns(String)
	local parts = {}
	--: is(parts, List(String))
	for _, statement in ipairs(statements) do
		parts[#parts + 1] = encode_leb128(statement.field) .. encode_leb128(statement.source) .. encode_leb128(statement.written_by_change) .. encode_leb128(statement.difference_count) .. encode_leb128(#statement.encoded_value)
		parts[#parts + 1] = statement.encoded_value
	end
	return table.concat(parts)
end

-- Returns the bytes to append to the addresses that a change wrote. previous_object_number: that of the preceding address, 0 for the first
-- one
function M.encode_address(address, previous_object_number)
	--: is(address, StatementAddress)
	--: is(previous_object_number, Number)
	--: returns(String)
	local start = address.object_number ~= previous_object_number and "\0" .. encode_leb128(address.object_number) or ""
	return start .. encode_leb128(address.field + 1) .. encode_leb128(address.source) .. encode_leb128(address.item)
end

-- Calls callback(object_number, field, source, item) for each address, in the order of writing. The same address can occur more than once.
-- Doesn't return a list, because a change can have millions of addresses.
function M.for_each_address(encoded_addresses, callback)
	--: is(encoded_addresses, String)
	--: is(callback, Function({ Number, Number, Number, Number }, {}))
	--: returns()
	local start, object_number = 1, 0
	while start <= #encoded_addresses do
		local field, source, item
		field, start = decode_leb128(encoded_addresses, start)
		if field == 0 then
			object_number, start = decode_leb128(encoded_addresses, start)
		else
			source, start = decode_leb128(encoded_addresses, start)
			item, start = decode_leb128(encoded_addresses, start)
			callback(object_number, field - 1, source, item)
		end
	end
end

-- Returns the length of the common prefix of two texts, or of their common suffix if from_end, but at most max_count.
local function count_common_bytes(a, b, max_count, from_end)
	--: is(a, String); is(b, String)
	--: is(max_count, Number)
	--: is(from_end, Boolean)
	--: returns(Number)
	local common_count = 0
	while common_count + COMPARED_BLOCK_BYTES <= max_count do
		local block_a = from_end and sub(a, #a - common_count - COMPARED_BLOCK_BYTES + 1, #a - common_count) or sub(a, common_count + 1, common_count + COMPARED_BLOCK_BYTES)
		local block_b = from_end and sub(b, #b - common_count - COMPARED_BLOCK_BYTES + 1, #b - common_count) or sub(b, common_count + 1, common_count + COMPARED_BLOCK_BYTES)
		if block_a ~= block_b then break end
		common_count = common_count + COMPARED_BLOCK_BYTES
	end
	if from_end then
		while common_count < max_count and byte(a, #a - common_count) == byte(b, #b - common_count) do common_count = common_count + 1 end
	else
		while common_count < max_count and byte(a, common_count + 1) == byte(b, common_count + 1) do common_count = common_count + 1 end
	end
	return common_count
end

-- Encodes the complete value `old` as its difference from the complete value `new`. Returns nil if that wouldn't save at least half of it,
-- or if one of them isn't text.
function M.encode_difference(old, new)
	--: is(old, String); is(new, String)
	--: returns(Optional(String))
	if #old < MIN_DIFFERENCE_SOURCE_BYTES or sub(old, 1, 1) ~= "s" or sub(new, 1, 1) ~= "s" then return nil end
	local max_common_bytes = math.min(#old, #new)
	local prefix_length = count_common_bytes(old, new, max_common_bytes, false)
	local suffix_length = count_common_bytes(old, new, max_common_bytes - prefix_length, true)
	if #old - prefix_length - suffix_length > #old / 2 then return nil end
	return "d" .. encode_leb128(prefix_length) .. encode_leb128(suffix_length) .. sub(old, prefix_length + 1, #old - suffix_length)
end

function M.is_difference(bytes)
	--: is(bytes, String)
	--: returns(Boolean)
	return sub(bytes, 1, 1) == "d"
end

-- Returns the old value that encode_difference(old, new) was called with.
function M.apply_difference(difference, new)
	--: is(difference, String); is(new, String)
	--: returns(String)
	local prefix_length, suffix_length, next_byte
	prefix_length, next_byte = decode_leb128(difference, 2)
	suffix_length, next_byte = decode_leb128(difference, next_byte)
	return sub(new, 1, prefix_length) .. sub(difference, next_byte) .. sub(new, #new - suffix_length + 1)
end

return M
