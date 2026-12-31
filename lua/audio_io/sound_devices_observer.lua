-- From lua/audio_io/sound_devices.lua. Made by lua/watching_from_annotations/write_wrappers.lua: don't change it here.
local sound_devices = require("audio_io.sound_devices")
local results = require("results")
local call_observer = require("call_observer")

--: VolumeControl_read_volume = { does = "sound_devices.VolumeControl.read_volume", on = sound_devices.VolumeControl, result = Optional(results.Result(sound_devices.VolumeState)) }
--: VolumeControl_set_volume = { does = "sound_devices.VolumeControl.set_volume", on = sound_devices.VolumeControl, given = Number, result = Optional(results.Result(results.NoValue)) }
--: VolumeControl_set_muted = { does = "sound_devices.VolumeControl.set_muted", on = sound_devices.VolumeControl, given = Boolean, result = Optional(results.Result(results.NoValue)) }
--: DevicePort_activate = { does = "sound_devices.DevicePort.activate", on = sound_devices.DevicePort, result = Optional(results.Result(results.NoValue)) }
--: SoundDevice_make_default = { does = "sound_devices.SoundDevice.make_default", on = sound_devices.SoundDevice, result = Optional(results.Result(results.NoValue)) }
--: ProgramPlaybackStream_move_to = { does = "sound_devices.ProgramPlaybackStream.move_to", on = sound_devices.ProgramPlaybackStream, given = sound_devices.SoundDevice, result = Optional(results.Result(results.NoValue)) }
--: ProgramCaptureStream_stop = { does = "sound_devices.ProgramCaptureStream.stop", on = sound_devices.ProgramCaptureStream, result = Optional(results.Result(results.NoValue)) }
--: SoundDevices_list_output_devices = { does = "sound_devices.SoundDevices.list_output_devices", on = sound_devices.SoundDevices, result = Optional(results.Result(List(sound_devices.SoundDevice))) }
--: SoundDevices_list_input_devices = { does = "sound_devices.SoundDevices.list_input_devices", on = sound_devices.SoundDevices, result = Optional(results.Result(List(sound_devices.SoundDevice))) }
--: SoundDevices_list_playback_streams = { does = "sound_devices.SoundDevices.list_playback_streams", on = sound_devices.SoundDevices, result = Optional(results.Result(List(sound_devices.ProgramPlaybackStream))) }
--: SoundDevices_list_capture_streams = { does = "sound_devices.SoundDevices.list_capture_streams", on = sound_devices.SoundDevices, result = Optional(results.Result(call_observer.ObservedWithDataLosses(List(sound_devices.ProgramCaptureStream)))) }
--: SoundDevices_subscribe_to_changes = { does = "sound_devices.SoundDevices.subscribe_to_changes", on = sound_devices.SoundDevices, heard = Optional(call_observer.SubscriptionEvent(sound_devices.DevicesChanged)) }
--: Call = OneOf(VolumeControl_read_volume, VolumeControl_set_volume, VolumeControl_set_muted, DevicePort_activate, SoundDevice_make_default, ProgramPlaybackStream_move_to, ProgramCaptureStream_stop, SoundDevices_list_output_devices, SoundDevices_list_input_devices, SoundDevices_list_playback_streams, SoundDevices_list_capture_streams, SoundDevices_subscribe_to_changes)
--: Watcher = { began = call_observer.CallStartedCallback(Call) }
--: Visitor = { VolumeControl = Optional(Function({ sound_devices.VolumeControl }, {})), DevicePort = Optional(Function({ sound_devices.DevicePort }, {})), SoundDevice = Optional(Function({ sound_devices.SoundDevice }, {})), ProgramPlaybackStream = Optional(Function({ sound_devices.ProgramPlaybackStream }, {})), ProgramCaptureStream = Optional(Function({ sound_devices.ProgramCaptureStream }, {})), SoundDevices = Optional(Function({ sound_devices.SoundDevices }, {})) }

