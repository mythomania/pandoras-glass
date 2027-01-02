-- Implements PortConnections for a server that lists all its ports and connections at once.
local port_connections = require("audio_io.port_connections")
local results = require("results")

--: local Port = port_connections.Port
--: local OperationSequence = results.OperationSequence
-- key: identifies the port even after the server restarts. id: identifies it until then.
--: PortSnapshot = { key = String, id = Number, owner_name = String, name = String, port_type = port_connections.PortType, direction = port_connections.PortDirection }
--: PortConnectionSnapshot = { output_port_id = Number, input_port_id = Number }
--: ServerSnapshot = { ports = List(PortSnapshot), connections = List(PortConnectionSnapshot) }
-- The parameters are the output port, the input port, on_error and on_success.
--: ConnectionChange = Function({ OperationSequence, PortSnapshot, PortSnapshot, Function({ results.ErrorResult }, {}), Function({}, {}) }, {})
-- connect_ports: only called for existing ports that aren't connected. disconnect_ports: only called for ports that are connected.
--: PortConnectionsOptions = {
--:   event_loop = results.EventLoop,
--:   read_snapshot = Function({ OperationSequence, Function({ results.ErrorResult }, {}), Function({ ServerSnapshot }, {}) }, {}),
--:   connect_ports = ConnectionChange,
--:   disconnect_ports = ConnectionChange,
--:   subscribe_to_changes = Function({ results.EventListener(port_connections.PortsChanged) }, { results.Operation }),
--: }
--: is_data_type(PortConnectionsOptions)

local function find_port_by_key(snapshot, key)
	--: is(snapshot, ServerSnapshot); is(key, String)
	--: returns(Optional(PortSnapshot))
	for _, port in ipairs(snapshot.ports) do if port.key == key then return port end end
	return nil
end

return function(options)
	--: is(options, PortConnectionsOptions)
	--: returns(port_connections.PortConnections)
	local snapshot_by_port = weak_map() --: is(snapshot_by_port, Map(Port, PortSnapshot))

	-- Calls on_checked(operation_sequence, output_port, input_port, is_connected) with the current state of the ports if they can be connected.
	local function check_ports(port, other_port, callback, on_checked)
		--: is(port, PortSnapshot); is(other_port, Port); is(callback, results.ResultCallback(results.NoValue)); is(on_checked, Function({ OperationSequence, PortSnapshot, PortSnapshot, Boolean }, {}))
		--: returns(results.Operation)
		local other_snapshot = snapshot_by_port[other_port]
		if not other_snapshot then return results.deliver_later(options.event_loop, callback, results.failed("this port is one of another server")) end
		if other_snapshot.port_type ~= port.port_type then return results.deliver_later(options.event_loop, callback, results.failed("one is for sound and the other for MIDI")) end
		if other_snapshot.direction == port.direction then
			return results.deliver_later(options.event_loop, callback, results.failed(port.direction == "output" and "both give, and none takes" or "both take, and none gives"))
		end
		local output_key = port.direction == "output" and port.key or other_snapshot.key
		local input_key = port.direction == "output" and other_snapshot.key or port.key
		local operation_sequence = results.create_operation_sequence()
		options.read_snapshot(operation_sequence, callback, function(snapshot)
			local output_port, input_port = find_port_by_key(snapshot, output_key), find_port_by_key(snapshot, input_key)
			if not output_port or not input_port then return callback(results.failed("one of the ports is gone")) end
			local is_connected = false
			for _, connection in ipairs(snapshot.connections) do if connection.output_port_id == output_port.id and connection.input_port_id == input_port.id then is_connected = true end end
			on_checked(operation_sequence, output_port, input_port, is_connected)
		end)
		return operation_sequence.operation
	end

	local create_port
	create_port = function(port_snapshot)
		--: is(port_snapshot, PortSnapshot)
		--: returns(Port)
		local function list_connected_ports(callback)
			--: is(callback, results.ResultCallback(List(Port)))
			--: returns(results.Operation)
			local operation_sequence = results.create_operation_sequence()
			options.read_snapshot(operation_sequence, callback, function(snapshot)
				local current_port = find_port_by_key(snapshot, port_snapshot.key)
				if not current_port then return callback(results.failed("the port is gone")) end
				local connected_ports = {} --: is(connected_ports, List(Port))
				for _, connection in ipairs(snapshot.connections) do
					local connected_port_id = connection.output_port_id == current_port.id and connection.input_port_id or connection.input_port_id == current_port.id and connection.output_port_id or nil
					for _, other_port in ipairs(snapshot.ports) do if other_port.id == connected_port_id then connected_ports[#connected_ports + 1] = create_port(other_port) end end
				end
				callback(results.success(connected_ports))
			end)
			return operation_sequence.operation
		end
		local port = { owner_name = port_snapshot.owner_name, name = port_snapshot.name, port_type = port_snapshot.port_type, direction = port_snapshot.direction, list_connected_ports = list_connected_ports, connect = function(other_port, callback)
			return check_ports(port_snapshot, other_port, callback, function(operation_sequence, output_port, input_port, is_connected)
				if is_connected then return callback(results.success_without_value) end
				options.connect_ports(operation_sequence, output_port, input_port, callback, function() callback(results.success_without_value) end)
			end)
		end, disconnect = function(other_port, callback)
			return check_ports(port_snapshot, other_port, callback, function(operation_sequence, output_port, input_port, is_connected)
				if not is_connected then return callback(results.success_without_value) end
				options.disconnect_ports(operation_sequence, output_port, input_port, callback, function() callback(results.success_without_value) end)
			end)
		end } --: is(port, Port)
		snapshot_by_port[port] = port_snapshot
		return port
	end

	return { list_ports = function(callback)
		--: is(callback, results.ResultCallback(List(Port)))
		--: returns(results.Operation)
		local operation_sequence = results.create_operation_sequence()
		options.read_snapshot(operation_sequence, callback, function(snapshot)
			local ports = {} --: is(ports, List(Port))
			for index, port_snapshot in ipairs(snapshot.ports) do ports[index] = create_port(port_snapshot) end
			callback(results.success(ports))
		end)
		return operation_sequence.operation
	end, subscribe_to_changes = options.subscribe_to_changes }
end
