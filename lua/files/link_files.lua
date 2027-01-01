-- Files that hold only an address of the web, as Windows and browsers write them, which KDE and others read, too.
--
--   link_files.address_of(text) -> the address, if that is all there is in the text, or nil
--   link_files.name(address, title) -> the name of the file. title: what its page is called, if known. link_files.content(address)
local texts = require("unicode.text_operations")

local M = {}

-- In bytes, for file systems that allow 255: what makes the name unique, and the ending, are added.
local MAX_NAME_BYTES = 200

function M.find_web_address(text)
	--: is(text, String)
	--: returns(Optional(String))
	return text:match("^%s*([Hh][Tt][Tt][Pp][Ss]?://%S+)%s*$")
end

-- No folders, nothing invisible, not hidden.
local function sanitize_name(name)
	--: is(name, String)
	--: returns(String)
	name = name:gsub("%c", " "):gsub('[/\\:*?"<>|]', "-"):gsub("%s+", " ")
	local max_code_points = MAX_NAME_BYTES
	while texts.utf8_byte_count(name) > MAX_NAME_BYTES do
		name = texts.first_code_points(name, max_code_points)
		max_code_points = max_code_points - 10
	end
	return (name:gsub("^[%s.]+", ""):gsub("[%s.]+$", ""))
end

function M.create_shortcut_file_name(address, title)
	--: is(address, String); is(title, Optional(String))
	--: returns(String)
	local stem = title and sanitize_name(title) or ""
	if stem == "" then stem = sanitize_name((address:gsub("^%a[%w+.-]*:/*", ""):gsub("[?#].*$", ""):gsub("/+$", ""))) end
	return (stem == "" and "Link" or stem) .. ".url"
end

function M.create_shortcut_content(address)
	--: is(address, String)
	--: returns(String)
	return "[InternetShortcut]\r\nURL=" .. address:gsub("%c", "") .. "\r\n"
end

return M