local kinds, texts, walks, M = {}, {}, {}, {}
-- By wrapper, the original object, which unwrap() returns.
local VolumeControl_originals = weak_map() --: is(VolumeControl_originals, Map(sound_devices.VolumeControl, sound_devices.VolumeControl))
local DevicePort_originals = weak_map() --: is(DevicePort_originals, Map(sound_devices.DevicePort, sound_devices.DevicePort))
local SoundDevice_originals = weak_map() --: is(SoundDevice_originals, Map(sound_devices.SoundDevice, sound_devices.SoundDevice))
local ProgramPlaybackStream_originals = weak_map() --: is(ProgramPlaybackStream_originals, Map(sound_devices.ProgramPlaybackStream, sound_devices.ProgramPlaybackStream))
local ProgramCaptureStream_originals = weak_map() --: is(ProgramCaptureStream_originals, Map(sound_devices.ProgramCaptureStream, sound_devices.ProgramCaptureStream))
local SoundDevices_originals = weak_map() --: is(SoundDevices_originals, Map(sound_devices.SoundDevices, sound_devices.SoundDevices))

function kinds.VolumeState(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(sound_devices.VolumeState, sound_devices.VolumeState))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.VolumeState(value)
	--: is(value, sound_devices.VolumeState)
	--: returns(String)
	return call_observer.format_record("VolumeState", call_observer.format_field("volume", call_observer.text_from_number(value.volume)) .. call_observer.format_field("is_muted", call_observer.text_from_boolean(value.is_muted)))
end

function kinds.VolumeControl(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(sound_devices.VolumeControl, sound_devices.VolumeControl))
	local function unwrap(value)
		--: is(value, sound_devices.VolumeControl)
		--: returns(sound_devices.VolumeControl)
		return VolumeControl_originals[value] or value
	end
	local function wrap(value)
		--: is(value, sound_devices.VolumeControl)
		--: returns(sound_devices.VolumeControl)
		local own_read_volume = value.read_volume
		local own_set_volume = value.set_volume
		local own_set_muted = value.set_muted
		local kept = {} --: is(kept, List(sound_devices.VolumeControl))
		local function on() return kept[1] or value end
		local wrapped = {
			read_volume = call_observer.wrap_async_function(own_read_volume, kinds.VolumeState(watcher), watcher.began, function(result)
				local call = { does = "sound_devices.VolumeControl.read_volume", on = on(), result = result } --: is(call, VolumeControl_read_volume)
				return call
			end),
			set_volume = function(given, told)
			local given_noted = call_observer.number_wrapper.create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_set_volume(call_observer.number_wrapper.unwrap(given), own_told) end, call_observer.no_value_wrapper, watcher.began, function(result)
				local call = { does = "sound_devices.VolumeControl.set_volume", on = on(), given = given_noted, result = result } --: is(call, VolumeControl_set_volume)
				return call
			end)(told)
		end,
			set_muted = own_set_muted and function(given, told)
			local given_noted = call_observer.boolean_wrapper.create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_set_muted(call_observer.boolean_wrapper.unwrap(given), own_told) end, call_observer.no_value_wrapper, watcher.began, function(result)
				local call = { does = "sound_devices.VolumeControl.set_muted", on = on(), given = given_noted, result = result } --: is(call, VolumeControl_set_muted)
				return call
			end)(told)
		end or nil,
		} --: is(wrapped, sound_devices.VolumeControl)
		kept[1] = wrapped
		VolumeControl_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.VolumeControl(_)
	--: is(_, sound_devices.VolumeControl)
	--: returns(String)
	return "VolumeControl"
end
function walks.VolumeControl(value, visitor)
	--: is(value, sound_devices.VolumeControl)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.VolumeControl
	if take then take(value) end
end

function kinds.DevicePort(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(sound_devices.DevicePort, sound_devices.DevicePort))
	local function unwrap(value)
		--: is(value, sound_devices.DevicePort)
		--: returns(sound_devices.DevicePort)
		return DevicePort_originals[value] or value
	end
	local function wrap(value)
		--: is(value, sound_devices.DevicePort)
		--: returns(sound_devices.DevicePort)
		local own_activate = value.activate
		local kept = {} --: is(kept, List(sound_devices.DevicePort))
		local function on() return kept[1] or value end
		local wrapped = {
			name = value.name,
			is_available = value.is_available,
			is_active = value.is_active,
			activate = call_observer.wrap_async_function(own_activate, call_observer.no_value_wrapper, watcher.began, function(result)
				local call = { does = "sound_devices.DevicePort.activate", on = on(), result = result } --: is(call, DevicePort_activate)
				return call
			end),
		} --: is(wrapped, sound_devices.DevicePort)
		kept[1] = wrapped
		DevicePort_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.DevicePort(value)
	--: is(value, sound_devices.DevicePort)
	--: returns(String)
	return call_observer.format_record("DevicePort", call_observer.format_field("name", call_observer.quote_text(value.name)) .. call_observer.format_field("is_available", call_observer.create_optional_formatter(call_observer.text_from_boolean)(value.is_available)) .. call_observer.format_field("is_active", call_observer.text_from_boolean(value.is_active)))
