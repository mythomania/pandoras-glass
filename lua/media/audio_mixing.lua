-- Calculates the samples of a sound composition (media.sounds), one step after the other. docs/making.md defines what each operation means.
--
-- A StepMixer carries out single steps. In a step, input sounds are already samples.
local memories = require("bind.memory")
local results = require("results")
local sounds = require("media.sounds")
local animated_values = require("media.animated_values")

local ceil, floor, max, min = math.ceil, math.floor, math.max, math.min

local M = {}

--: local SoundSamples = sounds.SoundSamples
--: local SoundComposition = sounds.SoundComposition
-- Sample n is sin(2π · frequency_hz · (first_sample + n) / samples_per_second).
--: ToneStep = { discriminator = "tone", samples_per_second = Number, first_sample = Number, sample_count = Number, frequency_hz = Number }
-- The same seed and sample count give the same samples.
--: SoundNoiseStep = { discriminator = "noise", samples_per_second = Number, sample_count = Number, seed = Number, standard_deviation = Number }
-- The gain of sample n is that at (first_sample + n) / samples_per_second.
--: AmplificationStep = { discriminator = "amplified", samples = SoundSamples, first_sample = Number, gain = animated_values.AnimatedNumber }
-- The sum of the inputs, which have the same sample count and channels.
--: SoundMixStep = { discriminator = "mixed", inputs = List(SoundSamples) }
-- The sound was silent before its first sample.
--: FilterStep = { discriminator = "filtered", samples = SoundSamples, filter_type = sounds.FilterType, cutoff_hz = Number }
-- channel_gains[output_channel][input_channel]
--: ChannelMappingStep = { discriminator = "channels mapped", samples = SoundSamples, channel_gains = List(List(Number)) }
-- Sample n is the input at sample input_start + n * input_increment, which can have a fraction. Up to 0.9 of half the lower sample rate,
-- frequencies are preserved within 0.001, and those above half of it are attenuated to at most 0.001. The input is silent beyond its ends.
--: ResamplingStep = { discriminator = "resampled", samples = SoundSamples, samples_per_second = Number, sample_count = Number, input_start = Number, input_increment = Number }
-- Starts at the beginning of the samples, which are at least 0.2 s longer than necessary.
--: TimeStretchStep = { discriminator = "time-stretched", samples = SoundSamples, speed = Number, sample_count = Number }
--: MixingStep = OneOf(ToneStep, SoundNoiseStep, AmplificationStep, SoundMixStep, FilterStep, ChannelMappingStep, ResamplingStep, TimeStretchStep)
-- name: for display.
-- max_error: the largest deviation from the definition for samples up to 1. Doesn't apply to noise, resampling and time stretching.
-- find_unsupported_reason(step): returns why the mixer can't carry out the step, or nil if it can.
local StepMixer = {} --: is_interface(StepMixer)
StepMixer.name = {} --: is_interface_field(StepMixer.name, String)
StepMixer.max_error = {} --: is_interface_field(StepMixer.max_error, Number)
function StepMixer.find_unsupported_reason(audio_mixing_step)
	--: is(audio_mixing_step, MixingStep)
	--: returns(Optional(String))
end
function StepMixer.mix_step(audio_mixing_step, on_step_mixer_mix_step_result)
	--: is(audio_mixing_step, MixingStep)
	--: is(on_step_mixer_mix_step_result, results.ResultCallback(SoundSamples))
	--: returns(results.Operation)
end
-- Sample n of the result is at (first_sample + n) / samples_per_second seconds. The result doesn't depend on how a sound is divided into
-- requests.
--: local MixingRequest = { sound = SoundComposition, samples_per_second = Number, channels = Number, first_sample = Number, sample_count = Number }
--: local MixingOptions = { event_loop = results.EventLoop, memory = memories.Memory, mixer = StepMixer }
--: local MixingJob = { options = MixingOptions, operation_sequence = results.OperationSequence, on_error = Function({ results.ErrorResult }, {}) }

