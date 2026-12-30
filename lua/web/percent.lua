-- Percent-encoding (RFC 3986, 2.1). In a page, page/web/percent.js replaces this file, as texts have no bytes there.
--
--   percent.decoded(text) -> without percent signs
--   percent.key(text) -> a key or a value as a part of an address (web.resource_urls): only what separates the parts there is encoded, and bytes that JSON can't have
--   percent.file(path) -> the address of a file on this computer (RFC 8089)
local json = require("web.json")

local M = {}

function M.decoded(text)
	--: is(text, String)
	--: returns(String)
	return (text:gsub("%%(%x%x)", function(digits)
		--: is(digits, String)
		return string.char(tonumber(digits, 16) or 0)
	end))
end

function M.key(text)
	--: is(text, String)
	--: returns(String)
	local function encoded(c)
		--: is(c, String)
		--: returns(String)
		return ("%%%02X"):format(c:byte() or 0)
	end
	local out = text:gsub("[%z\1-\31/#%%+~]", encoded)
	return json.is_utf8(text) and out or (out:gsub("[\128-\255]", encoded))
end

-- RFC 3986: what isn't unreserved or a separator is encoded.
function M.file(path)
	--: is(path, String)
	--: returns(String)
	return "file://" .. path:gsub("[^%w%-%._~/]", function(c)
		--: is(c, String)
		return ("%%%02X"):format(c:byte() or 0)
	end)
end

return M