end
function walks.DevicePort(value, visitor)
	--: is(value, sound_devices.DevicePort)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.DevicePort
	if take then take(value) end
end

function kinds.SoundDevice(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(sound_devices.SoundDevice, sound_devices.SoundDevice))
	local function unwrap(value)
		--: is(value, sound_devices.SoundDevice)
		--: returns(sound_devices.SoundDevice)
		return SoundDevice_originals[value] or value
	end
	local function wrap(value)
		--: is(value, sound_devices.SoundDevice)
		--: returns(sound_devices.SoundDevice)
		local own_make_default = value.make_default
		local kept = {} --: is(kept, List(sound_devices.SoundDevice))
		local function on() return kept[1] or value end
		local wrapped = {
			name = value.name,
			is_default = value.is_default,
			ports = call_observer.create_list_wrapper(kinds.DevicePort(watcher)).wrap(value.ports),
			volume_control = call_observer.create_optional_wrapper(kinds.VolumeControl(watcher)).wrap(value.volume_control),
			make_default = own_make_default and call_observer.wrap_async_function(own_make_default, call_observer.no_value_wrapper, watcher.began, function(result)
				local call = { does = "sound_devices.SoundDevice.make_default", on = on(), result = result } --: is(call, SoundDevice_make_default)
				return call
			end) or nil,
		} --: is(wrapped, sound_devices.SoundDevice)
		kept[1] = wrapped
		SoundDevice_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.SoundDevice(value)
	--: is(value, sound_devices.SoundDevice)
	--: returns(String)
	return call_observer.format_record("SoundDevice", call_observer.format_field("name", call_observer.quote_text(value.name)) .. call_observer.format_field("is_default", call_observer.text_from_boolean(value.is_default)) .. call_observer.format_field("ports", call_observer.create_list_formatter(texts.DevicePort)(value.ports)) .. call_observer.format_field("volume_control", call_observer.create_optional_formatter(texts.VolumeControl)(value.volume_control)))
end
function walks.SoundDevice(value, visitor)
	--: is(value, sound_devices.SoundDevice)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.SoundDevice
	if take then take(value) end
	call_observer.walk_list(walks.DevicePort)(value.ports, visitor)
	call_observer.walk_optional(walks.VolumeControl)(value.volume_control, visitor)
end

function kinds.ProgramPlaybackStream(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(sound_devices.ProgramPlaybackStream, sound_devices.ProgramPlaybackStream))
	local function unwrap(value)
		--: is(value, sound_devices.ProgramPlaybackStream)
		--: returns(sound_devices.ProgramPlaybackStream)
		return ProgramPlaybackStream_originals[value] or value
	end
	local function wrap(value)
		--: is(value, sound_devices.ProgramPlaybackStream)
		--: returns(sound_devices.ProgramPlaybackStream)
		local own_move_to = value.move_to
		local kept = {} --: is(kept, List(sound_devices.ProgramPlaybackStream))
		local function on() return kept[1] or value end
		local wrapped = {
			program_name = value.program_name,
			stream_description = value.stream_description,
			volume_control = call_observer.create_optional_wrapper(kinds.VolumeControl(watcher)).wrap(value.volume_control),
			move_to = own_move_to and function(given, told)
			local given_noted = kinds.SoundDevice(watcher).create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_move_to(kinds.SoundDevice(watcher).unwrap(given), own_told) end, call_observer.no_value_wrapper, watcher.began, function(result)
				local call = { does = "sound_devices.ProgramPlaybackStream.move_to", on = on(), given = given_noted, result = result } --: is(call, ProgramPlaybackStream_move_to)
				return call
			end)(told)
		end or nil,
		} --: is(wrapped, sound_devices.ProgramPlaybackStream)
		kept[1] = wrapped
		ProgramPlaybackStream_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.ProgramPlaybackStream(value)
	--: is(value, sound_devices.ProgramPlaybackStream)
	--: returns(String)
	return call_observer.format_record("ProgramPlaybackStream", call_observer.format_field("program_name", call_observer.create_optional_formatter(call_observer.quote_text)(value.program_name)) .. call_observer.format_field("stream_description", call_observer.create_optional_formatter(call_observer.quote_text)(value.stream_description)) .. call_observer.format_field("volume_control", call_observer.create_optional_formatter(texts.VolumeControl)(value.volume_control)))
