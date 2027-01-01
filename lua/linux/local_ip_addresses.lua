-- The IPv4 addresses under which other computers can reach this one.
local bit = require("bit")

local M = {}

-- Numbers as in /proc/net/route: with the first byte of the address as the lowest one, as on x86_64 and aarch64.
--: LocalNetwork = { network_interface_name = String, network_number = Number, netmask = Number }

local function number_from_ip_address(ip_address)
	--: is(ip_address, String)
	--: returns(Number)
	local a, b, c, d = ip_address:match("^(%d+)%.(%d+)%.(%d+)%.(%d+)$")
	return bit.tobit((tonumber(a) or 0) + (tonumber(b) or 0) * 2 ^ 8 + (tonumber(c) or 0) * 2 ^ 16 + (tonumber(d) or 0) * 2 ^ 24)
end

-- Returns the addresses such as "192.168.1.4", with those in the networks of the default route's interface first.
-- From proc_pid_net(5): net/route lists the networks in hexadecimal, net/fib_trie the addresses.
function M.list_local_ip_addresses(read_file)
	--: is(read_file, Function({ String }, { Optional(String) }))
	--: returns(List(String))
	local networks, default_interface_name = {}, nil
	--: is(networks, List(LocalNetwork)); is(default_interface_name, Optional(String))
	for line in (read_file("/proc/net/route") or ""):gmatch("[^\n]+") do
		local network_interface_name, network_hex, netmask_hex = line:match("^(%S+)%s+(%x+)%s+%x+%s+%x+%s+%S+%s+%S+%s+%S+%s+(%x+)")
		if network_interface_name and network_hex and netmask_hex then
			if netmask_hex == "00000000" then default_interface_name = default_interface_name or network_interface_name
			else networks[#networks + 1] = { network_interface_name = network_interface_name, network_number = bit.tobit(tonumber(network_hex, 16) or 0), netmask = bit.tobit(tonumber(netmask_hex, 16) or 0) } end
		end
	end
	local ip_addresses, other_ip_addresses, seen_ip_addresses, last_ip_address = {}, {}, {}, ""
	--: is(ip_addresses, List(String)); is(other_ip_addresses, List(String)); is(seen_ip_addresses, Set(String))
	for line in (read_file("/proc/net/fib_trie") or ""):gmatch("[^\n]+") do
		last_ip_address = line:match("|%-%- (%S+)") or last_ip_address
		if line:find("/32 host LOCAL", 1, true) and not seen_ip_addresses[last_ip_address] and last_ip_address:sub(1, 4) ~= "127." then
			seen_ip_addresses[last_ip_address] = true
			local is_in_default_network = false
			for _, network in ipairs(networks) do
				if network.network_interface_name == default_interface_name and bit.band(number_from_ip_address(last_ip_address), network.netmask) == network.network_number then is_in_default_network = true end
			end
			local target_list = is_in_default_network and ip_addresses or other_ip_addresses
			target_list[#target_list + 1] = last_ip_address
		end
	end
	for _, ip_address in ipairs(other_ip_addresses) do ip_addresses[#ip_addresses + 1] = ip_address end
	return ip_addresses
end

return M
