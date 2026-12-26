-- Percent-encoding (RFC 3986, 2.1). In a page, page/web/percent.js replaces this file, as texts have no bytes there.
--
--   percent.decoded(text) -> without percent signs
local M = {}

function M.decoded(text)
	--: is(text, String)
	return (text:gsub("%%(%x%x)", function(digits)
		--: is(digits, String)
		return string.char(tonumber(digits, 16) or 0)
	end))
end

return M
