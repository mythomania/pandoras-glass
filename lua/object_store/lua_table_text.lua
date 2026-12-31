-- Serializes plain data as text in the syntax of Lua table constructors, which people can read, and parses it.
local M = {}

-- Numbers have to be finite. A table must not contain itself; one that it contains twice becomes two tables.
--: PlainValue = OneOf(String, Number, Boolean, Map(OneOf(String, Number), PlainValue))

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
	--: is(value, PlainValue)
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
	--: is(value, PlainValue)
	--: returns(String)
	local output = {}
	--: is(output, List(String))
	write(value, "", output)
	return table.concat(output)
end

local ESCAPES = { n = "\n", r = "\r", ['"'] = '"', ["\\"] = "\\" }
--: is(ESCAPES, Map(String, String))

-- The read functions return the value that begins at `at`, and the position after it.
local read_value
local function read_string(text, at)
	--: is(text, String)
	--: is(at, Number)
	--: returns(String, Number)
	local parts, from = {}, at + 1
	--: is(parts, List(String))
	while true do
		local stop = text:find('["\\]', from)
		if not stop then error("a string without an end", 0) end
		parts[#parts + 1] = text:sub(from, stop - 1)
		if text:sub(stop, stop) == '"' then return table.concat(parts), stop + 1 end
		local digits = text:match("^%d%d?%d?", stop + 1)
		if digits then
			local code = tonumber(digits) or 0
			if code > 255 then error("no such byte: " .. digits, 0) end
			parts[#parts + 1], from = string.char(code), stop + 1 + #digits
		else
			local escape = text:sub(stop + 1, stop + 1)
			parts[#parts + 1], from = ESCAPES[escape] or error("unknown: \\" .. escape, 0), stop + 2
		end
	end
end

local function skip_whitespace(text, at)
	--: is(text, String)
	--: is(at, Number)
	--: returns(Number)
	return text:find("%S", at) or #text + 1
end

local function read_table(text, at)
	--: is(text, String)
	--: is(at, Number)
	--: returns(Map(OneOf(String, Number), PlainValue), Number)
	local data, index = {}, 1
	--: is(data, Map(OneOf(String, Number), PlainValue))
	at = skip_whitespace(text, at + 1)
	while text:sub(at, at) ~= "}" do
		local key = nil
		--: is(key, Optional(OneOf(String, Number)))
		if text:sub(at, at) == "[" then
			local parsed_key, after = read_value(text, at + 1)
			if type(parsed_key) ~= "string" and type(parsed_key) ~= "number" then error("not a key", 0) end
			key = parsed_key
			local _, stop = text:find("^%s*%]%s*=", after)
			if not stop then error("a key without a value", 0) end
			at = skip_whitespace(text, stop + 1)
		end
		local value, after = read_value(text, at)
		if key == nil then key, index = index, index + 1 end
		data[key] = value
		at = skip_whitespace(text, after)
		local next_character = text:sub(at, at)
		if next_character == "," then at = skip_whitespace(text, at + 1) elseif next_character ~= "}" then error("a table without an end", 0) end
	end
	return data, at + 1
end

function read_value(text, at)
	--: is(text, String)
	--: is(at, Number)
	--: returns(PlainValue, Number)
	at = skip_whitespace(text, at)
	local first = text:sub(at, at)
	if first == "{" then return read_table(text, at) end
	if first == '"' then return read_string(text, at) end
	local word = text:match("^[%w+.-]+", at) or ""
	if word == "true" then return true, at + 4 end
	if word == "false" then return false, at + 5 end
	return tonumber(word) or error("expected a value at byte " .. at, 0), at + #word
end

-- Returns nil and an error message if the text isn't valid. Doesn't execute anything in the text.
function M.parse_value(text)
	--: is(text, String)
	--: returns(Optional(PlainValue), Optional(String))
	local worked, value_or_error = pcall(function()
		local value, after = read_value(text, 1)
		if skip_whitespace(text, after) <= #text then error("more after the value", 0) end
		return value
	end)
	if not worked then return nil, value_or_error end
	return value_or_error, nil
end

return M
