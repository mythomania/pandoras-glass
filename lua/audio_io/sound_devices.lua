-- The sound devices of a computer, their volumes, and which programs play and record.
local results = require("results")

-- volume: perceived loudness. 0 is silent, 1 is the loudest without amplification, more can distort. 0.5 sounds half as loud and isn't half the amplitude.
--: VolumeState = { volume = Number, is_muted = Boolean }
-- set_muted(is_muted, callback): nil if the device can only be silenced with its volume.
local VolumeControl = {} --: is_interface(VolumeControl)
function VolumeControl.read_volume(on_volume_control_read_volume_result)
	--: is(on_volume_control_read_volume_result, results.ResultCallback(VolumeState))
	--: returns(results.Operation)
end
function VolumeControl.set_volume(new_volume_level, on_volume_control_set_volume_result)
	--: is(new_volume_level, Number)
	--: is(on_volume_control_set_volume_result, results.ResultCallback(results.NoValue))
	--: returns(results.Operation)
end
VolumeControl.set_muted = {} --: is_interface_field(VolumeControl.set_muted, Optional(Function({ Boolean, results.ResultCallback(results.NoValue) }, { results.Operation })))
-- A connector of a device, such as headphones or loudspeakers.
-- is_available: whether something is plugged in, nil if unknown. is_active: whether the device uses this port.
local DevicePort = {} --: is_interface(DevicePort)
DevicePort.name = {} --: is_interface_field(DevicePort.name, String)
DevicePort.is_available = {} --: is_interface_field(DevicePort.is_available, Optional(Boolean))
DevicePort.is_active = {} --: is_interface_field(DevicePort.is_active, Boolean)
function DevicePort.activate(on_device_port_activate_result)
	--: is(on_device_port_activate_result, results.ResultCallback(results.NoValue))
	--: returns(results.Operation)
end
-- name: for display. is_default: whether programs use this device unless they choose another one.
-- ports: empty if the device has nothing to choose from.
-- volume_control: nil if software can't change the volume, as with JACK and with cards that only have a knob.
-- make_default(callback): also moves programs that already play. nil if every program chooses its device itself.
local SoundDevice = {} --: is_interface(SoundDevice)
SoundDevice.name = {} --: is_interface_field(SoundDevice.name, String)
SoundDevice.is_default = {} --: is_interface_field(SoundDevice.is_default, Boolean)
SoundDevice.ports = {} --: is_interface_field(SoundDevice.ports, List(DevicePort))
SoundDevice.volume_control = {} --: is_interface_field(SoundDevice.volume_control, Optional(VolumeControl))
SoundDevice.make_default = {} --: is_interface_field(SoundDevice.make_default, Optional(Function({ results.ResultCallback(results.NoValue) }, { results.Operation })))
-- program_name, stream_description: nil if unknown. stream_description: what the program says that it plays.
-- move_to(device, callback): fails if the device isn't an output device from the same SoundDevices.
local ProgramPlaybackStream = {} --: is_interface(ProgramPlaybackStream)
ProgramPlaybackStream.program_name = {} --: is_interface_field(ProgramPlaybackStream.program_name, Optional(String))
ProgramPlaybackStream.stream_description = {} --: is_interface_field(ProgramPlaybackStream.stream_description, Optional(String))
ProgramPlaybackStream.volume_control = {} --: is_interface_field(ProgramPlaybackStream.volume_control, Optional(VolumeControl))
ProgramPlaybackStream.move_to = {} --: is_interface_field(ProgramPlaybackStream.move_to, Optional(Function({ SoundDevice, results.ResultCallback(results.NoValue) }, { results.Operation })))
-- device_name: nil if unknown. is_monitor: whether it records what the computer plays and not a microphone, nil if unknown.
-- stop(callback): the program can start to record again. nil if the recording can't be ended.
local ProgramCaptureStream = {} --: is_interface(ProgramCaptureStream)
ProgramCaptureStream.program_name = {} --: is_interface_field(ProgramCaptureStream.program_name, Optional(String))
ProgramCaptureStream.stream_description = {} --: is_interface_field(ProgramCaptureStream.stream_description, Optional(String))
ProgramCaptureStream.device_name = {} --: is_interface_field(ProgramCaptureStream.device_name, Optional(String))
ProgramCaptureStream.is_monitor = {} --: is_interface_field(ProgramCaptureStream.is_monitor, Optional(Boolean))
ProgramCaptureStream.stop = {} --: is_interface_field(ProgramCaptureStream.stop, Optional(Function({ results.ResultCallback(results.NoValue) }, { results.Operation })))
--: DevicesChanged = {}
-- list_capture_streams(): includes this app's streams. Its data losses say which recordings can't be detected, so nobody records only if both lists are empty.
-- subscribe_to_changes(): reports changes in any of the lists. nil if the lists have to be read again to find out.
local SoundDevices = {} --: is_interface(SoundDevices)
function SoundDevices.list_output_devices(on_sound_devices_list_output_devices_result)
	--: is(on_sound_devices_list_output_devices_result, results.ResultCallback(List(SoundDevice)))
	--: returns(results.Operation)
