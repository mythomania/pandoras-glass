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
local results = require("results")

--: local Running = results.Running
--: local Nothing = results.Nothing
--: NetworkKind = OneOf("Wi-Fi", "cable", "VPN", "mobile", "other")
--: Protection = OneOf("nothing", "password", "account", "unsafe", "unknown")
--: InIt = { is = "joined" }
--: NeedsPassword = { is = "needs password", is_first = Boolean, go_on = Function({ results.Login, results.Told(Joined) }, { Running }) }
--: Joined = OneOf(InIt, NeedsPassword)
--: Network = { name = String, of_kind = NetworkKind, is_joined = Boolean, is_known = Boolean, is_in_reach = Boolean, strength = Optional(Number), protection = Protection, join = Function({ results.Told(Joined) }, { Running }), leave = Optional(Function({ results.Told(Nothing) }, { Running })), forget = Optional(Function({ results.Told(Nothing) }, { Running })) }
--: Radio = { find_whether_on = Function({ results.Told(Boolean) }, { Running }), change = Function({ Boolean, results.Told(Nothing) }, { Running }) }
--: Networks = { list = Function({ results.Told(List(Network)) }, { Running }), look_around = Optional(Function({ results.Told(Nothing) }, { Running })), radio = Optional(Radio), follow = Optional(Function({ results.Follower(List(Network)) }, { Running })) }

return {}
