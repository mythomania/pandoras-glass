-- The ports of a sound server, for audio and MIDI, and the connections between them.
local results = require("results")

-- Only ports of the same type can be connected.
--: PortType = OneOf("audio", "midi")
--: PortDirection = OneOf("output", "input")
-- owner_name: the program or device that has the port. name: such as "playback_1".
-- connect(other_port, callback): connects an output with an input. Either of them can be called. Succeeds if they are already connected. Fails for ports with different types or the same direction, and for ports from another PortConnections.
-- disconnect(other_port, callback): succeeds if they aren't connected.
local Port = {} --: is_interface(Port)
Port.owner_name = {} --: is_interface_field(Port.owner_name, String)
Port.name = {} --: is_interface_field(Port.name, String)
Port.port_type = {} --: is_interface_field(Port.port_type, PortType)
Port.direction = {} --: is_interface_field(Port.direction, PortDirection)
function Port.list_connected_ports(on_port_list_connected_ports_result)
	--: is(on_port_list_connected_ports_result, results.ResultCallback(List(Port)))
	--: returns(results.Operation)
end
function Port.connect(connected_audio_port, on_port_connect_result)
	--: is(connected_audio_port, Port)
	--: is(on_port_connect_result, results.ResultCallback(results.NoValue))
	--: returns(results.Operation)
end
function Port.disconnect(disconnected_audio_port, on_port_disconnect_result)
	--: is(disconnected_audio_port, Port)
	--: is(on_port_disconnect_result, results.ResultCallback(results.NoValue))
	--: returns(results.Operation)
end
--: PortsChanged = {}
-- subscribe_to_changes(): reports changes of ports and connections.
local PortConnections = {} --: is_interface(PortConnections)
function PortConnections.list_ports(on_port_connections_list_ports_result)
	--: is(on_port_connections_list_ports_result, results.ResultCallback(List(Port)))
	--: returns(results.Operation)
end
function PortConnections.subscribe_to_changes(port_connections_subscribe_to_changes_event_listener)
	--: is(port_connections_subscribe_to_changes_event_listener, results.EventListener(PortsChanged))
	--: returns(results.Operation)
end

local port_connections_interface_function_effects = {
	[Port.list_connected_ports] = { changes_nothing_observable = true },
	[Port.connect] = { is_safe_to_repeat = true },
	[Port.disconnect] = { is_safe_to_repeat = true },
	[PortConnections.list_ports] = { changes_nothing_observable = true },
	[PortConnections.subscribe_to_changes] = { changes_nothing_observable = true },
}
--: is(port_connections_interface_function_effects, Map(InterfaceMember, results.InterfaceFunctionEffects))

return { Port = Port, PortConnections = PortConnections, port_connections_interface_function_effects = port_connections_interface_function_effects }
