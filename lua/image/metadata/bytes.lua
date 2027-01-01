-- Reads and writes the numbers and texts of binary file formats. Positions are counted from 1, as in Lua strings.
local create_inflate = require("inflate")
local json = require("web.json")
local memories = require("bind.memory")
local utf8 = require("unicode.utf8")

local M = {}

--: BytePatch = { start_position = Number, replacement_bytes = String }
--: Inflate = Function({ String, Number }, { String })

local TRUNCATED_DATA_ERROR = "the data is truncated"

-- read_unsigned_integer(s, position, byte_count, is_little_endian): Returns an unsigned integer. Raises an error if not all of its bytes
-- exist.
function M.read_unsigned_integer(s, position, byte_count, is_little_endian)
	--: is(s, String); is(position, Number); is(byte_count, Number); is(is_little_endian, Boolean)
	--: returns(Number)
	if position < 1 or position + byte_count - 1 > #s then error(TRUNCATED_DATA_ERROR, 0) end
	local value = 0
	for i = 0, byte_count - 1 do value = value * 256 + (s:byte(is_little_endian and position + byte_count - 1 - i or position + i) or 0) end
	return value
end

-- read_byte_range(s, position, count): Returns `count` bytes. Raises an error if not all of them exist.
function M.read_byte_range(s, position, count)
	--: is(s, String); is(position, Number); is(count, Number)
	--: returns(String)
	if position < 1 or count < 0 or position + count - 1 > #s then error(TRUNCATED_DATA_ERROR, 0) end
	return s:sub(position, position + count - 1)
end

-- bytes_from_unsigned_integer(value, byte_count, is_little_endian): Returns the bytes of an unsigned integer.
function M.bytes_from_unsigned_integer(value, byte_count, is_little_endian)
	--: is(value, Number); is(byte_count, Number); is(is_little_endian, Boolean)
	--: returns(String)
	local encoded = ""
	for _ = 1, byte_count do
		local byte = string.char(value % 256)
		encoded = is_little_endian and encoded .. byte or byte .. encoded
		value = math.floor(value / 256)
	end
	return encoded
end

-- utf8_from_utf8_or_latin1(s): Returns `s` if it's valid UTF-8. Otherwise decodes it as Latin-1.
function M.utf8_from_utf8_or_latin1(s)
	--: is(s, String)
	--: returns(String)
	if json.is_utf8(s) then return s end
	return (s:gsub("[\128-\255]", function(byte)
		--: is(byte, String)
		return utf8.encode_code_point(byte:byte() or 0)
	end))
end

-- utf8_from_utf16(s, is_little_endian): Converts UTF-16 to UTF-8. A byte order mark takes precedence over is_little_endian.
function M.utf8_from_utf16(s, is_little_endian)
	--: is(s, String); is(is_little_endian, Boolean)
	--: returns(String)
	local first_two_bytes, parts, position = s:sub(1, 2), {}, 1 --: is(parts, List(String))
	if first_two_bytes == "\255\254" or first_two_bytes == "\254\255" then is_little_endian, position = first_two_bytes == "\255\254", 3 end
	while position + 1 <= #s do
		local unit = M.read_unsigned_integer(s, position, 2, is_little_endian)
		position = position + 2
		if unit >= 0xD800 and unit < 0xDC00 and position + 1 <= #s then
			local low = M.read_unsigned_integer(s, position, 2, is_little_endian)
			if low >= 0xDC00 and low < 0xE000 then
				unit = 0x10000 + (unit - 0xD800) * 1024 + low - 0xDC00
				position = position + 2
			end
		end
		parts[#parts + 1] = utf8.encode_code_point(unit >= 0xD800 and unit < 0xE000 and 0xFFFD or unit)
	end
	return table.concat(parts)
end

-- apply_patches(s, patches): Returns `s` with each range of bytes replaced by others of the same length. If patches overlap, it's undefined
-- which one wins.
function M.apply_patches(s, patches)
	--: is(s, String); is(patches, List(BytePatch))
	--: returns(String)
	local sorted, parts, position = {}, {}, 1 --: is(sorted, List(BytePatch)); is(parts, List(String))
	for i, patch in ipairs(patches) do sorted[i] = patch end
	table.sort(sorted, function(a, b) return a.start_position < b.start_position end)
	for _, patch in ipairs(sorted) do
		if patch.start_position < 1 or patch.start_position + #patch.replacement_bytes - 1 > #s then error(TRUNCATED_DATA_ERROR, 0) end
		local bytes = patch.replacement_bytes
		if patch.start_position < position then bytes = bytes:sub(position - patch.start_position + 1) else
			parts[#parts + 1] = s:sub(position, patch.start_position - 1)
			position = patch.start_position
		end
		parts[#parts + 1] = bytes
		position = position + #bytes
	end
	parts[#parts + 1] = s:sub(position)
	return table.concat(parts)
end

-- The pattern matches Base64, base64url and hexadecimal, with line breaks and "/" optionally escaped as in JSON.
local MAX_PLAIN_RUN_LENGTH = 1000

-- remove_encoded_data(text): Returns the text without encoded data, such as an image in Base64.
-- Encoded data is a run of more than 1000 characters of Base64, base64url or hexadecimal digits. Line breaks and "/" can be escaped as in
-- JSON.
function M.remove_encoded_data(text)
	--: is(text, String)
	--: returns(String)
	if #text <= MAX_PLAIN_RUN_LENGTH then return text end
	return (text:gsub("[%w+/=_%-\\\r\n]+", function(run)
		--: is(run, String)
		if #run <= MAX_PLAIN_RUN_LENGTH or #run:gsub("[\\\r\n]", "") <= MAX_PLAIN_RUN_LENGTH then return run end
		-- A backslash at the end escapes the next character.
		return run:match("\\+$") or ""
	end))
end
-- has_encoded_data(text): Returns whether the text contains encoded data as remove_encoded_data defines it.
function M.has_encoded_data(text)
	--: is(text, String)
	--: returns(Boolean)
	return M.remove_encoded_data(text) ~= text
end

-- create_inflate_function(memory): Returns inflate(data, max_byte_count), which decompresses zlib and gzip data.
-- inflate raises an error if the data is damaged, or longer than max_byte_count when decompressed.
function M.create_inflate_function(memory)
	--: is(memory, memories.Memory)
	--: returns(Inflate)
	local create_decoder = create_inflate(memory).create_decoder
	local function inflate(data, max_byte_count)
		--: is(data, String); is(max_byte_count, Number)
		local decoder, parts, size = create_decoder(), {}, 0 --: is(parts, List(String))
		local ok, error_message = decoder:push(data, function(part)
			size = size + #part
			if size > max_byte_count then error("it's larger than " .. math.floor(max_byte_count / 2 ^ 20) .. " MiB after decompression", 0) end
			parts[#parts + 1] = part
		end)
		if ok then ok, error_message = decoder:finish() end
		if not ok then error(error_message or "it can't be decompressed", 0) end
		return table.concat(parts)
	end
	--: is(inflate, Inflate)
	return inflate
end

return M
