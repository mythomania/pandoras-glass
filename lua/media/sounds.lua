-- Describes sounds without calculating them: sources, tones, noise and operations on them, which media.audio_mixing turns into samples.
-- docs/making.md defines each operation exactly.
--
-- Samples are from -1 to 1. Larger values aren't clipped until the sound is saved or played. Before 0 seconds and after its end, a sound is
-- silent. Silence, tones and noise don't end.
-- Sounds with one channel are played on all channels. Where a single channel is needed, the mean of all channels is used. To convert
-- between other numbers of channels, use ChannelMappedSound.
local memories = require("bind.memory")
local results = require("results")
local animated_values = require("media.animated_values")

local max, min = math.max, math.min

local M = {}

-- sample_count: for each channel.
--: SoundSamples = { samples_per_second = Number, channels = Number, sample_count = Number, interleaved_samples = results.Content(memories.Floats) }
-- first_sample: from 0.
--: SampleRange = { first_sample = Number, sample_count = Number }
-- duration_seconds: nil if unknown.
-- read_samples(sample_range, callback): the samples are silent beyond the end of the sound.
local SoundSource = {} --: is_interface(SoundSource)
SoundSource.channels = {} --: is_interface_field(SoundSource.channels, Number)
SoundSource.samples_per_second = {} --: is_interface_field(SoundSource.samples_per_second, Number)
SoundSource.duration_seconds = {} --: is_interface_field(SoundSource.duration_seconds, Optional(Number))
function SoundSource.read_samples(sound_sample_range, on_sound_source_read_samples_result)
	--: is(sound_sample_range, SampleRange)
	--: is(on_sound_source_read_samples_result, results.ResultCallback(SoundSamples))
	--: returns(results.Operation)
end
--: SourcedSound = { discriminator = "source", source = SoundSource }
--: Silence = { discriminator = "silence" }
-- A sine wave that starts at 0.
--: ToneSound = { discriminator = "tone", frequency_hz = Number }
-- Independent, normally distributed samples.
--: NoiseSound = { discriminator = "noise", seed = Number, standard_deviation = Number }
-- gain: a factor, see gain_from_decibels(). Animate it to fade.
--: AmplifiedSound = { discriminator = "amplified", input = SoundComposition, gain = animated_values.AnimatedNumber }
-- The sum of all inputs, without normalization.
--: MixedSound = { discriminator = "mixed", inputs = List(SoundComposition) }
--: FilterType = OneOf("low-pass", "high-pass")
-- A second-order Butterworth filter, calculated with the bilinear transform. It attenuates by 3 dB at the cutoff frequency.
--: FilteredSound = { discriminator = "filtered", input = SoundComposition, filter_type = FilterType, cutoff_hz = Number }
-- Starts at start_seconds of the input. Speeds other than 1 also change the pitch. Negative speeds play backward. 0 is invalid.
--: RetimedSound = { discriminator = "retimed", input = SoundComposition, start_seconds = Number, speed = Number }
-- Changes the speed but not the pitch. The result depends on the mixer.
--: TimeStretchedSound = { discriminator = "time-stretched", input = SoundComposition, speed = Number }
-- duration_seconds: that of the input if nil. Only the last part can be endless.
--: SoundSequencePart = { input = SoundComposition, duration_seconds = Optional(Number) }
--: SoundSequence = { discriminator = "sequence", parts = List(SoundSequencePart) }
-- channel_gains[output_channel][input_channel]
--: ChannelMappedSound = { discriminator = "channels mapped", input = SoundComposition, channel_gains = List(List(Number)) }
--: SoundComposition = OneOf(SourcedSound, Silence, ToneSound, NoiseSound, AmplifiedSound, MixedSound, FilteredSound, RetimedSound, TimeStretchedSound, SoundSequence, ChannelMappedSound)

