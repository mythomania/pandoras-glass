-- Where links in a thing lead that a person presses, such as in a Markdown file.
--
--   links.is_web(address) -> whether a browser or a mail program opens it: http:, https:, mailto: and "//host"
--   links.is_followed(address) -> whether it's one of these, or has no scheme: what runs something, such as javascript:, isn't
--   links.own(address) -> the address of a thing in this program (pdog.resource's `at`) that the link leads to, or nil. links.to(at) -> the link that leads to the thing
--     at an address: a web address as it is, an address of this program with links.OWN before it, so that it can be told from the path of a file.
--     Such a link is followed where a person put it, on a board; in a document it isn't (is_followed, and pages.document_view lets no other scheme through)
--   links.names(address) -> the names on the way to a file, and whether it begins at the root; nil: the address has another scheme, or leads nowhere. ".." is one folder up. What is behind "?" or "#" is left out
--   links.path(from, address) -> the path of the file, seen from the one with the path `from`, or nil
--   links.loaded(address) -> the whole address of a picture on the web, or nil
--   links.offer(address) -> what stands instead of a picture on the web that isn't loaded, as pages.from_document takes it. links.offered(to) -> the address that such a link is for, or nil
--   links.failure(address, why) -> what stands instead of one that couldn't be loaded. links.again(to) -> the address that such a link is for, or nil
local percent = require("web.percent_encoding")
local texts = require("unicode.text_operations")

local M = {}

function M.is_web(address)
	--: is(address, String)
	--: returns(Boolean)
	local scheme = address:match("^(%a[%w+.-]*):")
	scheme = scheme and texts.lowercase_ascii(scheme)
	return scheme == "http" or scheme == "https" or scheme == "mailto" or texts.starts_with(address, "//")
end

M.OWN = "pdog:"
-- What boards have in them from before the program's name changed.
local EARLIER_OWN = "everything:"
function M.resource_address_from_link(address)
	--: is(address, String)
	--: returns(Optional(String))
	local at = texts.strip_prefix(address, M.OWN) or texts.strip_prefix(address, EARLIER_OWN)

	return at ~= "" and at or nil
end
function M.link_from_resource_address(at)
	--: is(at, String)
	--: returns(String)
	return M.is_web(at) and at or M.OWN .. at
end

function M.is_followed(address)
	--: is(address, String)
	--: returns(Boolean)
	-- Browsers leave out what can't be seen in a scheme, so nothing with it counts as having none.
	return M.is_web(address) or not address:find("[%z\1-\32]") and not (address:match("^[^/?#]*") or ""):find(":", 1, true)
end

-- It has no scheme, so it's followed as any link, and leads to no file.
--: Offer = { label = String, target_url = Optional(String) }
local OFFER = "?load="
function M.loaded(address)
	--: is(address, String)
	--: returns(Optional(String))
	if texts.starts_with(address, "//") then return "https:" .. address end
	return M.is_web(address) and not texts.starts_with(texts.lowercase_ascii(address), "mailto:") and address or nil
end
function M.offer(address)
	--: is(address, String)
	--: returns(Offer)
	return { label = "Image from " .. (address:match("^[^/]*//([^/?#]*)") or address), target_url = OFFER .. address }
end
function M.image_address_from_load_link(to)
	--: is(to, String)
	--: returns(Optional(String))
	return texts.starts_with(to, OFFER) and to:match("^%?load=(.*)$") or nil
end

local AGAIN = "?again="
function M.failure(address, why)
	--: is(address, String); is(why, String)
	--: returns(Offer)
	local host = address:match("^[^/]*//([^/?#]*)") or address
	local first = texts.first_code_points(why, 1)
	return { label = "Can't load the image from " .. host .. ". " .. texts.uppercase_ascii(first) .. (texts.strip_prefix(why, first) or "") .. (texts.last_code_points(why, 1) == "." and "" or ".") .. " Try again", target_url = AGAIN .. address }
end
function M.image_address_from_retry_link(to)
	--: is(to, String)
	--: returns(Optional(String))
	return texts.starts_with(to, AGAIN) and to:match("^%?again=(.*)$") or nil
end

function M.names(address)
	--: is(address, String)
	--: returns(Optional(List(String)), Boolean)
	-- Org writes "file:" before a path.
	local after = texts.strip_prefix(address, "file:")
	if after and not texts.starts_with(after, "//") then address = after end
	local path, out = address:match("^[^?#]*") or "", {} --: is(out, List(String))
	if path == "" or address:find("^%a[%w+.-]*:") or texts.starts_with(address, "//") then return nil, false end
	for one in path:gmatch("[^/]+") do
		local name = percent.decode(one)
		-- A name with "/" in it would lead elsewhere than it says.
		if name:find("[/%z]") then return nil, false end
		if name ~= "." then out[#out + 1] = name end
	end
	return out, texts.starts_with(path, "/")
end

function M.path(from, address)
	--: is(from, String); is(address, String)
	--: returns(Optional(String))
	local names, is_rooted = M.names(address)
	if not names then return nil end
	local out = {} --: is(out, List(String))
	if not is_rooted then for one in (from:match("^(.*)/[^/]*$") or ""):gmatch("[^/]+") do out[#out + 1] = one end end
	for _, one in ipairs(names) do if one == ".." then out[#out] = nil else out[#out + 1] = one end end
	return "/" .. table.concat(out, "/")
end

return M
