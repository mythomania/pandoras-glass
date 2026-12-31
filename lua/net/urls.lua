-- Parses, resolves and writes URLs (RFC 3986).
local M = {}

-- scheme, host: In lowercase. port: As given, or the default port of the scheme. path: As written, or "/" if a URL with a host has none.
-- query, fragment: Without "?" and "#". userinfo: What comes before "@", such as a user name and password, so don't show it to people.
--: Url = { scheme = String, userinfo = Optional(String), host = String, port = Optional(Number), path = String, query = Optional(String), fragment = Optional(String) }

local DEFAULT_PORTS = { http = 80, https = 443, ftp = 21 }
--: is(DEFAULT_PORTS, Map(String, Number))

-- RFC 3986, section 5.2.4.
local function remove_dot_segments(path)
	--: is(path, String)
	--: returns(String)
	local segments, ends_with_slash = {}, false
	--: is(segments, List(String))
	for segment in (path .. "/"):gmatch("([^/]*)/") do
		ends_with_slash = segment == "." or segment == ".."
		if segment == ".." then segments[#segments > 1 and #segments or 2] = nil elseif segment ~= "." then segments[#segments + 1] = segment end
	end
	return table.concat(segments, "/") .. (ends_with_slash and "/" or "")
end

local function split_query_and_fragment(text)
	--: is(text, String)
	--: returns(String, Optional(String), Optional(String))
	local before_fragment, fragment = text:match("^([^#]*)#(.*)$")
	local without_fragment = before_fragment or text
	local path, query = without_fragment:match("^([^?]*)%?(.*)$")
	return path or without_fragment, query, fragment
end

local function clean_input(text)
	--: is(text, String)
	--: returns(String)
	-- Browsers do the same: characters that a URL can't contain are percent-encoded.
	return (text:gsub("^%s+", ""):gsub("%s+$", ""):gsub("[\r\n\t]", ""):gsub("[%z\1-\32\"<>\127-\255]", function(character)
		--: is(character, String)
		return ("%%%02X"):format(character:byte() or 0)
	end))
end

-- Returns nil if the text has no scheme, or if the host of an http, https or ftp URL is missing or invalid.
function M.parse_url(text)
	--: is(text, String)
	--: returns(Optional(Url))
	local scheme, after_scheme = clean_input(text):match("^(%a[%w+.-]*):(.*)$")
	if not scheme or not after_scheme then return nil end
	scheme = scheme:lower()
	local before_query, query, fragment = split_query_and_fragment(after_scheme)
	local authority, path = before_query:match("^//([^/]*)(.*)$")
	if not authority or not path then return { scheme = scheme, userinfo = nil, host = "", port = nil, path = before_query, query = query, fragment = fragment } end
	local userinfo, host = authority:match("^(.*)@([^@]*)$")
	host = host or authority
	local name, port = host:match("^(.-):(%d*)$")
	-- The colons in an IPv6 address such as "[::1]" don't separate a port.
	if name and name:find("^%[") and not name:find("%]$") then name, port = nil, nil end
	host = (name or host):lower()
	if DEFAULT_PORTS[scheme] and (host == "" or not (host:find("^[%w%-._~!$&'()*+,;=]+$") or host:find("^%[[%x:.]+%]$"))) then return nil end
	return { scheme = scheme, userinfo = userinfo, host = host, port = tonumber(port or "") or DEFAULT_PORTS[scheme], path = path == "" and "/" or remove_dot_segments(path), query = query, fragment = fragment }
end

function M.serialize_url(url)
	--: is(url, Url)
	--: returns(String)
	local port, userinfo, query, fragment = url.port, url.userinfo, url.query, url.fragment
	return url.scheme .. ":" .. ((url.host ~= "" or url.scheme == "file") and "//" .. (userinfo and userinfo .. "@" or "") .. url.host .. (port and port ~= DEFAULT_PORTS[url.scheme] and (":%d"):format(port) or "") or "")
		.. url.path .. (query and "?" .. query or "") .. (fragment and "#" .. fragment or "")
end

-- Returns the path and query, which an HTTP request begins with, such as "/a?b".
function M.get_request_target(url)
	--: is(url, Url)
	--: returns(String)
	local query = url.query
	return url.path .. (query and "?" .. query or "")
end

-- Resolves a reference in a document at `base`, such as "../a?b" or a whole URL. Returns nil if it's an invalid URL.
function M.resolve_reference(base, reference)
	--: is(base, Url)
	--: is(reference, String)
	--: returns(Optional(Url))
	local absolute_url = M.parse_url(reference)
	if absolute_url then return absolute_url end
	if reference:find("^%s*%a[%w+.-]*:") then return nil end
	local cleaned = clean_input(reference)
	if cleaned:find("^//") then return M.parse_url(base.scheme .. ":" .. cleaned) end
	local path, query, fragment = split_query_and_fragment(cleaned)
	local resolved = { scheme = base.scheme, userinfo = base.userinfo, host = base.host, port = base.port, path = path, query = query, fragment = fragment } --: is(resolved, Url)
	if path == "" then
		resolved.path = base.path
		if not query then resolved.query = base.query end
	elseif path:sub(1, 1) ~= "/" then resolved.path = remove_dot_segments((base.path:match("^(.*/)") or "/") .. path)
	else resolved.path = remove_dot_segments(path) end
	return resolved
end

return M