-- Returns nil if the sound doesn't end or if its duration is unknown.
function M.get_duration_seconds(sound)
	--: is(sound, SoundComposition)
	--: returns(Optional(Number))
	if sound.discriminator == "source" then return sound.source.duration_seconds
	elseif sound.discriminator == "silence" or sound.discriminator == "tone" or sound.discriminator == "noise" then return nil
	elseif sound.discriminator == "mixed" then
		local max_duration_seconds = 0
		for _, input in ipairs(sound.inputs) do
			local duration_seconds = M.get_duration_seconds(input)
			if not duration_seconds then return nil end
			max_duration_seconds = max(max_duration_seconds, duration_seconds)
		end
		return max_duration_seconds
	elseif sound.discriminator == "sequence" then
		local total_seconds = 0
		for _, part in ipairs(sound.parts) do
			local duration_seconds = part.duration_seconds or M.get_duration_seconds(part.input)
			if not duration_seconds then return nil end
			total_seconds = total_seconds + duration_seconds
		end
		return total_seconds
	else
		local duration_seconds = M.get_duration_seconds(sound.input)
		if sound.discriminator == "retimed" then
			local speed = sound.speed
			if speed < 0 then return max(0, sound.start_seconds / -speed) end
			return duration_seconds and max(0, (duration_seconds - sound.start_seconds) / speed) or nil
		elseif sound.discriminator == "time-stretched" then return duration_seconds and duration_seconds / sound.speed or nil
		else return duration_seconds end
	end
end

-- Returns the number of channels that the sound has before it is converted.
function M.get_channels(sound)
	--: is(sound, SoundComposition)
	--: returns(Number)
	if sound.discriminator == "source" then return sound.source.channels
	elseif sound.discriminator == "silence" or sound.discriminator == "tone" or sound.discriminator == "noise" then return 1
	elseif sound.discriminator == "channels mapped" then return #sound.channel_gains
	elseif sound.discriminator == "mixed" then
		local max_channels = 1
		for _, input in ipairs(sound.inputs) do max_channels = max(max_channels, M.get_channels(input)) end
		return max_channels
	elseif sound.discriminator == "sequence" then
		local max_channels = 1
		for _, part in ipairs(sound.parts) do max_channels = max(max_channels, M.get_channels(part.input)) end
		return max_channels
	else return M.get_channels(sound.input) end
end

function M.gain_from_decibels(decibels)
	--: is(decibels, Number)
	--: returns(Number)
	return 10 ^ (decibels / 20)
end

-- Linear interpolation between this many points of a sine is off by at most 0.0001.
local FADE_SEGMENTS = 64

-- Plays the first sound until first_duration_seconds. The second one starts fade_seconds before that. The squares of the gains add up to 1,
-- which keeps the loudness constant if the sounds are uncorrelated.
function M.create_crossfade(first_sound, first_duration_seconds, second_sound, fade_seconds)
	--: is(first_sound, SoundComposition)
	--: is(first_duration_seconds, Number)
	--: is(second_sound, SoundComposition)
	--: is(fade_seconds, Number)
	--: returns(SoundComposition)
	local fade_start_seconds, falling_gains, rising_gains = max(0, first_duration_seconds - fade_seconds), {}, {}
	--: is(falling_gains, List(animated_values.Keyframe))
	--: is(rising_gains, List(animated_values.Keyframe))
	local limited_fade_seconds = max(1e-9, min(fade_seconds, first_duration_seconds))
	for i = 0, FADE_SEGMENTS do
		local share = i / FADE_SEGMENTS
		falling_gains[i + 1] = { at_seconds = fade_start_seconds + share * limited_fade_seconds, value = i == FADE_SEGMENTS and 0 or math.cos(share * math.pi / 2), interpolation = "linear" }
		rising_gains[i + 1] = { at_seconds = share * limited_fade_seconds, value = math.sin(share * math.pi / 2), interpolation = "linear" }
	end
	local faded_out = { discriminator = "amplified", input = first_sound, gain = { discriminator = "keyframes", keyframes = falling_gains } } --: is(faded_out, AmplifiedSound)
	local faded_in = { discriminator = "amplified", input = second_sound, gain = { discriminator = "keyframes", keyframes = rising_gains } } --: is(faded_in, AmplifiedSound)
	return { discriminator = "mixed", inputs = { faded_out, { discriminator = "sequence", parts = { { input = { discriminator = "silence" }, duration_seconds = fade_start_seconds }, { input = faded_in, duration_seconds = nil } } } } }
