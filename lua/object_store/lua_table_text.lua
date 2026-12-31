-- Serializes plain data as text in the syntax of Lua table constructors, which people can read, and parses it.
local M = {}

-- Numbers have to be finite. A table must not contain itself; one that it contains twice becomes two tables.
--: SerializableValue = OneOf(String, Number, Boolean, Map(OneOf(String, Number), SerializableValue))

local function format_number(value)
	--: is(value, Number)
	--: returns(String)
	return ("%.17g"):format(value)
end

local write
local function write_key(key)
	--: is(key, OneOf(String, Number))
	--: returns(String)
	if type(key) == "number" then return "[" .. format_number(key) .. "]" end
	-- Always quoted, because a key could be a keyword of Lua.
	return "[" .. ("%q"):format(key) .. "]"
end

function write(value, indent, output)
	--: is(value, SerializableValue)
	--: is(indent, String)
	--: is(output, List(String))
	--: returns()
	if type(value) == "string" then
		output[#output + 1] = ("%q"):format(value):gsub("\\\n", "\\n")
	elseif type(value) == "number" then
		output[#output + 1] = format_number(value)
	elseif type(value) == "boolean" then
		output[#output + 1] = value and "true" or "false"
	else
		local sorted_keys, inner_indent = {}, indent .. "\t"
		--: is(sorted_keys, List(OneOf(String, Number)))
		for key in pairs(value) do sorted_keys[#sorted_keys + 1] = key end
		table.sort(sorted_keys, function(a, b)
			--: is(a, OneOf(String, Number))
			--: is(b, OneOf(String, Number))
			if type(a) == "number" and type(b) == "number" then return a < b end
			if type(a) == "string" and type(b) == "string" then return a < b end
			return type(a) == "number"
		end)
		if #sorted_keys == 0 then
			output[#output + 1] = "{}"
			return
		end
		output[#output + 1] = "{\n"
		for i, key in ipairs(sorted_keys) do
			local item = value[key]
			if item ~= nil then
				output[#output + 1] = inner_indent
				-- The keys 1, 2, 3 and so on are implicit.
				if key ~= i then output[#output + 1] = write_key(key) .. " = " end
				write(item, inner_indent, output)
				output[#output + 1] = ",\n"
			end
		end
		output[#output + 1] = indent .. "}"
	end
end

function M.serialize_value(value)
	--: is(value, SerializableValue)
	--: returns(String)
	local output = {}
	--: is(output, List(String))
	write(value, "", output)
	return table.concat(output)
end

local ESCAPES = { n = "\n", r = "\r", ['"'] = '"', ["\\"] = "\\" }
--: is(ESCAPES, Map(String, String))

-- The read functions return the value that begins at start_position, and the position after it.
local read_value
local function read_string(text, start_position)
	--: is(text, String)
	--: is(start_position, Number)
	--: returns(String, Number)
	local parts, next_position = {}, start_position + 1
	--: is(parts, List(String))
	while true do
		local special_position = text:find('["\\]', next_position)
		if not special_position then error("a string without an end", 0) end
		parts[#parts + 1] = text:sub(next_position, special_position - 1)
		if text:sub(special_position, special_position) == '"' then return table.concat(parts), special_position + 1 end
		local digits = text:match("^%d%d?%d?", special_position + 1)
		if digits then
			local code = tonumber(digits) or 0
			if code > 255 then error("no such byte: " .. digits, 0) end
			parts[#parts + 1], next_position = string.char(code), special_position + 1 + #digits
		else
			local escape = text:sub(special_position + 1, special_position + 1)
			parts[#parts + 1], next_position = ESCAPES[escape] or error("unknown: \\" .. escape, 0), special_position + 2
		end
	end
end

local function skip_whitespace(text, start_position)
	--: is(text, String)
	--: is(start_position, Number)
	--: returns(Number)
	return text:find("%S", start_position) or #text + 1
end

local function read_table(text, position)
	--: is(text, String)
	--: is(position, Number)
	--: returns(Map(OneOf(String, Number), SerializableValue), Number)
	local parsed_table, next_index = {}, 1
	--: is(parsed_table, Map(OneOf(String, Number), SerializableValue))
	position = skip_whitespace(text, position + 1)
	while text:sub(position, position) ~= "}" do
		local key = nil
		--: is(key, Optional(OneOf(String, Number)))
		if text:sub(position, position) == "[" then
			local parsed_key, key_end = read_value(text, position + 1)
			if type(parsed_key) ~= "string" and type(parsed_key) ~= "number" then error("not a key", 0) end
			key = parsed_key
			local _, equals_position = text:find("^%s*%]%s*=", key_end)
			if not equals_position then error("a key without a value", 0) end
			position = skip_whitespace(text, equals_position + 1)
		end
		local value, value_end = read_value(text, position)
		if key == nil then key, next_index = next_index, next_index + 1 end
		parsed_table[key] = value
		position = skip_whitespace(text, value_end)
		local next_character = text:sub(position, position)
		if next_character == "," then position = skip_whitespace(text, position + 1) elseif next_character ~= "}" then error("a table without an end", 0) end
	end
	return parsed_table, position + 1
end

function read_value(text, position)
	--: is(text, String)
	--: is(position, Number)
	--: returns(SerializableValue, Number)
	position = skip_whitespace(text, position)
	local first = text:sub(position, position)
	if first == "{" then return read_table(text, position) end
	if first == '"' then return read_string(text, position) end
	local literal = text:match("^[%w+.-]+", position) or ""
	if literal == "true" then return true, position + 4 end
	if literal == "false" then return false, position + 5 end
	return tonumber(literal) or error("expected a value at byte " .. position, 0), position + #literal
end

-- Returns nil and an error message if the text isn't valid. Doesn't execute anything in the text.
function M.parse_value(text)
	--: is(text, String)
	--: returns(Optional(SerializableValue), Optional(String))
	local is_valid, value_or_error = pcall(function()
		local value, value_end = read_value(text, 1)
		if skip_whitespace(text, value_end) <= #text then error("more after the value", 0) end
		return value
	end)
	if not is_valid then return nil, value_or_error end
	return value_or_error, nil
end

return M
