-- Plain data as text and back, in the notation of Lua tables, so that a person can read it:
--
--   plain.write(value) -> text
--   plain.read(text) -> value, or nil and why not. It only reads data: nothing in the text is run.
--
-- A value is a string, a finite number, a boolean, or a table with strings or numbers as keys that contains no table
-- twice.
local M = {}

--: PlainValue = OneOf(String, Number, Boolean, Map(OneOf(String, Number), PlainValue))

local function number(value)
	--: is(value, Number)
	--: returns(String)
	return ("%.17g"):format(value)
end

local write
local function write_key(key)
	--: is(key, OneOf(String, Number))
	--: returns(String)
	if type(key) == "number" then return "[" .. number(key) .. "]" end
	-- Quoted, so that no word of Lua's gets in the way.
	return "[" .. ("%q"):format(key) .. "]"
end

function write(value, indent, out)
	--: is(value, PlainValue)
	--: is(indent, String)
	--: is(out, List(String))
	--: returns()
	if type(value) == "string" then
		out[#out + 1] = ("%q"):format(value):gsub("\\\n", "\\n")
	elseif type(value) == "number" then
		out[#out + 1] = number(value)
	elseif type(value) == "boolean" then
		out[#out + 1] = value and "true" or "false"
	else
		local keys, inner = {}, indent .. "\t"
		--: is(keys, List(OneOf(String, Number)))
		for key in pairs(value) do keys[#keys + 1] = key end
		table.sort(keys, function(a, b)
			--: is(a, OneOf(String, Number))
			--: is(b, OneOf(String, Number))
			if type(a) == "number" and type(b) == "number" then return a < b end
			if type(a) == "string" and type(b) == "string" then return a < b end
			return type(a) == "number"
		end)
		if #keys == 0 then
			out[#out + 1] = "{}"
			return
		end
		out[#out + 1] = "{\n"
		for i, key in ipairs(keys) do
			local item = value[key]
			if item ~= nil then
				out[#out + 1] = inner
				-- 1, 2, 3 and so on go without saying.
				if key ~= i then out[#out + 1] = write_key(key) .. " = " end
				write(item, inner, out)
				out[#out + 1] = ",\n"
			end
		end
		out[#out + 1] = indent .. "}"
	end
end

function M.serialize_value(value)
	--: is(value, PlainValue)
	--: returns(String)
	local out = {}
	--: is(out, List(String))
	write(value, "", out)
	return table.concat(out)
end

local ESCAPES = { n = "\n", r = "\r", ['"'] = '"', ["\\"] = "\\" }
--: is(ESCAPES, Map(String, String))

-- Each gives the value that starts at `at`, and where it ends.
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

local function skip(text, at)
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
	at = skip(text, at + 1)
	while text:sub(at, at) ~= "}" do
		local key = nil
		--: is(key, Optional(OneOf(String, Number)))
		if text:sub(at, at) == "[" then
			local read, after = read_value(text, at + 1)
			if type(read) ~= "string" and type(read) ~= "number" then error("not a key", 0) end
			key = read
			local _, stop = text:find("^%s*%]%s*=", after)
			if not stop then error("a key without a value", 0) end
			at = skip(text, stop + 1)
		end
		local value, after = read_value(text, at)
		if key == nil then key, index = index, index + 1 end
		data[key] = value
		at = skip(text, after)
		local mark = text:sub(at, at)
		if mark == "," then at = skip(text, at + 1) elseif mark ~= "}" then error("a table without an end", 0) end
	end
	return data, at + 1
end

function read_value(text, at)
	--: is(text, String)
	--: is(at, Number)
	--: returns(PlainValue, Number)
	at = skip(text, at)
	local first = text:sub(at, at)
	if first == "{" then return read_table(text, at) end
	if first == '"' then return read_string(text, at) end
	local word = text:match("^[%w+.-]+", at) or ""
	if word == "true" then return true, at + 4 end
	if word == "false" then return false, at + 5 end
	return tonumber(word) or error("expected a value at byte " .. at, 0), at + #word
end

function M.parse_value(text)
	--: is(text, String)
	--: returns(Optional(PlainValue), Optional(String))
	local worked, value_or_why = pcall(function()
		local value, after = read_value(text, 1)
		if skip(text, after) <= #text then error("more after the value", 0) end
		return value
	end)
	if not worked then return nil, value_or_why end
	return value_or_why, nil
end

return M
