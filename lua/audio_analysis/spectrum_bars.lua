-- Turns a spectrum into bars for display. The bars fall slowly, and a mark above each bar holds its peak. Used by windows and pages.
local M = {}

local floor, log, max, min = math.floor, math.log, math.max, math.min

-- Bass starts at about 40 Hz, and little is audible above 16 kHz.
local MIN_FREQUENCY_HZ, MAX_FREQUENCY_HZ = 40, 16000
-- A bar is 0 at this level, and 1 at 0 dB.
local BAR_MIN_DECIBELS = -72
-- For bins that are missing.
local SILENCE_DECIBELS = -120

-- All levels are from 0 to 1.
-- update_levels(new_levels, elapsed_ms, fall_ms, peak_hold_ms): elapsed_ms: since the last update. fall_ms: how long a bar takes to fall from 1 to 0. peak_hold_ms: how long a peak stays before it falls at the same speed. If new_levels is empty,
-- the bars fall to 0.
--: FallingBars = {
--:   get_levels = Function({}, { List(Number) }),
--:   get_peaks = Function({}, { List(Number) }),
--:   update_levels = Function({ List(Number), Number, Number, Number }, {}),
--: }

-- Without the constant factor of the mel scale, which cancels out here.
local function mel_from_frequency(frequency_hz)
	--: is(frequency_hz, Number)
	--: returns(Number)
	return log(1 + frequency_hz / 700)
end

-- Returns the level of each bar, from the lowest frequency to the highest. Each bar shows the loudest frequency in its range.
-- decibels: of evenly spaced frequencies from 0 to half of samples_per_second, as from audio_analysis.spectrum or a browser's AnalyserNode. 0 dB is a sine at full scale.
-- frequency_scale: "log" or "mel".
function M.levels_from_spectrum(decibels, samples_per_second, bar_count, frequency_scale)
	--: is(decibels, List(Number)); is(samples_per_second, Number); is(bar_count, Number); is(frequency_scale, String)
	--: returns(List(Number))
	local levels = {} --: is(levels, List(Number))
	local bin_count = #decibels
	local lowest_hz, highest_hz = MIN_FREQUENCY_HZ, min(MAX_FREQUENCY_HZ, samples_per_second / 2)
	local bin_width_hz = samples_per_second / 2 / max(1, bin_count)
	local bar_start_hz = lowest_hz
	for bar_index = 1, bar_count do
		local bar_end_hz = lowest_hz * (highest_hz / lowest_hz) ^ (bar_index / bar_count)
		if frequency_scale == "mel" then
			local lowest_mel, highest_mel = mel_from_frequency(lowest_hz), mel_from_frequency(highest_hz)
			bar_end_hz = 700 * (math.exp(lowest_mel + (highest_mel - lowest_mel) * bar_index / bar_count) - 1)
		end
		local first_bin = floor(bar_start_hz / bin_width_hz + 0.5) + 1
		local max_decibels = SILENCE_DECIBELS
		for bin = max(1, first_bin), min(bin_count, max(first_bin, floor(bar_end_hz / bin_width_hz + 0.5))) do max_decibels = max(max_decibels, decibels[bin] or SILENCE_DECIBELS) end
		levels[#levels + 1] = max(0, min(1, 1 - max_decibels / BAR_MIN_DECIBELS))
		bar_start_hz = bar_end_hz
	end
	return levels
end

function M.create_falling_bars()
	--: returns(FallingBars)
	local levels, peaks, peak_ages_ms = {}, {}, {} --: is(levels, List(Number)); is(peaks, List(Number)); is(peak_ages_ms, List(Number))
	local falling_bars = { get_levels = function() return levels end, get_peaks = function() return peaks end, update_levels = function(new_levels, elapsed_ms, fall_ms, peak_hold_ms)
		local fallen_distance = fall_ms > 0 and elapsed_ms / fall_ms or 1
		local next_levels, next_peaks, next_peak_ages_ms = {}, {}, {} --: is(next_levels, List(Number)); is(next_peaks, List(Number)); is(next_peak_ages_ms, List(Number))
		for index = 1, #new_levels > 0 and #new_levels or #levels do
			local level, peak, peak_age_ms = max(new_levels[index] or 0, (levels[index] or 0) - fallen_distance), peaks[index] or 0, (peak_ages_ms[index] or 0) + elapsed_ms
			if level >= peak then peak, peak_age_ms = level, 0 elseif peak_age_ms > peak_hold_ms then peak = max(level, peak - fallen_distance) end
			next_levels[index], next_peaks[index], next_peak_ages_ms[index] = level, peak, peak_age_ms
		end
		levels, peaks, peak_ages_ms = next_levels, next_peaks, next_peak_ages_ms
	end } --: is(falling_bars, FallingBars)
	return falling_bars
end

return M
