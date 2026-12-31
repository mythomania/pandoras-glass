-- The sound devices of a computer, their volumes, and which programs play and record.
local results = require("results")

-- volume: perceived loudness. 0 is silent, 1 is the loudest without amplification, more can distort. 0.5 sounds half as loud and isn't half the amplitude.
--: VolumeState = { volume = Number, is_muted = Boolean }
-- set_muted(is_muted, callback): nil if the device can only be silenced with its volume.
--: VolumeControl = { read_volume = results.ReadOnly(Function({ results.ResultCallback(VolumeState) }, { results.Operation })), set_volume = results.Idempotent(Function({ Number, results.ResultCallback(results.NoValue) }, { results.Operation })), set_muted = Optional(results.Idempotent(Function({ Boolean, results.ResultCallback(results.NoValue) }, { results.Operation }))) }
-- A connector of a device, such as headphones or loudspeakers.
-- is_available: whether something is plugged in, nil if unknown. is_active: whether the device uses this port.
--: DevicePort = { name = String, is_available = Optional(Boolean), is_active = Boolean, activate = results.Idempotent(Function({ results.ResultCallback(results.NoValue) }, { results.Operation })) }
-- name: for display. is_default: whether programs use this device unless they choose another one.
-- ports: empty if the device has nothing to choose from.
-- volume_control: nil if software can't change the volume, as with JACK and with cards that only have a knob.
-- make_default(callback): also moves programs that already play. nil if every program chooses its device itself.
--: SoundDevice = { name = String, is_default = Boolean, ports = List(DevicePort), volume_control = Optional(VolumeControl), make_default = Optional(results.Idempotent(Function({ results.ResultCallback(results.NoValue) }, { results.Operation }))) }
-- program_name, stream_description: nil if unknown. stream_description: what the program says that it plays.
-- move_to(device, callback): fails if the device isn't an output device from the same SoundDevices.
--: ProgramPlaybackStream = { program_name = Optional(String), stream_description = Optional(String), volume_control = Optional(VolumeControl), move_to = Optional(results.Idempotent(Function({ SoundDevice, results.ResultCallback(results.NoValue) }, { results.Operation }))) }
-- device_name: nil if unknown. is_monitor: whether it records what the computer plays and not a microphone, nil if unknown.
-- stop(callback): the program can start to record again. nil if the recording can't be ended.
--: ProgramCaptureStream = { program_name = Optional(String), stream_description = Optional(String), device_name = Optional(String), is_monitor = Optional(Boolean), stop = Optional(results.Idempotent(Function({ results.ResultCallback(results.NoValue) }, { results.Operation }))) }
--: DevicesChanged = {}
-- list_capture_streams(): includes this app's streams. Its data losses say which recordings can't be detected, so nobody records only if both lists are empty.
-- subscribe_to_changes(): reports changes in any of the lists. nil if the lists have to be read again to find out.
--: SoundDevices = { list_output_devices = results.ReadOnly(Function({ results.ResultCallback(List(SoundDevice)) }, { results.Operation })), list_input_devices = results.ReadOnly(Function({ results.ResultCallback(List(SoundDevice)) }, { results.Operation })), list_playback_streams = results.ReadOnly(Function({ results.ResultCallback(List(ProgramPlaybackStream)) }, { results.Operation })), list_capture_streams = results.ReadOnly(Function({ results.ResultCallback(results.WithDataLosses(List(ProgramCaptureStream))) }, { results.Operation })), subscribe_to_changes = Optional(results.ReadOnly(Function({ results.EventListener(DevicesChanged) }, { results.Operation }))) }

local M = {}

-- For list_capture_streams() of sound servers.
M.STREAMS_WITHOUT_SERVER_LOSS = { lost_item_description = "programs that record from a sound card without the sound server", reason = "the server isn't told of them" } --: is(M.STREAMS_WITHOUT_SERVER_LOSS, results.DataLoss)

return M
