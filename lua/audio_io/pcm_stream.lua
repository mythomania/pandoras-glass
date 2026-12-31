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
-- set_delay(delay_ms, callback): fails if the device's buffer is too small. nil if the server chooses the delay.
-- close(): discards what hasn't been heard yet. No events follow.
--: PcmStream = { samples_per_second = Number, channels = Number, has_exclusive_access = Boolean, get_delay_samples = results.Unobserved(Function({}, { Number })), is_delay_complete = results.Unobserved(Function({}, { Boolean })), set_delay = Optional(results.Idempotent(Function({ Number, results.ResultCallback(results.NoValue) }, { results.Operation }))), close = Function({}, {}) }

-- writable_samples: how many write() accepts now. Reported again only after a write.
--: Writable = { discriminator = "writable", writable_samples = Number }
-- lost_samples: how many samples weren't heard in time, nil if unknown.
--: Underrun = { discriminator = "underrun", lost_samples = Optional(Number) }
--: PlaybackEvent = OneOf(results.Unobserved(Writable), Underrun)
-- subscribe(listener): on_interrupted means that the stream has ended, because the device or server is gone. Open another one.
-- write(samples, sample_count): returns how many samples were accepted. Never blocks.
-- mark_samples_complete(): announces that nothing follows for now, so that playing everything that was written isn't an underrun. The next write is heard without delay.
--: PlaybackStream = { samples_per_second = Number, channels = Number, has_exclusive_access = Boolean, subscribe = Function({ results.EventListener(PlaybackEvent) }, { results.Operation }), write = results.Unobserved(Function({ Floats, Number }, { Number })), mark_samples_complete = results.Unobserved(Function({}, {})), get_delay_samples = results.Unobserved(Function({}, { Number })), is_delay_complete = results.Unobserved(Function({}, { Boolean })), set_delay = Optional(results.Idempotent(Function({ Number, results.ResultCallback(results.NoValue) }, { results.Operation }))), close = Function({}, {}) }
--: extends(PlaybackStream, PcmStream)

-- samples: only valid during the callback.
--: CapturedSamples = { discriminator = "samples", samples = results.Unobserved(Floats), sample_count = Number }
-- lost_samples: how many samples were discarded because they weren't read in time, nil if unknown.
--: Overrun = { discriminator = "overrun", lost_samples = Optional(Number) }
--: CaptureEvent = OneOf(results.Unobserved(CapturedSamples), Overrun)
-- subscribe(listener): captures only while there is a listener. on_interrupted means that the stream has ended, because the device or server is gone. Open another one.
--: CaptureStream = { samples_per_second = Number, channels = Number, has_exclusive_access = Boolean, subscribe = Function({ results.EventListener(CaptureEvent) }, { results.Operation }), get_delay_samples = results.Unobserved(Function({}, { Number })), is_delay_complete = results.Unobserved(Function({}, { Boolean })), set_delay = Optional(results.Idempotent(Function({ Number, results.ResultCallback(results.NoValue) }, { results.Operation }))), close = Function({}, {}) }
--: extends(CaptureStream, PcmStream)

-- name: for display. open_stream() returns "not now" if another program has exclusive access or the server isn't running.
--: PlaybackDevice = { name = String, open_stream = Function({ PcmStreamOptions, results.ResultCallback(PlaybackStream) }, { results.Operation }) }
--: CaptureDevice = { name = String, open_stream = Function({ PcmStreamOptions, results.ResultCallback(CaptureStream) }, { results.Operation }) }

return {}
