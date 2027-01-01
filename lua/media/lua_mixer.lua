-- Mixes in Lua, in this process, in slices of a few milliseconds. Supports all steps.
local memories = require("bind.memory")
local audio_mixing = require("media.audio_mixing")
local results = require("results")
local sliced_computation = require("media.sliced_computation")
local sounds = require("media.sounds")
local create_time_stretcher = require("video.time_stretcher")
local animated_values = require("media.animated_values")

local floor, max, min, sin = math.floor, math.max, math.min, math.sin

--: local SoundSamples = sounds.SoundSamples

-- How many samples are calculated between two checks of the clock.
local SAMPLES_PER_SLICE = 4096
-- The resampling kernel: its zero crossings on each side, its table entries between two crossings, its cutoff as a share of the lower
-- Nyquist frequency, and the shape of the Kaiser window. The last two follow from Kaiser's formula for 80 dB of attenuation and a
-- transition from 0.9 to 1.
local KERNEL_ZERO_CROSSINGS, KERNEL_STEPS_PER_CROSSING, CUTOFF_SHARE, KAISER_BETA = 48, 512, 0.95, 8

return function(event_loop, memory)
	--: is(event_loop, results.EventLoop)
	--: is(memory, memories.Memory)
	--: returns(audio_mixing.StepMixer)
	local cached_kernel = nil
	--: is(cached_kernel, Optional(memories.Doubles))
	-- The modified Bessel function of the first kind and order 0, by its power series.
	local function calculate_bessel_i0(x)
		--: is(x, Number)
		--: returns(Number)
		local sum, term, term_number = 1, 1, 1
		while term > 1e-14 * sum do
			term = term * (x / 2 / term_number) ^ 2
			sum, term_number = sum + term, term_number + 1
		end
		return sum
	end
	local function get_kernel()
		--: returns(memories.Doubles)
		local known_kernel = cached_kernel
		if known_kernel then return known_kernel end
		local kernel_size = KERNEL_ZERO_CROSSINGS * KERNEL_STEPS_PER_CROSSING
		local values = memory.Doubles(kernel_size + 2)
		for input_sample = 0, kernel_size do
			local x = input_sample / KERNEL_STEPS_PER_CROSSING
			values:set(input_sample, (x == 0 and 1 or sin(math.pi * x) / (math.pi * x)) * calculate_bessel_i0(KAISER_BETA * math.sqrt(1 - (x / KERNEL_ZERO_CROSSINGS) ^ 2)) / calculate_bessel_i0(KAISER_BETA))
		end
		cached_kernel = values
		return values
	end

	local function resample(step, yield)
		--: is(step, audio_mixing.ResamplingStep)
		--: is(yield, Function({}, {}))
		--: returns(SoundSamples)
		local input, channels, kernel = step.samples, step.samples.channels, get_kernel()
		local result, input_values = audio_mixing.create_samples(memory, step.samples_per_second, channels, step.sample_count), input.interleaved_samples
		-- The position of the first zero crossing, in input samples.
		local crossing_width = max(1, step.input_increment) / CUTOFF_SHARE
		local kernel_radius = KERNEL_ZERO_CROSSINGS * crossing_width
		local sums = {} --: is(sums, List(Number))
		for sample = 0, step.sample_count - 1 do
			local input_position = step.input_start + sample * step.input_increment
			for channel = 1, channels do sums[channel] = 0 end
			for input_sample = max(0, math.ceil(input_position - kernel_radius)), min(input.sample_count - 1, floor(input_position + kernel_radius)) do
				local kernel_position = math.abs(input_sample - input_position) / crossing_width * KERNEL_STEPS_PER_CROSSING
				local kernel_index = floor(kernel_position)
				local kernel_value = kernel:get(kernel_index)
				local weight = (kernel_value + (kernel:get(kernel_index + 1) - kernel_value) * (kernel_position - kernel_index)) / crossing_width
				for channel = 1, channels do sums[channel] = (sums[channel] or 0) + weight * input_values:get(input_sample * channels + channel - 1) end
			end
			for channel = 1, channels do result.interleaved_samples:set(sample * channels + channel - 1, sums[channel] or 0) end
			if sample % 64 == 0 then yield() end
		end
		return result
	end

	local function filter(step, yield)
		--: is(step, audio_mixing.FilterStep)
		--: is(yield, Function({}, {}))
		--: returns(SoundSamples)
		local input = step.samples
		local channels, result = input.channels, audio_mixing.create_samples(memory, input.samples_per_second, input.channels, input.sample_count)
		-- Robert Bristow-Johnson, "Cookbook formulae for audio equalizer biquad filter coefficients", with Q = 1/sqrt(2) for a Butterworth
		-- filter.
		local angle = 2 * math.pi * step.cutoff_hz / input.samples_per_second
		local cos, alpha = math.cos(angle), sin(angle) / math.sqrt(2)
		local b0 = (step.filter_type == "low-pass" and 1 - cos or 1 + cos) / 2 / (1 + alpha)
		local b1 = step.filter_type == "low-pass" and 2 * b0 or -2 * b0
		local a1, a2 = -2 * cos / (1 + alpha), (1 - alpha) / (1 + alpha)
		for channel = 0, channels - 1 do
			local x1, x2, y1, y2 = 0, 0, 0, 0
			for sample = 0, input.sample_count - 1 do
				local x = input.interleaved_samples:get(sample * channels + channel)
				local y = b0 * x + b1 * x1 + b0 * x2 - a1 * y1 - a2 * y2
				-- Calculating with subnormal numbers would be 30 times as slow.
				if y < 1e-30 and y > -1e-30 then y = 0 end
				x1, x2, y1, y2 = x, x1, y, y1
				result.interleaved_samples:set(sample * channels + channel, y)
				if sample % SAMPLES_PER_SLICE == 0 then yield() end
			end
		end
		return result
	end

	local function calculate(step, yield)
		--: is(step, audio_mixing.MixingStep)
		--: is(yield, Function({}, {}))
		--: returns(SoundSamples)
		if step.discriminator == "resampled" then return resample(step, yield)
		elseif step.discriminator == "filtered" then return filter(step, yield)
		elseif step.discriminator == "tone" then
			local result, cycles_per_sample = audio_mixing.create_samples(memory, step.samples_per_second, 1, step.sample_count), step.frequency_hz / step.samples_per_second
			for sample = 0, step.sample_count - 1 do
				-- Only the fractional part matters. It stays exact for hours.
				local cycles = (step.first_sample + sample) * cycles_per_sample
				result.interleaved_samples:set(sample, sin(2 * math.pi * (cycles - floor(cycles))))
				if sample % SAMPLES_PER_SLICE == 0 then yield() end
			end
			return result
		elseif step.discriminator == "noise" then
			local result, state = audio_mixing.create_samples(memory, step.samples_per_second, 1, step.sample_count), step.seed % 2147483646 + 1
			-- Park and Miller, "Random number generators: good ones are hard to find", 1988. All products are below 2^53, so they're exact.
			local function get_next_random()
				state = state * 48271 % 2147483647
				return state / 2147483647
			end
			for _ = 1, 10 do get_next_random() end
			for sample = 0, step.sample_count - 1, 2 do
				-- The Box-Muller transform, which creates two numbers at a time.
				local radius, angle = math.sqrt(-2 * math.log(get_next_random())) * step.standard_deviation, 2 * math.pi * get_next_random()
				result.interleaved_samples:set(sample, radius * math.cos(angle))
				if sample + 1 < step.sample_count then result.interleaved_samples:set(sample + 1, radius * sin(angle)) end
				if sample % SAMPLES_PER_SLICE == 0 then yield() end
			end
			return result
		elseif step.discriminator == "amplified" then
			local input = step.samples
			local result = audio_mixing.create_samples(memory, input.samples_per_second, input.channels, input.sample_count)
			for sample = 0, input.sample_count - 1 do
				local gain = animated_values.evaluate_at(step.gain, (step.first_sample + sample) / input.samples_per_second)
				for value_index = sample * input.channels, (sample + 1) * input.channels - 1 do result.interleaved_samples:set(value_index, gain * input.interleaved_samples:get(value_index)) end
				if sample % SAMPLES_PER_SLICE == 0 then yield() end
			end
			return result
		elseif step.discriminator == "mixed" then
			local first_input = step.inputs[1]
			if not first_input then error("there is nothing to mix", 0) end
			local result = audio_mixing.create_samples(memory, first_input.samples_per_second, first_input.channels, first_input.sample_count)
			for _, input in ipairs(step.inputs) do
				for value_index = 0, first_input.sample_count * first_input.channels - 1 do
					result.interleaved_samples:set(value_index, result.interleaved_samples:get(value_index) + input.interleaved_samples:get(value_index))
					if value_index % SAMPLES_PER_SLICE == 0 then yield() end
				end
			end
			return result
		elseif step.discriminator == "channels mapped" then
			local input = step.samples
			local result = audio_mixing.create_samples(memory, input.samples_per_second, #step.channel_gains, input.sample_count)
			for channel, input_gains in ipairs(step.channel_gains) do
				for sample = 0, input.sample_count - 1 do
					local sum = 0
					for input_channel, gain in ipairs(input_gains) do sum = sum + gain * input.interleaved_samples:get(sample * input.channels + input_channel - 1) end
					result.interleaved_samples:set(sample * result.channels + channel - 1, sum)
					if sample % SAMPLES_PER_SLICE == 0 then yield() end
				end
			end
			return result
		else
			local input = step.samples
			local result = audio_mixing.create_samples(memory, input.samples_per_second, input.channels, step.sample_count)
			local get_stretched = create_time_stretcher(memory, input.samples_per_second, input.channels, step.speed, function(first_input_sample, input_count)
				-- Pads the input with silence after its end.
				return audio_mixing.slice_samples(memory, input, first_input_sample, input_count).interleaved_samples
			end)
			for first_sample = 0, step.sample_count - 1, SAMPLES_PER_SLICE do
				local sample_count = min(SAMPLES_PER_SLICE, step.sample_count - first_sample)
				local samples = get_stretched(first_sample, sample_count)
				if samples then result.interleaved_samples:copy(first_sample * input.channels, samples, 0, sample_count * input.channels) end
				yield()
			end
			return result
		end
	end

	return { name = "our own", max_error = 1e-6, find_unsupported_reason = function() return nil end, mix_step = function(step, callback) return sliced_computation.run_in_slices(event_loop, function(yield) return calculate(step, yield) end, callback) end }
end
