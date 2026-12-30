-- What a file with data says, whichever language it's written in, as the values of web.json.
--
--   value.read(language, text) -> the fields of its one record; an empty file has none. Or nil and why not, with the line
--   Dates are texts, as they are written. nan and what can't be a number of LuaJIT aren't read.
local language = require("data.language")
local json = require("web.json")

local M = {}

--: local Json = json.Json
--: local Entry = language.Entry

local function number_of(source)
	--: is(source, String)
	--: returns(Optional(Number))
	local plain = source:gsub("_", ""):gsub("^%+", "")
	local base, digits = plain:match("^0([ob])(%w+)$")
	local number = base and digits and tonumber(digits, base == "o" and 8 or 2) or tonumber(plain)
	return number == number and number or nil
end

function M.read(spoken, text)
	--: is(spoken, language.Language); is(text, String)
	--: returns(Optional(Map(String, Json)), Optional(String))
	if not json.is_utf8(text) then return nil, "it isn't valid UTF-8" end
	local doc = language.read_text(spoken, text)
	local function line_of(at)
		--: is(at, Number)
		--: returns(String)
		local _, count = text:sub(1, at):gsub("\n", "")
		return "line " .. count + 1
	end
	local wrong = doc.mistakes(nil)[1]
	if wrong then
		-- A file without anything is a mistake in JSON.
		if not text:find("%S") then return {}, nil end
		return nil, line_of(wrong.byte_offset) .. ": " .. wrong.error_message
	end
	local function fields_at(at, key)
		--: is(at, Number); is(key, String)
		--: returns(Map(String, Json))
		local fields = {} --: is(fields, Map(String, Json))
		local function value_of(one)
			--: is(one, Entry)
			--: returns(Json)
			if one.node_type == "record" then return { discriminator = "object", fields = fields_at(one.value_from, one.key) } end
			if one.node_type == "list" then
				local items = {} --: is(items, List(Json))
				for i, item in ipairs(language.entries(doc.get_container_content(one.value_from, one.key))) do items[i] = value_of(item) end
				return { discriminator = "list", items = items }
			end
			local typed, _, meant = spoken.typed_of(doc, one)
			if one.node_type == "yes or no" then return typed == "true"
			elseif one.node_type == "number" then
				local number = number_of(typed)
				if not number then error(line_of(one.value_from) .. ": “" .. typed .. "” can't be used as a number", 0) end
				return number
			elseif one.node_type == "nothing" then return { discriminator = "null" } end
			return meant or typed
		end
		for _, one in ipairs(language.entries(doc.get_container_content(at, key))) do fields[one.name or ""] = value_of(one) end
		return fields
	end
	local top = doc.get_container_content(language.WHOLE, "").entry(1)
	if not top then return {}, nil end
	if top.node_type ~= "record" then return nil, "it isn't a table" end
	local worked, value_or_why = pcall(function() return fields_at(top.value_from, top.key) end)
	if not worked then return nil, value_or_why end
	return value_or_why, nil
end

return M
