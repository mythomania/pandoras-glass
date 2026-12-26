-- The IPv4 addresses of this machine by which others can reach it, those of the network with the default route first.
--
--   addresses(read_file) -> a list such as { "192.168.1.4" }. read_file(path) -> its text, or nil
-- From proc_pid_net(5): net/route has the networks as hexadecimal numbers in the order of x86_64 and aarch64, and net/fib_trie which addresses are local.
local bit = require("bit")

local function number_of(address)
	--: is(address, String)
	local a, b, c, d = address:match("^(%d+)%.(%d+)%.(%d+)%.(%d+)$")
	return bit.tobit((tonumber(a) or 0) + (tonumber(b) or 0) * 2 ^ 8 + (tonumber(c) or 0) * 2 ^ 16 + (tonumber(d) or 0) * 2 ^ 24)
end
--: is_function(number_of, { String }, { Number })

--: Network = { interface = String, number = Number, mask = Number }

return function(read_file)
	--: is(read_file, Function({ String }, { Optional(String) }))
	local networks, first = {}, nil
	--: is(networks, List(Network)); is(first, Optional(String))
	for line in (read_file("/proc/net/route") or ""):gmatch("[^\n]+") do
		local interface, number, mask = line:match("^(%S+)%s+(%x+)%s+%x+%s+%x+%s+%S+%s+%S+%s+%S+%s+(%x+)")
		if interface and number and mask then
			if mask == "00000000" then first = first or interface
			else networks[#networks + 1] = { interface = interface, number = bit.tobit(tonumber(number, 16) or 0), mask = bit.tobit(tonumber(mask, 16) or 0) } end
		end
	end
	local near, others, seen, last = {}, {}, {}, ""
	--: is(near, List(String)); is(others, List(String)); is(seen, Set(String))
	for line in (read_file("/proc/net/fib_trie") or ""):gmatch("[^\n]+") do
		last = line:match("|%-%- (%S+)") or last
		if line:find("/32 host LOCAL", 1, true) and not seen[last] and last:sub(1, 4) ~= "127." then
			seen[last] = true
			local is_near = false
			for _, one in ipairs(networks) do
				if one.interface == first and bit.band(number_of(last), one.mask) == one.number then is_near = true end
			end
			local list = is_near and near or others
			list[#list + 1] = last
		end
	end
	for _, one in ipairs(others) do near[#near + 1] = one end
	return near
end