-- 6 minutes at 48000 Hz with 4 channels.
local MAX_SAMPLES = 2 ^ 26
-- Sample positions that are this close to an integer only differ from it by rounding errors.
local INTEGER_TOLERANCE = 1e-6
-- Noise is generated in blocks of this size, so that it doesn't depend on the part that is requested.
local NOISE_BLOCK_SAMPLES = 65536
-- Time stretching works in blocks that start independently of the request. Each block overlaps the previous one by STRETCH_OVERLAP_SECONDS
-- and gets STRETCH_MARGIN_SECONDS more input than it needs.
local STRETCH_BLOCK_SECONDS, STRETCH_OVERLAP_SECONDS, STRETCH_MARGIN_SECONDS = 10, 0.05, 0.25
-- A filter is silent this many periods of its cutoff frequency after its input: the ringing decays by e^(-4.4) per period, to 1e-9 here.
local FILTER_DECAY_PERIODS = 4.7
-- How many input samples a resampler can use on each side, counted at the lower sample rate.
local RESAMPLING_MARGIN_SAMPLES = 96

-- Returns silence.
function M.create_samples(memory, samples_per_second, channels, sample_count)
	--: is(memory, memories.Memory)
	--: is(samples_per_second, Number)
	--: is(channels, Number)
	--: is(sample_count, Number)
	--: returns(SoundSamples)
	return { samples_per_second = samples_per_second, channels = channels, sample_count = sample_count, interleaved_samples = memory.Floats(max(1, channels * sample_count)) }
end

-- Returns a part of the samples, with silence where there are none. first_sample can be negative.
function M.slice_samples(memory, samples, first_sample, sample_count)
	--: is(memory, memories.Memory)
	--: is(samples, SoundSamples)
	--: is(first_sample, Number)
	--: is(sample_count, Number)
	--: returns(SoundSamples)
	local slice = M.create_samples(memory, samples.samples_per_second, samples.channels, sample_count)
	local start, stop = max(0, -first_sample), min(sample_count, samples.sample_count - first_sample)
	if stop > start then slice.interleaved_samples:copy(start * samples.channels, samples.interleaved_samples, (first_sample + start) * samples.channels, (stop - start) * samples.channels) end
	return slice
end

-- Copies a single channel to all channels, and otherwise sets all channels to the mean. Returns the same samples if the number of channels
-- matches.
function M.convert_channels(memory, samples, channels)
	--: is(memory, memories.Memory)
	--: is(samples, SoundSamples)
	--: is(channels, Number)
	--: returns(SoundSamples)
	local old_channels = samples.channels
	if old_channels == channels then return samples end
	local result, old_values = M.create_samples(memory, samples.samples_per_second, channels, samples.sample_count), samples.interleaved_samples
	for n = 0, samples.sample_count - 1 do
		local value = 0
		for channel = 0, old_channels - 1 do value = value + old_values:get(n * old_channels + channel) end
		for channel = 0, channels - 1 do result.interleaved_samples:set(n * channels + channel, value / old_channels) end
	end
	return result
end

local function carry_out_step(job, step, on_success)
	--: is(job, MixingJob)
	--: is(step, MixingStep)
	--: is(on_success, Function({ SoundSamples }, {}))
	--: returns()
	local unsupported_reason = job.options.mixer.find_unsupported_reason(step)
	if unsupported_reason then return job.on_error(results.failed(unsupported_reason)) end
	job.operation_sequence.set_current_operation(job.options.mixer.mix_step(step, function(result)
		if result.discriminator ~= "done" then return job.on_error(result) end
		on_success(result.value)
	end))
end

local mix

