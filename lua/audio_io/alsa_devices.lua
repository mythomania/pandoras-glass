-- The SoundDevices of the kernel's sound cards, through ALSA without a sound server.
--
-- volume_control: the card's main control, scaled like in alsamixer. Only the first device of a card has it, because ALSA doesn't say whether the control affects the others, such as HDMI.
-- ports: the capture sources of a card. ALSA doesn't say which of its other switches select a connector, and reports plugged-in connectors under names that don't match them.
-- make_default: nil. The default card is set in .asoundrc, which programs only read when they open a device.
-- list_playback_streams(): programs have no volume of their own and can't be moved. A program in a container can have no name.
-- list_capture_streams(): lists the processes that have a card open. For a sound server, this is the server and not its clients. Streams of other processes can't be stopped, because only the whole process could be ended.
local alsa_card_streams = require("audio_io.alsa_card_streams")
local alsa_process = require("audio_io.alsa_process")
local app_recordings = require("audio_io.app_recordings")
local protocol = require("library_process.protocol")
local results = require("results")
local sound_devices = require("audio_io.sound_devices")

local get_number_field, get_text_field, get_boolean_field = alsa_process.get_number_field, alsa_process.get_text_field, alsa_process.get_boolean_field
local fields_from_value, items_from_value = alsa_process.fields_from_value, alsa_process.items_from_value

--: local Value = protocol.Value
-- recordings: the capture streams of this app, which can be stopped.
--: Options = { process = alsa_process.AlsaProcess, files = alsa_process.FileReader, event_loop = results.EventLoop, recordings = app_recordings.AppRecordings }
-- A process that uses a card. process_id: nil if unknown. device_name: as in audio_io.alsa_card_streams.format_device_name().
--: DeviceUser = { process_id = Optional(Number), device_name = String, program_name = Optional(String), card_name = Optional(String) }

local RETRY_MS = 2000
local ALSA_PROC_DIRECTORY = "/proc/asound/"
-- The suffixes of the directories pcm<number>p and pcm<number>c there.
local PLAYBACK_SUFFIX, CAPTURE_SUFFIX = "p", "c"

