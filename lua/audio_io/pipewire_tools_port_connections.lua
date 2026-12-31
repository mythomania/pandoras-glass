-- The PortConnections of PipeWire, through the programs pw-dump and pw-link.
--
-- WirePlumber connects streams by its own rules, and does so again when a device appears or disappears. It can then undo changes that are made here.
local command_queue = require("repositories.command_queue")
local create_port_connections = require("audio_io.port_connections_from_snapshots")
local json = require("web.json")
local port_connections = require("audio_io.port_connections")
local pw_dump = require("commands.made.pw_dump")
local pw_link = require("commands.made.pw_link")
local results = require("results")
local schema = require("net.json_schema")
local sound_server_commands = require("audio_io.sound_server_commands")

--: local Fields = schema.Fields
-- The runners of the two programs. Their environment chooses the server.
--: Options = { pw_dump = command_queue.Runner, pw_link = command_queue.Runner }

local NO_FIELDS = {} --: is(NO_FIELDS, Fields)
local PORTS_CHANGED = {} --: is(PORTS_CHANGED, port_connections.PortsChanged)
-- pw-dump's output is nested deeper than web.json allows by default.
local MAX_JSON_DEPTH = 64
local DIRECTION_BY_PORT_DIRECTION = { ["in"] = "input", out = "output" }
--: is(DIRECTION_BY_PORT_DIRECTION, Map(String, port_connections.PortDirection))

-- format: "32 bit float mono audio", "8 bit raw midi" or "32 bit raw UMP" (spa/param/audio/raw.h, pipewire/impl-port.c). UMP is MIDI 2, which PipeWire converts from and to MIDI 1.
local function port_type_from_format(format)
	--: is(format, String)
	--: returns(Optional(port_connections.PortType))
	if format:find("midi", 1, true) or format:find("UMP", 1, true) then return "midi" end
	return format:find("audio", 1, true) and "audio" or nil
end

return function(options)
	--: is(options, Options)
	--: returns(port_connections.PortConnections)
	local function read_snapshot(operation_sequence, on_error, on_success)
		--: is(operation_sequence, results.OperationSequence); is(on_error, Function({ results.ErrorResult }, {})); is(on_success, Function({ create_port_connections.ServerSnapshot }, {}))
		--: returns()
		sound_server_commands.run_read_only(options.pw_dump, operation_sequence, pw_dump.itself.call({ pw_dump.itself.no_colors() }), on_error, function(output)
			local objects, error_message = json.parse(output, MAX_JSON_DEPTH)
			if objects == nil then return on_error(results.failed("pw-dump told something else than what there is: " .. (error_message or ""))) end
			local snapshot, name_by_node_id, port_objects = { ports = {}, connections = {} }, {}, {}
			--: is(snapshot, create_port_connections.ServerSnapshot); is(name_by_node_id, Map(Number, String)); is(port_objects, List(Fields))
			for _, object in ipairs(schema.items_from_json(objects) or {}) do
				local fields = schema.fields_from_json(object) or NO_FIELDS
				local info, interface_type, id = schema.fields_from_json(fields.info) or NO_FIELDS, schema.text_from_json(fields.type), schema.number_from_json(fields.id)
				local properties = schema.fields_from_json(info.props) or NO_FIELDS
				if interface_type == "PipeWire:Interface:Node" and id then
					name_by_node_id[id] = schema.text_from_json(properties["node.description"]) or schema.text_from_json(properties["application.name"]) or schema.text_from_json(properties["node.name"]) or ""
				elseif interface_type == "PipeWire:Interface:Port" then port_objects[#port_objects + 1] = fields
				elseif interface_type == "PipeWire:Interface:Link" then
					local output_port_id, input_port_id = schema.number_from_json(info["output-port-id"]), schema.number_from_json(info["input-port-id"])
					if output_port_id and input_port_id then snapshot.connections[#snapshot.connections + 1] = { output_port_id = output_port_id, input_port_id = input_port_id } end
				end
			end
			for _, port_object in ipairs(port_objects) do
				local properties = schema.fields_from_json((schema.fields_from_json(port_object.info) or NO_FIELDS).props) or NO_FIELDS
				local id, serial, node_id = schema.number_from_json(port_object.id), schema.number_from_json(properties["object.serial"]), schema.number_from_json(properties["node.id"])
				local port_type, direction = port_type_from_format(schema.text_from_json(properties["format.dsp"]) or ""), DIRECTION_BY_PORT_DIRECTION[schema.text_from_json(properties["port.direction"]) or ""]
				if id and serial and port_type and direction then
					snapshot.ports[#snapshot.ports + 1] = { key = tostring(serial), id = id, owner_name = name_by_node_id[node_id or -1] or "", name = schema.text_from_json(properties["port.name"]) or "", port_type = port_type, direction = direction }
				end
			end
			on_success(snapshot)
		end)
	end

	local pw_link_command = pw_link.itself
	local function connect_ports(operation_sequence, output_port, input_port, on_error, on_success)
		--: is(connect_ports, create_port_connections.ConnectionChange)
		command_queue.run(options.pw_link, operation_sequence, pw_link_command.call({ pw_link_command.wait(), pw_link_command.raw(tostring(output_port.id)), pw_link_command.raw(tostring(input_port.id)) }), on_error, function() on_success() end)
	end
	local function disconnect_ports(operation_sequence, output_port, input_port, on_error, on_success)
		--: is(disconnect_ports, create_port_connections.ConnectionChange)
		command_queue.run(options.pw_link, operation_sequence, pw_link_command.call({ pw_link_command.disconnect(), pw_link_command.raw(tostring(output_port.id)), pw_link_command.raw(tostring(input_port.id)) }), on_error, function() on_success() end)
	end

	return create_port_connections({ event_loop = options.pw_dump.event_loop, read_snapshot = read_snapshot, connect_ports = connect_ports, disconnect_ports = disconnect_ports,
		subscribe_to_changes = sound_server_commands.create_change_monitor({ runner = options.pw_dump, monitor_command = pw_dump.itself.call({ pw_dump.itself.monitor(), pw_dump.itself.no_colors() }),
			-- It starts with a list of all objects.
			has_monitor_started = function(output) return output:find("\n]", 1, true) ~= nil end, probe_command = nil }, PORTS_CHANGED) })
end
