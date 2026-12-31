-- The SoundDevices of a sound server that speaks PulseAudio's protocol, through the program pactl. PipeWire's server supports it, too.
local argument_list = require("commands.argument_list")
local command_queue = require("repositories.command_queue")
local json = require("web.json")
local pactl = require("commands.made.pactl")
local results = require("results")
local schema = require("net.json_schema")
local sound_devices = require("audio_io.sound_devices")
local sound_server_commands = require("audio_io.sound_server_commands")

--: local OperationSequence = results.OperationSequence
--: local Fields = schema.Fields
-- What pactl calls a type of object in `pactl list` and in the names of its commands.
--: ObjectType = { list_name = String, command_name = String }

local SINK, SOURCE = { list_name = "sinks", command_name = "sink" }, { list_name = "sources", command_name = "source" }
local SINK_INPUT, SOURCE_OUTPUT = { list_name = "sink-inputs", command_name = "sink-input" }, { list_name = "source-outputs", command_name = "source-output" }
--: is(SINK, ObjectType); is(SOURCE, ObjectType); is(SINK_INPUT, ObjectType); is(SOURCE_OUTPUT, ObjectType)
-- PA_VOLUME_NORM. PulseAudio's volumes are perceptual, like those of sound_devices.
local FULL_VOLUME = 65536
local NO_FIELDS = {} --: is(NO_FIELDS, Fields)
local DEVICES_CHANGED = {} --: is(DEVICES_CHANGED, sound_devices.DevicesChanged)

