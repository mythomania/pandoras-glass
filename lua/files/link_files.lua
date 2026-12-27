-- Files that hold only an address of the web, as Windows and browsers write them, which KDE and others read, too.
--
--   link_files.address_of(text) -> the address, if that is all there is in the text, or nil
--   link_files.name(address, title) -> the name of the file. title: what its page is called, if known. link_files.content(address)
local texts = require("unicode.texts")

local M = {}

-- In bytes, for file systems that allow 255: what makes the name unique, and the ending, are added.
local LONGEST = 200

function M.address_of(text)
	--: is(text, String)
	return text:match("^%s*([Hh][Tt][Tt][Pp][Ss]?://%S+)%s*$")
end
--: is_function(M.address_of, { String }, { Optional(String) })

-- No folders, nothing invisible, not hidden.
local function clean(name)
	--: is(name, String)
	name = name:gsub("%c", " "):gsub('[/\\:*?"<>|]', "-"):gsub("%s+", " ")
	local most = LONGEST
	while texts.size(name) > LONGEST do
		name = texts.first(name, most)
		most = most - 10
	end
	return (name:gsub("^[%s.]+", ""):gsub("[%s.]+$", ""))
end
--: is_function(clean, { String }, { String })

function M.name(address, title)
	--: is(address, String); is(title, Optional(String))
	local out = title and clean(title) or ""
	if out == "" then out = clean((address:gsub("^%a[%w+.-]*:/*", ""):gsub("[?#].*$", ""):gsub("/+$", ""))) end
	return (out == "" and "Link" or out) .. ".url"
end
--: is_function(M.name, { String, Optional(String) }, { String })

function M.content(address)
	--: is(address, String)
	return "[InternetShortcut]\r\nURL=" .. address:gsub("%c", "") .. "\r\n"
end
--: is_function(M.content, { String }, { String })

return M
