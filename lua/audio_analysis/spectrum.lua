-- Measures how loud each frequency is in a short piece of sound.
local M = {}

local cos, floor, log, pi = math.cos, math.floor, math.log, math.pi

local MIN_DECIBELS = -120

-- Returns a function measure_spectrum(samples). It returns the decibels of sample_count / 2 frequencies. The first one is 0 Hz, and the distance between two is samples_per_second / sample_count. 0 dB is a sine at full scale, and MIN_DECIBELS is the
-- lowest value. Each call overwrites the list that the last call returned.
-- sample_count: how many samples each call gets, a power of two.
-- Applies a Hann window, because the cut edges of a piece would add frequencies of their own.
function M.create_spectrum_analyzer(sample_count)
	--: is(sample_count, Number)
	--: returns(Function({ List(Number) }, { List(Number) }))
	if sample_count < 2 or 2 ^ floor(log(sample_count) / log(2) + 0.5) ~= sample_count then error("a spectrum is of a power of two samples, not " .. sample_count) end
	local bin_count = sample_count / 2
	-- The tables of a radix-2 FFT. bit_reversed_indexes: where each sample goes.
	local window, cosines, sines, bit_reversed_indexes = {}, {}, {}, {} --: is(window, List(Number)); is(cosines, List(Number)); is(sines, List(Number)); is(bit_reversed_indexes, List(Number))
	local window_sum = 0
	for index = 1, sample_count do
		window[index] = 0.5 - 0.5 * cos(2 * pi * (index - 1) / (sample_count - 1))
		window_sum = window_sum + window[index]
		local remaining_bits, reversed_index, bit = index - 1, 0, bin_count
		while bit >= 1 do
			if remaining_bits % 2 == 1 then reversed_index = reversed_index + bit end
			remaining_bits, bit = floor(remaining_bits / 2), bit / 2
		end
		bit_reversed_indexes[index] = reversed_index + 1
	end
	for index = 1, bin_count do cosines[index], sines[index] = cos(2 * pi * (index - 1) / sample_count), -math.sin(2 * pi * (index - 1) / sample_count) end
	local real, imaginary, decibels = {}, {}, {} --: is(real, List(Number)); is(imaginary, List(Number)); is(decibels, List(Number))
	for index = 1, sample_count do real[index], imaginary[index] = 0, 0 end
	-- A sine with amplitude 1 has the magnitude window_sum / 2 in its bin.
	local amplitude_scale, decibels_per_log = 2 / window_sum, 10 / log(10)
	local min_power = 10 ^ (MIN_DECIBELS / 10)
	return function(samples)
		--: is(samples, List(Number))
		for index = 1, sample_count do real[bit_reversed_indexes[index] or index], imaginary[index] = (samples[index] or 0) * (window[index] or 0), 0 end
		local span = 1
		while span < sample_count do
			local twiddle_step = bin_count / span
			for block_start = 1, sample_count, span * 2 do
				local twiddle_index = 1
				for upper = block_start, block_start + span - 1 do
					local lower = upper + span
					local cosine, sine, lower_real, lower_imaginary = cosines[twiddle_index] or 1, sines[twiddle_index] or 0, real[lower] or 0, imaginary[lower] or 0
					local product_real, product_imaginary = lower_real * cosine - lower_imaginary * sine, lower_real * sine + lower_imaginary * cosine
					local upper_real, upper_imaginary = real[upper] or 0, imaginary[upper] or 0
					real[lower], imaginary[lower], real[upper], imaginary[upper] = upper_real - product_real, upper_imaginary - product_imaginary, upper_real + product_real, upper_imaginary + product_imaginary
					twiddle_index = twiddle_index + twiddle_step
				end
			end
			span = span * 2
		end
		for bin = 1, bin_count do
			local real_part, imaginary_part = real[bin] or 0, imaginary[bin] or 0
			local power = (real_part * real_part + imaginary_part * imaginary_part) * amplitude_scale * amplitude_scale
			decibels[bin] = power > min_power and decibels_per_log * log(power) or MIN_DECIBELS
		end
		return decibels
	end
end

return M
