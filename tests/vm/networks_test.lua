-- The networks: the same tests for NetworkManager and iwd, each with a radio of its own that the kernel makes up, and access points of hostapd.
local neighbors = require("neighbors")
local results = require("results")
local surroundings = require("surroundings")
local support = ...

local IMPLS, CHECKS = {}, {}
function IMPLS.network_manager(world) return { networks = require("networks.network_manager")(world.tools, surroundings.system_bus(world, support).bus) } end
function IMPLS.iwd(world) return { networks = require("networks.iwd")(world.tools, surroundings.system_bus(world, support).bus) } end
for _, name in ipairs({ "network_manager", "iwd" }) do
	IMPLS[name .. "_watched"] = function(world) return { networks = require("networks.network_watched").Networks(IMPLS[name](world).networks, world.watcher) } end
end

local function find(world, own, name)
	for _, one in ipairs(world.value(own.networks.list)) do if one.name == name then return one end end
	return nil
end
-- Looks around until it's in reach.
local function reach(world, own, name)
	return surroundings.wait(world, function()
		local one = find(world, own, name)
		if one and one.is_in_reach then return one end
		world.ask(own.networks.look_around)
		return nil
	end)
end
local function joined(world, own, name) return surroundings.wait(world, function()
	local one = find(world, own, name)
	return one and one.is_joined and one
end) end

function CHECKS.what_is_there(world, own, eq)
	local secret, open = reach(world, own, "Made up"), reach(world, own, "Open to all")
	eq(("%s %s %s %s"):format(secret.of_kind, secret.protection, tostring(secret.is_joined), tostring(secret.is_known)), "Wi-Fi password false false")
	eq(open.protection, "nothing")
	assert(secret.strength > 0 and secret.strength <= 1, secret.strength)
	eq(secret.leave, nil)
	eq(secret.forget, nil)
end

function CHECKS.with_a_password(world, own, eq)
	local answer = world.value(reach(world, own, "Made up").join)
	eq(answer.is .. " " .. tostring(answer.is_first), "needs password true")
	answer = world.value(function(told) return answer.go_on({ user_name = "", password = "something else" }, told) end)
	eq(answer.is .. " " .. tostring(answer.is_first), "needs password false")
	-- What didn't work isn't kept.
	eq(find(world, own, "Made up").is_known, false)
	eq(world.value(function(told) return answer.go_on({ user_name = "", password = "made up password" }, told) end).is, "joined")
	local network = joined(world, own, "Made up")
	eq(network.is_known, true)
	eq(world.value(own.networks.list)[1].name, "Made up")
	world.value(network.leave)
	surroundings.wait(world, function() return not find(world, own, "Made up").is_joined end)
	network = reach(world, own, "Made up")
	eq(network.is_known, true)
	eq(world.value(network.join).is, "joined")
	world.value(joined(world, own, "Made up").forget)
	surroundings.wait(world, function()
		local one = find(world, own, "Made up")
		return not one or not one.is_joined and not one.is_known
	end)
	assert(not world.texts_in_log():find("made up password", 1, true))
end

-- Nothing here says whose network it is, so nobody is asked for a password that somebody else could get.
function CHECKS.with_an_account(world, own, eq)
	local work = reach(world, own, "With accounts")
	eq(work.protection, "account")
	local answer = world.ask(work.join)
	eq(answer.is, "failed")
	eq(find(world, own, "With accounts").is_known, false)
end

function CHECKS.without_one(world, own, eq)
	local heard = {}
	local running = own.networks.follow({ started = function() end, interrupted = function(why) error(why) end, heard = function(all) heard[#heard + 1] = all end })
	eq(world.value(reach(world, own, "Open to all").join).is, "joined")
	world.run(function()
		local first = (heard[#heard] or {})[1]
		return first and first.name == "Open to all" and first.is_joined
	end)
	running.stop()
	world.value(joined(world, own, "Open to all").forget)
	surroundings.wait(world, function()
		local one = find(world, own, "Open to all")
		return not one or not one.is_known
	end)
end

function CHECKS.the_radio(world, own, eq)
	eq(world.value(own.networks.radio.find_whether_on), true)
	world.value(function(told) return own.networks.radio.change(false, told) end)
	surroundings.wait(world, function() return world.value(own.networks.radio.find_whether_on) == false end)
	surroundings.wait(world, function()
		local one = find(world, own, "Made up")
		return not one or not one.is_in_reach
	end)
	world.value(function(told) return own.networks.radio.change(true, told) end)
	reach(world, own, "Made up")
end

local tests = neighbors.each(support, IMPLS, CHECKS)

-- What isn't Wi-Fi: only NetworkManager has it.
function tests.cables_and_a_vpn_of_network_manager()
	local world, eq = neighbors.new(support), support.eq
	local own = IMPLS.network_manager(world)
	local ok, why = support.run(60, "sh", "-e", "-c", [[
ip link add plug0 type veth peer name plug1
ip link set plug0 up; ip link set plug1 up
# It leaves this kind alone otherwise, as containers have them.
nmcli device set plug0 managed yes
nmcli connection add type ethernet ifname plug0 con-name "A cable" autoconnect no ipv4.method manual ipv4.addresses 10.7.0.2/24 ipv6.method disabled
nmcli connection add type wireguard ifname made0 con-name "A tunnel" autoconnect no ipv4.method manual ipv4.addresses 10.6.0.2/24 ipv6.method disabled wireguard.private-key "$(head -c 32 /dev/urandom | base64)"]])
	assert(ok, why)
	for _, of in ipairs({ { "A cable", "cable" }, { "A tunnel", "VPN" } }) do
		local one = surroundings.wait(world, function()
			local found = find(world, own, of[1])
			return found and found.is_in_reach and found
		end)
		eq(one.of_kind, of[2])
		eq(world.value(one.join).is, "joined")
		world.value(joined(world, own, of[1]).leave)
		surroundings.wait(world, function() return not find(world, own, of[1]).is_joined end)
		world.value(find(world, own, of[1]).forget)
		surroundings.wait(world, function() return not find(world, own, of[1]) end)
	end
	support.run(10, "ip", "link", "del", "plug0")
	world.close()
end

return tests
