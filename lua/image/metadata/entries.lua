-- Builds the names and values that the app shows of a file's metadata, in the order in which they are meant to be read, and serializes them
-- as JSON.
local byte_functions = require("image.metadata.bytes")
local json = require("web.json")

local M = {}

--: MetadataEntry = { name = String, json_text = Optional(String), child_entries = Optional(List(MetadataEntry)) }
-- What a file says about itself, for the view of data files. json: The document. open: The keys that are expanded at first.
--: JsonDocumentView = { json = String, open = List(String) }

local INDENT = "  "

-- create_json_entry(name, json_text): Returns an entry with valid JSON, whose key order and number formatting are kept.
function M.create_json_entry(name, json_text)
	--: is(name, String); is(json_text, String)
	--: returns(MetadataEntry)
	return { name = name, json_text = json_text, child_entries = nil }
end

function M.create_text_entry(name, text)
	--: is(name, String); is(text, String)
	--: returns(MetadataEntry)
	return { name = name, json_text = json.serialize_text(byte_functions.utf8_from_utf8_or_latin1(text)), child_entries = nil }
end

function M.create_group_entry(name, child_entries)
	--: is(name, String); is(child_entries, List(MetadataEntry))
	--: returns(MetadataEntry)
	return { name = name, json_text = nil, child_entries = child_entries }
end

-- Changes JSON outside of its strings.
local function replace_outside_strings(json_text, replace_part)
	--: is(json_text, String); is(replace_part, Function({ String }, { String }))
	--: returns(String)
	local parts, position = {}, 1 --: is(parts, List(String))
	while position <= #json_text do
		local quote_position = json_text:find('"', position, true) or #json_text + 1
		parts[#parts + 1] = replace_part(json_text:sub(position, quote_position - 1))
		local end_position = quote_position + 1
		while true do
			end_position = json_text:find('["\\]', end_position) or #json_text + 1
			if json_text:sub(end_position, end_position) ~= "\\" then break end
			end_position = end_position + 2
		end
		parts[#parts + 1] = json_text:sub(quote_position, end_position)
		position = end_position + 1
	end
	return table.concat(parts)
end

local function replace_nan_with_null(json_text)
	--: is(json_text, String)
	--: returns(String)
	if not json_text:find("NaN", 1, true) and not json_text:find("Infinity", 1, true) then return json_text end
	return replace_outside_strings(json_text, function(part) return (part:gsub("%-?Infinity", "null"):gsub("NaN", "null")) end)
end

-- quote_long_integers(json_text): Turns integers of 16 or more digits into strings, because a Number would lose their last digits.
-- ComfyUI's seeds have up to 20 digits.
function M.quote_long_integers(json_text)
	--: is(json_text, String)
	--: returns(String)
	return replace_outside_strings(json_text, function(part) return (part:gsub("%f[%w%-%.]%d%d%d%d%d%d%d%d%d%d%d%d%d%d%d%d+%f[^%w%.]", '"%0"')) end)
end

-- json_from_text(text): Returns the text if it's valid JSON, or nil. Replaces NaN, which ComfyUI writes, with null.
function M.json_from_text(text)
	--: is(text, String)
	--: returns(Optional(String))
	text = replace_nan_with_null(byte_functions.utf8_from_utf8_or_latin1(text))
	return json.parse(text) ~= nil and text or nil
end

-- create_entry_from_text(name, text): Returns a JSON entry if the text is a JSON object or array, and a text entry otherwise.
function M.create_entry_from_text(name, text)
	--: is(name, String); is(text, String)
	--: returns(MetadataEntry)
	local json_text = text:find("^%s*[{%[]") and M.json_from_text(text)
	return json_text and M.create_json_entry(name, json_text) or M.create_text_entry(name, text)
end

-- find_text(entries, name): Returns the text of the first entry with this name, or nil.
function M.find_text(entries, name)
	--: is(entries, List(MetadataEntry)); is(name, String)
	--: returns(Optional(String))
	for _, entry in ipairs(entries) do
		local parsed_value = entry.name == name and entry.json_text and json.parse(entry.json_text)
		if type(parsed_value) == "string" then return parsed_value end
	end
	return nil
end

-- add_text(entries, name, value): Adds a text entry unless the value is nil or empty.
function M.add_text(entries, name, value)
	--: is(entries, List(MetadataEntry)); is(name, String); is(value, Optional(String))
	--: returns()
	if value and value ~= "" then entries[#entries + 1] = M.create_text_entry(name, value) end
end

local function serialize_object(entries, indent)
	--: is(entries, List(MetadataEntry)); is(indent, String)
	--: returns(String)
	if #entries == 0 then return "{}" end
	local parts, used_names = {}, {} --: is(parts, List(String)); is(used_names, Set(String))
	for i, entry in ipairs(entries) do
		local original_name, count, child_entries = byte_functions.utf8_from_utf8_or_latin1(entry.name), 1, entry.child_entries
		local name = original_name
		while used_names[name] do
			count = count + 1
			name = original_name .. " (" .. count .. ")"
		end
		used_names[name] = true
		parts[i] = indent .. INDENT .. json.serialize_text(name) .. ": " .. (child_entries and serialize_object(child_entries, indent .. INDENT) or entry.json_text or "null")
	end
	return "{\n" .. table.concat(parts, ",\n") .. "\n" .. indent .. "}"
end

-- serialize_entries(entries): Returns the entries as a JSON object. Repeated names get a number.
function M.serialize_entries(entries)
	--: is(entries, List(MetadataEntry))
	--: returns(String)
	return serialize_object(entries, "") .. "\n"
end

return M
