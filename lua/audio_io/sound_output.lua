-- Plays sounds: several at once, each with a rate of its own. A program is handed one and needn't know whether a sound server is behind it (audio_io.pulse_sound_output) or something that only takes one stream
-- (audio_io.mixed_sound_output over a audio_io.pcm_stream).
--
--   SoundOutput:
--     play(sound, options) -> Playing: begins at once. options, optional: volume, from 0 to 1. from: the sample where it begins
--     set_master(volume): from 0 to 1, which multiplies everything that it plays, also what plays already
--     keep_ready(is_wanted): whether what it takes to play is there all the time, so that a sound doesn't have to wait for it. A device that only one program can have is then this program's all the time
--     find_wait_ms(): how long a sound of up to a second that began now would take until it's heard, by what the server or the device said the last time. nil if nobody knows, as while nothing is
--       open, or if something adds to it and nobody says how much. A sound that answers a key or a click needs at most AT_ONCE_MS; what does with less is up to whoever chooses
--     problem: why nothing can be heard at the moment, or nil. close(): ends all
--   Sound: rate: samples a second for each of the channels, of which there are 1, 2, 6 (left, right, center, low, back left, back right) or 8 (and left, right). count: samples for each channel, nil
--     without an end. read(from, count): these samples from -1 to 1, those of one moment beside each other; nil if they aren't ready, and then it is asked again. What it gives is copied
--   Playing:
--     heard(): the place in the sound that is heard now, in samples, with fractions
--     set_volume(volume): of what isn't on its way yet. stop()
--     is_over; problem: why this one isn't heard, or nil
--
-- Without a server or a device time goes on just the same, so that pictures can follow it. When there is one again, it is heard from the place where it is by then.
local memories = require("bind.memory")

--: Sound = { rate = Number, channels = Number, count = Optional(Number), read = Function({ Number, Number }, { Optional(memories.Floats) }) }
--: PlaybackOptions = { volume = Optional(Number), start_sample = Optional(Number) }
--: Playing = { get_position_samples = Method({}, { Number }), set_volume = Method({ Number }, {}), stop = Method({}, {}), has_playback_ended = Boolean, problem = Optional(String) }
--: SoundOutput = { problem = Optional(String), play = Method({ Sound, Optional(PlaybackOptions) }, { Playing }), set_master = Method({ Number }, {}), keep_ready = Method({ Boolean }, {}), find_wait_ms = Method({}, { Optional(Number) }), close = Method({}, {}) }


local M = {}

-- Best is what is heard 20 to 70 ms after the touch (Kaaresoja, Latency guidelines for touchscreen virtual button feedback, Glasgow 2016, https://theses.gla.ac.uk/7075). The way from the key to the
-- program takes some of that: 20 ms are left for it here.
M.AT_ONCE_MS = 50

return M
