-- The formats of a copy, as MIME types: which ones are worth reading, and in which order. docs/clipboard.md, "Formats", has the reasons.
--
--   formats.is_secret(types): whether the program marked the copy as a password or something like it. The presence of the type is enough
--   formats.chosen(types) -> those to be read, the most useful one first. Aliases of text are only read once, as formats.TEXT
--   formats.is_picture(type), is_text(type). formats.ending(type) -> such as ".png", or ".bin"
--   formats.of_name(name) -> the type of a file with this name: "application/octet-stream" if it isn't one that this knows by its ending
--   formats.LINK: a file that holds only an address (files.link_files)
--   formats.label(type) -> what people call it, or nil if it's of no use to them
--   formats.line(text, most_bytes) -> the first line that isn't empty, shortened, or nil. formats.file_name(text, ending): the same as a name that is valid everywhere
local selections = require("window.selections")

local M = {}

M.TEXT = "text/plain;charset=utf-8"
M.LINK = "application/x-mswinurl"
-- What password managers set, with the value "secret".
M.SECRET = "x-kde-passwordManagerHint"
-- The same on Windows and macOS (docs/clipboard.md, "Marks"), which programs from there can bring along.
local SECRETS = { [M.SECRET] = true, ExcludeClipboardContentFromMonitorProcessing = true, ["org.nspasteboard.ConcealedType"] = true } --: is(SECRETS, Set(String))

local ENDINGS = { ["image/png"] = ".png", ["image/jpeg"] = ".jpg", ["image/gif"] = ".gif", ["image/webp"] = ".webp", ["image/avif"] = ".avif", ["image/bmp"] = ".bmp", ["image/svg+xml"] = ".svg", ["image/tiff"] = ".tiff",
	["text/html"] = ".html", ["text/rtf"] = ".rtf", ["application/rtf"] = ".rtf", ["text/uri-list"] = ".txt", ["audio/flac"] = ".flac", ["audio/ogg"] = ".ogg", ["audio/mpeg"] = ".mp3", ["audio/wav"] = ".wav", ["audio/x-wav"] = ".wav" }
--: is(ENDINGS, Map(String, String))
-- Programs convert a picture into these when it's requested, and they are large. They aren't read if there's a compressed one.
local UNCOMPRESSED = { "image/bmp", "image/x-bmp", "image/x-MS-bmp", "image/x-win-bitmap", "image/tiff", "image/ico", "image/x-ico", "image/x-icon", "image/vnd.microsoft.icon" }
local COMPRESSED = { "image/gif", "image/apng", "image/png", "image/webp", "image/avif", "image/jpeg", "image/svg+xml" }
local RICH = { "text/rtf", "application/rtf", "text/richtext" }

local function set_of(list)
	--: is(list, List(String))
	local out = {} --: is(out, Set(String))
	for _, one in ipairs(list) do out[one] = true end
	return out
end
--: is_function(set_of, { List(String) }, { Set(String) })

local IS_UNCOMPRESSED = set_of(UNCOMPRESSED)

function M.of_name(name)
	--: is(name, String)
	local ending = (name:match("%.%w+$") or ""):lower()
	if ending == ".jpeg" then ending = ".jpg" end
	local best = nil --: is(best, Optional(String))
	for type_, one in pairs(ENDINGS) do if one == ending and ending ~= ".txt" and (not best or type_ < best) then best = type_ end end
	return best or "application/octet-stream"
end
--: is_function(M.of_name, { String }, { String })

function M.is_picture(type_)
	--: is(type_, String)
	return type_:find("^image/") ~= nil
end
--: is_function(M.is_picture, { String }, { Boolean })
function M.is_text(type_)
	--: is(type_, String)
	return type_ == M.TEXT or selections.text_type({ [type_] = true }) ~= nil
end
--: is_function(M.is_text, { String }, { Boolean })

