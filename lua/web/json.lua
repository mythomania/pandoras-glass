-- Parses and serializes JSON (RFC 8259), including untrusted input. Stricter than most parsers, so that a browser and this program can't
-- interpret the same text differently: rejects duplicate field names, values nested deeper than MAX_DEPTH and numbers that aren't finite.
-- In a page, page/web/json.js replaces this file.
local utf8 = require("unicode.utf8")

local M = {}

local byte, floor = string.byte, math.floor

local MAX_DEPTH = 32
local HUGE = math.huge

-- Strings, numbers and booleans are plain Lua values. The other values are tables with a discriminator, because an empty list and an empty
-- object would be the same Lua table.
--: JsonNull = { discriminator = "null" }
--: JsonArray = { discriminator = "list", items = List(Json) }
-- field_order: The order in which serializing writes the fields, set by parse_with_field_order and by codecs (web.codec), as the hash in the address
-- of an object is that of its text. Fields that aren't in it follow, sorted by name, as do all fields without it.
-- cached_surrogateescape_json_text: Of an object that has already been serialized, the result of serialize_surrogateescape, which writes it instead of
-- serializing the object again. Nothing in the object may change after it's set.
--: JsonObject = { discriminator = "object", fields = Map(String, Json), field_order = Optional(List(String)), cached_surrogateescape_json_text = Optional(String) }
--: JsonTableValue = OneOf(JsonNull, JsonArray, JsonObject)
--: Json = OneOf(String, Number, Boolean, JsonTableValue)

-- Returns whether the text is valid UTF-8.
function M.is_utf8(text)
	--: is(text, String)
	--: returns(Boolean)
	local position, length = text:find("[\128-\255]") or #text + 1, #text
	while position <= length do
		local first_byte = byte(text, position) or 0
		if first_byte < 0x80 then
			position = text:find("[\128-\255]", position) or length + 1
		else
			-- The range of the second byte excludes overlong encodings, surrogates and code points above U+10FFFF (The Unicode
			-- Standard, table 3-7).
			local continuation_count, low, high = 0, 0x80, 0xBF
			if first_byte >= 0xC2 and first_byte <= 0xDF then continuation_count = 1
			elseif first_byte >= 0xE0 and first_byte <= 0xEF then continuation_count, low, high = 2, first_byte == 0xE0 and 0xA0 or 0x80, first_byte == 0xED and 0x9F or 0xBF
			elseif first_byte >= 0xF0 and first_byte <= 0xF4 then continuation_count, low, high = 3, first_byte == 0xF0 and 0x90 or 0x80, first_byte == 0xF4 and 0x8F or 0xBF
			else return false end
			for index = 1, continuation_count do
				local continuation_byte = byte(text, position + index)
				if not continuation_byte or continuation_byte < low or continuation_byte > high then return false end
				low, high = 0x80, 0xBF
			end
			position = position + continuation_count + 1
		end
	end
	return true
end

local CHARACTERS_BY_ESCAPE = { ['"'] = '"', ["\\"] = "\\", ["/"] = "/", b = "\b", f = "\f", n = "\n", r = "\r", t = "\t" }
--: is(CHARACTERS_BY_ESCAPE, Map(String, String))

local function skip_whitespace(text, position)
	--: is(text, String)
	--: is(position, Number)
	--: returns(Number)
	return text:find("[^ \t\r\n]", position) or #text + 1
end

local function parse_hex_escape(text, position)
	--: is(text, String)
	--: is(position, Number)
	--: returns(Number)
	local digits = text:match("^%x%x%x%x", position)
	return digits and tonumber(digits, 16) or error("a \\u without its four digits", 0)
end

