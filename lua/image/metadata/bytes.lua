-- Reading numbers and texts from the bytes of a file. Places are counted from 1, as in Lua's strings.
--
--   number(s, at, size, is_little) -> a whole number without a sign. Raises an error if the bytes aren't all there
--   part(s, at, count) -> so many bytes, or an error as above
--   write(value, size, is_little) -> the bytes of a number
--   text(s) -> UTF-8: s itself if it's valid, otherwise s read as Latin-1
--   utf16(s, is_little) -> UTF-8. A byte order mark takes precedence
--   patched(s, patches) -> s with these parts replaced by others of the same length. Where patches overlap, it's undefined which one wins
--   has_data(text) -> whether it contains encoded data, such as a picture in Base64: more than 1000 characters of these alphabets in a row, ignoring line breaks
--   without_data(text) -> the text without such parts
--   inflater(memory) -> inflate(data, most) -> decompressed zlib or gzip data. Raises an error if that is damaged or longer than `most` bytes
local create_inflate = require("inflate")
local json = require("web.json")
local memories = require("bind.memory")
local utf8 = require("unicode.utf8")

local M = {}

--: Patch = { at = Number, bytes = String }
--: Inflate = Function({ String, Number }, { String })

local CUT_OFF = "the data is truncated"

function M.number(s, at, size, is_little)
	--: is(s, String); is(at, Number); is(size, Number); is(is_little, Boolean)
	--: returns(Number)
	if at < 1 or at + size - 1 > #s then error(CUT_OFF, 0) end
	local value = 0
	for i = 0, size - 1 do value = value * 256 + (s:byte(is_little and at + size - 1 - i or at + i) or 0) end
	return value
end

function M.read_byte_range(s, position, count)
	--: is(s, String); is(position, Number); is(count, Number)
	--: returns(String)
	if position < 1 or count < 0 or position + count - 1 > #s then error(CUT_OFF, 0) end
	return s:sub(position, position + count - 1)
end

function M.write(value, size, is_little)
	--: is(value, Number); is(size, Number); is(is_little, Boolean)
	--: returns(String)
	local out = ""
	for _ = 1, size do
		local one = string.char(value % 256)
		out = is_little and out .. one or one .. out
		value = math.floor(value / 256)
	end
	return out
end

function M.text(s)
	--: is(s, String)
	--: returns(String)
	if json.is_utf8(s) then return s end
	return (s:gsub("[\128-\255]", function(one)
		--: is(one, String)
		return utf8.char(one:byte() or 0)
	end))
end

function M.utf16(s, is_little)
	--: is(s, String); is(is_little, Boolean)
	--: returns(String)
	local first, parts, at = s:sub(1, 2), {}, 1 --: is(parts, List(String))
	if first == "\255\254" or first == "\254\255" then is_little, at = first == "\255\254", 3 end
	while at + 1 <= #s do
		local unit = M.number(s, at, 2, is_little)
		at = at + 2
		if unit >= 0xD800 and unit < 0xDC00 and at + 1 <= #s then
			local low = M.number(s, at, 2, is_little)
			if low >= 0xDC00 and low < 0xE000 then
				unit = 0x10000 + (unit - 0xD800) * 1024 + low - 0xDC00
				at = at + 2
			end
		end
		parts[#parts + 1] = utf8.char(unit >= 0xD800 and unit < 0xE000 and 0xFFFD or unit)
	end
	return table.concat(parts)
end

function M.patched(s, patches)
	--: is(s, String); is(patches, List(Patch))
	--: returns(String)
	local sorted, parts, position = {}, {}, 1 --: is(sorted, List(Patch)); is(parts, List(String))
	for i, patch in ipairs(patches) do sorted[i] = patch end
	table.sort(sorted, function(a, b) return a.at < b.at end)
	for _, patch in ipairs(sorted) do
		if patch.at < 1 or patch.at + #patch.bytes - 1 > #s then error(CUT_OFF, 0) end
		local bytes = patch.bytes
		if patch.at < position then bytes = bytes:sub(position - patch.at + 1) else
			parts[#parts + 1] = s:sub(position, patch.at - 1)
			position = patch.at
		end
		parts[#parts + 1] = bytes
		position = position + #bytes
	end
	parts[#parts + 1] = s:sub(position)
	return table.concat(parts)
end

-- The pattern matches Base64, base64url and hexadecimal, with line breaks and "/" optionally escaped as in JSON.
local LONG = 1000

function M.without_data(text)
	--: is(text, String)
	--: returns(String)
	if #text <= LONG then return text end
	return (text:gsub("[%w+/=_%-\\\r\n]+", function(run)
		--: is(run, String)
		if #run <= LONG or #run:gsub("[\\\r\n]", "") <= LONG then return run end
		-- A backslash at the end escapes the next character.
		return run:match("\\+$") or ""
	end))
end
function M.has_data(text)
	--: is(text, String)
	--: returns(Boolean)
	return M.without_data(text) ~= text
end

function M.inflater(memory)
	--: is(memory, memories.Memory)
	--: returns(Inflate)
	local new = create_inflate(memory).create_decoder
	local function inflate(data, most)
		--: is(data, String); is(most, Number)
		local decoder, parts, size = new(), {}, 0 --: is(parts, List(String))
		local ok, error_message = decoder:push(data, function(part)
			size = size + #part
			if size > most then error("it's larger than " .. math.floor(most / 2 ^ 20) .. " MiB after decompression", 0) end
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
