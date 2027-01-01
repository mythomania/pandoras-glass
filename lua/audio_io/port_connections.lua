-- The ports of a sound server, for audio and MIDI, and the connections between them.
local results = require("results")

-- Only ports of the same type can be connected.
--: PortType = OneOf("audio", "midi")
--: PortDirection = OneOf("output", "input")
-- owner_name: the program or device that has the port. name: such as "playback_1".
-- connect(other_port, callback): connects an output with an input. Either of them can be called. Succeeds if they are already connected. Fails for ports with different types or the same direction, and for ports from another PortConnections.
-- disconnect(other_port, callback): succeeds if they aren't connected.
--: Port = { owner_name = String, name = String, port_type = PortType, direction = PortDirection, list_connected_ports = results.ReadOnly(Function({ results.ResultCallback(List(Port)) }, { results.Operation })), connect = results.Idempotent(Function({ Port, results.ResultCallback(results.NoValue) }, { results.Operation })), disconnect = results.Idempotent(Function({ Port, results.ResultCallback(results.NoValue) }, { results.Operation })) }
--: PortsChanged = {}
-- subscribe_to_changes(): reports changes of ports and connections.
--: PortConnections = { list_ports = results.ReadOnly(Function({ results.ResultCallback(List(Port)) }, { results.Operation })), subscribe_to_changes = results.ReadOnly(Function({ results.EventListener(PortsChanged) }, { results.Operation })) }

return {}
