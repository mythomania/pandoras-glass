-- Encodes and decodes DNS messages about the addresses of a host (RFC 1035, and RFC 3596 for AAAA). linux.tcp_client sends them. Addresses
-- are strings of 4 or 16 bytes.
local M = {}

local byte, char = string.byte, string.char

local A, AAAA, IN = 1, 28, 1

-- The first and last 3 bytes of the IPv4 ranges that aren't public, from the IANA registry of special-purpose addresses (RFC 6890).
local NON_PUBLIC_IPV4_RANGES = { { "\0\0\0", "\0\255\255" }, { "\10\0\0", "\10\255\255" }, { "\100\64\0", "\100\127\255" }, { "\127\0\0", "\127\255\255" }, { "\169\254\0", "\169\254\255" }, { "\172\16\0", "\172\31\255" }, { "\192\0\0", "\192\0\0" },
	{ "\192\0\2", "\192\0\2" }, { "\192\88\99", "\192\88\99" }, { "\192\168\0", "\192\168\255" }, { "\198\18\0", "\198\19\255" }, { "\198\51\100", "\198\51\100" }, { "\203\0\113", "\203\0\113" }, { "\224\0\0", "\255\255\255" } }

-- Compares bytes, because `<` depends on the locale of the system.
local function is_before(a, b)
	--: is(a, String); is(b, String)
	--: returns(Boolean)
	for i = 1, 3 do
		local x, y = byte(a, i) or 0, byte(b, i) or 0
		if x ~= y then return x < y end
	end
	return false
end
-- Whether an address belongs to the internet, rather than to this computer, a local network or a special purpose.
function M.is_public_address(address)
	--: is(address, String)
	--: returns(Boolean)
	if #address == 4 then
		for _, range in ipairs(NON_PUBLIC_IPV4_RANGES) do if not is_before(address, range[1]) and not is_before(range[2], address) then return false end end
		return true
	end
	if #address ~= 16 then return false end
	-- An IPv6 address can contain an IPv4 address: mapped (RFC 4291) or by NAT64 (RFC 6052).
	if address:sub(1, 12) == ("\0"):rep(10) .. "\255\255" or address:sub(1, 12) == "\0\100\255\155" .. ("\0"):rep(8) then return M.is_public_address(address:sub(13)) end
	-- Only 2000::/3 is assigned. Of this, 2001::/23 is for protocols, 2001:db8::/32 for examples, and 2002::/16 for 6to4, which leads to an
	-- IPv4 address.
	local first, second, third = byte(address, 1, 3)
	if not first or not second or not third or first < 32 or first > 63 then return false end
	if first == 32 and second == 1 and third < 2 or address:sub(1, 4) == "\32\1\13\184" or first == 32 and second == 2 then return false end
	return true
end

