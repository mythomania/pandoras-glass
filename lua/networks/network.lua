-- What a computer can be connected to in order to reach others: Wi-Fi, a cable, a VPN. Which program does that is an impl.
--
--   Networks:
--     list(told): those that are in reach or known, the ones that it's in first
--     look_around(told): searches for Wi-Fi anew, and is done once list has what was found
--     radio: whether Wi-Fi is on, and turning it on or off. nil if there is none, or if that can't be done
--     follow(follower): all of them, whenever something changed. nil if they can only be looked at again
--   Network: as it was when it was told
--     is_in_reach: false for one that is only known. strength: from 0 to 1, nil if it has none
--     protection: "password": one for all who use it. "account": each has their own. "unsafe": something that is no protection any more
--     is_known: whether what it takes to join it is kept here, so that it's joined by itself when it's in reach
--     join(told): done once it can be used, or once something is needed for that. leave(told): and it isn't joined again by itself until somebody joins it or the
--       computer starts again. nil if it isn't joined. forget(told): with its password; leaves it, too. nil if it isn't known
--   Joined: "needs password": go_on(login, told): user_name is "" where there is only a password. It tells the same again if it was wrong; is_first: false then
--
--   network.written(networks) -> a text that is the same if nothing changed that a person could see. For impls
--   network.order(networks): puts them in the order that list promises. For impls
local results = require("results")

local M = {}

--: local Running = results.Operation
--: local Nothing = results.NoValue
--: NetworkKind = OneOf("Wi-Fi", "cable", "VPN", "mobile", "other")
--: Protection = OneOf("nothing", "password", "account", "unsafe", "unknown")
--: InIt = { discriminator = "joined" }
local NeedsPassword = {} --: is_interface(NeedsPassword)
NeedsPassword.discriminator = {} --: is_interface_field(NeedsPassword.discriminator, "needs password")
NeedsPassword.is_first = {} --: is_interface_field(NeedsPassword.is_first, Boolean)
function NeedsPassword.go_on(network_credentials, on_needs_password_go_on_result)
	--: is(network_credentials, results.Credentials)
	--: is(on_needs_password_go_on_result, results.ResultCallback(Joined))
	--: returns(Running)
end
--: Joined = OneOf(InIt, NeedsPassword)
local Network = {} --: is_interface(Network)
Network.name = {} --: is_interface_field(Network.name, String)
Network.of_kind = {} --: is_interface_field(Network.of_kind, NetworkKind)
Network.is_joined = {} --: is_interface_field(Network.is_joined, Boolean)
Network.is_known = {} --: is_interface_field(Network.is_known, Boolean)
Network.is_in_reach = {} --: is_interface_field(Network.is_in_reach, Boolean)
Network.strength = {} --: is_interface_field(Network.strength, Optional(Number))
Network.protection = {} --: is_interface_field(Network.protection, Protection)
function Network.join(on_network_join_result)
	--: is(on_network_join_result, results.ResultCallback(Joined))
	--: returns(Running)
end
Network.leave = {} --: is_interface_field(Network.leave, Optional(Function({ results.ResultCallback(Nothing) }, { Running })))
Network.forget = {} --: is_interface_field(Network.forget, Optional(Function({ results.ResultCallback(Nothing) }, { Running })))
local Radio = {} --: is_interface(Radio)
function Radio.find_whether_on(on_radio_find_whether_on_result)
	--: is(on_radio_find_whether_on_result, results.ResultCallback(Boolean))
	--: returns(Running)
end
function Radio.change(should_radio_be_on, on_radio_change_result)
	--: is(should_radio_be_on, Boolean)
	--: is(on_radio_change_result, results.ResultCallback(Nothing))
	--: returns(Running)
end
local Networks = {} --: is_interface(Networks)
function Networks.list(on_networks_list_result)
	--: is(on_networks_list_result, results.ResultCallback(List(Network)))
	--: returns(Running)
end
Networks.look_around = {} --: is_interface_field(Networks.look_around, Optional(Function({ results.ResultCallback(Nothing) }, { Running })))
Networks.radio = {} --: is_interface_field(Networks.radio, Optional(Radio))
Networks.follow = {} --: is_interface_field(Networks.follow, Optional(Function({ results.EventListener(List(Network)) }, { Running })))

function M.serialize_visible_state(networks)
	--: is(networks, List(Network))
	--: returns(String)
	local all = {} --: is(all, List(String))
	-- In steps of a tenth, as a signal is never still.
	for i, one in ipairs(networks) do all[i] = ("%s %s %s %s %s %d"):format(one.name, one.of_kind, one.is_joined, one.is_known, one.is_in_reach, math.floor((one.strength or 0) * 10 + 0.5)) end
	return table.concat(all, "\n")
end

function M.order(networks)
	--: is(networks, List(Network))
	--: returns()
	local function rank(one)
		--: is(one, Network)
		--: returns(Number)
		return (one.is_joined and 4 or 0) + (one.is_in_reach and 2 or 0) + (one.is_known and 1 or 0)
	end
	table.sort(networks, function(a, b)
		if rank(a) ~= rank(b) then return rank(a) > rank(b) end
		if (a.strength or 0) ~= (b.strength or 0) then return (a.strength or 0) > (b.strength or 0) end
		return a.name < b.name
	end)
end

M.NeedsPassword, M.Network, M.Radio, M.Networks = NeedsPassword, Network, Radio, Networks
M.network_interface_function_effects = {
	[Network.join] = { is_safe_to_repeat = true },
	[Network.leave] = { is_safe_to_repeat = true },
	[Network.forget] = { is_safe_to_repeat = true, destroys_irrecoverably = true },
	[Radio.find_whether_on] = { changes_nothing_observable = true },
	[Radio.change] = { is_safe_to_repeat = true },
	[Networks.list] = { changes_nothing_observable = true },
	[Networks.look_around] = { is_safe_to_repeat = true },
	[Networks.follow] = { changes_nothing_observable = true },
}
--: is(M.network_interface_function_effects, Map(InterfaceMember, results.InterfaceFunctionEffects))

return M
