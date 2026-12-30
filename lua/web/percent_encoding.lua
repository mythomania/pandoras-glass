-- Percent-encoding (RFC 3986, 2.1). In a page, page/web/percent_encoding.js replaces this file, as texts have no bytes there.
--
--   percent.decoded(text) -> without percent signs
--   percent.key(text) -> a key or a value as a part of an address (web.resource_addresses): only what separates the parts there is encoded, and bytes that JSON can't have
--   percent.file(path) -> the address of a file on this computer (RFC 8089)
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

function M.encode_key(text)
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

-- RFC 3986: what isn't unreserved or a separator is encoded.
function M.file_url_from_path(path)
	--: is(path, String)
	--: returns(String)
	return "file://" .. path:gsub("[^%w%-%._~/]", function(character)
		--: is(character, String)
		return ("%%%02X"):format(character:byte() or 0)
	end)
end

return M