-- This and the other local parse functions return the value that starts at `position`, and the position after it.
-- allows_escaped_bytes: Accept the escapes that serialize_surrogateescape_text writes for bytes that aren't valid UTF-8.
local function parse_string(text, position, allows_escaped_bytes)
	--: is(allows_escaped_bytes, Boolean)
	--: is(text, String)
	--: is(position, Number)
	--: returns(String, Number)
	local parts, part_position = {}, position + 1
	--: is(parts, List(String))
	while true do
		local special_position = text:find('["\\%z\1-\31]', part_position)
		if not special_position then error("a text without an end", 0) end
		local special_character = text:sub(special_position, special_position)
		if special_character ~= '"' and special_character ~= "\\" then error("a control character in a text", 0) end
		parts[#parts + 1] = text:sub(part_position, special_position - 1)
		if special_character == '"' then return table.concat(parts), special_position + 1 end
		local escape_character = text:sub(special_position + 1, special_position + 1)
		if escape_character == "u" then
			local code_point = parse_hex_escape(text, special_position + 2)
			part_position = special_position + 6
			if allows_escaped_bytes and code_point >= 0xDC80 and code_point <= 0xDCFF then
				parts[#parts + 1], code_point = string.char(code_point - 0xDC00), -1
			elseif code_point >= 0xD800 and code_point < 0xE000 then
				local low_surrogate = code_point < 0xDC00 and text:sub(part_position, part_position + 1) == "\\u" and parse_hex_escape(text, part_position + 2) or 0
				if low_surrogate < 0xDC00 or low_surrogate >= 0xE000 then error("half of a pair", 0) end
				code_point, part_position = 0x10000 + (code_point - 0xD800) * 0x400 + (low_surrogate - 0xDC00), part_position + 6
			end
			if code_point >= 0 then parts[#parts + 1] = utf8.encode_code_point(code_point) end
		else
			parts[#parts + 1], part_position = CHARACTERS_BY_ESCAPE[escape_character] or error("an unknown escape", 0), special_position + 2
		end
	end
end

local function parse_number(text, position)
	--: is(text, String)
	--: is(position, Number)
	--: returns(Number, Number)
	local _, end_position = text:find("^%-?0", position)
	if not end_position then _, end_position = text:find("^%-?[1-9]%d*", position) end
	if not end_position then error("not a value", 0) end
	local _, fraction_end_position = text:find("^%.%d+", end_position + 1)
	end_position = fraction_end_position or end_position
	local _, exponent_end_position = text:find("^[eE][+-]?%d+", end_position + 1)
	end_position = exponent_end_position or end_position
	local number = tonumber(text:sub(position, end_position)) or HUGE
	if number == HUGE or number == -HUGE then error("a number that is too large", 0) end
	return number == 0 and 0 or number, end_position + 1
end

-- on_nested_value: Called before each list and object. The body of a create_step_function can pause there.
--: JsonParseOptions = { allows_escaped_bytes = Boolean, preserves_order = Boolean, on_nested_value = Optional(Function({}, {})) }
local DEFAULT_OPTIONS, ESCAPED_BYTES_OPTIONS, ORDERED_OPTIONS = { allows_escaped_bytes = false, preserves_order = false, on_nested_value = nil }, { allows_escaped_bytes = true, preserves_order = false, on_nested_value = nil }, { allows_escaped_bytes = false, preserves_order = true, on_nested_value = nil }
--: is(DEFAULT_OPTIONS, JsonParseOptions); is(ESCAPED_BYTES_OPTIONS, JsonParseOptions); is(ORDERED_OPTIONS, JsonParseOptions)

local parse_value
local function parse_array(text, position, depth, options)
	--: is(options, JsonParseOptions)
	--: is(text, String)
	--: is(position, Number)
	--: is(depth, Number)
	--: returns(JsonArray, Number)
	local items = {}
	--: is(items, List(Json))
	position = skip_whitespace(text, position + 1)
	if byte(text, position) == 93 then return { discriminator = "list", items = items }, position + 1 end
	while true do
		local item, next_position = parse_value(text, position, depth, options)
		items[#items + 1] = item
		next_position = skip_whitespace(text, next_position)
		local separator_byte = byte(text, next_position)
		if separator_byte == 93 then return { discriminator = "list", items = items }, next_position + 1 end
		if separator_byte ~= 44 then error("a list without an end", 0) end
		position = next_position + 1
	end
end

local function parse_object(text, position, depth, options)
	--: is(options, JsonParseOptions)
	--: is(text, String)
	--: is(position, Number)
	--: is(depth, Number)
	--: returns(JsonObject, Number)
	local fields = {}
	--: is(fields, Map(String, Json))
	local field_order = options.preserves_order and {} or nil --: is(field_order, Optional(List(String)))
	position = skip_whitespace(text, position + 1)
	if byte(text, position) == 125 then return { discriminator = "object", fields = fields, field_order = field_order }, position + 1 end
	while true do
		position = skip_whitespace(text, position)
		if byte(text, position) ~= 34 then error("a field without a name", 0) end
		local name, colon_position = parse_string(text, position, options.allows_escaped_bytes)
		colon_position = skip_whitespace(text, colon_position)
		if byte(text, colon_position) ~= 58 then error("a field without a value", 0) end
		if fields[name] ~= nil then error("a field twice", 0) end
		local value, next_position = parse_value(text, colon_position + 1, depth, options)
		fields[name] = value
		if field_order then field_order[#field_order + 1] = name end
		next_position = skip_whitespace(text, next_position)
		local separator_byte = byte(text, next_position)
		if separator_byte == 125 then return { discriminator = "object", fields = fields, field_order = field_order }, next_position + 1 end
		if separator_byte ~= 44 then error("an object without an end", 0) end
		position = next_position + 1
	end
end

local LITERALS = { { "true", true }, { "false", false }, { "null", { discriminator = "null" } } }
--: is(LITERALS, List({ String, Json }))

function parse_value(text, position, depth, options)
	--: is(options, JsonParseOptions)
	--: is(text, String)
	--: is(position, Number)
	--: is(depth, Number)
	--: returns(Json, Number)
	position = skip_whitespace(text, position)
	local first_byte = byte(text, position)
	if first_byte == 34 then return parse_string(text, position, options.allows_escaped_bytes) end
	if first_byte == 91 or first_byte == 123 then
		local on_nested_value = options.on_nested_value
		if on_nested_value then on_nested_value() end
		if depth >= MAX_DEPTH then error("too deep", 0) end
		if first_byte == 91 then return parse_array(text, position, depth + 1, options) end
		return parse_object(text, position, depth + 1, options)
	end
	for _, literal in ipairs(LITERALS) do
		if text:sub(position, position + #literal[1] - 1) == literal[1] then return literal[2], position + #literal[1] end
	end
	return parse_number(text, position)
end

local function parse_document(text, max_depth, options)
	--: is(text, String)
	--: is(max_depth, Optional(Number))
	--: is(options, JsonParseOptions)
	--: returns(Optional(Json), Optional(String))
	local is_success, value_or_error_message = pcall(function()
		local value, next_position = parse_value(text, 1, MAX_DEPTH - (max_depth or MAX_DEPTH), options)
		if skip_whitespace(text, next_position) <= #text then error("more after the value", 0) end
		return value
	end)
	if not is_success then return nil, value_or_error_message end
	return value_or_error_message, nil
end
-- Parses a complete JSON text, which must be valid UTF-8. Returns nil and an error message on failure.
-- max_depth: Replaces MAX_DEPTH, for input that doesn't come only from untrusted sources.
-- on_nested_value: See JsonParseOptions.
function M.parse(text, max_depth, on_nested_value)
	--: is(text, String); is(max_depth, Optional(Number)); is(on_nested_value, Optional(Function({}, {})))
	--: returns(Optional(Json), Optional(String))
	return parse_document(text, max_depth, on_nested_value and { allows_escaped_bytes = false, preserves_order = false, on_nested_value = on_nested_value } or DEFAULT_OPTIONS)
end
-- Parses the value that starts at `position`. Returns the value and the position after it, so that a caller can go through a long text
-- itself. On failure, returns nil, `position` and an error message.
function M.parse_at(text, position, max_depth)
	--: is(text, String); is(position, Number); is(max_depth, Optional(Number))
	--: returns(Optional(Json), Number, Optional(String))
	local next_position = position
	local is_success, value_or_error_message = pcall(function()
		local json_value, end_position = parse_value(text, position, MAX_DEPTH - (max_depth or MAX_DEPTH), DEFAULT_OPTIONS)
		next_position = end_position
		return json_value
	end)
	if not is_success then return nil, next_position, value_or_error_message end
	return value_or_error_message, next_position, nil
end
-- Like parse, but also accepts the output of serialize_surrogateescape.
function M.parse_surrogateescape(text)
	--: is(text, String)
	--: returns(Optional(Json), Optional(String))
	return parse_document(text, nil, ESCAPED_BYTES_OPTIONS)
end
-- Like parse, but also sets field_order of each object.
function M.parse_with_field_order(text, max_depth)
	--: is(text, String); is(max_depth, Optional(Number))
	--: returns(Optional(Json), Optional(String))
	return parse_document(text, max_depth, ORDERED_OPTIONS)
end

local ESCAPES_BY_CHARACTER = { ['"'] = '\\"', ["\\"] = "\\\\" } --: is(ESCAPES_BY_CHARACTER, Map(String, String))
for control_code = 0, 31 do ESCAPES_BY_CHARACTER[string.char(control_code)] = ("\\u%04x"):format(control_code) end

-- Returns the text as a JSON string. Raises an error if it isn't valid UTF-8.
function M.serialize_text(text)
	--: is(text, String)
	--: returns(String)
	if not M.is_utf8(text) then error("a text that isn't valid UTF-8", 0) end
	return '"' .. text:gsub('["\\%z\1-\31]', ESCAPES_BY_CHARACTER) .. '"'
end

-- Returns a string of any bytes, such as a file name, as a JSON string. Each byte that isn't part of valid UTF-8 becomes the lone surrogate
-- U+DC00 plus the byte, as in Python's surrogateescape (PEP 383).
function M.serialize_surrogateescape_text(bytes)
	--: is(bytes, String)
	--: returns(String)
	if M.is_utf8(bytes) then return M.serialize_text(bytes) end
	local parts, position = {}, 1
	--: is(parts, List(String))
	while position <= #bytes do
		local ascii_text = bytes:match("^[%z\1-\127]+", position)
		if ascii_text then
			parts[#parts + 1] = M.serialize_text(ascii_text):sub(2, -2)
			position = position + #ascii_text
		else
			local character = nil --: is(character, Optional(String))
			for byte_count = 2, 4 do
				local candidate = bytes:sub(position, position + byte_count - 1)
				if not character and #candidate == byte_count and M.is_utf8(candidate) then character = candidate end
			end
			parts[#parts + 1] = character or ("\\udc%02x"):format(byte(bytes, position) or 0)
			position = position + (character and #character or 1)
		end
	end
	return '"' .. table.concat(parts) .. '"'
end

-- Returns the number as JSON. Raises an error if it isn't finite.
function M.serialize_number(number)
	--: is(number, Number)
	--: returns(String)
	if number ~= number or number == HUGE or number == -HUGE then error("a number that isn't finite", 0) end
	if number == floor(number) and number > -2 ^ 53 and number < 2 ^ 53 then return ("%d"):format(number) end
	-- Uses the shorter form if it gives the same number again, so that 50.12 doesn't become 50.119999999999997.
	local short_text = ("%.15g"):format(number)
	return tonumber(short_text) == number and short_text or ("%.17g"):format(number)
end

local function serialize_value(value, serialize_string)
	--: is(value, Json)
	--: is(serialize_string, Function({ String }, { String }))
	--: returns(String)
	if type(value) == "string" then return serialize_string(value) end
	if type(value) == "number" then return M.serialize_number(value) end
	if type(value) == "boolean" then return value and "true" or "false" end
	if value.discriminator == "null" then return "null" end
	local parts = {}
	--: is(parts, List(String))
	if value.discriminator == "list" then
		for _, item in ipairs(value.items) do parts[#parts + 1] = serialize_value(item, serialize_string) end
		return "[" .. table.concat(parts, ",") .. "]"
	end
	local cached_text = value.cached_surrogateescape_json_text
	if cached_text and serialize_string == M.serialize_surrogateescape_text then return cached_text end
	local names, is_named = {}, {}
	--: is(names, List(String)); is(is_named, Set(String))
	for _, name in ipairs(value.field_order or {}) do names[#names + 1], is_named[name] = name, true end
	local unordered_names = {}
	--: is(unordered_names, List(String))
	for name in pairs(value.fields) do if not is_named[name] then unordered_names[#unordered_names + 1] = name end end
	table.sort(unordered_names)
	for _, name in ipairs(unordered_names) do names[#names + 1] = name end
	for _, name in ipairs(names) do
		local item = value.fields[name]
		if item ~= nil then parts[#parts + 1] = serialize_string(name) .. ":" .. serialize_value(item, serialize_string) end
	end
	return "{" .. table.concat(parts, ",") .. "}"
end
-- Returns the value as JSON, with the fields of each object sorted by name. Raises an error for text that isn't valid UTF-8 and for numbers
-- that aren't finite.
function M.serialize(value)
	--: is(value, Json)
	--: returns(String)
	return serialize_value(value, M.serialize_text)
end
-- Like serialize, but writes texts with serialize_surrogateescape_text. parse_surrogateescape reads the result.
function M.serialize_surrogateescape(value)
	--: is(value, Json)
	--: returns(String)
	return serialize_value(value, M.serialize_surrogateescape_text)
end

return M