local function mix_inputs(job, inputs, samples_per_second, channels, first_sample, sample_count, on_success)
	--: is(job, MixingJob)
	--: is(inputs, List(SoundComposition))
	--: is(samples_per_second, Number)
	--: is(channels, Number)
	--: is(first_sample, Number)
	--: is(sample_count, Number)
	--: is(on_success, Function({ SoundSamples }, {}))
	--: returns()
	local mixed_inputs = {} --: is(mixed_inputs, List(SoundSamples))
	local function mix_next_input()
		--: returns()
		local sound = inputs[#mixed_inputs + 1]
		if not sound then return carry_out_step(job, { discriminator = "mixed", inputs = mixed_inputs }, on_success) end
		mix(job, sound, samples_per_second, channels, first_sample, sample_count, function(samples)
			mixed_inputs[#mixed_inputs + 1] = samples
			mix_next_input()
		end)
	end
	mix_next_input()
end

local function find_greatest_common_divisor(a, b)
	--: is(a, Number); is(b, Number)
	--: returns(Number)
	while b > 0 do a, b = b, a % b end
	return a
end

local function read_source(job, source, samples_per_second, first_sample, sample_count, on_success)
	--: is(job, MixingJob)
	--: is(source, sounds.SoundSource)
	--: is(samples_per_second, Number)
	--: is(first_sample, Number)
	--: is(sample_count, Number)
	--: is(on_success, Function({ SoundSamples }, {}))
	--: returns()
	local memory, source_rate = job.options.memory, source.samples_per_second
	local function read_range(range_start, range_count, on_read)
		--: is(range_start, Number)
		--: is(range_count, Number)
		--: is(on_read, Function({ SoundSamples }, {}))
		--: returns()
		-- Sources only provide samples from their beginning on.
		local leading_silence = min(range_count, max(0, -range_start))
		if leading_silence == range_count then return on_read(M.create_samples(memory, source_rate, source.channels, range_count)) end
		job.operation_sequence.set_current_operation(source.read_samples({ first_sample = range_start + leading_silence, sample_count = range_count - leading_silence }, function(result)
			if result.discriminator ~= "done" then return job.on_error(result) end
			on_read(leading_silence == 0 and result.value.sample_count == range_count and result.value or M.slice_samples(memory, result.value, -leading_silence, range_count))
		end))
	end
	local rounded_first_sample = floor(first_sample + 0.5)
	if source_rate == samples_per_second and math.abs(first_sample - rounded_first_sample) < INTEGER_TOLERANCE then return read_range(rounded_first_sample, sample_count, on_success) end
	local input_increment, output_start = source_rate / samples_per_second, first_sample
	local margin = ceil(RESAMPLING_MARGIN_SAMPLES * max(1, input_increment))
	-- With integer sample rates, the samples of both coincide at regular intervals. Starting at such a sample lets external programs do the
	-- step, because they can't start in between.
	if source_rate % 1 == 0 and samples_per_second % 1 == 0 and math.abs(first_sample - rounded_first_sample) < INTEGER_TOLERANCE then
		local common_divisor = find_greatest_common_divisor(source_rate, samples_per_second)
		output_start = floor(rounded_first_sample * common_divisor / samples_per_second) * samples_per_second / common_divisor
		margin = ceil(margin * common_divisor / source_rate) * source_rate / common_divisor
	end
	local output_count = floor(first_sample - output_start + 0.5) + sample_count
	local input_start = floor(output_start * input_increment + INTEGER_TOLERANCE)
	read_range(input_start - margin, ceil(output_count * input_increment) + 2 * margin + 1, function(samples)
		local start_in_input = output_start * input_increment - input_start + margin
		carry_out_step(job, { discriminator = "resampled", samples = samples, samples_per_second = samples_per_second, sample_count = output_count, input_start = math.abs(start_in_input - floor(start_in_input + 0.5)) < INTEGER_TOLERANCE and floor(start_in_input + 0.5) or start_in_input, input_increment = input_increment }, function(new)
			on_success(output_count == sample_count and new or M.slice_samples(memory, new, output_count - sample_count, sample_count))
		end)
	end)
end

local function mix_noise(job, sound, samples_per_second, first_sample, sample_count, on_success)
	--: is(job, MixingJob)
	--: is(sound, sounds.NoiseSound)
	--: is(samples_per_second, Number)
	--: is(first_sample, Number)
	--: is(sample_count, Number)
	--: is(on_success, Function({ SoundSamples }, {}))
	--: returns()
	local result, mixed_count = M.create_samples(job.options.memory, samples_per_second, 1, sample_count), 0
	local start = floor(first_sample + 0.5)
	local function mix_next_block()
		--: returns()
		if mixed_count >= sample_count then return on_success(result) end
		local block_number = floor((start + mixed_count) / NOISE_BLOCK_SAMPLES)
		local start_in_block = start + mixed_count - block_number * NOISE_BLOCK_SAMPLES
		carry_out_step(job, { discriminator = "noise", samples_per_second = samples_per_second, sample_count = NOISE_BLOCK_SAMPLES, seed = (sound.seed * 7919 + block_number) % 2147483647, standard_deviation = sound.standard_deviation }, function(block)
			local copied_count = min(sample_count - mixed_count, NOISE_BLOCK_SAMPLES - start_in_block)
			result.interleaved_samples:copy(mixed_count, block.interleaved_samples, start_in_block, copied_count)
			mixed_count = mixed_count + copied_count
			mix_next_block()
		end)
	end
	mix_next_block()
end

local function mix_time_stretched(job, sound, samples_per_second, channels, first_sample, sample_count, on_success)
	--: is(job, MixingJob)
	--: is(sound, sounds.TimeStretchedSound)
	--: is(samples_per_second, Number)
	--: is(channels, Number)
	--: is(first_sample, Number)
	--: is(sample_count, Number)
	--: is(on_success, Function({ SoundSamples }, {}))
	--: returns()
	local result, speed = M.create_samples(job.options.memory, samples_per_second, channels, sample_count), sound.speed
	local block_samples, overlap, fraction = floor(STRETCH_BLOCK_SECONDS * samples_per_second), floor(STRETCH_OVERLAP_SECONDS * samples_per_second), first_sample - floor(first_sample)
	local whole_first_sample = floor(first_sample)
	local block_number = max(0, floor((whole_first_sample - overlap) / block_samples))
	local function mix_next_block()
		--: returns()
		local block_start = block_number * block_samples
		if block_start >= whole_first_sample + sample_count then return on_success(result) end
		local stretched_count = block_samples + overlap
		mix(job, sound.input, samples_per_second, channels, (block_start + fraction) * speed, ceil((stretched_count + STRETCH_MARGIN_SECONDS * samples_per_second) * speed + STRETCH_MARGIN_SECONDS * samples_per_second), function(samples)
			carry_out_step(job, { discriminator = "time-stretched", samples = samples, speed = speed, sample_count = stretched_count }, function(block)
				for n = max(0, whole_first_sample - block_start), min(stretched_count, whole_first_sample + sample_count - block_start) - 1 do
					-- Crossfades from each block to the next.
					local share = n >= block_samples and 1 - (n - block_samples) / overlap or n < overlap and block_number > 0 and n / overlap or 1
					for channel = 0, channels - 1 do
						local offset = (block_start + n - whole_first_sample) * channels + channel
						result.interleaved_samples:set(offset, result.interleaved_samples:get(offset) + share * block.interleaved_samples:get(n * channels + channel))
					end
				end
				block_number = block_number + 1
				mix_next_block()
			end)
		end)
	end
	mix_next_block()
end

local function mix_sequence(job, sound, samples_per_second, channels, first_sample, sample_count, on_success)
	--: is(job, MixingJob)
	--: is(sound, sounds.SoundSequence)
	--: is(samples_per_second, Number)
	--: is(channels, Number)
	--: is(first_sample, Number)
	--: is(sample_count, Number)
	--: is(on_success, Function({ SoundSamples }, {}))
	--: returns()
	local result, part_start_seconds, part_index = M.create_samples(job.options.memory, samples_per_second, channels, sample_count), 0, 0
	local function mix_next_part()
		--: returns()
		part_index = part_index + 1
		local part = sound.parts[part_index]
		if not part then return on_success(result) end
		local start_seconds, duration_seconds = part_start_seconds, part.duration_seconds or sounds.get_duration_seconds(part.input)
		part_start_seconds = duration_seconds and part_start_seconds + duration_seconds or math.huge
		-- A sample belongs to the part that is heard at its time.
		local first_heard, end_heard = max(0, ceil(start_seconds * samples_per_second - first_sample - INTEGER_TOLERANCE)), min(sample_count, ceil(part_start_seconds * samples_per_second - first_sample - INTEGER_TOLERANCE))
		if end_heard <= first_heard then return mix_next_part() end
		mix(job, part.input, samples_per_second, channels, first_sample + first_heard - start_seconds * samples_per_second, end_heard - first_heard, function(samples)
			result.interleaved_samples:copy(first_heard * channels, samples.interleaved_samples, 0, (end_heard - first_heard) * channels)
			mix_next_part()
		end)
	end
	mix_next_part()
end

function mix(job, sound, samples_per_second, channels, first_sample, sample_count, on_success)
	--: is(job, MixingJob)
	--: is(sound, SoundComposition)
	--: is(samples_per_second, Number)
	--: is(channels, Number)
	--: is(first_sample, Number)
	--: is(sample_count, Number)
	--: is(on_success, Function({ SoundSamples }, {}))
	--: returns()
	local memory, channels_before = job.options.memory, sounds.get_channels(sound)
	-- Before its beginning, a sound is silent.
	if first_sample < -INTEGER_TOLERANCE then
		local leading_silence = min(sample_count, ceil(-first_sample - INTEGER_TOLERANCE))
		if leading_silence == sample_count then return on_success(M.create_samples(memory, samples_per_second, channels, sample_count)) end
		return mix(job, sound, samples_per_second, channels, first_sample + leading_silence, sample_count - leading_silence, function(samples) on_success(M.slice_samples(memory, samples, -leading_silence, sample_count)) end)
	end
	local function finish(samples)
		--: is(samples, SoundSamples)
		--: returns()
		on_success(M.convert_channels(memory, samples, channels))
	end
	if sound.discriminator == "source" then return read_source(job, sound.source, samples_per_second, first_sample, sample_count, finish)
	elseif sound.discriminator == "silence" then return on_success(M.create_samples(memory, samples_per_second, channels, sample_count))
	elseif sound.discriminator == "tone" then return carry_out_step(job, { discriminator = "tone", samples_per_second = samples_per_second, first_sample = first_sample, sample_count = sample_count, frequency_hz = sound.frequency_hz }, finish)
	elseif sound.discriminator == "noise" then return mix_noise(job, sound, samples_per_second, first_sample, sample_count, finish)
	elseif sound.discriminator == "amplified" then
		local gain = sound.gain
		if gain == 1 then return mix(job, sound.input, samples_per_second, channels, first_sample, sample_count, on_success) end
		return mix(job, sound.input, samples_per_second, channels_before, first_sample, sample_count, function(samples) carry_out_step(job, { discriminator = "amplified", samples = samples, first_sample = first_sample, gain = gain }, finish) end)
	elseif sound.discriminator == "mixed" then
		if #sound.inputs == 0 then return on_success(M.create_samples(memory, samples_per_second, channels, sample_count)) end
		return mix_inputs(job, sound.inputs, samples_per_second, channels_before, first_sample, sample_count, finish)
	elseif sound.discriminator == "filtered" then
		-- The sound has no frequencies above the Nyquist frequency anyway.
		if sound.cutoff_hz >= samples_per_second / 2 then
			if sound.filter_type == "high-pass" then return on_success(M.create_samples(memory, samples_per_second, channels, sample_count)) end
			return mix(job, sound.input, samples_per_second, channels, first_sample, sample_count, on_success)
		end
		local warm_up_samples = ceil(FILTER_DECAY_PERIODS / sound.cutoff_hz * samples_per_second)
		return mix(job, sound.input, samples_per_second, channels_before, first_sample - warm_up_samples, sample_count + warm_up_samples, function(samples)
			carry_out_step(job, { discriminator = "filtered", samples = samples, filter_type = sound.filter_type, cutoff_hz = sound.cutoff_hz }, function(new) finish(M.slice_samples(memory, new, warm_up_samples, sample_count)) end)
		end)
	elseif sound.discriminator == "channels mapped" then
		return mix(job, sound.input, samples_per_second, sounds.get_channels(sound.input), first_sample, sample_count, function(samples) carry_out_step(job, { discriminator = "channels mapped", samples = samples, channel_gains = sound.channel_gains }, finish) end)
	elseif sound.discriminator == "retimed" then
		-- A higher speed is the same samples at a lower sample rate.
		local speed = sound.speed
		local input_rate = samples_per_second / math.abs(speed)
		if speed > 0 then
			return mix(job, sound.input, input_rate, channels_before, sound.start_seconds * input_rate + first_sample, sample_count, function(samples) finish({ samples_per_second = samples_per_second, channels = channels_before, sample_count = sample_count, interleaved_samples = samples.interleaved_samples }) end)
		end
		return mix(job, sound.input, input_rate, channels_before, sound.start_seconds * input_rate - first_sample - (sample_count - 1), sample_count, function(samples)
			local result = M.create_samples(memory, samples_per_second, channels_before, sample_count)
			for n = 0, sample_count - 1 do result.interleaved_samples:copy(n * channels_before, samples.interleaved_samples, (sample_count - 1 - n) * channels_before, channels_before) end
			finish(result)
		end)
	elseif sound.discriminator == "time-stretched" then
		if sound.speed == 1 then return mix(job, sound.input, samples_per_second, channels, first_sample, sample_count, on_success) end
		return mix_time_stretched(job, sound, samples_per_second, channels_before, first_sample, sample_count, finish)
	else return mix_sequence(job, sound, samples_per_second, channels, first_sample, sample_count, on_success) end
end

-- Never calls back before it has returned.
function M.mix_sound(options, request, callback)
	--: is(options, MixingOptions)
	--: is(request, MixingRequest)
	--: is(callback, results.ResultCallback(SoundSamples))
	--: returns(results.Operation)
	local operation_sequence, error_message = results.create_operation_sequence(), sounds.find_sound_error(request.sound)
	if not (request.samples_per_second > 0 and request.channels >= 1 and request.channels % 1 == 0 and request.sample_count >= 0 and request.sample_count % 1 == 0) then error_message = "samples need a rate, a channel and a whole number of them" end
	if request.sample_count * request.channels > MAX_SAMPLES then error_message = "this is too long to be mixed at once" end
	if error_message then return results.deliver_later(options.event_loop, callback, results.failed(error_message)) end
	local is_finished, has_returned, early_result = false, false, nil
	--: is(early_result, Optional(results.Result(SoundSamples)))
	local function finish(result)
		--: is(result, results.Result(SoundSamples))
		--: returns()
		if is_finished then return end
		is_finished = true
		-- Silence doesn't need a mixer.
		if has_returned then callback(result) else early_result = result end
	end
	mix({ options = options, operation_sequence = operation_sequence, on_error = finish }, request.sound, request.samples_per_second, request.channels, request.first_sample, request.sample_count, function(samples) finish(results.success(samples)) end)
	has_returned = true
	local result = early_result
	if result then return results.deliver_later(options.event_loop, callback, result) end
	return operation_sequence.operation
end

-- Returns a source that mixes the sound when it is read.
function M.create_sound_source(options, sound, samples_per_second, channels)
	--: is(options, MixingOptions)
	--: is(sound, SoundComposition)
	--: is(samples_per_second, Number)
	--: is(channels, Number)
	--: returns(sounds.SoundSource)
	return { channels = channels, samples_per_second = samples_per_second, duration_seconds = sounds.get_duration_seconds(sound), read_samples = function(sample_range, callback)
		return M.mix_sound(options, { sound = sound, samples_per_second = samples_per_second, channels = channels, first_sample = sample_range.first_sample, sample_count = sample_range.sample_count }, callback)
	end }
end

-- Returns a mixer that uses the first one that supports a step.
function M.create_combined_mixer(event_loop, mixers)
	--: is(event_loop, results.EventLoop)
	--: is(mixers, List(StepMixer))
	--: returns(StepMixer)
	local names, max_error = {}, 0
	--: is(names, List(String))
	for i, mixer in ipairs(mixers) do
		names[i] = mixer.name
		max_error = max(max_error, mixer.max_error)
	end
	local function find_unsupported_reason(step)
		--: is(step, MixingStep)
		--: returns(Optional(String))
		local reasons = {} --: is(reasons, List(String))
		for i, mixer in ipairs(mixers) do
			local reason = mixer.find_unsupported_reason(step)
			if not reason then return nil end
			reasons[i] = mixer.name .. ": " .. reason
		end
		return #reasons > 0 and table.concat(reasons, "; ") or "there is no mixer"
	end
	return { name = table.concat(names, " or "), max_error = max_error, find_unsupported_reason = find_unsupported_reason, mix_step = function(step, callback)
		for _, mixer in ipairs(mixers) do if not mixer.find_unsupported_reason(step) then return mixer.mix_step(step, callback) end end
		return results.deliver_later(event_loop, callback, results.failed(find_unsupported_reason(step) or "nobody can do it"))
	end }
end

M.StepMixer = StepMixer
M.audio_mixing_interface_function_effects = {
	[StepMixer.mix_step] = { changes_nothing_observable = true },
}
--: is(M.audio_mixing_interface_function_effects, Map(InterfaceMember, results.InterfaceFunctionEffects))

return M