-- Raises an error if the host name is invalid.
function M.create_query(id, host, record_type)
	--: is(id, Number)
	--: is(host, String)
	--: is(record_type, OneOf("A", "AAAA"))
	--: returns(String)
	host = host:gsub("%.$", "")
	if #host > 253 or host == "" then error("not a name of a host: " .. host, 0) end
	local encoded_labels = {}
	--: is(encoded_labels, List(String))
	for label in (host .. "."):gmatch("([^.]*)%.") do
		--: is(label, String)
		if #label == 0 or #label > 63 or label:find("[^%w_-]") then error("not a name of a host: " .. host, 0) end
		encoded_labels[#encoded_labels + 1] = char(#label) .. label
	end
	-- Flags: a standard query with recursion desired.
	return char(math.floor(id / 256), id % 256, 1, 0, 0, 1, 0, 0, 0, 0, 0, 0) .. table.concat(encoded_labels) .. "\0" .. char(0, record_type == "AAAA" and AAAA or A, 0, IN)
end

local function read_uint16(message, position)
	--: is(message, String)
	--: is(position, Number)
	--: returns(Number)
	return (byte(message, position) or 0) * 256 + (byte(message, position + 1) or 0)
end

-- Returns the position after a name. A name can end with a pointer to another place, which takes two bytes (section 4.1.4).
local function skip_name(message, position)
	--: is(message, String)
	--: is(position, Number)
	--: returns(Number)
	while true do
		local length = byte(message, position)
		if not length then return #message + 1 end
		if length >= 192 then return position + 2 end
		position = position + 1 + length
		if length == 0 then return position end
	end
end

-- Returns the addresses, or nil and an error message if the server reports an error. Returns nil without a message if it isn't the response
-- to the query with this id.
function M.parse_response(message, id)
	--: is(message, String)
	--: is(id, Number)
	--: returns(Optional(List(String)), Optional(String))
	if #message < 12 or read_uint16(message, 1) ~= id or (byte(message, 3) or 0) < 128 then return nil, nil end
	local response_code = (byte(message, 4) or 0) % 16
	if response_code == 3 then return nil, "host not found" end
	if response_code ~= 0 then return nil, "the DNS server failed (" .. response_code .. ")" end
	local position, addresses = 13, {}
	--: is(addresses, List(String))
	for _ = 1, read_uint16(message, 5) do position = skip_name(message, position) + 4 end
	for _ = 1, read_uint16(message, 7) do
		position = skip_name(message, position)
		local record_type, length = read_uint16(message, position), read_uint16(message, position + 8)
		local data = message:sub(position + 10, position + 9 + length)
		if record_type == A and #data == 4 or record_type == AAAA and #data == 16 then addresses[#addresses + 1] = data end
		position = position + 10 + length
	end
	return addresses
end

-- Reads an IPv4 or IPv6 address in text form, the latter also in brackets. Returns nil if it isn't one.
function M.parse_ip_address(text)
	--: is(text, String)
	--: returns(Optional(String))
	local a, b, c, d = text:match("^(%d%d?%d?)%.(%d%d?%d?)%.(%d%d?%d?)%.(%d%d?%d?)$")
	if a and b and c and d then
		local bytes = {}
		--: is(bytes, List(String))
		for _, digits in ipairs({ a, b, c, d }) do
			local number = tonumber(digits) or 256
			if number > 255 then return nil end
			bytes[#bytes + 1] = char(number)
		end
		return table.concat(bytes)
	end
	text = text:match("^%[(.*)%]$") or text
	if type(text) ~= "string" or not text:find(":", 1, true) or text:find("[^%x:]") then return nil end
	local function encode_groups(part)
		--: is(part, String)
		--: returns(String)
		local encoded = {}
		--: is(encoded, List(String))
		for group in part:gmatch("%x+") do
			local number = tonumber(group, 16) or 0
			encoded[#encoded + 1] = char(math.floor(number / 256) % 256, number % 256)
		end
		return table.concat(encoded)
	end
	local leading_groups, trailing_groups = text:match("^(.-)::(.*)$")
	if not leading_groups or not trailing_groups then
		local address = encode_groups(text)
		return #address == 16 and address or nil
	end
	local leading, trailing = encode_groups(leading_groups), encode_groups(trailing_groups)
	if #leading + #trailing > 14 then return nil end
	return leading .. ("\0"):rep(16 - #leading - #trailing) .. trailing
end

-- Returns the addresses of the name servers in resolv.conf(5).
function M.list_name_servers(resolv_conf)
	--: is(resolv_conf, String)
	--: returns(List(String))
	local addresses = {}
	--: is(addresses, List(String))
	for text in ("\n" .. resolv_conf):gmatch("\n%s*nameserver%s+(%S+)") do
		addresses[#addresses + 1] = M.parse_ip_address(text)
	end
	return addresses
end

-- Returns the addresses that hosts(5) has for a host name.
function M.find_addresses_in_hosts_file(hosts_file, host_name)
	--: is(hosts_file, String)
	--: is(host_name, String)
	--: returns(List(String))
	local addresses = {}
	--: is(addresses, List(String))
	for line in (hosts_file .. "\n"):gmatch("([^\n]*)\n") do
		local address, names = line:gsub("#.*", ""):match("^%s*(%S+)(.*)$")
		for name in (names or ""):gmatch("%S+") do
			if name:lower() == host_name:lower() and address then addresses[#addresses + 1] = M.parse_ip_address(address) end
		end
	end
	return addresses
end

return M
