-- Values as GLib writes them for people (GVariant's text format, "GVariant Text Format" in GLib's documentation).
--
--   gvariant.read(text) -> a settings.setting.Value. What isn't a yes or no, a number, a text or a list of texts is "other", as it's written
--   gvariant.write(value) -> the text. A number is written so that it fits every type of number that can have it
local settings = require("settings.setting")

local M = {}

local ESCAPES = { a = "\a", b = "\b", f = "\f", n = "\n", r = "\r", t = "\t", v = "\v" }
--: is(ESCAPES, Map(String, String))

local function utf8(code)
	--: is(code, Number)
	local floor = math.floor
	if code < 0x80 then return string.char(code) end
	if code < 0x800 then return string.char(0xc0 + floor(code / 64), 0x80 + code % 64) end
	if code < 0x10000 then return string.char(0xe0 + floor(code / 4096), 0x80 + floor(code / 64) % 64, 0x80 + code % 64) end
	return string.char(0xf0 + floor(code / 262144) % 8, 0x80 + floor(code / 4096) % 64, 0x80 + floor(code / 64) % 64, 0x80 + code % 64)
end

-- The text that begins at `at`, and where it's over; nil if there is none.
local function read_text(text, at)
	--: is(text, String)
	--: is(at, Number)
	local quote = text:sub(at, at)
	if quote ~= "'" and quote ~= '"' then return nil, at end
	local out = {} --: is(out, List(String))
	at = at + 1
	while at <= #text do
		local one = text:sub(at, at)
		if one == quote then return table.concat(out), at + 1 end
		if one == "\\" then
			local kind = text:sub(at + 1, at + 1)
			local size = kind == "u" and 4 or kind == "U" and 8 or 0
			local code = size > 0 and tonumber(text:sub(at + 2, at + 1 + size), 16) or nil
			out[#out + 1] = code and utf8(code) or ESCAPES[kind] or kind
			at = at + 2 + (code and size or 0)
		else
			out[#out + 1] = one
			at = at + 1
		end
	end
	return nil, at
end
--: is_function(read_text, { String, Number }, { Optional(String), Number })

local function read_texts(text)
	--: is(text, String)
	local all, at = {}, 2
	--: is(all, List(String))
	if text == "[]" then return all end
	while true do
		local own, after = read_text(text, at)
		if not own then return nil end
		all[#all + 1] = own
		if text:sub(after) == "]" then return all end
		if text:sub(after, after + 1) ~= ", " then return nil end
		at = after + 2
	end
end
--: is_function(read_texts, { String }, { Optional(List(String)) })

function M.read(written)
	--: is(written, String)
	if written == "true" or written == "false" then return { is = "yes or no", yes = written == "true" } end
	-- "uint32 5"; 0x05 is a byte
	local number = tonumber(written:match("^%l+%d+ (%S+)$") or written:match("^byte (%S+)$") or written)
	if number then return { is = "number", number = number } end
	local own, after = read_text(written, 1)
	if own and after == #written + 1 then return { is = "text", text = own } end
	local list = written:gsub("^@as ", "")
	local texts = list:sub(1, 1) == "[" and (list ~= "[]" or written:sub(1, 3) == "@as") and read_texts(list) or nil
	if texts then return { is = "texts", texts = texts } end
	return { is = "other", written = written }
end
--: is_function(M.read, { String }, { settings.Value })

local function quoted(text)
	--: is(text, String)
	return "'" .. text:gsub("[\\']", "\\%0"):gsub("%c", function(one) return ("\\u%04x"):format(one:byte() or 0) end) .. "'"
end

function M.write(value)
	--: is(value, settings.Value)
	if value.is == "yes or no" then return value.yes and "true" or "false"
	elseif value.is == "number" then return ("%.17g"):format(value.number)
	elseif value.is == "text" then return quoted(value.text)
	elseif value.is == "other" then return value.written end
	local all = {} --: is(all, List(String))
	for i, one in ipairs(value.texts) do all[i] = quoted(one) end
	return "[" .. table.concat(all, ", ") .. "]"
end
--: is_function(M.write, { settings.Value }, { String })

return M