end
function walks.ProgramPlaybackStream(value, visitor)
	--: is(value, sound_devices.ProgramPlaybackStream)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.ProgramPlaybackStream
	if take then take(value) end
	call_observer.walk_optional(walks.VolumeControl)(value.volume_control, visitor)
end

function kinds.ProgramCaptureStream(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(sound_devices.ProgramCaptureStream, sound_devices.ProgramCaptureStream))
	local function unwrap(value)
		--: is(value, sound_devices.ProgramCaptureStream)
		--: returns(sound_devices.ProgramCaptureStream)
		return ProgramCaptureStream_originals[value] or value
	end
	local function wrap(value)
		--: is(value, sound_devices.ProgramCaptureStream)
		--: returns(sound_devices.ProgramCaptureStream)
		local own_stop = value.stop
		local kept = {} --: is(kept, List(sound_devices.ProgramCaptureStream))
		local function on() return kept[1] or value end
		local wrapped = {
			program_name = value.program_name,
			stream_description = value.stream_description,
			device_name = value.device_name,
			is_monitor = value.is_monitor,
			stop = own_stop and call_observer.wrap_async_function(own_stop, call_observer.no_value_wrapper, watcher.began, function(result)
				local call = { does = "sound_devices.ProgramCaptureStream.stop", on = on(), result = result } --: is(call, ProgramCaptureStream_stop)
				return call
			end) or nil,
		} --: is(wrapped, sound_devices.ProgramCaptureStream)
		kept[1] = wrapped
		ProgramCaptureStream_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.ProgramCaptureStream(value)
	--: is(value, sound_devices.ProgramCaptureStream)
	--: returns(String)
	return call_observer.format_record("ProgramCaptureStream", call_observer.format_field("program_name", call_observer.create_optional_formatter(call_observer.quote_text)(value.program_name)) .. call_observer.format_field("stream_description", call_observer.create_optional_formatter(call_observer.quote_text)(value.stream_description)) .. call_observer.format_field("device_name", call_observer.create_optional_formatter(call_observer.quote_text)(value.device_name)) .. call_observer.format_field("is_monitor", call_observer.create_optional_formatter(call_observer.text_from_boolean)(value.is_monitor)))
end
function walks.ProgramCaptureStream(value, visitor)
	--: is(value, sound_devices.ProgramCaptureStream)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.ProgramCaptureStream
	if take then take(value) end
end

function kinds.DevicesChanged(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(sound_devices.DevicesChanged, sound_devices.DevicesChanged))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.DevicesChanged(_)
	--: is(_, sound_devices.DevicesChanged)
	--: returns(String)
	return "DevicesChanged"
end

