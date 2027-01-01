-- Parses and formats the addresses of folders on other machines.
local percent_encoding = require("web.percent_encoding")

local M = {}

-- host: A host name, an IP address, or a Host from the user's ssh configuration.
-- user, port: nil for the default of `ssh`.
-- path: Absolute if it starts with "/", otherwise relative to the login folder; "" is the login folder.
--: RemoteAddress = { scheme = String, user = Optional(String), host = String, port = Optional(Number), path = String }

-- Encodes everything except unreserved characters (RFC 3986, section 2.3), and "/" if unescaped_characters is "/".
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

-- Removes "." and empty parts and resolves "..", except at the beginning of a relative path.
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

-- parse_address(text, is_known_address): Returns the address, or nil and an error message for the user, as a sentence. Accepts:
--   "sftp://[user@]host[:port][/path]" and "ssh://…": the path is absolute. "/~/a" is "a" in the login folder. No path is the login
--     folder, and so is "/" with "ssh://" (draft-ietf-secsh-scp-sftp-ssh-uri-04, section 4, which doesn't define "~").
--   "[user@]host:path", as `scp` does: the path is relative to the login folder unless it starts with "/".
-- is_known_address: Whether the text is known to be an address. "host:path" without a user and "host" alone are then accepted too.
--   Otherwise they could be search terms, such as "in:games".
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
		-- A password in the address would be saved and displayed with it.
		if user and user:find(":", 1, true) then return nil, "Enter the address without the password. You're asked for it when it's needed." end
		local host, port = host_and_port:match("^%[(.*)%]:?(%d*)$")
		if not host then host, port = host_and_port:match("^([^:]*):?(.*)$") end
		path = percent_encoding.decode(path)
		if path == "/~" or path:sub(1, 3) == "/~/" then path = path:sub(4) elseif path == "/" and scheme == "ssh" then path = "" end
		return create_address(user and percent_encoding.decode(user), percent_encoding.decode(host or ""), port, path)
	end
	local user_and_host, path = text:match("^([^:/%s]+):(.*)$")
	-- A host alone means its login folder.
	if not user_and_host and is_known_address and text:find("^[^:/%s]+$") then user_and_host, path = text, "" end
	if not user_and_host or not path then return nil, "Not a valid address. Enter it as sftp://host/path or host:path." end
	local user, host = user_and_host:match("^(.*)@([^@]*)$")
	if not user and not is_known_address then return nil, "Not a valid address. Enter it as sftp://host/path or host:path." end
	-- Rejects Windows paths such as "C:\…".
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

-- text_from_address(address): Returns the canonical text, for which parse_address returns the same address.
function M.text_from_address(address)
	--: is(address, RemoteAddress)
	--: returns(String)
	local path = address.path
	return "sftp://" .. format_server(address, address.user) .. (path:sub(1, 1) == "/" and percent_encode(path, "/") or path == "" and "" or "/~/" .. percent_encode(path, "/"))
end

-- server_key_from_address(address): Returns a key for the connection. It's the same for all folders that one login can reach.
function M.server_key_from_address(address)
	--: is(address, RemoteAddress)
	--: returns(String)
	return format_server(address, address.user)
end

-- display_text_from_address(address): Returns the text for display, without percent-encoding. It can't always be parsed.
function M.display_text_from_address(address)
	--: is(address, RemoteAddress)
	--: returns(String)
	local path = address.path
	local host = address.host:find(":", 1, true) and "[" .. address.host .. "]" or address.host
	return "sftp://" .. (address.user and address.user .. "@" or "") .. host .. (address.port and ":" .. address.port or "") .. (path:sub(1, 1) == "/" and path or path == "" and "" or "/~/" .. path)
end

-- append_names(address, names): Returns the address of the item that these names lead to, from the folder at this address.
function M.append_names(address, names)
	--: is(address, RemoteAddress); is(names, List(String))
	--: returns(RemoteAddress)
	local path = address.path
	for _, name in ipairs(names) do path = (path == "/" or path == "") and path .. name or path .. "/" .. name end
	local child_address = { scheme = address.scheme, user = address.user, host = address.host, port = address.port, path = path } --: is(child_address, RemoteAddress)
	return child_address
end

-- find_parent_address(address): Returns nil for "/" and for the login folder, whose parent isn't known.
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

-- folder_name_from_address(address): Returns the folder's name for display, or the host for "/" and the login folder.
function M.folder_name_from_address(address)
	--: is(address, RemoteAddress)
	--: returns(String)
	return address.path:match("([^/]+)$") or address.host
end

return M
