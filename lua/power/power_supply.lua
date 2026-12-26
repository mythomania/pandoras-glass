-- Where the power comes from, and how much is left.
--
--   PowerSupply:
--     find_state(told). follow(follower): each new state. nil if it can only be looked at again
--   PowerState: is_plugged_in: nil if nobody knows. batteries: of the computer itself; none in one without
--   Battery: charge: from 0 to 1. health: how much it holds of what it held when it was new, nil if nobody knows. seconds_left: until it's empty or, while it's charging, full, if it
--     goes on like now; nil if nobody knows
local results = require("results")

--: local Running = results.Running
--: Charging = OneOf("charging", "discharging", "full", "neither", "unknown")
--: Battery = { name = String, charge = Number, now = Charging, health = Optional(Number), seconds_left = Optional(Number) }
--: PowerState = { is_plugged_in = Optional(Boolean), batteries = List(Battery) }
--: PowerSupply = { find_state = Function({ results.Told(PowerState) }, { Running }), follow = Optional(Function({ results.Follower(PowerState) }, { Running })) }

return {}
