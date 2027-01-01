-- The SoundDevices of a PipeWire server with the session manager WirePlumber, through the programs wpctl, pw-cli, pw-dump and pw-metadata.
--
-- PipeWire reuses the IDs of objects, so before each change, the current ID is looked up by the object's serial number.
local argument_list = require("commands.argument_list")
local command_queue = require("repositories.command_queue")
local json = require("web.json")
local pw_cli = require("commands.made.pw_cli")
local pw_dump = require("commands.made.pw_dump")
local pw_metadata = require("commands.made.pw_metadata")
local results = require("results")
local schema = require("net.json_schema")
local sound_devices = require("audio_io.sound_devices")
local sound_server_commands = require("audio_io.sound_server_commands")
local wpctl = require("commands.made.wpctl")

--: local OperationSequence = results.OperationSequence
--: local Fields = schema.Fields
-- The runners of the programs. Their environment chooses the server, with "XDG_RUNTIME_DIR=..." and "PIPEWIRE_REMOTE=..." if its name isn't the default.
--: Options = { wpctl = command_queue.Runner, pw_cli = command_queue.Runner, pw_dump = command_queue.Runner, pw_metadata = command_queue.Runner }
-- id: can be reused. serial: isn't reused.
--: Node = { id = Number, serial = Number, media_class = String, properties = Fields, parameters = Fields }
-- One per channel, so there can be several between the same nodes.
--: ActiveLink = { output_node_id = Number, input_node_id = Number }
-- default_node_names: by metadata key, such as "default.audio.sink".
--: PipewireServerState = { nodes = List(Node), default_node_names = Map(String, String), device_parameters_by_id = Map(Number, Fields), active_links = List(ActiveLink) }

local NO_FIELDS = {} --: is(NO_FIELDS, Fields)
local DEVICES_CHANGED = {} --: is(DEVICES_CHANGED, sound_devices.DevicesChanged)
local OUTPUT_DEVICE_CLASSES, INPUT_DEVICE_CLASSES = { ["Audio/Sink"] = true, ["Audio/Duplex"] = true }, { ["Audio/Source"] = true, ["Audio/Source/Virtual"] = true, ["Audio/Duplex"] = true }
--: is(OUTPUT_DEVICE_CLASSES, Set(String)); is(INPUT_DEVICE_CLASSES, Set(String))
local PLAYBACK_STREAM_CLASS, CAPTURE_STREAM_CLASS = "Stream/Output/Audio", "Stream/Input/Audio"
-- pw-dump's output is nested deeper than web.json allows by default.
local MAX_JSON_DEPTH = 64

