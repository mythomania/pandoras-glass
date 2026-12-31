-- Devices that aren't plugged in but near, and that belong to a computer once both agreed to that, such as headphones, a mouse, a phone.
--
--   NearbyDevices:
--     list(told): those that belong to it, and those that were found
--     look_around(follower): each Device that is there, as long as it isn't stopped. It costs power and disturbs what is connected
--     radio: turning it on and off. nil if that can't be done
--   NearbyDevice: as it was when it was told
--     what: such as "headphones", nil if nobody knows. charge: of its battery, from 0 to 1, nil if nobody knows. belongs_here: whether it was paired
--     pair(told): it belongs to this computer from then on. nil if it does already. connect(told): done once it can be used. disconnect(told): it still belongs here. forget(told): it doesn't any more
--   Pairing: "compare": both show a code, and a person says whether it's the same: go_on(whether, told). "type there": the code has to be typed in on the device; go_on(told) then waits
--     for that. "type here": the device has a code, on it or on paper: go_on(code, told). A pairing that nobody goes on with is
--     given up by the device after a while
local results = require("results")

--: local Running = results.Operation
--: local Nothing = results.NoValue
--: Paired = { discriminator = "paired" }
--: Compare = { discriminator = "compare", code = String, go_on = Function({ Boolean, results.ResultCallback(Pairing) }, { Running }) }
--: TypeThere = { discriminator = "type there", code = String, go_on = Function({ results.ResultCallback(Pairing) }, { Running }) }
--: TypeHere = { discriminator = "type here", go_on = Function({ String, results.ResultCallback(Pairing) }, { Running }) }
--: Pairing = OneOf(Paired, Compare, TypeThere, TypeHere)
--: NearbyDevice = { name = String, what = Optional(String), belongs_here = Boolean, is_connected = Boolean, charge = Optional(Number), pair = Optional(Function({ results.ResultCallback(Pairing) }, { Running })), connect = Optional(results.Idempotent(Function({ results.ResultCallback(Nothing) }, { Running }))), disconnect = Optional(results.Idempotent(Function({ results.ResultCallback(Nothing) }, { Running }))), forget = Optional(results.Idempotent(Function({ results.ResultCallback(Nothing) }, { Running }))) }
--: Radio = { find_whether_on = results.ReadOnly(Function({ results.ResultCallback(Boolean) }, { Running })), change = results.Idempotent(Function({ Boolean, results.ResultCallback(Nothing) }, { Running })) }
--: NearbyDevices = { list = results.ReadOnly(Function({ results.ResultCallback(List(NearbyDevice)) }, { Running })), look_around = Function({ results.EventListener(NearbyDevice) }, { Running }), radio = Optional(Radio) }

return {}
