-- What is shown of metadata: names with values, in the order in which they are meant to be read, and written as JSON for the view of data files.
--
--   text(name, value), source(name, json), group(name, entries) -> Entry. json: valid JSON, whose order and numbers stay as they are
--   value(name, text) -> the same as `source` if the text is a JSON object or array, otherwise the same as `text`
--   json_of(text) -> the text if it's valid JSON, or nil. ComfyUI writes Python's NaN, which becomes null
--   exact(json) -> the same with integers of 16 digits or more as texts, as a Number would lose their last digits. ComfyUI's seeds have up to 20
--   text_of(entries, name) -> the text of the first entry with that name, or nil
--   add(entries, name, value): adds a text unless the value is nil or empty
--   write(entries) -> JSON. A name that is there twice gets a number
local bytes = require("picture.metadata.bytes")
local json = require("web.json")

local M = {}

--: Entry = { name = String, source = Optional(String), entries = Optional(List(Entry)) }
-- What a file says about itself, for a view of data: as JSON, and the keys of what is open in it at first.
--: Shown = { json = String, open = List(String) }

local INDENT = "  "

function M.source(name, source)
	--: is(name, String); is(source, String)
	return { name = name, source = source, entries = nil }
end
--: is_function(M.source, { String, String }, { Entry })

function M.text(name, value)
	--: is(name, String); is(value, String)
	return { name = name, source = json.text(bytes.text(value)), entries = nil }
end
--: is_function(M.text, { String, String }, { Entry })

function M.group(name, entries)
	--: is(name, String); is(entries, List(Entry))
	return { name = name, source = nil, entries = entries }
end
--: is_function(M.group, { String, List(Entry) }, { Entry })

-- Changes JSON outside of its texts.
local function outside(text, change)
	--: is(text, String); is(change, Function({ String }, { String }))
	local out, at = {}, 1 --: is(out, List(String))
	while at <= #text do
		local quote = text:find('"', at, true) or #text + 1
		out[#out + 1] = change(text:sub(at, quote - 1))
		local stop = quote + 1
		while true do
			stop = text:find('["\\]', stop) or #text + 1
			if text:sub(stop, stop) ~= "\\" then break end
			stop = stop + 2
		end
		out[#out + 1] = text:sub(quote, stop)
		at = stop + 1
	end
	return table.concat(out)
end
--: is_function(outside, { String, Function({ String }, { String }) }, { String })

local function without_nan(text)
	--: is(text, String)
	if not text:find("NaN", 1, true) and not text:find("Infinity", 1, true) then return text end
	return outside(text, function(part) return (part:gsub("%-?Infinity", "null"):gsub("NaN", "null")) end)
end
--: is_function(without_nan, { String }, { String })

function M.exact(source)
	--: is(source, String)
	return outside(source, function(part) return (part:gsub("%f[%w%-%.]%d%d%d%d%d%d%d%d%d%d%d%d%d%d%d%d+%f[^%w%.]", '"%0"')) end)
end
--: is_function(M.exact, { String }, { String })

function M.json_of(text)
	--: is(text, String)
	text = without_nan(bytes.text(text))
	return json.read(text) ~= nil and text or nil
end
--: is_function(M.json_of, { String }, { Optional(String) })

function M.value(name, text)
	--: is(name, String); is(text, String)
	local source = text:find("^%s*[{%[]") and M.json_of(text)
	return source and M.source(name, source) or M.text(name, text)
end
--: is_function(M.value, { String, String }, { Entry })

function M.text_of(entries, name)
	--: is(entries, List(Entry)); is(name, String)
	for _, one in ipairs(entries) do
		local own = one.name == name and one.source and json.read(one.source)
		if type(own) == "string" then return own end
	end
	return nil
end
--: is_function(M.text_of, { List(Entry), String }, { Optional(String) })

function M.add(entries, name, value)
	--: is(entries, List(Entry)); is(name, String); is(value, Optional(String))
	if value and value ~= "" then entries[#entries + 1] = M.text(name, value) end
end
--: is_function(M.add, { List(Entry), String, Optional(String) }, {})

local function write(entries, indent)
	--: is(entries, List(Entry)); is(indent, String)
	if #entries == 0 then return "{}" end
	local out, taken = {}, {} --: is(out, List(String)); is(taken, Set(String))
	for i, one in ipairs(entries) do
		local own_name, count, inside = bytes.text(one.name), 1, one.entries
		local name = own_name
		while taken[name] do
			count = count + 1
			name = own_name .. " (" .. count .. ")"
		end
		taken[name] = true
		out[i] = indent .. INDENT .. json.text(name) .. ": " .. (inside and write(inside, indent .. INDENT) or one.source or "null")
	end
	return "{\n" .. table.concat(out, ",\n") .. "\n" .. indent .. "}"
end
--: is_function(write, { List(Entry), String }, { String })

function M.write(entries)
	--: is(entries, List(Entry))
	return write(entries, "") .. "\n"
end
--: is_function(M.write, { List(Entry) }, { String })

return M