return function(options)
	--: is(options, Options)
	--: returns(sound_devices.SoundDevices)
	local event_loop = options.wpctl.event_loop
	-- object: an ID or a serial number, nil for all objects.
	local function read_state(operation_sequence, object, on_error, on_success)
		--: is(operation_sequence, OperationSequence); is(object, Optional(Number)); is(on_error, Function({ results.ErrorResult }, {})); is(on_success, Function({ PipewireServerState }, {}))
		--: returns()
		sound_server_commands.run_read_only(options.pw_dump, operation_sequence, pw_dump.itself.call({ pw_dump.itself.no_colors(), object and pw_dump.itself.raw(("%d"):format(object)) or nil }), on_error, function(output)
			-- It writes nothing if the object doesn't exist.
			local objects, error_message = json.parse(output:find("%S") and output or "[]", MAX_JSON_DEPTH)
			if objects == nil then return on_error(results.failed("pw-dump told something else than what there is: " .. (error_message or ""))) end
			local state = { nodes = {}, default_node_names = {}, device_parameters_by_id = {}, active_links = {} } --: is(state, PipewireServerState)
			for _, item in ipairs(schema.items_from_json(objects) or {}) do
				local fields = schema.fields_from_json(item) or NO_FIELDS
				local info, interface_type, id = schema.fields_from_json(fields.info) or NO_FIELDS, schema.text_from_json(fields.type), schema.number_from_json(fields.id)
				local properties = schema.fields_from_json(info.props) or NO_FIELDS
				local serial = schema.number_from_json(properties["object.serial"])
				if interface_type == "PipeWire:Interface:Node" and id and serial then
					state.nodes[#state.nodes + 1] = { id = id, serial = serial, media_class = schema.text_from_json(properties["media.class"]) or "", properties = properties, parameters = schema.fields_from_json(info.params) or NO_FIELDS }
				elseif interface_type == "PipeWire:Interface:Device" and id then state.device_parameters_by_id[id] = schema.fields_from_json(info.params) or NO_FIELDS
				elseif interface_type == "PipeWire:Interface:Link" and schema.text_from_json(info.state) == "active" then
					local output_node_id, input_node_id = schema.number_from_json(info["output-node-id"]), schema.number_from_json(info["input-node-id"])
					if output_node_id and input_node_id then state.active_links[#state.active_links + 1] = { output_node_id = output_node_id, input_node_id = input_node_id } end
				elseif interface_type == "PipeWire:Interface:Metadata" and schema.text_from_json((schema.fields_from_json(fields.props) or NO_FIELDS)["metadata.name"]) == "default" then
					for _, entry_item in ipairs(schema.items_from_json(fields.metadata) or {}) do
						local entry = schema.fields_from_json(entry_item) or NO_FIELDS
						local key, node_name = schema.text_from_json(entry.key), schema.text_from_json((schema.fields_from_json(entry.value) or NO_FIELDS).name)
						if key and node_name then state.default_node_names[key] = node_name end
					end
				end
			end
			on_success(state)
		end)
	end
	local function read_node(operation_sequence, serial, on_error, on_success)
		--: is(operation_sequence, OperationSequence); is(serial, Number); is(on_error, Function({ results.ErrorResult }, {})); is(on_success, Function({ Node }, {}))
		--: returns()
		read_state(operation_sequence, serial, on_error, function(state)
			for _, node in ipairs(state.nodes) do if node.serial == serial then return on_success(node) end end
			on_error(results.failed("it no longer exists"))
		end)
	end
	-- create_command: gets the node's current ID.
	local function run_for_node(runner, serial, create_command, callback)
		--: is(runner, command_queue.Runner); is(serial, Number); is(create_command, Function({ String }, { argument_list.Call })); is(callback, results.ResultCallback(results.NoValue))
		--: returns(results.Operation)
		local operation_sequence = results.create_operation_sequence()
		read_node(operation_sequence, serial, callback, function(node)
			command_queue.run(runner, operation_sequence, create_command(tostring(node.id)), callback, function() callback(results.success_without_value) end)
		end)
		return operation_sequence.operation
	end

	-- Returns the factors by which samples are multiplied, and the largest one.
	local function read_channel_factors(node)
		--: is(node, Node)
		--: returns(List(Number), Number)
		local properties, channel_factors, max_factor = schema.fields_from_json((schema.items_from_json(node.parameters.Props) or {})[1]) or NO_FIELDS, {}, 0
		--: is(channel_factors, List(Number))
		for index, value in ipairs(schema.items_from_json(properties.channelVolumes) or {}) do
			local channel_factor = schema.number_from_json(value) or 0
			channel_factors[index], max_factor = channel_factor, math.max(max_factor, channel_factor)
		end
		return channel_factors, max_factor
	end

	local function create_volume_control(serial)
		--: is(serial, Number)
		--: returns(sound_devices.VolumeControl)
		return { read_volume = function(callback)
			--: is(callback, results.ResultCallback(sound_devices.VolumeState))
			local operation_sequence = results.create_operation_sequence()
			read_node(operation_sequence, serial, callback, function(node)
				local properties = schema.fields_from_json((schema.items_from_json(node.parameters.Props) or {})[1]) or NO_FIELDS
				local _, max_factor = read_channel_factors(node)
				-- WirePlumber's volumes are the cube roots of the factors, too.
				local volume_state = { volume = max_factor ^ (1 / 3), is_muted = properties.mute == true } --: is(volume_state, sound_devices.VolumeState)
				callback(results.success(volume_state))
			end)
			return operation_sequence.operation
		end, set_volume = function(volume, callback)
			--: is(volume, Number); is(callback, results.ResultCallback(results.NoValue))
			if not (volume >= 0) then return results.deliver_later(event_loop, callback, results.failed("a volume can't be less than 0")) end
			local operation_sequence = results.create_operation_sequence()
			read_node(operation_sequence, serial, callback, function(node)
				local device_id, profile_device = schema.number_from_json(node.properties["device.id"]), schema.number_from_json(node.properties["card.profile.device"])
				-- wpctl would set all channels to the same volume, so this uses pw-cli to keep the balance. A device's volume is set in its route, which saves it.
				local function set_channel_factors(device_parameters)
					--: is(device_parameters, Fields)
					--: returns()
					local channel_factors, max_factor = read_channel_factors(node)
					local new_factors = {} --: is(new_factors, List(String))
					for index, channel_factor in ipairs(channel_factors) do new_factors[index] = ("%.6f"):format(volume ^ 3 * (max_factor > 0 and channel_factor / max_factor or 1)) end
					local node_properties = "{ channelVolumes = [ " .. table.concat(new_factors, " ") .. " ] }"
					local object_id, parameter_name, parameter_value = node.id, "Props", node_properties
					for _, item in ipairs(schema.items_from_json(device_parameters.Route) or {}) do
						local route = schema.fields_from_json(item) or NO_FIELDS
						local route_index = schema.number_from_json(route.index)
						if device_id and profile_device and route_index and schema.number_from_json(route.device) == profile_device then
							object_id, parameter_name, parameter_value = device_id, "Route", ("{ index = %d device = %d props = %s save = true }"):format(route_index, profile_device, node_properties)
						end
					end
					command_queue.run(options.pw_cli, operation_sequence, pw_cli.itself.call({ pw_cli.itself.raw("set-param"), pw_cli.itself.raw(tostring(object_id)), pw_cli.itself.raw(parameter_name), pw_cli.itself.raw(parameter_value) }), callback,
						function() callback(results.success_without_value) end)
				end
				if not device_id then return set_channel_factors(NO_FIELDS) end
				read_state(operation_sequence, device_id, callback, function(state) set_channel_factors(state.device_parameters_by_id[device_id] or NO_FIELDS) end)
			end)
			return operation_sequence.operation
		end, set_muted = function(is_muted, callback)
			--: is(is_muted, Boolean); is(callback, results.ResultCallback(results.NoValue))
			return run_for_node(options.wpctl, serial, function(id) return wpctl.set_mute.call({ wpctl.set_mute.raw(id), wpctl.set_mute.raw(is_muted and "1" or "0") }) end, callback)
		end }
	end

	-- A device has routes for all of its nodes. Those of this node have its number in the device's profile.
	local function list_ports(node, state)
		--: is(node, Node); is(state, PipewireServerState)
		--: returns(List(sound_devices.DevicePort))
		local ports, device_parameters = {}, state.device_parameters_by_id[schema.number_from_json(node.properties["device.id"]) or -1]
		--: is(ports, List(sound_devices.DevicePort))
		local profile_device = schema.number_from_json(node.properties["card.profile.device"])
		if not device_parameters or not profile_device then return ports end
		local active_route_indexes = {} --: is(active_route_indexes, Set(Number))
		for _, item in ipairs(schema.items_from_json(device_parameters.Route) or {}) do
			local route = schema.fields_from_json(item) or NO_FIELDS
			local route_index = schema.number_from_json(route.index)
			if route_index and schema.number_from_json(route.device) == profile_device then active_route_indexes[route_index] = true end
		end
		for _, item in ipairs(schema.items_from_json(device_parameters.EnumRoute) or {}) do
			local route, belongs_to_node = schema.fields_from_json(item) or NO_FIELDS, false
			local route_index, availability = schema.number_from_json(route.index), schema.text_from_json(route.available)
			for _, route_device in ipairs(schema.items_from_json(route.devices) or {}) do belongs_to_node = belongs_to_node or schema.number_from_json(route_device) == profile_device end
			if not route_index or not belongs_to_node then continue end
			local is_available = nil --: is(is_available, Optional(Boolean))
			if availability == "yes" then is_available = true elseif availability == "no" then is_available = false end
			ports[#ports + 1] = { name = schema.text_from_json(route.description) or schema.text_from_json(route.name) or tostring(route_index), is_available = is_available, is_active = active_route_indexes[route_index] == true, activate = function(callback)
				--: is(callback, results.ResultCallback(results.NoValue))
				return run_for_node(options.wpctl, node.serial, function(id) return wpctl.set_route.call({ wpctl.set_route.raw(id), wpctl.set_route.raw(tostring(route_index)) }) end, callback)
			end }
		end
		return ports
	end

	local output_serial_by_device = weak_map() --: is(output_serial_by_device, Map(sound_devices.SoundDevice, Number))
	local function list_devices(media_classes, default_metadata_key, callback)
		--: is(media_classes, Set(String)); is(default_metadata_key, String); is(callback, results.ResultCallback(List(sound_devices.SoundDevice)))
		--: returns(results.Operation)
		local operation_sequence = results.create_operation_sequence()
		read_state(operation_sequence, nil, callback, function(state)
			local devices = {} --: is(devices, List(sound_devices.SoundDevice))
			for _, node in ipairs(state.nodes) do
				if not media_classes[node.media_class] then continue end
				local node_name = schema.text_from_json(node.properties["node.name"]) or ""
				local device = { name = schema.text_from_json(node.properties["node.description"]) or node_name, is_default = state.default_node_names[default_metadata_key] == node_name, ports = list_ports(node, state), volume_control = create_volume_control(node.serial), make_default = function(default_callback)
					--: is(default_callback, results.ResultCallback(results.NoValue))
					return run_for_node(options.wpctl, node.serial, function(id) return wpctl.set_default.call({ wpctl.set_default.raw(id) }) end, default_callback)
				end } --: is(device, sound_devices.SoundDevice)
				if media_classes == OUTPUT_DEVICE_CLASSES then output_serial_by_device[device] = node.serial end
				devices[#devices + 1] = device
			end
			callback(results.success(devices))
		end)
		return operation_sequence.operation
	end

	local function list_capture_streams(callback)
		--: is(callback, results.ResultCallback(results.WithDataLosses(List(sound_devices.ProgramCaptureStream))))
		--: returns(results.Operation)
		local operation_sequence = results.create_operation_sequence()
		read_state(operation_sequence, nil, callback, function(state)
			local streams, node_by_id, source_nodes_by_id = {}, {}, {} --: is(streams, List(sound_devices.ProgramCaptureStream))
			--: is(node_by_id, Map(Number, Node)); is(source_nodes_by_id, Map(Number, List(Node)))
			for _, node in ipairs(state.nodes) do node_by_id[node.id] = node end
			local seen_node_pairs = {} --: is(seen_node_pairs, Set(String))
			for _, link in ipairs(state.active_links) do
				local source_node, node_pair, source_nodes = node_by_id[link.output_node_id], link.output_node_id .. " " .. link.input_node_id, source_nodes_by_id[link.input_node_id] or {}
				if source_node and not seen_node_pairs[node_pair] then
					source_nodes_by_id[link.input_node_id], seen_node_pairs[node_pair], source_nodes[#source_nodes + 1] = source_nodes, true, source_node
				end
			end
			for _, node in ipairs(state.nodes) do
				-- JACK programs have no media class, so every node that isn't a device counts if it gets sound from a device. A capture stream can also get what another program plays.
				if OUTPUT_DEVICE_CLASSES[node.media_class] or INPUT_DEVICE_CLASSES[node.media_class] then continue end
				for _, source_node in ipairs(source_nodes_by_id[node.id] or {}) do
					if not OUTPUT_DEVICE_CLASSES[source_node.media_class] and not INPUT_DEVICE_CLASSES[source_node.media_class] and node.media_class ~= CAPTURE_STREAM_CLASS then continue end
					local properties = node.properties
					streams[#streams + 1] = { program_name = schema.text_from_json(properties["application.name"]) or schema.text_from_json(properties["node.name"]), stream_description = schema.text_from_json(properties["media.name"]),
						device_name = schema.text_from_json(source_node.properties["node.description"]) or schema.text_from_json(source_node.properties["node.name"]), is_monitor = not INPUT_DEVICE_CLASSES[source_node.media_class], stop = function(stop_callback)
							--: is(stop_callback, results.ResultCallback(results.NoValue))
							return run_for_node(options.pw_cli, node.serial, function(id) return pw_cli.itself.call({ pw_cli.itself.raw("destroy"), pw_cli.itself.raw(id) }) end, stop_callback)
						end }
				end
			end
			callback(results.success_with_data_losses(streams, { sound_devices.STREAMS_WITHOUT_SERVER_LOSS }))
		end)
		return operation_sequence.operation
	end

	local function list_playback_streams(callback)
		--: is(callback, results.ResultCallback(List(sound_devices.ProgramPlaybackStream)))
		--: returns(results.Operation)
		local operation_sequence = results.create_operation_sequence()
		read_state(operation_sequence, nil, callback, function(state)
			local streams = {} --: is(streams, List(sound_devices.ProgramPlaybackStream))
			for _, node in ipairs(state.nodes) do
				if node.media_class ~= PLAYBACK_STREAM_CLASS then continue end
				local properties = node.properties
				streams[#streams + 1] = { program_name = schema.text_from_json(properties["application.name"]) or schema.text_from_json(properties["node.name"]), stream_description = schema.text_from_json(properties["media.name"]), volume_control = create_volume_control(node.serial), move_to = function(device, move_callback)
					--: is(device, sound_devices.SoundDevice); is(move_callback, results.ResultCallback(results.NoValue))
					local device_serial = output_serial_by_device[device]
					if not device_serial then return results.deliver_later(event_loop, move_callback, results.failed("this isn't an output of the same server")) end
					local move_sequence = results.create_operation_sequence()
					read_node(move_sequence, device_serial, move_callback, function() read_node(move_sequence, node.serial, move_callback, function(stream_node)
						-- WirePlumber moves a stream to the node whose serial number is in "target.object".
						command_queue.run(options.pw_metadata, move_sequence, pw_metadata.itself.call({ pw_metadata.itself.raw(tostring(stream_node.id)), pw_metadata.itself.raw("target.object"), pw_metadata.itself.raw(tostring(device_serial)),
							pw_metadata.itself.raw("Spa:Id") }), move_callback, function() move_callback(results.success_without_value) end)
					end) end)
					return move_sequence.operation
				end }
			end
			callback(results.success(streams))
		end)
		return operation_sequence.operation
	end

	return { list_output_devices = function(callback) return list_devices(OUTPUT_DEVICE_CLASSES, "default.audio.sink", callback) end, list_input_devices = function(callback) return list_devices(INPUT_DEVICE_CLASSES, "default.audio.source", callback) end,
		list_playback_streams = list_playback_streams, list_capture_streams = list_capture_streams,
		subscribe_to_changes = sound_server_commands.create_change_monitor({ runner = options.pw_dump, monitor_command = pw_dump.itself.call({ pw_dump.itself.monitor(), pw_dump.itself.no_colors() }),
			-- It starts with a list of all objects.
			has_monitor_started = function(output) return output:find("\n%]\n") ~= nil end, probe_command = nil }, DEVICES_CHANGED) }
end
