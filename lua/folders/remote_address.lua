-- The address of a folder on another machine, as people type it and as it's kept.
--
--   remote_address.read(text, is_named) -> an Address, or nil and why it isn't one, as a sentence for the person
--     "sftp://[user@]host[:port][/path]" and "ssh://…": the path is absolute, "/~/a" is "a" in the folder that the login leads to, and no path is that folder (as in
--       draft-ietf-secsh-scp-sftp-ssh-uri-04, section 4, except that it has no "~")
--     "[user@]host:path", as scp takes it: the path is seen from the login folder unless it begins with "/"
--     is_named: the text is known to be an address, so "host:path" without a user counts too, and "host" alone for its login folder. Otherwise it could be a word of the search, such as "in:games"
--   remote_address.write(address) -> the one text for it, which read gives the same Address for
--   remote_address.server_of(address) -> what its connection is told apart by: the same for all folders that one login reaches
--   remote_address.shown(address) -> for people: without what the usual way of writing leaves out
--   remote_address.below(address, names) -> the Address of what these names lead to from there
--   remote_address.above(address) -> the Address of the folder that it's in; nil: it's the root, or the login folder, which nobody knows the parent of
--
-- Address: scheme: "sftp". host: a name, an address, or what the person's ssh settings call a machine. user, port: nil: what ssh takes by itself. path: absolute, or seen from the
--   login folder if it doesn't begin with "/"; "": that folder
local percent = require("web.percent")

local M = {}

--: Address = { scheme = String, user = Optional(String), host = String, port = Optional(Number), path = String }

-- Bytes that end a part of an address, or that an address can't have unwritten (RFC 3986, 2.2 and 2.3).
local function coded(text, kept)
	--: is(text, String); is(kept, String)
	local function write(one)
		--: is(one, String)
		return ("%%%02X"):format(one:byte() or 0)
	end
	if kept == "/" then return (text:gsub("[^%w%-%._~/]", write)) end
	return (text:gsub("[^%w%-%._~]", write))
end
--: is_function(coded, { String, String }, { String })

