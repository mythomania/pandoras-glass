-- Addresses on the web and elsewhere (RFC 3986), taken apart and put together.
--
--   addresses.read(text) -> an Address, or nil if it isn't one with a scheme
--   addresses.write(address) -> text
--   addresses.inside(base, text) -> the Address that text means in a document at base, or nil: "../a?b" as well as a whole one
--   addresses.target(address) -> what a request over HTTP begins with: "/a?b"
--   Address: scheme and host in small letters. port: as said, or what the scheme usually has, or nil. path: as written, and "/" if there is none with a host.
--     query, fragment: without "?" and "#", or nil. login: what is before "@", or nil: whoever writes an address for people leaves that out
local M = {}

--: Address = { scheme = String, login = Optional(String), host = String, port = Optional(Number), path = String, query = Optional(String), fragment = Optional(String) }

local PORTS = { http = 80, https = 443, ftp = 21 }
--: is(PORTS, Map(String, Number))

-- RFC 3986, section 5.2.4.
local function without_dots(path)
	--: is(path, String)
	local all, is_open = {}, false
	--: is(all, List(String))
	for part in (path .. "/"):gmatch("([^/]*)/") do
		is_open = part == "." or part == ".."
		if part == ".." then all[#all > 1 and #all or 2] = nil elseif part ~= "." then all[#all + 1] = part end
	end
	return table.concat(all, "/") .. (is_open and "/" or "")
end
--: is_function(without_dots, { String }, { String })

local function split(text)
	--: is(text, String)
	local before, fragment = text:match("^([^#]*)#(.*)$")
	local rest = before or text
	local path, query = rest:match("^([^?]*)%?(.*)$")
	return path or rest, query, fragment
end
--: is_function(split, { String }, { String, Optional(String), Optional(String) })

local function clean(text)
	--: is(text, String)
	-- As browsers do it: what can't be in one is written so that it can.
	return (text:gsub("^%s+", ""):gsub("%s+$", ""):gsub("[\r\n\t]", ""):gsub("[%z\1-\32\"<>\127-\255]", function(one)
		--: is(one, String)
		return ("%%%02X"):format(one:byte() or 0)
	end))
end
--: is_function(clean, { String }, { String })

function M.read(text)
	--: is(text, String)
	local scheme, rest = clean(text):match("^(%a[%w+.-]*):(.*)$")
	if not scheme or not rest then return nil end
	scheme = scheme:lower()
	local before, query, fragment = split(rest)
	local place, path = before:match("^//([^/]*)(.*)$")
	if not place or not path then return { scheme = scheme, login = nil, host = "", port = nil, path = before, query = query, fragment = fragment } end
	local login, host = place:match("^(.*)@([^@]*)$")
	host = host or place
	local name, port = host:match("^(.-):(%d*)$")
	-- "[::1]:80"
	if name and name:find("^%[") and not name:find("%]$") then name, port = nil, nil end
	host = (name or host):lower()
	if PORTS[scheme] and (host == "" or not (host:find("^[%w%-._~!$&'()*+,;=]+$") or host:find("^%[[%x:.]+%]$"))) then return nil end
	return { scheme = scheme, login = login, host = host, port = tonumber(port or "") or PORTS[scheme], path = path == "" and "/" or without_dots(path), query = query, fragment = fragment }
end
--: is_function(M.read, { String }, { Optional(Address) })

function M.write(address)
	--: is(address, Address)
	local port, login, query, fragment = address.port, address.login, address.query, address.fragment
	return address.scheme .. ":" .. ((address.host ~= "" or address.scheme == "file") and "//" .. (login and login .. "@" or "") .. address.host .. (port and port ~= PORTS[address.scheme] and (":%d"):format(port) or "") or "")
		.. address.path .. (query and "?" .. query or "") .. (fragment and "#" .. fragment or "")
end
--: is_function(M.write, { Address }, { String })

function M.target(address)
	--: is(address, Address)
	local query = address.query
	return address.path .. (query and "?" .. query or "")
end
--: is_function(M.target, { Address }, { String })

function M.inside(base, text)
	--: is(base, Address)
	--: is(text, String)
	local whole = M.read(text)
	if whole then return whole end
	if text:find("^%s*%a[%w+.-]*:") then return nil end
	local written = clean(text)
	if written:find("^//") then return M.read(base.scheme .. ":" .. written) end
	local path, query, fragment = split(written)
	local own = { scheme = base.scheme, login = base.login, host = base.host, port = base.port, path = path, query = query, fragment = fragment } --: is(own, Address)
	if path == "" then
		own.path = base.path
		if not query then own.query = base.query end
	elseif path:sub(1, 1) ~= "/" then own.path = without_dots((base.path:match("^(.*/)") or "/") .. path)
	else own.path = without_dots(path) end
	return own
end
--: is_function(M.inside, { Address, String }, { Optional(Address) })

return M
