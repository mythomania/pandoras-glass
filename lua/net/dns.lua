-- Questions to a name server for the addresses of a host, and what it answers (RFC 1035; AAAA: RFC 3596). Only the texts of the
-- messages: who sends them is linux.dialing.
--
--   dns.question(id, host, is_six) -> the message. An error: that can't be a host's name
--   dns.answer(message, id) -> a list of addresses, each of 4 or 16 bytes; nil and why: it says that there are none. nil, nil: not an answer to
--     the question with this id
--   dns.address(text) -> the bytes of an address that is written out, or nil
--   dns.is_public(address): whether these 4 or 16 bytes are an address in the internet, and not of this computer, a local network, or for something else
--   dns.servers(resolv_conf) -> the addresses of the name servers in resolv.conf(5)
--   dns.hosts(hosts, host) -> the addresses that hosts(5) has for it
local M = {}

local byte, char = string.byte, string.char

local A, AAAA, IN = 1, 28, 1

-- The IANA's lists of special addresses (RFC 6890): each the first and the last 3 bytes of what isn't public in IPv4.
local SPECIAL = { { "\0\0\0", "\0\255\255" }, { "\10\0\0", "\10\255\255" }, { "\100\64\0", "\100\127\255" }, { "\127\0\0", "\127\255\255" }, { "\169\254\0", "\169\254\255" }, { "\172\16\0", "\172\31\255" }, { "\192\0\0", "\192\0\0" },
	{ "\192\0\2", "\192\0\2" }, { "\192\88\99", "\192\88\99" }, { "\192\168\0", "\192\168\255" }, { "\198\18\0", "\198\19\255" }, { "\198\51\100", "\198\51\100" }, { "\203\0\113", "\203\0\113" }, { "\224\0\0", "\255\255\255" } }

-- Compared byte by byte, as `<` goes by the language of the system.
local function is_before(a, b)
	--: is(a, String); is(b, String)
	for i = 1, 3 do
		local x, y = byte(a, i) or 0, byte(b, i) or 0
		if x ~= y then return x < y end
	end
	return false
end
--: is_function(is_before, { String, String }, { Boolean })
function M.is_public(address)
	--: is(address, String)
	if #address == 4 then
		for _, one in ipairs(SPECIAL) do if not is_before(address, one[1]) and not is_before(one[2], address) then return false end end
		return true
	end
	if #address ~= 16 then return false end
	-- An address of IPv4 within: as such (RFC 4291), and by NAT64 (RFC 6052).
	if address:sub(1, 12) == ("\0"):rep(10) .. "\255\255" or address:sub(1, 12) == "\0\100\255\155" .. ("\0"):rep(8) then return M.is_public(address:sub(13)) end
	-- 2000::/3 is all that is given out, without 2001::/23 (for protocols), 2001:db8::/32 (for examples) and 2002::/16 (6to4, which leads to one of IPv4).
	local first, second, third = byte(address, 1, 3)
	if not first or not second or not third or first < 32 or first > 63 then return false end
	if first == 32 and second == 1 and third < 2 or address:sub(1, 4) == "\32\1\13\184" or first == 32 and second == 2 then return false end
	return true
end
--: is_function(M.is_public, { String }, { Boolean })