return function(options)
	--: is(options, Options)
	--: returns(sound_devices.SoundDevices)
	local process, event_loop, files = options.process, options.event_loop, options.files

	local function change(function_name, arguments, callback)
		--: is(function_name, String); is(arguments, List(Value)); is(callback, results.ResultCallback(results.NoValue))
		--: returns(results.Operation)
		return process.change(function_name, arguments, function(result)
			if result.discriminator == "done" then callback(results.success_without_value) else callback(result) end
		end)
	end

	local function create_volume_control(card_id, is_capture, mixer_control)
		--: is(card_id, String); is(is_capture, Boolean); is(mixer_control, protocol.Fields)
		--: returns(sound_devices.VolumeControl)
		local function read_volume(callback)
			--: is(callback, results.ResultCallback(sound_devices.VolumeState))
			--: returns(results.Operation)
			return process.read("level", { card_id, is_capture, mixer_control }, function(result)
				if result.discriminator ~= "done" then return callback(result) end
				local level = fields_from_value(result.value[1])
				local volume_state = { volume = get_number_field(level, "volume"), is_muted = not get_boolean_field(level, "is_on") } --: is(volume_state, sound_devices.VolumeState)
				callback(results.success(volume_state))
			end)
		end
		local function set_volume(volume, callback)
			--: is(volume, Number); is(callback, results.ResultCallback(results.NoValue))
			--: returns(results.Operation)
			if not (volume >= 0 and volume < math.huge) then return results.deliver_later(event_loop, callback, results.failed("a volume can't be below 0")) end
			return change("set_volume", { card_id, is_capture, mixer_control, volume }, callback)
		end
		local set_muted = nil --: is(set_muted, Optional(Function({ Boolean, results.ResultCallback(results.NoValue) }, { results.Operation })))
		if get_boolean_field(mixer_control, "has_switch") then
			set_muted = function(is_muted, callback)
				--: is(is_muted, Boolean); is(callback, results.ResultCallback(results.NoValue))
				--: returns(results.Operation)
				return change("set_switch", { card_id, is_capture, mixer_control, not is_muted }, callback)
			end
		end
		return { read_volume = read_volume, set_volume = set_volume, set_muted = set_muted }
	end

	local function list_capture_ports(card)
		--: is(card, protocol.Fields)
		--: returns(List(sound_devices.DevicePort))
		local ports = {} --: is(ports, List(sound_devices.DevicePort))
		for _, value in ipairs(items_from_value(card.fields.sources)) do
			local source_control = fields_from_value(value)
			for index, name in ipairs(items_from_value(source_control.fields.items)) do
				ports[#ports + 1] = { name = tostring(name), is_available = nil, is_active = get_number_field(source_control, "chosen") == index, activate = function(callback)
					--: is(callback, results.ResultCallback(results.NoValue))
					return change("choose", { get_text_field(card, "id"), source_control, index }, callback)
				end }
			end
		end
		return ports
	end

	local function list_devices(is_capture, callback)
		--: is(is_capture, Boolean); is(callback, results.ResultCallback(List(sound_devices.SoundDevice)))
		--: returns(results.Operation)
		local devices = {} --: is(devices, List(sound_devices.SoundDevice))
		if not process.has_sound_cards() then return results.deliver_later(event_loop, callback, results.success(devices)) end
		return process.read("cards", {}, function(result)
			if result.discriminator ~= "done" then return callback(result) end
			for _, card_value in ipairs(items_from_value(result.value[1])) do
				local card = fields_from_value(card_value)
				local pcm_devices = items_from_value(card.fields[is_capture and "inputs" or "outputs"])
				local mixer_control = card.fields[is_capture and "recording" or "playing"]
				for index, pcm_device_value in ipairs(pcm_devices) do
					local pcm_device = fields_from_value(pcm_device_value)
					local card_name, device_number = get_text_field(card, "name"), get_number_field(pcm_device, "device")
					devices[#devices + 1] = { name = #pcm_devices > 1 and ("%s, %s (%d)"):format(card_name, get_text_field(pcm_device, "name"), device_number) or card_name,
						is_default = get_boolean_field(card, "is_usual") and get_number_field(card, "usual_device") == device_number, ports = is_capture and index == 1 and list_capture_ports(card) or {},
						volume_control = index == 1 and mixer_control and create_volume_control(get_text_field(card, "id"), is_capture, fields_from_value(mixer_control)) or nil, make_default = nil }
				end
			end
			callback(results.success(devices))
		end)
	end

	-- Returns the paths of the subdirectories whose names match, each with a slash at the end.
	local function list_subdirectories(directory, name_pattern)
		--: is(directory, String); is(name_pattern, String)
		--: returns(List(String))
		local paths = {} --: is(paths, List(String))
		for _, entry in ipairs(files.list_directory(directory) or {}) do if entry.name:find(name_pattern) then paths[#paths + 1] = directory .. entry.name .. "/" end end
		return paths
	end
	local function list_device_users(direction_suffix)
		--: is(direction_suffix, String)
		--: returns(List(DeviceUser))
		local users = {} --: is(users, List(DeviceUser))
		local card_name_by_id = {} --: is(card_name_by_id, Map(String, String))
		for line in (files.read_file(ALSA_PROC_DIRECTORY .. "cards") or ""):gmatch("[^\n]+") do
			local card_id, card_name = line:match("^%s*%d+ %[([^%s%]]+)%s*%]:.- %- (.+)$")
			if card_id and card_name then card_name_by_id[tostring(card_id)] = tostring(card_name) end
		end
		for _, card_directory in ipairs(list_subdirectories(ALSA_PROC_DIRECTORY, "^card%d+$")) do
			local card_id = tostring((files.read_file(card_directory .. "id") or ""):match("^%S+") or "")
			for _, device_directory in ipairs(list_subdirectories(card_directory, "^pcm%d+" .. direction_suffix .. "$")) do
				local device_number = tonumber(device_directory:match("pcm(%d+)")) or 0
				for _, subdevice_directory in ipairs(list_subdirectories(device_directory, "^sub%d+$")) do
					local status = files.read_file(subdevice_directory .. "status") or ""
					local state = status:match("^state:%s*(%u+)")
					if state == "RUNNING" or state == "DRAINING" then
						-- owner_pid is the ID of a thread.
						local thread_id = status:match("owner_pid%s*:%s*(%d+)") or "0"
						local process_id = tonumber((files.read_file("/proc/" .. thread_id .. "/status") or ""):match("\nTgid:%s*(%d+)"))
						local program_name = process_id and (files.read_file(("/proc/%d/comm"):format(process_id)) or ""):match("^[^\n]+") or nil
						users[#users + 1] = { process_id = process_id, device_name = alsa_card_streams.format_device_name({ card_id = card_id, device_number = device_number }), program_name = program_name, card_name = card_name_by_id[card_id] }
					end
				end
			end
		end
		return users
	end

	local function list_playback_streams(callback)
		--: is(callback, results.ResultCallback(List(sound_devices.ProgramPlaybackStream)))
		--: returns(results.Operation)
		local streams = {} --: is(streams, List(sound_devices.ProgramPlaybackStream))
		for index, user in ipairs(list_device_users(PLAYBACK_SUFFIX)) do streams[index] = { program_name = user.program_name, stream_description = nil, volume_control = nil, move_to = nil } end
		return results.deliver_later(event_loop, callback, results.success(streams))
	end
	local function list_capture_streams(callback)
		--: is(callback, results.ResultCallback(results.WithDataLosses(List(sound_devices.ProgramCaptureStream))))
		--: returns(results.Operation)
		local streams, data_losses = {}, {} --: is(streams, List(sound_devices.ProgramCaptureStream)); is(data_losses, List(results.DataLoss))
		for index, user in ipairs(list_device_users(CAPTURE_SUFFIX)) do
			local app_recording = user.process_id and options.recordings.find(user.process_id, user.device_name)
			streams[index] = { program_name = user.program_name, stream_description = nil, device_name = user.card_name, is_monitor = nil, stop = app_recording and function(stop_callback)
				--: is(stop_callback, results.ResultCallback(results.NoValue))
				app_recording.stop()
				return results.deliver_later(event_loop, stop_callback, results.success_without_value)
			end or nil }
			if not app_recording then data_losses[1] = { lost_item_description = "programs that record through one of these, if it is a sound server", reason = "the kernel only knows who has the card" } end
		end
		if process.has_sound_cards() and not files.stat(ALSA_PROC_DIRECTORY) then data_losses[1] = { lost_item_description = "all programs that record", reason = "this kernel doesn't say who uses its sound cards" } end
		return results.deliver_later(event_loop, callback, results.success_with_data_losses(streams, data_losses))
	end

	local exit_callbacks = {} --: is(exit_callbacks, Set(Function({ String }, {})))
	process.subscribe_to_exit(function(reason)
		local current_callbacks = {} --: is(current_callbacks, List(Function({ String }, {})))
		for exit_callback in pairs(exit_callbacks) do current_callbacks[#current_callbacks + 1] = exit_callback end
		for _, exit_callback in ipairs(current_callbacks) do exit_callback(reason) end
	end)
	local function subscribe_to_changes(unordered_listener)
		--: is(unordered_listener, results.EventListener(sound_devices.DevicesChanged))
		--: returns(results.Operation)
		local listener, is_canceled, has_started_before = results.create_order_enforcing_listener(unordered_listener), false, false
		local callback_reference = process.create_callback_reference(function() if not is_canceled then listener.on_event({}) end end)
		local start = function() end
		local function on_interrupted(reason)
			--: is(reason, String)
			--: returns()
			if is_canceled then return end
			listener.on_interrupted(reason)
			event_loop.schedule(start, event_loop.now_ms() + RETRY_MS)
		end
		start = function()
			if is_canceled then return end
			process.read("follow", { callback_reference }, function(result)
				if result.discriminator ~= "done" then return on_interrupted(results.error_message_from_result(result)) end
				if is_canceled then return end
				listener.on_started({ can_have_missed_events = has_started_before })
				has_started_before = true
			end)
		end
		exit_callbacks[on_interrupted] = true
		start()
		return { cancel = function()
			if is_canceled then return end
			is_canceled = true
			exit_callbacks[on_interrupted] = nil
			event_loop.schedule(start, nil)
			process.release_callback_reference(callback_reference)
			if has_started_before and process.has_sound_cards() then process.read("unfollow", { callback_reference }, function() end) end
		end }
	end
	return { list_output_devices = function(callback) return list_devices(false, callback) end, list_input_devices = function(callback) return list_devices(true, callback) end,
		list_playback_streams = list_playback_streams, list_capture_streams = list_capture_streams, subscribe_to_changes = subscribe_to_changes }
end
