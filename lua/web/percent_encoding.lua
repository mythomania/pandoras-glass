-- Percent-encoding for URLs (RFC 3986, section 2.1). In a page, page/web/percent_encoding.js replaces this file, because strings aren't
-- bytes there.
local json = require("web.json")

local M = {}

function M.decode(text)
	--: is(text, String)
	--: returns(String)
	return (text:gsub("%%(%x%x)", function(digits)
		--: is(digits, String)
		return string.char(tonumber(digits, 16) or 0)
	end))
end

-- Encodes a key or an argument for use in an address of lua/web/resource_addresses.lua. Only encodes control characters, the characters
-- that have a meaning in such an address, and, if the text isn't valid UTF-8, all bytes that aren't ASCII, as JSON can't contain them.
function M.encode_resource_address_part(text)
	--: is(text, String)
	--: returns(String)
	local function encode_character(character)
		--: is(character, String)
		--: returns(String)
		return ("%%%02X"):format(character:byte() or 0)
	end
	local encoded_text = text:gsub("[%z\1-\31/#%%+~]", encode_character)
	return json.is_utf8(text) and encoded_text or (encoded_text:gsub("[\128-\255]", encode_character))
end

-- Returns the file URL (RFC 8089) of an absolute path. Encodes all characters except "/" and the unreserved ones (RFC 3986, section 2.3).
function M.file_url_from_path(path)
	--: is(path, String)
	--: returns(String)
	return "file://" .. path:gsub("[^%w%-%._~/]", function(character)
		--: is(character, String)
		return ("%%%02X"):format(character:byte() or 0)
	end)
end

return M
