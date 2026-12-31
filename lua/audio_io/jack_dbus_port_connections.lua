-- The PortConnections of JACK, through its D-Bus service (jackdbus). It doesn't see a server that was started without jackdbus, and never starts one.
local results_from_bus_calls = require("services.results_from_bus_calls")
local create_port_connections = require("audio_io.port_connections_from_snapshots")
local org_jackaudio_JackControl = require("dbus.made.org_jackaudio_JackControl")
local org_jackaudio_JackPatchbay = require("dbus.made.org_jackaudio_JackPatchbay")
local port_connections = require("audio_io.port_connections")
local results = require("results")
local service = require("dbus.service")

local CALL_OPTIONS = { timeout_ms = results_from_bus_calls.CALL_TIMEOUT_MS, no_start = true }
--: is(CALL_OPTIONS, service.CallOptions)
-- JackPortIsInput in jack/types.h, and the port type in jackdbus's patchbay.c
local PORT_FLAG_INPUT, PORT_TYPE_MIDI = 1, 1
local COALESCING_MS = 30
local NOT_RUNNING_MESSAGE = "JACK isn't running"

return function(event_loop, bus)
	--: is(event_loop, results.EventLoop); is(bus, service.Bus)
	--: returns(port_connections.PortConnections)
	local jack_service = bus.service("org.jackaudio.service")
	local controller = jack_service.object("/org/jackaudio/Controller")

	local function read_snapshot(operation_sequence, on_error, on_success)
		--: is(operation_sequence, results.OperationSequence); is(on_error, Function({ results.ErrorResult }, {})); is(on_success, Function({ create_port_connections.ServerSnapshot }, {}))
		--: returns()
		results_from_bus_calls.run_call(operation_sequence, false, function(callback) return org_jackaudio_JackControl.call.IsStarted(controller, CALL_OPTIONS, callback) end, on_error, function(status)
			if not status.started then return on_error({ discriminator = "not now", error_message = NOT_RUNNING_MESSAGE, retry_after_ms = nil }) end
			results_from_bus_calls.run_call(operation_sequence, false, function(callback) return org_jackaudio_JackPatchbay.call.GetGraph(controller, 0, CALL_OPTIONS, callback) end, on_error, function(graph)
				local snapshot = { ports = {}, connections = {} } --: is(snapshot, create_port_connections.ServerSnapshot)
				-- Clients: ID, name, ports. Ports: ID, name, flags, type.
				for _, client in ipairs(graph.clients_and_ports) do
					for _, port in ipairs(client.item3) do
						-- IDs start again at 1 when the server restarts, so an ID alone could then mean another port.
						snapshot.ports[#snapshot.ports + 1] = { key = ("%s:%s:%s"):format(port.item1, client.item2, port.item2), id = tonumber(port.item1) or 0, owner_name = client.item2, name = port.item2,
							port_type = port.item4 == PORT_TYPE_MIDI and "midi" or "audio", direction = port.item3 % 2 == PORT_FLAG_INPUT and "input" or "output" }
					end
				end
				for index, connection in ipairs(graph.connections) do snapshot.connections[index] = { output_port_id = tonumber(connection.item3) or 0, input_port_id = tonumber(connection.item7) or 0 } end
				on_success(snapshot)
			end)
		end)
	end

	local function connect_ports(operation_sequence, output_port, input_port, on_error, on_success)
		--: is(connect_ports, create_port_connections.ConnectionChange)
		results_from_bus_calls.run_call(operation_sequence, true, function(callback) return org_jackaudio_JackPatchbay.call.ConnectPortsByID(controller, output_port.id, input_port.id, CALL_OPTIONS, callback) end, on_error, function() on_success() end)
	end
	local function disconnect_ports(operation_sequence, output_port, input_port, on_error, on_success)
		--: is(disconnect_ports, create_port_connections.ConnectionChange)
		results_from_bus_calls.run_call(operation_sequence, true, function(callback) return org_jackaudio_JackPatchbay.call.DisconnectPortsByID(controller, output_port.id, input_port.id, CALL_OPTIONS, callback) end, on_error, function() on_success() end)
	end

	local function subscribe_to_changes(unordered_listener)
		--: is(unordered_listener, results.EventListener(port_connections.PortsChanged))
		--: returns(results.Operation)
		local listener, was_running_before, is_running, is_canceled = results.create_order_enforcing_listener(unordered_listener), false, false, false
		local function report_change() if is_running then listener.on_event({}) end end
		local function on_server_started()
			if is_canceled or is_running then return end
			is_running = true
			listener.on_started({ can_have_missed_events = was_running_before })
			was_running_before = true
		end
		local function on_server_stopped()
			if is_canceled or not is_running then return end
			is_running = false
			listener.on_interrupted(NOT_RUNNING_MESSAGE)
		end
		local unsubscribe_functions = {
			org_jackaudio_JackPatchbay.hear.GraphChanged(controller, function(signal) if signal then event_loop.schedule(report_change, event_loop.now_ms() + COALESCING_MS) end end),
			org_jackaudio_JackControl.hear.ServerStarted(controller, function(signal) if signal then on_server_started() end end),
			org_jackaudio_JackControl.hear.ServerStopped(controller, function(signal) if signal then on_server_stopped() end end),
			jack_service.subscribe_to_availability(function(is_available)
				if not is_available then
					if not was_running_before and not is_running and not is_canceled then listener.on_interrupted(NOT_RUNNING_MESSAGE) end
					return on_server_stopped()
				end
				org_jackaudio_JackControl.call.IsStarted(controller, CALL_OPTIONS, function(status)
					if status and status.started then on_server_started() elseif not is_running and not is_canceled then listener.on_interrupted(NOT_RUNNING_MESSAGE) end
				end)
			end) }
		return { cancel = function()
			is_canceled, is_running = true, false
			event_loop.schedule(report_change, nil)
			for _, unsubscribe in ipairs(unsubscribe_functions) do unsubscribe() end
		end }
	end

	return create_port_connections({ event_loop = event_loop, read_snapshot = read_snapshot, connect_ports = connect_ports, disconnect_ports = disconnect_ports, subscribe_to_changes = subscribe_to_changes })
end
