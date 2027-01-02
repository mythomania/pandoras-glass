-- Plays several sounds at once, each with its own sample rate. audio_io.pulse_sound_output implements it for sound servers, and audio_io.mixed_sound_output for devices that play a single stream (audio_io.pcm_stream).
local memories = require("bind.memory")

-- samples_per_second: for each channel.
-- channels: 1, 2, 6 (front left, front right, front center, low-frequency, rear left, rear right) or 8 (and side left, side right).
-- sample_count: samples per channel, nil if the sound has no end.
-- read_samples(first_sample, sample_count): returns interleaved samples from -1 to 1, which are copied. Returns nil if they aren't ready. Then it is called again later.
local Sound = {} --: is_interface(Sound)
Sound.samples_per_second = {} --: is_interface_field(Sound.samples_per_second, Number)
Sound.channels = {} --: is_interface_field(Sound.channels, Number)
Sound.sample_count = {} --: is_interface_field(Sound.sample_count, Optional(Number))
function Sound.read_samples(first_sample_index, sample_count_to_read)
	--: is(first_sample_index, Number)
	--: is(sample_count_to_read, Number)
	--: returns(Optional(memories.Floats))
end
-- volume: 0 to 1, 1 if it is nil. start_sample: 0 if it is nil.
--: PlaybackOptions = { volume = Optional(Number), start_sample = Optional(Number) }
-- get_position_samples(): which sample is heard now, with a fraction. The time continues without a sound server or device, so that video can follow it. When there is one again, the sound is heard from the position that it has reached.
-- set_volume(volume): doesn't affect samples that are already buffered.
-- error_message: why the sound can't be heard, or nil.
--: Playback = { get_position_samples = Method({}, { Number }), set_volume = Method({ Number }, {}), stop = Method({}, {}), has_ended = Boolean, error_message = Optional(String) }
-- error_message: why nothing can be heard at the moment, or nil.
-- set_master_volume(volume): 0 to 1, for all sounds, including those that are already playing.
-- set_kept_ready(is_kept_ready): whether to stay connected while nothing plays, so that sounds start sooner. A device that only one program can use is then unavailable to others.
-- estimate_latency_ms(): how long it would take until a sound of up to a second that started now is heard, by the latest measurement. nil if unknown, for example while no device is open. For feedback to a key or click, see MAX_FEEDBACK_LATENCY_MS.
-- close(): ends all sounds.
--: SoundOutput = { error_message = Optional(String), play = Method({ Sound, Optional(PlaybackOptions) }, { Playback }), set_master_volume = Method({ Number }, {}), set_kept_ready = Method({ Boolean }, {}), estimate_latency_ms = Method({}, { Optional(Number) }), close = Method({}, {}) }

local M = {}

-- Feedback is best when it is heard 20 to 70 ms after the touch (Kaaresoja, Latency guidelines for touchscreen virtual button feedback, Glasgow 2016, https://theses.gla.ac.uk/7075). This leaves 20 ms for the way from the key to the app.
M.MAX_FEEDBACK_LATENCY_MS = 50

M.Sound = Sound

return M
