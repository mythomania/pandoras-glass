-- What is shown of metadata: names with values, in the order in which they are meant to be read, and written as JSON for the view of data files.
--
--   text(name, value), source(name, json), group(name, entries) -> Entry. json: valid JSON, whose order and numbers stay as they are
--   value(name, text) -> the same as `source` if the text is a JSON object or array, otherwise the same as `text`
--   json_of(text) -> the text if it's valid JSON, or nil. ComfyUI writes Python's NaN, which becomes null
--   exact(json) -> the same with integers of 16 digits or more as texts, as a Number would lose their last digits. ComfyUI's seeds have up to 20
--   text_of(entries, name) -> the text of the first entry with that name, or nil
--   add(entries, name, value): adds a text unless the value is nil or empty
--   write(entries) -> JSON. A name that is there twice gets a number
local bytes = require("image.metadata.bytes")
local json = require("web.json")

local M = {}

--: Entry = { name = String, source = Optional(String), entries = Optional(List(Entry)) }
-- What a file says about itself, for a view of data: as JSON, and the keys of what is open in it at first.
--: JsonDocumentView = { json = String, open = List(String) }

local INDENT = "  "

function M.source(name, source)
	--: is(name, String); is(source, String)
	--: returns(Entry)
	return { name = name, source = source, entries = nil }
end

function M.text(name, value)
	--: is(name, String); is(value, String)
	--: returns(Entry)
	return { name = name, source = json.serialize_text(bytes.text(value)), entries = nil }
end

function M.group(name, entries)
	--: is(name, String); is(entries, List(Entry))
	--: returns(Entry)
	return { name = name, source = nil, entries = entries }
end

-- Changes JSON outside of its texts.
local function outside(text, change)
	--: is(text, String); is(change, Function({ String }, { String }))
	--: returns(String)
	local parts, position = {}, 1 --: is(parts, List(String))
	while position <= #text do
		local quote = text:find('"', position, true) or #text + 1
		parts[#parts + 1] = change(text:sub(position, quote - 1))
		local stop = quote + 1
		while true do
			stop = text:find('["\\]', stop) or #text + 1
			if text:sub(stop, stop) ~= "\\" then break end
			stop = stop + 2
		end
		parts[#parts + 1] = text:sub(quote, stop)
		position = stop + 1
	end
	return table.concat(parts)
end

local function without_nan(text)
	--: is(text, String)
	--: returns(String)
	if not text:find("NaN", 1, true) and not text:find("Infinity", 1, true) then return text end
	return outside(text, function(part) return (part:gsub("%-?Infinity", "null"):gsub("NaN", "null")) end)
end

function M.exact(source)
	--: is(source, String)
	--: returns(String)
	return outside(source, function(part) return (part:gsub("%f[%w%-%.]%d%d%d%d%d%d%d%d%d%d%d%d%d%d%d%d+%f[^%w%.]", '"%0"')) end)
end

function M.json_of(text)
	--: is(text, String)
	--: returns(Optional(String))
	text = without_nan(bytes.text(text))
	return json.parse(text) ~= nil and text or nil
end

function M.value(name, text)
	--: is(name, String); is(text, String)
	--: returns(Entry)
	local source = text:find("^%s*[{%[]") and M.json_of(text)
	return source and M.source(name, source) or M.text(name, text)
end

function M.find_text(entries, name)
	--: is(entries, List(Entry)); is(name, String)
	--: returns(Optional(String))
	for _, entry in ipairs(entries) do
		local own = entry.name == name and entry.source and json.parse(entry.source)
		if type(own) == "string" then return own end
	end
	return nil
end

function M.add_text(entries, name, value)
	--: is(entries, List(Entry)); is(name, String); is(value, Optional(String))
	--: returns()
	if value and value ~= "" then entries[#entries + 1] = M.text(name, value) end
end

local function write(entries, indent)
	--: is(entries, List(Entry)); is(indent, String)
	--: returns(String)
	if #entries == 0 then return "{}" end
	local parts, taken = {}, {} --: is(parts, List(String)); is(taken, Set(String))
	for i, entry in ipairs(entries) do
		local own_name, count, inside = bytes.text(entry.name), 1, entry.entries
		local name = own_name
		while taken[name] do
			count = count + 1
			name = own_name .. " (" .. count .. ")"
		end
		taken[name] = true
		parts[i] = indent .. INDENT .. json.serialize_text(name) .. ": " .. (inside and write(inside, indent .. INDENT) or entry.source or "null")
	end
	return "{\n" .. table.concat(parts, ",\n") .. "\n" .. indent .. "}"
end

function M.write(entries)
	--: is(entries, List(Entry))
	--: returns(String)
	return write(entries, "") .. "\n"
end

return M