-- runner: for pactl. Its environment chooses the server, with "PULSE_SERVER=unix:/..." or "XDG_RUNTIME_DIR=...".
-- kill_source_output: from audio_io.pulse_kill_source_output, for the same server. If it is nil, recordings can't be stopped.
return function(runner, kill_source_output)
	--: is(runner, command_queue.Runner)
	--: is(kill_source_output, Optional(Function({ Number, results.ResultCallback(results.NoValue) }, { results.Operation })))
	--: returns(sound_devices.SoundDevices)
	local event_loop = runner.event_loop
	local function create_command(arguments)
		--: is(arguments, List(String))
		--: returns(argument_list.Call)
		local raw_arguments = {} --: is(raw_arguments, List(pactl.OfPactl))
		for index, argument in ipairs(arguments) do raw_arguments[index] = pactl.itself.raw(argument) end
		return pactl.itself.call(raw_arguments)
	end
	local function run(arguments, callback)
		--: is(arguments, List(String)); is(callback, results.ResultCallback(results.NoValue))
		--: returns(results.Operation)
		local operation_sequence = results.create_operation_sequence()
		command_queue.run(runner, operation_sequence, create_command(arguments), callback, function() callback(results.success_without_value) end)
		return operation_sequence.operation
	end

	local function read_json(operation_sequence, arguments, on_error, on_success)
		--: is(operation_sequence, OperationSequence); is(arguments, List(String)); is(on_error, Function({ results.ErrorResult }, {})); is(on_success, Function({ json.Json }, {}))
		--: returns()
		local pactl_arguments = { pactl.itself.format("json") } --: is(pactl_arguments, List(pactl.OfPactl))
		for _, argument in ipairs(arguments) do pactl_arguments[#pactl_arguments + 1] = pactl.itself.raw(argument) end
		sound_server_commands.run_read_only(runner, operation_sequence, pactl.itself.call(pactl_arguments), on_error, function(output)
			local value, error_message = json.parse(output)
			if value == nil then return on_error(results.failed("pactl told something else than what there is: " .. (error_message or ""))) end
			on_success(value)
		end)
	end
	local function read_objects(operation_sequence, object_type, on_error, on_success)
		--: is(operation_sequence, OperationSequence); is(object_type, ObjectType); is(on_error, Function({ results.ErrorResult }, {})); is(on_success, Function({ List(Fields) }, {}))
		--: returns()
		read_json(operation_sequence, { "list", object_type.list_name }, on_error, function(value)
			local objects = {} --: is(objects, List(Fields))
			for _, item in ipairs(schema.items_from_json(value) or {}) do objects[#objects + 1] = schema.fields_from_json(item) end
			on_success(objects)
		end)
	end

	-- Also returns the largest one.
	local function read_channel_volumes(object)
		--: is(object, Fields)
		--: returns(List(Number), Number)
		local volume_by_channel, channel_volumes, max_volume = schema.fields_from_json(object.volume) or NO_FIELDS, {}, 0
		--: is(channel_volumes, List(Number))
		for channel_name in (schema.text_from_json(object.channel_map) or ""):gmatch("[^,]+") do
			local channel = schema.fields_from_json(volume_by_channel[channel_name])
			local channel_volume = schema.number_from_json(channel and channel.value) or 0
			channel_volumes[#channel_volumes + 1], max_volume = channel_volume, math.max(max_volume, channel_volume)
		end
		return channel_volumes, max_volume
	end

	-- index: identifies the object. The server doesn't reuse it.
	local function create_volume_control(object_type, index)
		--: is(object_type, ObjectType); is(index, Number)
		--: returns(sound_devices.VolumeControl)
		local function read_object(operation_sequence, on_error, on_success)
			--: is(operation_sequence, OperationSequence); is(on_error, Function({ results.ErrorResult }, {})); is(on_success, Function({ Fields }, {}))
			--: returns()
			read_objects(operation_sequence, object_type, on_error, function(objects)
				for _, object in ipairs(objects) do if schema.number_from_json(object.index) == index then return on_success(object) end end
				on_error(results.failed("it no longer exists"))
			end)
		end
		return { read_volume = function(callback)
			--: is(callback, results.ResultCallback(sound_devices.VolumeState))
			local operation_sequence = results.create_operation_sequence()
			read_object(operation_sequence, callback, function(object)
				local _, max_volume = read_channel_volumes(object)
				local volume_state = { volume = max_volume / FULL_VOLUME, is_muted = object.mute == true } --: is(volume_state, sound_devices.VolumeState)
				callback(results.success(volume_state))
			end)
			return operation_sequence.operation
		end, set_volume = function(volume, callback)
			--: is(volume, Number); is(callback, results.ResultCallback(results.NoValue))
			if not (volume >= 0) then return results.deliver_later(event_loop, callback, results.failed("a volume can't be less than 0")) end
			local operation_sequence = results.create_operation_sequence()
			read_object(operation_sequence, callback, function(object)
				-- Keeps the balance between the channels.
				local channel_volumes, max_volume = read_channel_volumes(object)
				local arguments = { "set-" .. object_type.command_name .. "-volume", tostring(index) }
				for _, channel_volume in ipairs(channel_volumes) do arguments[#arguments + 1] = ("%d"):format(math.floor(volume * FULL_VOLUME * (max_volume > 0 and channel_volume / max_volume or 1) + 0.5)) end
				command_queue.run(runner, operation_sequence, create_command(arguments), callback, function() callback(results.success_without_value) end)
			end)
			return operation_sequence.operation
		end, set_muted = function(is_muted, callback)
			--: is(is_muted, Boolean); is(callback, results.ResultCallback(results.NoValue))
			return run({ "set-" .. object_type.command_name .. "-mute", tostring(index), is_muted and "1" or "0" }, callback)
		end }
	end

	local function is_monitor(source)
		--: is(source, Fields)
		--: returns(Boolean)
		return (schema.fields_from_json(source.properties) or NO_FIELDS)["device.class"] == "monitor" or (schema.text_from_json(source.name) or ""):find("%.monitor$") ~= nil
	end

	local function list_ports(object_type, index, device)
		--: is(object_type, ObjectType); is(index, Number); is(device, Fields)
		--: returns(List(sound_devices.DevicePort))
		local ports, active_port_name = {}, schema.text_from_json(device.active_port) --: is(ports, List(sound_devices.DevicePort))
		for _, item in ipairs(schema.items_from_json(device.ports) or {}) do
			local port = schema.fields_from_json(item) or NO_FIELDS
			local name, availability = schema.text_from_json(port.name), schema.text_from_json(port.availability)
			if not name then continue end
			local is_available = nil --: is(is_available, Optional(Boolean))
			if availability == "available" then is_available = true elseif availability == "not available" then is_available = false end
			ports[#ports + 1] = { name = schema.text_from_json(port.description) or name, is_available = is_available, is_active = name == active_port_name, activate = function(callback)
				--: is(callback, results.ResultCallback(results.NoValue))
				return run({ "set-" .. object_type.command_name .. "-port", tostring(index), name }, callback)
			end }
		end
		return ports
	end

	local sink_index_by_device = weak_map() --: is(sink_index_by_device, Map(sound_devices.SoundDevice, Number))
	local function list_devices(object_type, callback)
		--: is(object_type, ObjectType); is(callback, results.ResultCallback(List(sound_devices.SoundDevice)))
		--: returns(results.Operation)
		local operation_sequence = results.create_operation_sequence()
		read_json(operation_sequence, { "info" }, callback, function(info)
			local default_name = schema.text_from_json((schema.fields_from_json(info) or NO_FIELDS)["default_" .. object_type.command_name .. "_name"])
			read_objects(operation_sequence, object_type, callback, function(objects)
				local devices = {} --: is(devices, List(sound_devices.SoundDevice))
				for _, object in ipairs(objects) do
					local name, index = schema.text_from_json(object.name), schema.number_from_json(object.index)
					-- Monitors are sources, too, but not input devices.
					if not name or not index or object_type == SOURCE and is_monitor(object) then continue end
					local device = { name = schema.text_from_json(object.description) or name, is_default = name == default_name, ports = list_ports(object_type, index, object), volume_control = create_volume_control(object_type, index), make_default = function(default_callback)
						--: is(default_callback, results.ResultCallback(results.NoValue))
						return run({ "set-default-" .. object_type.command_name, name }, default_callback)
					end } --: is(device, sound_devices.SoundDevice)
					if object_type == SINK then sink_index_by_device[device] = index end
					devices[#devices + 1] = device
				end
				callback(results.success(devices))
			end)
		end)
		return operation_sequence.operation
	end

	local function list_capture_streams(callback)
		--: is(callback, results.ResultCallback(results.WithDataLosses(List(sound_devices.ProgramCaptureStream))))
		--: returns(results.Operation)
		local operation_sequence = results.create_operation_sequence()
		read_objects(operation_sequence, SOURCE, callback, function(sources)
			local source_by_index = {} --: is(source_by_index, Map(Number, Fields))
			for _, source in ipairs(sources) do source_by_index[schema.number_from_json(source.index) or -1] = source end
			read_objects(operation_sequence, SOURCE_OUTPUT, callback, function(source_outputs)
				local streams = {} --: is(streams, List(sound_devices.ProgramCaptureStream))
				for _, source_output in ipairs(source_outputs) do
					local index, properties = schema.number_from_json(source_output.index), schema.fields_from_json(source_output.properties) or NO_FIELDS
					-- A corked stream gets no samples until its program resumes it.
					if not index or source_output.corked == true then continue end
					local source, is_monitor_source = source_by_index[schema.number_from_json(source_output.source) or -1], nil --: is(is_monitor_source, Optional(Boolean))
					if source then is_monitor_source = is_monitor(source) end
					streams[#streams + 1] = { program_name = schema.text_from_json(properties["application.name"]), stream_description = schema.text_from_json(properties["media.name"]), device_name = source and (schema.text_from_json(source.description) or schema.text_from_json(source.name)) or nil,
						is_monitor = is_monitor_source, stop = kill_source_output and function(stop_callback)
							--: is(stop_callback, results.ResultCallback(results.NoValue))
							return kill_source_output(index, stop_callback)
						end or nil }
				end
				callback(results.success_with_data_losses(streams, { sound_devices.STREAMS_WITHOUT_SERVER_LOSS }))
			end)
		end)
		return operation_sequence.operation
	end

	local function list_playback_streams(callback)
		--: is(callback, results.ResultCallback(List(sound_devices.ProgramPlaybackStream)))
		--: returns(results.Operation)
		local operation_sequence = results.create_operation_sequence()
		read_objects(operation_sequence, SINK_INPUT, callback, function(sink_inputs)
			local streams = {} --: is(streams, List(sound_devices.ProgramPlaybackStream))
			for _, sink_input in ipairs(sink_inputs) do
				local index, properties = schema.number_from_json(sink_input.index), schema.fields_from_json(sink_input.properties) or NO_FIELDS
				if not index then continue end
				streams[#streams + 1] = { program_name = schema.text_from_json(properties["application.name"]), stream_description = schema.text_from_json(properties["media.name"]), volume_control = create_volume_control(SINK_INPUT, index), move_to = function(device, move_callback)
					--: is(device, sound_devices.SoundDevice); is(move_callback, results.ResultCallback(results.NoValue))
					local sink_index = sink_index_by_device[device]
					if not sink_index then return results.deliver_later(event_loop, move_callback, results.failed("this isn't an output of the same server")) end
					return run({ "move-sink-input", tostring(index), tostring(sink_index) }, move_callback)
				end }
			end
			callback(results.success(streams))
		end)
		return operation_sequence.operation
	end

	return { list_output_devices = function(callback) return list_devices(SINK, callback) end, list_input_devices = function(callback) return list_devices(SOURCE, callback) end,
		list_playback_streams = list_playback_streams, list_capture_streams = list_capture_streams,
		-- `pactl subscribe` writes nothing until something changes. Each `pactl info` is a new client, which it reports.
		subscribe_to_changes = sound_server_commands.create_change_monitor({ runner = runner, monitor_command = create_command({ "subscribe" }), has_monitor_started = function(output) return output:find("\n", 1, true) ~= nil end, probe_command = create_command({ "info" }) }, DEVICES_CHANGED) }
end