function kinds.SoundDevices(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(sound_devices.SoundDevices, sound_devices.SoundDevices))
	local function unwrap(value)
		--: is(value, sound_devices.SoundDevices)
		--: returns(sound_devices.SoundDevices)
		return SoundDevices_originals[value] or value
	end
	local function wrap(value)
		--: is(value, sound_devices.SoundDevices)
		--: returns(sound_devices.SoundDevices)
		local own_list_output_devices = value.list_output_devices
		local own_list_input_devices = value.list_input_devices
		local own_list_playback_streams = value.list_playback_streams
		local own_list_capture_streams = value.list_capture_streams
		local own_subscribe_to_changes = value.subscribe_to_changes
		local kept = {} --: is(kept, List(sound_devices.SoundDevices))
		local function on() return kept[1] or value end
		local wrapped = {
			list_output_devices = call_observer.wrap_async_function(own_list_output_devices, call_observer.create_list_wrapper(kinds.SoundDevice(watcher)), watcher.began, function(result)
				local call = { does = "sound_devices.SoundDevices.list_output_devices", on = on(), result = result } --: is(call, SoundDevices_list_output_devices)
				return call
			end),
			list_input_devices = call_observer.wrap_async_function(own_list_input_devices, call_observer.create_list_wrapper(kinds.SoundDevice(watcher)), watcher.began, function(result)
				local call = { does = "sound_devices.SoundDevices.list_input_devices", on = on(), result = result } --: is(call, SoundDevices_list_input_devices)
				return call
			end),
			list_playback_streams = call_observer.wrap_async_function(own_list_playback_streams, call_observer.create_list_wrapper(kinds.ProgramPlaybackStream(watcher)), watcher.began, function(result)
				local call = { does = "sound_devices.SoundDevices.list_playback_streams", on = on(), result = result } --: is(call, SoundDevices_list_playback_streams)
				return call
			end),
			list_capture_streams = call_observer.wrap_async_function(own_list_capture_streams, call_observer.create_with_data_losses_wrapper(call_observer.create_list_wrapper(kinds.ProgramCaptureStream(watcher))), watcher.began, function(result)
				local call = { does = "sound_devices.SoundDevices.list_capture_streams", on = on(), result = result } --: is(call, SoundDevices_list_capture_streams)
				return call
			end),
			subscribe_to_changes = own_subscribe_to_changes and call_observer.wrap_subscription(own_subscribe_to_changes, kinds.DevicesChanged(watcher), watcher.began, function(heard)
				local call = { does = "sound_devices.SoundDevices.subscribe_to_changes", on = on(), heard = heard } --: is(call, SoundDevices_subscribe_to_changes)
				return call
			end) or nil,
		} --: is(wrapped, sound_devices.SoundDevices)
		kept[1] = wrapped
		SoundDevices_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.SoundDevices(_)
	--: is(_, sound_devices.SoundDevices)
	--: returns(String)
	return "SoundDevices"
end
function walks.SoundDevices(value, visitor)
	--: is(value, sound_devices.SoundDevices)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.SoundDevices
	if take then take(value) end
end

function M.VolumeControl(value, watcher)
	--: is(value, sound_devices.VolumeControl)
	--: is(watcher, Watcher)
	--: returns(sound_devices.VolumeControl)
	return kinds.VolumeControl(watcher).wrap(value)
end

function M.DevicePort(value, watcher)
	--: is(value, sound_devices.DevicePort)
	--: is(watcher, Watcher)
	--: returns(sound_devices.DevicePort)
	return kinds.DevicePort(watcher).wrap(value)
end

function M.SoundDevice(value, watcher)
	--: is(value, sound_devices.SoundDevice)
	--: is(watcher, Watcher)
	--: returns(sound_devices.SoundDevice)
	return kinds.SoundDevice(watcher).wrap(value)
end

function M.ProgramPlaybackStream(value, watcher)
	--: is(value, sound_devices.ProgramPlaybackStream)
	--: is(watcher, Watcher)
	--: returns(sound_devices.ProgramPlaybackStream)
	return kinds.ProgramPlaybackStream(watcher).wrap(value)
end

function M.ProgramCaptureStream(value, watcher)
	--: is(value, sound_devices.ProgramCaptureStream)
	--: is(watcher, Watcher)
	--: returns(sound_devices.ProgramCaptureStream)
	return kinds.ProgramCaptureStream(watcher).wrap(value)
end

function M.SoundDevices(value, watcher)
	--: is(value, sound_devices.SoundDevices)
	--: is(watcher, Watcher)
	--: returns(sound_devices.SoundDevices)
	return kinds.SoundDevices(watcher).wrap(value)
end