end

-- Plays the replacement instead of the sound from start_seconds until end_seconds.
function M.replace_between(sound, replacement, start_seconds, end_seconds)
	--: is(sound, SoundComposition)
	--: is(replacement, SoundComposition)
	--: is(start_seconds, Number)
	--: is(end_seconds, Number)
	--: returns(SoundComposition)
	return { discriminator = "sequence", parts = { { input = sound, duration_seconds = start_seconds }, { input = { discriminator = "retimed", input = replacement, start_seconds = start_seconds, speed = 1 }, duration_seconds = end_seconds - start_seconds },
		{ input = { discriminator = "retimed", input = sound, start_seconds = end_seconds, speed = 1 }, duration_seconds = nil } } }
end

local function is_number(value)
	--: is(value, Number)
	--: returns(Boolean)
	return value == value and value ~= math.huge and value ~= -math.huge
end

-- Checks only the operation itself, not its inputs.
local function find_operation_error(sound)
	--: is(sound, SoundComposition)
	--: returns(Optional(String))
	if sound.discriminator == "tone" then return not (is_number(sound.frequency_hz) and sound.frequency_hz > 0) and "a tone needs a frequency above 0" or nil
	elseif sound.discriminator == "noise" then return not (is_number(sound.seed) and is_number(sound.standard_deviation) and sound.standard_deviation >= 0) and "noise needs a seed, and a deviation that isn't below 0" or nil
	elseif sound.discriminator == "amplified" then return animated_values.find_animation_error(sound.gain)
	elseif sound.discriminator == "filtered" then return not (is_number(sound.cutoff_hz) and sound.cutoff_hz > 0) and "a filter needs a frequency above 0" or nil
	elseif sound.discriminator == "retimed" then
		local speed = sound.speed
		return not (is_number(sound.start_seconds) and is_number(speed) and speed ~= 0) and "this needs a time, and a speed that isn't 0" or nil
	elseif sound.discriminator == "time-stretched" then return not (is_number(sound.speed) and sound.speed > 0) and "it can only be stretched to a speed above 0" or nil
	elseif sound.discriminator == "sequence" then
		if #sound.parts == 0 then return "a sequence needs a part" end
		for i, part in ipairs(sound.parts) do
			local duration_seconds = part.duration_seconds
			if duration_seconds and not (is_number(duration_seconds) and duration_seconds >= 0) then return "a part can't be shorter than nothing" end
			if not duration_seconds and i < #sound.parts and not M.get_duration_seconds(part.input) then return "only the last part can be without an end" end
		end
		return nil
	elseif sound.discriminator == "channels mapped" then
		local input_channels = M.get_channels(sound.input)
		if #sound.channel_gains == 0 then return "a sound needs a channel" end
		for _, input_gains in ipairs(sound.channel_gains) do if #input_gains ~= input_channels then return ("each new channel needs a number for each of the %d old ones"):format(input_channels) end end
		return nil
	else return nil end
end

-- Returns the error message if the sound can't be mixed, otherwise nil.
function M.find_sound_error(sound)
	--: is(sound, SoundComposition)
	--: returns(Optional(String))
	local error_message = find_operation_error(sound)
	if error_message then return error_message end
	local inputs = {} --: is(inputs, List(SoundComposition))
	if sound.discriminator == "mixed" then inputs = sound.inputs
	elseif sound.discriminator == "sequence" then for i, part in ipairs(sound.parts) do inputs[i] = part.input end
	elseif sound.discriminator == "source" or sound.discriminator == "silence" or sound.discriminator == "tone" or sound.discriminator == "noise" then return nil
	else inputs[1] = sound.input end
	for _, input in ipairs(inputs) do
		local input_error = M.find_sound_error(input)
		if input_error then return input_error end
	end
	return nil
end

M.SoundSource = SoundSource
M.sounds_interface_function_effects = {
	[SoundSource.read_samples] = { changes_nothing_observable = true },
}
--: is(M.sounds_interface_function_effects, Map(InterfaceMember, results.InterfaceFunctionEffects))

return M
