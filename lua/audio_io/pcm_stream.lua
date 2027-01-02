-- A stream of samples to or from a sound device, whose sample rate stays the same while it is open.
--
-- All sample counts are per channel. Samples are interleaved and range from -1 to 1.
-- Observers see when a stream is opened and closed and what it lost, but neither the samples nor each transfer of them.
local memories = require("bind.memory")
local results = require("results")

--: local Floats = memories.Floats
-- channels: 1, 2, 6 or 8, in the order that audio_io.sound_output.Sound specifies.
-- max_delay_ms: how much audio to buffer at most. A server or device can make it more: see get_delay_samples().
--: PcmStreamOptions = { channels = Number, max_delay_ms = Number }

-- has_exclusive_access: no other program can use the device while the stream is open.
-- get_delay_samples(): for playback, how many written samples haven't been heard yet; for capture, the age of the newest sample that was delivered. It is too low if is_delay_complete() returns false.
-- is_delay_complete(): false if the server or device adds a delay of unknown length, and until the first event.
-- set_delay(stream_delay_ms, callback): fails if the device's buffer is too small. nil if the server chooses the delay.
-- close(): discards what hasn't been heard yet. No events follow.
local PcmStream = {} --: is_interface(PcmStream)
PcmStream.samples_per_second = {} --: is_interface_field(PcmStream.samples_per_second, Number)
PcmStream.channels = {} --: is_interface_field(PcmStream.channels, Number)
PcmStream.has_exclusive_access = {} --: is_interface_field(PcmStream.has_exclusive_access, Boolean)
function PcmStream.get_delay_samples()
	--: returns(Number)
end
function PcmStream.is_delay_complete()
	--: returns(Boolean)
end
PcmStream.set_delay = {} --: is_interface_field(PcmStream.set_delay, Optional(Function({ Number, results.ResultCallback(results.NoValue) }, { results.Operation })))
function PcmStream.close()
	--: returns()
end

-- writable_samples: how many write() accepts now. Reported again only after a write.
--: Writable = { discriminator = "writable", writable_samples = Number }
-- lost_samples: how many samples weren't heard in time, nil if unknown.
--: Underrun = { discriminator = "underrun", lost_samples = Optional(Number) }
--: PlaybackEvent = OneOf(Writable, Underrun)
-- subscribe(listener): on_interrupted means that the stream has ended, because the device or server is gone. Open another one.
-- write(samples, sample_count): returns how many samples were accepted. Never blocks.
-- mark_samples_complete(): announces that nothing follows for now, so that playing everything that was written isn't an underrun. The next write is heard without delay.
local PlaybackStream = {} --: is_interface(PlaybackStream)
PlaybackStream.samples_per_second = PcmStream.samples_per_second
PlaybackStream.channels = PcmStream.channels
PlaybackStream.has_exclusive_access = PcmStream.has_exclusive_access
function PlaybackStream.subscribe(playback_stream_subscribe_event_listener)
	--: is(playback_stream_subscribe_event_listener, results.EventListener(PlaybackEvent))
	--: returns(results.Operation)
end
function PlaybackStream.write(samples, sample_count)
	--: is(samples, Floats)
	--: is(sample_count, Number)
	--: returns(Number)
end
function PlaybackStream.mark_samples_complete()
	--: returns()
end
PlaybackStream.get_delay_samples = PcmStream.get_delay_samples
PlaybackStream.is_delay_complete = PcmStream.is_delay_complete
PlaybackStream.set_delay = PcmStream.set_delay
PlaybackStream.close = PcmStream.close
--: extends(PlaybackStream, PcmStream)

-- samples: only valid during the callback.
--: CapturedSamples = { discriminator = "samples", samples = Floats, sample_count = Number }
-- lost_samples: how many samples were discarded because they weren't read in time, nil if unknown.
--: Overrun = { discriminator = "overrun", lost_samples = Optional(Number) }
--: CaptureEvent = OneOf(CapturedSamples, Overrun)
-- subscribe(listener): captures only while there is a listener. on_interrupted means that the stream has ended, because the device or server is gone. Open another one.
local CaptureStream = {} --: is_interface(CaptureStream)
CaptureStream.samples_per_second = PcmStream.samples_per_second
CaptureStream.channels = PcmStream.channels
CaptureStream.has_exclusive_access = PcmStream.has_exclusive_access
function CaptureStream.subscribe(capture_stream_subscribe_event_listener)
	--: is(capture_stream_subscribe_event_listener, results.EventListener(CaptureEvent))
	--: returns(results.Operation)
end
CaptureStream.get_delay_samples = PcmStream.get_delay_samples
CaptureStream.is_delay_complete = PcmStream.is_delay_complete
CaptureStream.set_delay = PcmStream.set_delay
CaptureStream.close = PcmStream.close
--: extends(CaptureStream, PcmStream)

-- name: for display. open_stream() returns "not now" if another program has exclusive access or the server isn't running.
local PlaybackDevice = {} --: is_interface(PlaybackDevice)
PlaybackDevice.name = {} --: is_interface_field(PlaybackDevice.name, String)
function PlaybackDevice.open_stream(pcm_stream_options, on_playback_device_open_stream_result)
	--: is(pcm_stream_options, PcmStreamOptions)
	--: is(on_playback_device_open_stream_result, results.ResultCallback(PlaybackStream))
	--: returns(results.Operation)
end
local CaptureDevice = {} --: is_interface(CaptureDevice)
CaptureDevice.name = {} --: is_interface_field(CaptureDevice.name, String)
function CaptureDevice.open_stream(pcm_stream_options, on_capture_device_open_stream_result)
	--: is(pcm_stream_options, PcmStreamOptions)
	--: is(on_capture_device_open_stream_result, results.ResultCallback(CaptureStream))
	--: returns(results.Operation)
end

local pcm_stream_interface_function_effects = {
	[PcmStream.set_delay] = { is_safe_to_repeat = true },
}
--: is(pcm_stream_interface_function_effects, Map(InterfaceMember, results.InterfaceFunctionEffects))

return { PcmStream = PcmStream, PlaybackStream = PlaybackStream, CaptureStream = CaptureStream, PlaybackDevice = PlaybackDevice, CaptureDevice = CaptureDevice, pcm_stream_interface_function_effects = pcm_stream_interface_function_effects }