function M.visit(call, visitor)
	--: is(call, Call)
	--: is(visitor, Visitor)
	--: returns()
	if call.does == "sound_devices.VolumeControl.read_volume" then
		walks.VolumeControl(call.on, visitor)
	elseif call.does == "sound_devices.VolumeControl.set_volume" then
		walks.VolumeControl(call.on, visitor)
	elseif call.does == "sound_devices.VolumeControl.set_muted" then
		walks.VolumeControl(call.on, visitor)
	elseif call.does == "sound_devices.DevicePort.activate" then
		walks.DevicePort(call.on, visitor)
	elseif call.does == "sound_devices.SoundDevice.make_default" then
		walks.SoundDevice(call.on, visitor)
	elseif call.does == "sound_devices.ProgramPlaybackStream.move_to" then
		walks.ProgramPlaybackStream(call.on, visitor)
		walks.SoundDevice(call.given, visitor)
	elseif call.does == "sound_devices.ProgramCaptureStream.stop" then
		walks.ProgramCaptureStream(call.on, visitor)
	elseif call.does == "sound_devices.SoundDevices.list_output_devices" then
		walks.SoundDevices(call.on, visitor)
		call_observer.walk_result(call_observer.walk_list(walks.SoundDevice))(call.result, visitor)
	elseif call.does == "sound_devices.SoundDevices.list_input_devices" then
		walks.SoundDevices(call.on, visitor)
		call_observer.walk_result(call_observer.walk_list(walks.SoundDevice))(call.result, visitor)
	elseif call.does == "sound_devices.SoundDevices.list_playback_streams" then
		walks.SoundDevices(call.on, visitor)
		call_observer.walk_result(call_observer.walk_list(walks.ProgramPlaybackStream))(call.result, visitor)
	elseif call.does == "sound_devices.SoundDevices.list_capture_streams" then
		walks.SoundDevices(call.on, visitor)
		call_observer.walk_result(call_observer.walk_with_data_losses(call_observer.walk_list(walks.ProgramCaptureStream)))(call.result, visitor)
	else
		walks.SoundDevices(call.on, visitor)
	end
end

function M.to_text(call)
	--: is(call, Call)
	--: returns(String)
	if call.does == "sound_devices.VolumeControl.read_volume" then
		return texts.VolumeControl(call.on) .. ": read_volume()" .. call_observer.create_result_formatter(texts.VolumeState)(call.result)
	elseif call.does == "sound_devices.VolumeControl.set_volume" then
		return texts.VolumeControl(call.on) .. ": set_volume(" .. call_observer.text_from_number(call.given) .. ")" .. call_observer.create_result_formatter(call_observer.text_from_no_value)(call.result)
	elseif call.does == "sound_devices.VolumeControl.set_muted" then
		return texts.VolumeControl(call.on) .. ": set_muted(" .. call_observer.text_from_boolean(call.given) .. ")" .. call_observer.create_result_formatter(call_observer.text_from_no_value)(call.result)
	elseif call.does == "sound_devices.DevicePort.activate" then
		return texts.DevicePort(call.on) .. ": activate()" .. call_observer.create_result_formatter(call_observer.text_from_no_value)(call.result)
	elseif call.does == "sound_devices.SoundDevice.make_default" then
		return texts.SoundDevice(call.on) .. ": make_default()" .. call_observer.create_result_formatter(call_observer.text_from_no_value)(call.result)
	elseif call.does == "sound_devices.ProgramPlaybackStream.move_to" then
		return texts.ProgramPlaybackStream(call.on) .. ": move_to(" .. texts.SoundDevice(call.given) .. ")" .. call_observer.create_result_formatter(call_observer.text_from_no_value)(call.result)
	elseif call.does == "sound_devices.ProgramCaptureStream.stop" then
		return texts.ProgramCaptureStream(call.on) .. ": stop()" .. call_observer.create_result_formatter(call_observer.text_from_no_value)(call.result)
	elseif call.does == "sound_devices.SoundDevices.list_output_devices" then
		return texts.SoundDevices(call.on) .. ": list_output_devices()" .. call_observer.create_result_formatter(call_observer.create_list_formatter(texts.SoundDevice))(call.result)
	elseif call.does == "sound_devices.SoundDevices.list_input_devices" then
		return texts.SoundDevices(call.on) .. ": list_input_devices()" .. call_observer.create_result_formatter(call_observer.create_list_formatter(texts.SoundDevice))(call.result)
	elseif call.does == "sound_devices.SoundDevices.list_playback_streams" then
		return texts.SoundDevices(call.on) .. ": list_playback_streams()" .. call_observer.create_result_formatter(call_observer.create_list_formatter(texts.ProgramPlaybackStream))(call.result)
	elseif call.does == "sound_devices.SoundDevices.list_capture_streams" then
		return texts.SoundDevices(call.on) .. ": list_capture_streams()" .. call_observer.create_result_formatter(call_observer.create_with_data_losses_formatter(call_observer.create_list_formatter(texts.ProgramCaptureStream)))(call.result)
	else
		return texts.SoundDevices(call.on) .. ": subscribe_to_changes()" .. call_observer.create_subscription_event_formatter(texts.DevicesChanged)(call.heard)
	end
end

-- For the wrapper modules of interfaces that use these types.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