function M.question(id, host, is_six)
	--: is(id, Number)
	--: is(host, String)
	--: is(is_six, Boolean)
	host = host:gsub("%.$", "")
	if #host > 253 or host == "" then error("not a name of a host: " .. host, 0) end
	local parts = {}
	--: is(parts, List(String))
	for label in (host .. "."):gmatch("([^.]*)%.") do
		--: is(label, String)
		if #label == 0 or #label > 63 or label:find("[^%w_-]") then error("not a name of a host: " .. host, 0) end
		parts[#parts + 1] = char(#label) .. label
	end
	-- Flags: a question, and the server shall ask others.
	return char(math.floor(id / 256), id % 256, 1, 0, 0, 1, 0, 0, 0, 0, 0, 0) .. table.concat(parts) .. "\0" .. char(0, is_six and AAAA or A, 0, IN)
end

local function two(message, at)
	--: is(message, String)
	--: is(at, Number)
	return (byte(message, at) or 0) * 256 + (byte(message, at + 1) or 0)
end

-- Where the name that starts there ends. One can end with a pointer to another place (4.1.4), which takes two bytes.
local function after_name(message, at)
	--: is(message, String)
	--: is(at, Number)
	while true do
		local length = byte(message, at)
		if not length then return #message + 1 end
		if length >= 192 then return at + 2 end
		at = at + 1 + length
		if length == 0 then return at end
	end
end

function M.answer(message, id)
	--: is(message, String)
	--: is(id, Number)
	if #message < 12 or two(message, 1) ~= id or (byte(message, 3) or 0) < 128 then return nil, nil end
	local code = (byte(message, 4) or 0) % 16
	if code == 3 then return nil, "there is no host of that name" end
	if code ~= 0 then return nil, "the name server failed (" .. code .. ")" end
	local at, found = 13, {}
	--: is(found, List(String))
	for _ = 1, two(message, 5) do at = after_name(message, at) + 4 end
	for _ = 1, two(message, 7) do
		at = after_name(message, at)
		local kind, length = two(message, at), two(message, at + 8)
		local data = message:sub(at + 10, at + 9 + length)
		if kind == A and #data == 4 or kind == AAAA and #data == 16 then found[#found + 1] = data end
		at = at + 10 + length
	end
	return found
end
--: is_function(M.answer, { String, Number }, { Optional(List(String)), Optional(String) })

function M.address(text)
	--: is(text, String)
	local a, b, c, d = text:match("^(%d%d?%d?)%.(%d%d?%d?)%.(%d%d?%d?)%.(%d%d?%d?)$")
	if a and b and c and d then
		local out = {}
		--: is(out, List(String))
		for _, part in ipairs({ a, b, c, d }) do
			local n = tonumber(part) or 256
			if n > 255 then return nil end
			out[#out + 1] = char(n)
		end
		return table.concat(out)
	end
	text = text:match("^%[(.*)%]$") or text
	if type(text) ~= "string" or not text:find(":", 1, true) or text:find("[^%x:]") then return nil end
	local function groups(part)
		--: is(part, String)
		local out = {}
		--: is(out, List(String))
		for group in part:gmatch("%x+") do
			local n = tonumber(group, 16) or 0
			out[#out + 1] = char(math.floor(n / 256) % 256, n % 256)
		end
		return table.concat(out)
	end
	local before, after = text:match("^(.-)::(.*)$")
	if not before or not after then
		local whole = groups(text)
		return #whole == 16 and whole or nil
	end
	local first, last = groups(before), groups(after)
	if #first + #last > 14 then return nil end
	return first .. ("\0"):rep(16 - #first - #last) .. last
end
--: is_function(M.address, { String }, { Optional(String) })

function M.servers(resolv_conf)
	--: is(resolv_conf, String)
	local list = {}
	--: is(list, List(String))
	for text in ("\n" .. resolv_conf):gmatch("\n%s*nameserver%s+(%S+)") do
		list[#list + 1] = M.address(text)
	end
	return list
end
--: is_function(M.servers, { String }, { List(String) })

function M.hosts(hosts, host)
	--: is(hosts, String)
	--: is(host, String)
	local list = {}
	--: is(list, List(String))
	for line in (hosts .. "\n"):gmatch("([^\n]*)\n") do
		local address, names = line:gsub("#.*", ""):match("^%s*(%S+)(.*)$")
		for name in (names or ""):gmatch("%S+") do
			if name:lower() == host:lower() and address then list[#list + 1] = M.address(address) end
		end
	end
	return list
end
--: is_function(M.hosts, { String, String }, { List(String) })

return M
