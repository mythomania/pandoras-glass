-- Reading numbers and texts from the bytes of a file. Places are counted from 1, as in Lua's strings.
--
--   number(s, at, size, is_little) -> a whole number without a sign. Raises an error if the bytes aren't all there
--   part(s, at, count) -> so many bytes, or an error as above
--   write(value, size, is_little) -> the bytes of a number
--   text(s) -> UTF-8: s itself if it's valid, otherwise s read as Latin-1
--   utf16(s, is_little) -> UTF-8. A byte order mark takes precedence
--   patched(s, patches) -> s with these parts replaced by others of the same length. Where patches overlap, it's undefined which one wins
--   has_data(text) -> whether something in it can't be meant for people, but is data written as text, such as a picture in Base64: more than 1000 letters, digits and signs in a row, not counting line breaks
--   without_data(text) -> the text without such parts
--   inflater(memory) -> inflate(data, most) -> decompressed zlib or gzip data. Raises an error if that is damaged or longer than `most` bytes
local inflates = require("inflate")
local json = require("web.json")
local memories = require("bind.memory")
local utf8 = require("unicode.utf8")

local M = {}

--: Patch = { at = Number, bytes = String }
--: Inflate = Function({ String, Number }, { String })

local CUT_OFF = "the data ends too early"

function M.number(s, at, size, is_little)
	--: is(s, String); is(at, Number); is(size, Number); is(is_little, Boolean)
	if at < 1 or at + size - 1 > #s then error(CUT_OFF, 0) end
	local value = 0
	for i = 0, size - 1 do value = value * 256 + (s:byte(is_little and at + size - 1 - i or at + i) or 0) end
	return value
end
--: is_function(M.number, { String, Number, Number, Boolean }, { Number })

function M.part(s, at, count)
	--: is(s, String); is(at, Number); is(count, Number)
	if at < 1 or count < 0 or at + count - 1 > #s then error(CUT_OFF, 0) end
	return s:sub(at, at + count - 1)
end
--: is_function(M.part, { String, Number, Number }, { String })

function M.write(value, size, is_little)
	--: is(value, Number); is(size, Number); is(is_little, Boolean)
	local out = ""
	for _ = 1, size do
		local one = string.char(value % 256)
		out = is_little and out .. one or one .. out
		value = math.floor(value / 256)
	end
	return out
end
--: is_function(M.write, { Number, Number, Boolean }, { String })

function M.text(s)
	--: is(s, String)
	if json.is_utf8(s) then return s end
	return (s:gsub("[\128-\255]", function(one)
		--: is(one, String)
		return utf8.char(one:byte() or 0)
	end))
end
--: is_function(M.text, { String }, { String })

function M.utf16(s, is_little)
	--: is(s, String); is(is_little, Boolean)
	local first, out, at = s:sub(1, 2), {}, 1 --: is(out, List(String))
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
		out[#out + 1] = utf8.char(unit >= 0xD800 and unit < 0xE000 and 0xFFFD or unit)
	end
	return table.concat(out)
end
--: is_function(M.utf16, { String, Boolean }, { String })

function M.patched(s, patches)
	--: is(s, String); is(patches, List(Patch))
	local sorted, out, at = {}, {}, 1 --: is(sorted, List(Patch)); is(out, List(String))
	for i, one in ipairs(patches) do sorted[i] = one end
	table.sort(sorted, function(a, b) return a.at < b.at end)
	for _, one in ipairs(sorted) do
		if one.at < 1 or one.at + #one.bytes - 1 > #s then error(CUT_OFF, 0) end
		local bytes = one.bytes
		if one.at < at then bytes = bytes:sub(at - one.at + 1) else
			out[#out + 1] = s:sub(at, one.at - 1)
			at = one.at
		end
		out[#out + 1] = bytes
		at = at + #bytes
	end
	out[#out + 1] = s:sub(at)
	return table.concat(out)
end
--: is_function(M.patched, { String, List(Patch) }, { String })

-- Letters that Base64, its form for addresses, and hexadecimal digits use. In JSON and XML, line breaks can be escaped, and so can "/".
local LONG = 1000

function M.without_data(text)
	--: is(text, String)
	if #text <= LONG then return text end
	return (text:gsub("[%w+/=_%-\\\r\n]+", function(run)
		--: is(run, String)
		if #run <= LONG or #run:gsub("[\\\r\n]", "") <= LONG then return run end
		-- What is escaped at its end belongs to what follows.
		return run:match("\\+$") or ""
	end))
end
--: is_function(M.without_data, { String }, { String })
function M.has_data(text)
	--: is(text, String)
	return M.without_data(text) ~= text
end
--: is_function(M.has_data, { String }, { Boolean })

function M.inflater(memory)
	--: is(memory, memories.Memory)
	local new = inflates(memory).decoder
	local function inflate(data, most)
		--: is(data, String); is(most, Number)
		local decoder, out, size = new(), {}, 0 --: is(out, List(String))
		local ok, why = decoder:push(data, function(part)
			size = size + #part
			if size > most then error("it's larger than " .. math.floor(most / 2 ^ 20) .. " MB after decompression", 0) end
			out[#out + 1] = part
		end)
		if ok then ok, why = decoder:finish() end
		if not ok then error(why or "it can't be decompressed", 0) end
		return table.concat(out)
	end
	--: is(inflate, Inflate)
	return inflate
end
--: is_function(M.inflater, { memories.Memory }, { Inflate })

return M
