-- JSON (RFC 8259) from strangers, and to them. Stricter than most: no field twice, nothing deeper than DEEPEST, only
-- finite numbers, and only texts that are valid UTF-8, so that a browser and this program can't understand something
-- differently.
--
--   json.read(text) -> value, or nil and why not. A text, a number or a boolean is itself; the others are tables that
--     say which they are, as an empty list and an empty object would be the same: { is = "null" }, { is = "list", items },
--     { is = "object", fields }. text has to be valid UTF-8 already.
--     json.read(text, deepest, pause): deepest: how deep it may be instead of DEEPEST, for what isn't from strangers alone. pause: called between values, as in_pieces has it
--   json.read_in_order(text, deepest): the same, where each object also has `order`: the names of its fields as they come in the text
--   json.read_at(text, at, deepest): the value that begins at this byte, and the first byte after it, for who goes through a long text themselves. The third is why there's no value
--   json.text(s), json.number(n): as JSON; an error if it can't be
--   json.any_text(s): also of what isn't UTF-8, such as the name of a file: each byte that isn't is half of a pair, U+DC00 and the byte, as Python does it (PEP 383)
--   json.read_any(text): json.read, which also reads that
--   json.write(value): the same for any value, with the fields of an object in the order of their names
--   json.write_any(value): json.write, for texts of any bytes; json.read_any reads it
--   json.is_utf8(s)
local utf8 = require("unicode.utf8")

local M = {}

local byte, floor = string.byte, math.floor

local DEEPEST = 32
local HUGE = math.huge

--: Null = { is = "null" }
--: Items = { is = "list", items = List(Json) }
--: Object = { is = "object", fields = Map(String, Json), order = Optional(List(String)) }
--: Table = OneOf(Null, Items, Object)
--: Json = OneOf(String, Number, Boolean, Table)

function M.is_utf8(s)
	--: is(s, String)
	local i, n = s:find("[\128-\255]") or #s + 1, #s
	while i <= n do
		local b = byte(s, i) or 0
		if b < 0x80 then
			i = s:find("[\128-\255]", i) or n + 1
		else
			-- What the second byte may be keeps out what is written longer than it has to be, halves of pairs and what is
			-- above U+10FFFF (The Unicode Standard, table 3-7).
			local more, low, high = 0, 0x80, 0xBF
			if b >= 0xC2 and b <= 0xDF then more = 1
			elseif b >= 0xE0 and b <= 0xEF then more, low, high = 2, b == 0xE0 and 0xA0 or 0x80, b == 0xED and 0x9F or 0xBF
			elseif b >= 0xF0 and b <= 0xF4 then more, low, high = 3, b == 0xF0 and 0x90 or 0x80, b == 0xF4 and 0x8F or 0xBF
			else return false end
			for k = 1, more do
				local c = byte(s, i + k)
				if not c or c < low or c > high then return false end
				low, high = 0x80, 0xBF
			end
			i = i + more + 1
		end
	end
	return true
end

local ESCAPES = { ['"'] = '"', ["\\"] = "\\", ["/"] = "/", b = "\b", f = "\f", n = "\n", r = "\r", t = "\t" }
--: is(ESCAPES, Map(String, String))

local function skip(text, at)
	--: is(text, String)
	--: is(at, Number)
	return text:find("[^ \t\r\n]", at) or #text + 1
end

local function hex(text, at)
	--: is(text, String)
	--: is(at, Number)
	local digits = text:match("^%x%x%x%x", at)
	return digits and tonumber(digits, 16) or error("a \\u without its four digits", 0)
end

