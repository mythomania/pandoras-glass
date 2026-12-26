-- Names for files whose content another program gave, without a file of its own.
--
--   naming.of_bytes(name, address, type) -> a name that ends as the type wants it, or nil if nothing says one. name: what the other program calls it; address: where it is from
--   naming.of_link(address, title) -> the name of a file that holds only an address. naming.link_file(address) -> its content
--   naming.is_converted(name, address) -> whether this picture isn't of the type that its address names. True as well if the address names none
--   naming.ending(type) -> ".png" and so on, or ""
local M = {}

-- The usual one first.
local ENDINGS = { ["image/png"] = { "png" }, ["image/jpeg"] = { "jpg", "jpeg", "jpe", "jfif" }, ["image/gif"] = { "gif" }, ["image/webp"] = { "webp" }, ["image/avif"] = { "avif" }, ["image/bmp"] = { "bmp" }, ["image/svg+xml"] = { "svg" },
	["image/tiff"] = { "tiff", "tif" }, ["image/apng"] = { "png", "apng" }, ["audio/flac"] = { "flac" }, ["audio/ogg"] = { "ogg", "oga", "opus" }, ["audio/mpeg"] = { "mp3" }, ["audio/wav"] = { "wav" }, ["audio/x-wav"] = { "wav" } }
--: is(ENDINGS, Map(String, List(String)))
-- Most file systems allow 255 bytes. What follows is for a number that makes it unique, and the ending.
local LONGEST = 200

function M.ending(type_)
	--: is(type_, Optional(String))
	local known = ENDINGS[type_ or ""]
	return known and "." .. (known[1] or "") or ""
end
--: is_function(M.ending, { Optional(String) }, { String })

-- As one name of a file: no folders, nothing invisible, not hidden.
local function clean(name)
	--: is(name, String)
	name = name:gsub("[%z\1-\31\127]", " "):gsub('[/\\:*?"<>|]', "-"):gsub("%s+", " "):gsub("^[%s.]+", ""):gsub("[%s.]+$", "")
	if #name > LONGEST then
		name = name:sub(1, LONGEST)
		-- Not in the middle of a character of UTF-8.
		name = name:gsub("[\192-\255][\128-\191]*$", "")
	end
	return name
end
--: is_function(clean, { String }, { String })

local function decoded(text)
	--: is(text, String)
	return (text:gsub("%%(%x%x)", function(code) return string.char(tonumber(code, 16) or 0) end))
end
--: is_function(decoded, { String }, { String })

function M.of_bytes(name, address, type_)
	--: is(name, Optional(String)); is(address, Optional(String)); is(type_, Optional(String))
	local out = name and clean(name:match("([^/\\]+)[/\\]*$") or "") or ""
	if out == "" and address then
		local path = address:gsub("[?#].*$", ""):match("^%a[%w+.-]*://[^/]+/(.*)$") or ""
		out = clean(decoded(path:match("([^/]+)/*$") or ""))
	end
	if out == "" then return nil end
	local known = ENDINGS[type_ or ""]
	if not known then return out end
	local own, ending = out:match("^(.+)%.(%w+)$")
	for _, one in ipairs(known) do if ending and ending:lower() == one then return out end end
	-- A browser gives a JPEG as PNG, too, and the name is still that of the JPEG.
	local is_other = false
	for _, all in pairs(ENDINGS) do for _, one in ipairs(all) do if ending and ending:lower() == one then is_other = true end end end
	return (is_other and own or out) .. M.ending(type_)
end
--: is_function(M.of_bytes, { Optional(String), Optional(String), Optional(String) }, { Optional(String) })

local function type_of(name)
	--: is(name, String)
	local ending = (name:match("%.(%w+)$") or ""):lower()
	for type_, all in pairs(ENDINGS) do
		for _, one in ipairs(all) do if one == ending and type_ ~= "image/apng" then return type_ end end
	end
	return nil
end
--: is_function(type_of, { String }, { Optional(String) })

function M.is_converted(name, address)
	--: is(name, String); is(address, String)
	local own = type_of(name)
	return own ~= nil and own:find("^image/") ~= nil and type_of((address:gsub("[?#].*$", ""))) ~= own
end
--: is_function(M.is_converted, { String, String }, { Boolean })

function M.of_link(address, title)
	--: is(address, String); is(title, Optional(String))
	local out = title and clean(title) or ""
	if out == "" then out = clean((address:gsub("^%a[%w+.-]*:/*", ""):gsub("[?#].*$", ""))) end
	return (out == "" and "Link" or out) .. ".url"
end
--: is_function(M.of_link, { String, Optional(String) }, { String })

-- As Windows and browsers write it, which KDE and others read, too.
function M.link_file(address)
	--: is(address, String)
	return "[InternetShortcut]\r\nURL=" .. address:gsub("[%c]", "") .. "\r\n"
end
--: is_function(M.link_file, { String }, { String })

return M
