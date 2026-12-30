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
local percent = require("web.percent_encoding")

local M = {}

--: RemoteAddress = { scheme = String, user = Optional(String), host = String, port = Optional(Number), path = String }

-- Bytes that end a part of an address, or that an address can't have unwritten (RFC 3986, 2.2 and 2.3).
local function percent_encode(text, unescaped_characters)
	--: is(text, String); is(unescaped_characters, String)
	--: returns(String)
	local function escape_character(character)
		--: is(character, String)
		--: returns(String)
		return ("%%%02X"):format(character:byte() or 0)
	end
	if unescaped_characters == "/" then return (text:gsub("[^%w%-%._~/]", escape_character)) end
	return (text:gsub("[^%w%-%._~]", escape_character))
end

-- Without "." and empty parts; ".." leaves a folder, but never the top.
local function normalize_path(path)
	--: is(path, String)
	--: returns(String)
	local parts, is_absolute = {}, path:sub(1, 1) == "/" --: is(parts, List(String))
	for path_part in path:gmatch("[^/]+") do
		if path_part == ".." then
			if #parts > 0 and parts[#parts] ~= ".." then parts[#parts] = nil elseif not is_absolute then parts[#parts + 1] = path_part end
		elseif path_part ~= "." then parts[#parts + 1] = path_part end
	end
	return (is_absolute and "/" or "") .. table.concat(parts, "/")
end

local function create_address(user, host, port, path)
	--: is(user, Optional(String)); is(host, String); is(port, Optional(String)); is(path, String)
	--: returns(Optional(RemoteAddress), Optional(String))
	if user == "" then user = nil end
	-- A host that begins with "-" would be read as an option by ssh.
	if host == "" or host:find("^%-") or host:find("[%s%z/\\]") then return nil, "“" .. host .. "” isn't a valid host name." end
	if user and (user:find("^%-") or user:find("[%s%z:/]")) then return nil, "“" .. user .. "” isn't a valid user name." end
	local port_number = nil --: is(port_number, Optional(Number))
	if port and port ~= "" then
		port_number = tonumber(port)
		if not port_number or not port:find("^%d+$") or port_number < 1 or port_number > 65535 then return nil, "“" .. port .. "” isn't a valid port." end
	end
	if path:find("%z") then return nil, "The path isn't valid." end
	local address = { scheme = "sftp", user = user, host = host, port = port_number, path = normalize_path(path) } --: is(address, RemoteAddress)
	return address, nil
end

function M.parse_address(text, is_known_address)
	--: is(text, String); is(is_known_address, Boolean)
	--: returns(Optional(RemoteAddress), Optional(String))
	text = text:match("^%s*(.-)%s*$") or ""
	local scheme, remaining_text = text:match("^(%a[%w+.-]*)://(.*)$")
	if scheme and remaining_text then
		scheme = scheme:lower()
		if scheme ~= "sftp" and scheme ~= "ssh" then return nil, "Addresses that start with “" .. scheme .. "://” aren't supported." end
		local authority, path = remaining_text:match("^([^/]*)(.*)$")
		if not authority or not path then return nil, "Not a valid address." end
		local user, host_and_port = authority:match("^(.*)@([^@]*)$")
		host_and_port = host_and_port or authority
		-- A password in an address would be kept with it, and shown.
		if user and user:find(":", 1, true) then return nil, "Enter the address without the password. You're asked for it when it's needed." end
		local host, port = host_and_port:match("^%[(.*)%]:?(%d*)$")
		if not host then host, port = host_and_port:match("^([^:]*):?(.*)$") end
		path = percent.decode(path)
		if path == "/~" or path:sub(1, 3) == "/~/" then path = path:sub(4) elseif path == "/" and scheme == "ssh" then path = "" end
		return create_address(user and percent.decode(user), percent.decode(host or ""), port, path)
	end
	local user_and_host, path = text:match("^([^:/%s]+):(.*)$")
	-- A host alone, where nothing else can be meant: the folder that the login leads to.
	if not user_and_host and is_known_address and text:find("^[^:/%s]+$") then user_and_host, path = text, "" end
	if not user_and_host or not path then return nil, "Not a valid address. Enter it as sftp://host/path or host:path." end
	local user, host = user_and_host:match("^(.*)@([^@]*)$")
	if not user and not is_known_address then return nil, "Not a valid address. Enter it as sftp://host/path or host:path." end
	-- "C:\…" and "a:b c" are no machines.
	if path:find("^\\") or path:find("^//") then return nil, "Not a valid address. Enter it as sftp://host/path or host:path." end
	return create_address(user, host or user_and_host, nil, path)
end

local function format_server(address, user)
	--: is(address, RemoteAddress); is(user, Optional(String))
	--: returns(String)
	local host = address.host
	if host:find(":", 1, true) then host = "[" .. host .. "]" else host = percent_encode(host, "") end
	return (user and percent_encode(user, "") .. "@" or "") .. host .. (address.port and ":" .. address.port or "")
end

function M.text_from_address(address)
	--: is(address, RemoteAddress)
	--: returns(String)
	local path = address.path
	return "sftp://" .. format_server(address, address.user) .. (path:sub(1, 1) == "/" and percent_encode(path, "/") or path == "" and "" or "/~/" .. percent_encode(path, "/"))
end

function M.server_from_address(address)
	--: is(address, RemoteAddress)
	--: returns(String)
	return format_server(address, address.user)
end

function M.display_text_from_address(address)
	--: is(address, RemoteAddress)
	--: returns(String)
	local path = address.path
	local host = address.host:find(":", 1, true) and "[" .. address.host .. "]" or address.host
	return "sftp://" .. (address.user and address.user .. "@" or "") .. host .. (address.port and ":" .. address.port or "") .. (path:sub(1, 1) == "/" and path or path == "" and "" or "/~/" .. path)
end

function M.append_names(address, names)
	--: is(address, RemoteAddress); is(names, List(String))
	--: returns(RemoteAddress)
	local path = address.path
	for _, name in ipairs(names) do path = (path == "/" or path == "") and path .. name or path .. "/" .. name end
	local child_address = { scheme = address.scheme, user = address.user, host = address.host, port = address.port, path = path } --: is(child_address, RemoteAddress)
	return child_address
end

function M.find_parent_address(address)
	--: is(address, RemoteAddress)
	--: returns(Optional(RemoteAddress))
	local path = address.path
	if path == "/" or path == "" then return nil end
	local parent_path = path:match("^(.*)/[^/]+$")
	if not parent_path then parent_path = "" elseif parent_path == "" then parent_path = "/" end
	local parent_address = { scheme = address.scheme, user = address.user, host = address.host, port = address.port, path = parent_path } --: is(parent_address, RemoteAddress)
	return parent_address
end

-- What a folder at this address is called in a window: its own name, or the machine for the folder that the login leads to.
function M.folder_name_from_address(address)
	--: is(address, RemoteAddress)
	--: returns(String)
	return address.path:match("([^/]+)$") or address.host
end

return M
