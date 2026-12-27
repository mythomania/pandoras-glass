-- Where links in a thing lead that a person presses, such as in a Markdown file.
--
--   links.is_web(address) -> whether a browser or a mail program opens it: http:, https:, mailto: and "//host"
--   links.is_followed(address) -> whether it's one of these, or has no scheme: what runs something, such as javascript:, isn't
--   links.names(address) -> the names on the way to a file, and whether it begins at the root; nil: the address has another scheme, or leads nowhere. ".." is one folder up. What is behind "?" or "#" is left out
--   links.path(from, address) -> the path of the file, seen from the one with the path `from`, or nil
local percent = require("web.percent")
local texts = require("unicode.texts")

local M = {}

function M.is_web(address)
	--: is(address, String)
	local scheme = address:match("^(%a[%w+.-]*):")
	scheme = scheme and texts.fold(scheme)
	return scheme == "http" or scheme == "https" or scheme == "mailto" or texts.starts(address, "//")
end

function M.is_followed(address)
	--: is(address, String)
	-- Browsers leave out what can't be seen in a scheme, so nothing with it counts as having none.
	return M.is_web(address) or not address:find("[%z\1-\32]") and not (address:match("^[^/?#]*") or ""):find(":", 1, true)
end

function M.names(address)
	--: is(address, String)
	local path, out = address:match("^[^?#]*") or "", {} --: is(out, List(String))
	if path == "" or address:find("^%a[%w+.-]*:") or texts.starts(address, "//") then return nil, false end
	for one in path:gmatch("[^/]+") do
		local name = percent.decoded(one)
		-- A name with "/" in it would lead elsewhere than it says.
		if name:find("[/%z]") then return nil, false end
		if name ~= "." then out[#out + 1] = name end
	end
	return out, texts.starts(path, "/")
end
--: is_function(M.names, { String }, { Optional(List(String)), Boolean })

function M.path(from, address)
	--: is(from, String); is(address, String)
	local names, is_rooted = M.names(address)
	if not names then return nil end
	local out = {} --: is(out, List(String))
	if not is_rooted then for one in (from:match("^(.*)/[^/]*$") or ""):gmatch("[^/]+") do out[#out + 1] = one end end
	for _, one in ipairs(names) do if one == ".." then out[#out] = nil else out[#out + 1] = one end end
	return "/" .. table.concat(out, "/")
end
--: is_function(M.path, { String, String }, { Optional(String) })

return M
