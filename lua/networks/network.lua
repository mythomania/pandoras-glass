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
--: NeedsPassword = { discriminator = "needs password", is_first = Boolean, go_on = Function({ results.Credentials, results.ResultCallback(Joined) }, { Running }) }
--: Joined = OneOf(InIt, NeedsPassword)
--: Network = { name = String, of_kind = NetworkKind, is_joined = Boolean, is_known = Boolean, is_in_reach = Boolean, strength = Optional(Number), protection = Protection, join = results.Idempotent(Function({ results.ResultCallback(Joined) }, { Running })), leave = Optional(results.Idempotent(Function({ results.ResultCallback(Nothing) }, { Running }))), forget = Optional(results.Idempotent(results.Destructive(Function({ results.ResultCallback(Nothing) }, { Running })))) }
--: Radio = { find_whether_on = results.ReadOnly(Function({ results.ResultCallback(Boolean) }, { Running })), change = results.Idempotent(Function({ Boolean, results.ResultCallback(Nothing) }, { Running })) }
--: Networks = { list = results.ReadOnly(Function({ results.ResultCallback(List(Network)) }, { Running })), look_around = Optional(results.Idempotent(Function({ results.ResultCallback(Nothing) }, { Running }))), radio = Optional(Radio), follow = Optional(results.ReadOnly(Function({ results.EventListener(List(Network)) }, { Running }))) }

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

return M
