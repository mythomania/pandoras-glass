-- What gives sound or MIDI, what takes it, and which are connected.
--
--   Connections:
--     list_ports(told). follow(follower): ports or connections changed; what, the lists say
--   Port:
--     owner_name: the program or device it belongs to. name: which of its ports, such as "playback_1"
--     kind: only two of the same kind can be connected. direction: "gives" or "takes"
--     list_connected(told): the ports at the other ends
--     connect(port, told): from one that gives to one that takes, whichever of them is asked. Done if they are connected already. Fails for two of different kinds or the same direction,
--       and for a port of other Connections. disconnect(port, told): done if they aren't connected
local results = require("results")

--: local Nothing = results.NoValue
--: local Running = results.Operation
--: Kind = OneOf("sound", "midi")
--: Direction = OneOf("gives", "takes")
--: Port = { owner_name = String, name = String, kind = Kind, direction = Direction, list_connected = results.ReadOnly(Function({ results.ResultCallback(List(Port)) }, { Running })), connect = results.Idempotent(Function({ Port, results.ResultCallback(Nothing) }, { Running })), disconnect = results.Idempotent(Function({ Port, results.ResultCallback(Nothing) }, { Running })) }
--: SomethingChanged = {}
--: Connections = { list_ports = results.ReadOnly(Function({ results.ResultCallback(List(Port)) }, { Running })), follow = results.ReadOnly(Function({ results.EventListener(SomethingChanged) }, { Running })) }

return {}