end
function SoundDevices.list_input_devices(on_sound_devices_list_input_devices_result)
	--: is(on_sound_devices_list_input_devices_result, results.ResultCallback(List(SoundDevice)))
	--: returns(results.Operation)
end
function SoundDevices.list_playback_streams(on_sound_devices_list_playback_streams_result)
	--: is(on_sound_devices_list_playback_streams_result, results.ResultCallback(List(ProgramPlaybackStream)))
	--: returns(results.Operation)
end
function SoundDevices.list_capture_streams(on_sound_devices_list_capture_streams_result)
	--: is(on_sound_devices_list_capture_streams_result, results.ResultCallback(results.WithDataLosses(List(ProgramCaptureStream))))
	--: returns(results.Operation)
end
SoundDevices.subscribe_to_changes = {} --: is_interface_field(SoundDevices.subscribe_to_changes, Optional(Function({ results.EventListener(DevicesChanged) }, { results.Operation })))

local M = {}

-- For list_capture_streams() of sound servers.
M.STREAMS_WITHOUT_SERVER_LOSS = { lost_item_description = "programs that record from a sound card without the sound server", reason = "the server isn't told of them" } --: is(M.STREAMS_WITHOUT_SERVER_LOSS, results.DataLoss)

M.VolumeControl, M.DevicePort, M.SoundDevice, M.ProgramPlaybackStream, M.ProgramCaptureStream, M.SoundDevices = VolumeControl, DevicePort, SoundDevice, ProgramPlaybackStream, ProgramCaptureStream, SoundDevices
M.sound_devices_interface_function_effects = {
	[VolumeControl.read_volume] = { changes_nothing_observable = true },
	[VolumeControl.set_volume] = { is_safe_to_repeat = true },
	[VolumeControl.set_muted] = { is_safe_to_repeat = true },
	[DevicePort.activate] = { is_safe_to_repeat = true },
	[SoundDevice.make_default] = { is_safe_to_repeat = true },
	[ProgramPlaybackStream.move_to] = { is_safe_to_repeat = true },
	[ProgramCaptureStream.stop] = { is_safe_to_repeat = true },
	[SoundDevices.list_output_devices] = { changes_nothing_observable = true },
	[SoundDevices.list_input_devices] = { changes_nothing_observable = true },
	[SoundDevices.list_playback_streams] = { changes_nothing_observable = true },
	[SoundDevices.list_capture_streams] = { changes_nothing_observable = true },
	[SoundDevices.subscribe_to_changes] = { changes_nothing_observable = true },
}
--: is(M.sound_devices_interface_function_effects, Map(InterfaceMember, results.InterfaceFunctionEffects))

return M