function M.is_secret(types)
	--: is(types, List(String))
	for _, one in ipairs(types) do if SECRETS[one] then return true end end
	return false
end
--: is_function(M.is_secret, { List(String) }, { Boolean })

function M.chosen(types)
	--: is(types, List(String))
	local there, out, is_in, others = set_of(types), {}, {}, {}
	--: is(out, List(String)); is(is_in, Set(String)); is(others, List(String))
	local function add(type_)
		--: is(type_, String)
		if there[type_] and not is_in[type_] then out[#out + 1], is_in[type_] = type_, true end
	end
	for _, one in ipairs(types) do if one:find("^application/x%-everything%-") then add(one) end end
	add("text/uri-list")
	add("x-special/gnome-copied-files")
	local has_text, is_rich, is_compressed = false, false, false
	for _, one in ipairs(types) do has_text = has_text or M.is_text(one) end
	for _, one in ipairs(RICH) do is_rich = is_rich or there[one] == true end
	for _, one in ipairs(COMPRESSED) do is_compressed = is_compressed or there[one] == true end
	there[M.TEXT] = has_text or nil
	-- Office programs offer a picture of the text as well.
	if is_rich then add(M.TEXT) end
	for _, one in ipairs(COMPRESSED) do add(one) end
	if not is_compressed then
		for _, one in ipairs({ "image/tiff", "image/bmp" }) do if #out == 0 or not M.is_picture(out[#out] or "") then add(one) end end
	end
	add(M.TEXT)
	add("text/html")
	for _, one in ipairs(types) do
		-- Without a slash it's an X11 target and no format, such as TARGETS. The portal's is a key that is only valid for a moment.
		if one:find("/", 1, true) and not is_in[one] and not M.is_text(one) and not IS_UNCOMPRESSED[one] and one ~= "application/vnd.portal.filetransfer" and one ~= "application/vnd.portal.files" then others[#others + 1] = one end
	end
	table.sort(others)
	for _, one in ipairs(others) do add(one) end
	return out
end
--: is_function(M.chosen, { List(String) }, { List(String) })

function M.ending(type_)
	--: is(type_, String)
	return ENDINGS[type_] or M.is_text(type_) and ".txt" or ".bin"
end
--: is_function(M.ending, { String }, { String })

function M.label(type_)
	--: is(type_, String)
	if M.is_text(type_) then return "Plain text" end
	if type_ == "text/html" then return "Formatted text" end
	if type_ == "text/rtf" or type_ == "application/rtf" then return "Formatted text (RTF)" end
	if type_ == "text/uri-list" or type_ == "application/x-everything-things" then return "Files" end
	if type_ == "application/x-everything-cells" then return "Table" end
	local picture = type_:match("^image/([%w]+)")
	if picture then return "Picture (" .. (picture == "jpeg" and "JPEG" or picture:upper()) .. ")" end
	return nil
end
--: is_function(M.label, { String }, { Optional(String) })

function M.line(text, most_bytes)
	--: is(text, String); is(most_bytes, Number)
	local line = text:match("[^%c%s][^\r\n]*")
	if not line then return nil end
	local short = line:sub(1, most_bytes + 1):gsub("%c", " "):gsub("%s+", " ")
	if #short > most_bytes then short = short:sub(1, most_bytes):gsub("[\192-\255][\128-\191]*$", "") .. "…" end
	return (short:gsub("%s+$", ""))
end
--: is_function(M.line, { String, Number }, { Optional(String) })

function M.file_name(text, ending)
	--: is(text, String); is(ending, String)
	-- Names with a dot at the beginning count as hidden.
	local line = (M.line(text, 60) or "Text"):gsub("[/\\:*?\"<>|]", " "):gsub("%s+", " "):gsub("^[%s.]+", ""):gsub("[%s.]+$", "")
	return (line == "" and "Text" or line) .. ending
end
--: is_function(M.file_name, { String, String }, { String })

return M