-- Each gives the value that starts at `at`, and where it ends.
-- is_any: also what any_text writes for bytes that aren't UTF-8
local function read_string(text, at, is_any)
	--: is(is_any, Boolean)
	--: is(text, String)
	--: is(at, Number)
	local parts, from = {}, at + 1
	--: is(parts, List(String))
	while true do
		local stop = text:find('["\\%z\1-\31]', from)
		if not stop then error("a text without an end", 0) end
		local mark = text:sub(stop, stop)
		if mark ~= '"' and mark ~= "\\" then error("a control character in a text", 0) end
		parts[#parts + 1] = text:sub(from, stop - 1)
		if mark == '"' then return table.concat(parts), stop + 1 end
		local letter = text:sub(stop + 1, stop + 1)
		if letter == "u" then
			local code = hex(text, stop + 2)
			from = stop + 6
			if is_any and code >= 0xDC80 and code <= 0xDCFF then
				parts[#parts + 1], code = string.char(code - 0xDC00), -1
			elseif code >= 0xD800 and code < 0xE000 then
				local second = code < 0xDC00 and text:sub(from, from + 1) == "\\u" and hex(text, from + 2) or 0
				if second < 0xDC00 or second >= 0xE000 then error("half of a pair", 0) end
				code, from = 0x10000 + (code - 0xD800) * 0x400 + (second - 0xDC00), from + 6
			end
			if code >= 0 then parts[#parts + 1] = utf8.char(code) end
		else
			parts[#parts + 1], from = ESCAPES[letter] or error("an unknown escape", 0), stop + 2
		end
	end
end
--: is_function(read_string, { String, Number, Boolean }, { String, Number })

local function read_number(text, at)
	--: is(text, String)
	--: is(at, Number)
	local _, stop = text:find("^%-?0", at)
	if not stop then _, stop = text:find("^%-?[1-9]%d*", at) end
	if not stop then error("not a value", 0) end
	local _, fraction = text:find("^%.%d+", stop + 1)
	stop = fraction or stop
	local _, exponent = text:find("^[eE][+-]?%d+", stop + 1)
	stop = exponent or stop
	local n = tonumber(text:sub(at, stop)) or HUGE
	if n == HUGE or n == -HUGE then error("a number that is too large", 0) end
	return n == 0 and 0 or n, stop + 1
end
--: is_function(read_number, { String, Number }, { Number, Number })

-- pause: called between values, as in_pieces has it.
--: How = { is_any = Boolean, keeps_order = Boolean, pause = Optional(Function({}, {})) }
local USUAL, ANY, IN_ORDER = { is_any = false, keeps_order = false, pause = nil }, { is_any = true, keeps_order = false, pause = nil }, { is_any = false, keeps_order = true, pause = nil }
--: is(USUAL, How); is(ANY, How); is(IN_ORDER, How)

local read_value
local function read_list(text, at, depth, how)
	--: is(how, How)
	--: is(text, String)
	--: is(at, Number)
	--: is(depth, Number)
	local items = {}
	--: is(items, List(Json))
	at = skip(text, at + 1)
	if byte(text, at) == 93 then return { is = "list", items = items }, at + 1 end
	while true do
		local item, after = read_value(text, at, depth, how)
		items[#items + 1] = item
		after = skip(text, after)
		local mark = byte(text, after)
		if mark == 93 then return { is = "list", items = items }, after + 1 end
		if mark ~= 44 then error("a list without an end", 0) end
		at = after + 1
	end
end
--: is_function(read_list, { String, Number, Number, How }, { Items, Number })

local function read_object(text, at, depth, how)
	--: is(how, How)
	--: is(text, String)
	--: is(at, Number)
	--: is(depth, Number)
	local fields = {}
	--: is(fields, Map(String, Json))
	local order = how.keeps_order and {} or nil --: is(order, Optional(List(String)))
	at = skip(text, at + 1)
	if byte(text, at) == 125 then return { is = "object", fields = fields, order = order }, at + 1 end
	while true do
		at = skip(text, at)
		if byte(text, at) ~= 34 then error("a field without a name", 0) end
		local name, colon = read_string(text, at, how.is_any)
		colon = skip(text, colon)
		if byte(text, colon) ~= 58 then error("a field without a value", 0) end
		if fields[name] ~= nil then error("a field twice", 0) end
		local value, after = read_value(text, colon + 1, depth, how)
		fields[name] = value
		if order then order[#order + 1] = name end
		after = skip(text, after)
		local mark = byte(text, after)
		if mark == 125 then return { is = "object", fields = fields, order = order }, after + 1 end
		if mark ~= 44 then error("an object without an end", 0) end
		at = after + 1
	end
end
--: is_function(read_object, { String, Number, Number, How }, { Object, Number })

local WORDS = { { "true", true }, { "false", false }, { "null", { is = "null" } } }
--: is(WORDS, List({ String, Json }))

function read_value(text, at, depth, how)
	--: is(how, How)
	--: is(text, String)
	--: is(at, Number)
	--: is(depth, Number)
	at = skip(text, at)
	local first = byte(text, at)
	if first == 34 then return read_string(text, at, how.is_any) end
	if first == 91 or first == 123 then
		local pause = how.pause
		if pause then pause() end
		if depth >= DEEPEST then error("too deep", 0) end
		if first == 91 then return read_list(text, at, depth + 1, how) end
		return read_object(text, at, depth + 1, how)
	end
	for _, word in ipairs(WORDS) do
		if text:sub(at, at + #word[1] - 1) == word[1] then return word[2], at + #word[1] end
	end
	return read_number(text, at)
end
--: is_function(read_value, { String, Number, Number, How }, { Json, Number })

local function read(text, deepest, how)
	--: is(text, String)
	--: is(deepest, Optional(Number))
	--: is(how, How)
	return attempt(function()
		local value, after = read_value(text, 1, DEEPEST - (deepest or DEEPEST), how)
		if skip(text, after) <= #text then error("more after the value", 0) end
		-- attempt takes false for a result like any other.
		return value
	end)
end
--: is_function(read, { String, Optional(Number), How }, { Optional(Json), Optional(String) })
function M.read(text, deepest, pause)
	--: is(text, String); is(deepest, Optional(Number)); is(pause, Optional(Function({}, {})))
	return read(text, deepest, pause and { is_any = false, keeps_order = false, pause = pause } or USUAL)
end
--: is_function(M.read, { String, Optional(Number), Optional(Function({}, {})) }, { Optional(Json), Optional(String) })
function M.read_at(text, at, deepest)
	--: is(text, String); is(at, Number); is(deepest, Optional(Number))
	local after = at
	local value, why = attempt(function()
		local own, stop = read_value(text, at, DEEPEST - (deepest or DEEPEST), USUAL)
		after = stop
		return own
	end)
	if value == nil then return nil, after, why end
	return value, after, nil
end
--: is_function(M.read_at, { String, Number, Optional(Number) }, { Optional(Json), Number, Optional(String) })
function M.read_any(text) return read(text, nil, ANY) end
--: is_function(M.read_any, { String }, { Optional(Json), Optional(String) })
function M.read_in_order(text, deepest)
	--: is(text, String); is(deepest, Optional(Number))
	return read(text, deepest, IN_ORDER)
end
--: is_function(M.read_in_order, { String, Optional(Number) }, { Optional(Json), Optional(String) })

local ESCAPED = { ['"'] = '\\"', ["\\"] = "\\\\" } --: is(ESCAPED, Map(String, String))
for i = 0, 31 do ESCAPED[string.char(i)] = ("\\u%04x"):format(i) end

function M.text(s)
	--: is(s, String)
	if not M.is_utf8(s) then error("a text that isn't valid UTF-8", 0) end
	return '"' .. s:gsub('["\\%z\1-\31]', ESCAPED) .. '"'
end
--: is_function(M.text, { String }, { String })

function M.any_text(s)
	--: is(s, String)
	if M.is_utf8(s) then return M.text(s) end
	local parts, i = {}, 1
	--: is(parts, List(String))
	while i <= #s do
		local ascii = s:match("^[%z\1-\127]+", i)
		if ascii then
			parts[#parts + 1] = M.text(ascii):sub(2, -2)
			i = i + #ascii
		else
			local char = nil --: is(char, Optional(String))
			for count = 2, 4 do
				local some = s:sub(i, i + count - 1)
				if not char and #some == count and M.is_utf8(some) then char = some end
			end
			parts[#parts + 1] = char or ("\\udc%02x"):format(byte(s, i) or 0)
			i = i + (char and #char or 1)
		end
	end
	return '"' .. table.concat(parts) .. '"'
end
--: is_function(M.any_text, { String }, { String })

function M.number(n)
	--: is(n, Number)
	if n ~= n or n == HUGE or n == -HUGE then error("a number that isn't finite", 0) end
	if n == floor(n) and n > -2 ^ 53 and n < 2 ^ 53 then return ("%d"):format(n) end
	-- As few digits as give the same number again, so that 50.12 doesn't become 50.119999999999997.
	local short = ("%.15g"):format(n)
	return tonumber(short) == n and short or ("%.17g"):format(n)
end

local function write(value, write_text)
	--: is(value, Json)
	--: is(write_text, Function({ String }, { String }))
	if type(value) == "string" then return write_text(value) end
	if type(value) == "number" then return M.number(value) end
	if type(value) == "boolean" then return value and "true" or "false" end
	if value.is == "null" then return "null" end
	local parts = {}
	--: is(parts, List(String))
	if value.is == "list" then
		for _, item in ipairs(value.items) do parts[#parts + 1] = write(item, write_text) end
		return "[" .. table.concat(parts, ",") .. "]"
	end
	local names = {}
	--: is(names, List(String))
	for name in pairs(value.fields) do names[#names + 1] = name end
	table.sort(names)
	for _, name in ipairs(names) do
		local item = value.fields[name]
		if item ~= nil then parts[#parts + 1] = write_text(name) .. ":" .. write(item, write_text) end
	end
	return "{" .. table.concat(parts, ",") .. "}"
end
--: is_function(write, { Json, Function({ String }, { String }) }, { String })
function M.write(value) return write(value, M.text) end
--: is_function(M.write, { Json }, { String })
function M.write_any(value) return write(value, M.any_text) end
--: is_function(M.write_any, { Json }, { String })

return M