-- Without "." and empty parts; ".." leaves a folder, but never the top.
local function tidy(path)
	--: is(path, String)
	local parts, is_absolute = {}, path:sub(1, 1) == "/" --: is(parts, List(String))
	for part in path:gmatch("[^/]+") do
		if part == ".." then
			if #parts > 0 and parts[#parts] ~= ".." then parts[#parts] = nil elseif not is_absolute then parts[#parts + 1] = part end
		elseif part ~= "." then parts[#parts + 1] = part end
	end
	return (is_absolute and "/" or "") .. table.concat(parts, "/")
end
--: is_function(tidy, { String }, { String })

local function made(user, host, port, path)
	--: is(user, Optional(String)); is(host, String); is(port, Optional(String)); is(path, String)
	if user == "" then user = nil end
	-- A host that begins with "-" would be read as an option by ssh.
	if host == "" or host:find("^%-") or host:find("[%s%z/\\]") then return nil, "“" .. host .. "” isn't a valid host name." end
	if user and (user:find("^%-") or user:find("[%s%z:/]")) then return nil, "“" .. user .. "” isn't a valid user name." end
	local number = nil --: is(number, Optional(Number))
	if port and port ~= "" then
		number = tonumber(port)
		if not number or not port:find("^%d+$") or number < 1 or number > 65535 then return nil, "“" .. port .. "” isn't a valid port." end
	end
	if path:find("%z") then return nil, "The path isn't valid." end
	local address = { scheme = "sftp", user = user, host = host, port = number, path = tidy(path) } --: is(address, Address)
	return address, nil
end
--: is_function(made, { Optional(String), String, Optional(String), String }, { Optional(Address), Optional(String) })

function M.read(text, is_named)
	--: is(text, String); is(is_named, Boolean)
	text = text:match("^%s*(.-)%s*$") or ""
	local scheme, rest = text:match("^(%a[%w+.-]*)://(.*)$")
	if scheme and rest then
		scheme = scheme:lower()
		if scheme ~= "sftp" and scheme ~= "ssh" then return nil, "Addresses that start with “" .. scheme .. "://” aren't supported." end
		local authority, path = rest:match("^([^/]*)(.*)$")
		if not authority or not path then return nil, "Not a valid address." end
		local user, server = authority:match("^(.*)@([^@]*)$")
		server = server or authority
		-- A password in an address would be kept with it, and shown.
		if user and user:find(":", 1, true) then return nil, "Enter the address without the password. You're asked for it when it's needed." end
		local host, port = server:match("^%[(.*)%]:?(%d*)$")
		if not host then host, port = server:match("^([^:]*):?(.*)$") end
		path = percent.decoded(path)
		if path == "/~" or path:sub(1, 3) == "/~/" then path = path:sub(4) elseif path == "/" and scheme == "ssh" then path = "" end
		return made(user and percent.decoded(user), percent.decoded(host or ""), port, path)
	end
	local server, path = text:match("^([^:/%s]+):(.*)$")
	-- A host alone, where nothing else can be meant: the folder that the login leads to.
	if not server and is_named and text:find("^[^:/%s]+$") then server, path = text, "" end
	if not server or not path then return nil, "Not a valid address. Enter it as sftp://host/path or host:path." end
	local user, host = server:match("^(.*)@([^@]*)$")
	if not user and not is_named then return nil, "Not a valid address. Enter it as sftp://host/path or host:path." end
	-- "C:\…" and "a:b c" are no machines.
	if path:find("^\\") or path:find("^//") then return nil, "Not a valid address. Enter it as sftp://host/path or host:path." end
	return made(user, host or server, nil, path)
end
--: is_function(M.read, { String, Boolean }, { Optional(Address), Optional(String) })

local function server(address, user)
	--: is(address, Address); is(user, Optional(String))
	local host = address.host
	if host:find(":", 1, true) then host = "[" .. host .. "]" else host = coded(host, "") end
	return (user and coded(user, "") .. "@" or "") .. host .. (address.port and ":" .. address.port or "")
end
--: is_function(server, { Address, Optional(String) }, { String })

function M.write(address)
	--: is(address, Address)
	local path = address.path
	return "sftp://" .. server(address, address.user) .. (path:sub(1, 1) == "/" and coded(path, "/") or path == "" and "" or "/~/" .. coded(path, "/"))
end
--: is_function(M.write, { Address }, { String })

function M.server_of(address)
	--: is(address, Address)
	return server(address, address.user)
end
--: is_function(M.server_of, { Address }, { String })

function M.shown(address)
	--: is(address, Address)
	local path = address.path
	local host = address.host:find(":", 1, true) and "[" .. address.host .. "]" or address.host
	return "sftp://" .. (address.user and address.user .. "@" or "") .. host .. (address.port and ":" .. address.port or "") .. (path:sub(1, 1) == "/" and path or path == "" and "" or "/~/" .. path)
end
--: is_function(M.shown, { Address }, { String })

function M.below(address, names)
	--: is(address, Address); is(names, List(String))
	local path = address.path
	for _, name in ipairs(names) do path = (path == "/" or path == "") and path .. name or path .. "/" .. name end
	local own = { scheme = address.scheme, user = address.user, host = address.host, port = address.port, path = path } --: is(own, Address)
	return own
end
--: is_function(M.below, { Address, List(String) }, { Address })

function M.above(address)
	--: is(address, Address)
	local path = address.path
	if path == "/" or path == "" then return nil end
	local parent = path:match("^(.*)/[^/]+$")
	if not parent then parent = "" elseif parent == "" then parent = "/" end
	local own = { scheme = address.scheme, user = address.user, host = address.host, port = address.port, path = parent } --: is(own, Address)
	return own
end
--: is_function(M.above, { Address }, { Optional(Address) })

-- What a folder at this address is called in a window: its own name, or the machine for the folder that the login leads to.
function M.name_of(address)
	--: is(address, Address)
	return address.path:match("([^/]+)$") or address.host
end
--: is_function(M.name_of, { Address }, { String })

return M
