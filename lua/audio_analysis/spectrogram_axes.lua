-- The axes of a spectrogram: how its height depends on the frequency, and which values to label. Used by windows and pages.
--
-- frequency_scale: "linear" and "mel" (O'Shaughnessy's formula) start at 0 Hz, "log" at MIN_LOG_FREQUENCY_HZ. All end at half of the sample rate.
local M = {}

local abs, ceil, floor, log, max, min = math.abs, math.ceil, math.floor, math.log, math.max, math.min

-- Bass starts at about this frequency.
local MIN_LOG_FREQUENCY_HZ = 40

local function mel_from_frequency(frequency_hz)
	--: is(frequency_hz, Number)
	--: returns(Number)
	return 2595 * log(1 + frequency_hz / 700) / log(10)
end

-- height: from 0 at the bottom of the spectrogram to 1 at the top.
function M.frequency_from_height(frequency_scale, samples_per_second, height)
	--: is(frequency_scale, String); is(samples_per_second, Number); is(height, Number)
	--: returns(Number)
	local highest_hz, lowest_hz = samples_per_second / 2, min(MIN_LOG_FREQUENCY_HZ, samples_per_second / 8)
	if frequency_scale == "linear" then return height * highest_hz end
	if frequency_scale == "mel" then return 700 * (10 ^ (height * mel_from_frequency(highest_hz) / 2595) - 1) end
	return lowest_hz * (highest_hz / lowest_hz) ^ height
end

-- Returns a negative height for frequencies below the spectrogram.
function M.height_from_frequency(frequency_scale, samples_per_second, frequency_hz)
	--: is(frequency_scale, String); is(samples_per_second, Number); is(frequency_hz, Number)
	--: returns(Number)
	local highest_hz, lowest_hz = samples_per_second / 2, min(MIN_LOG_FREQUENCY_HZ, samples_per_second / 8)
	if frequency_scale == "linear" then return frequency_hz / highest_hz end
	if frequency_scale == "mel" then return mel_from_frequency(frequency_hz) / mel_from_frequency(highest_hz) end
	return frequency_hz > 0 and log(frequency_hz / lowest_hz) / log(highest_hz / lowest_hz) or -1
end

-- Steps for list_multiples().
M.FREQUENCY_STEPS_HZ = { 20000, 10000, 5000, 2000, 1000, 500, 200, 100, 50, 20, 10, 5, 2, 1 } --: is(M.FREQUENCY_STEPS_HZ, List(Number))
M.TIME_STEPS_SECONDS = { 3600, 1800, 600, 300, 120, 60, 30, 10, 5, 2, 1, 0.5, 0.2, 0.1 } --: is(M.TIME_STEPS_SECONDS, List(Number))

-- Returns the values to label on a linear axis: the multiples of the smallest step that is at least min_distance.
-- steps: in descending order.
function M.list_multiples(steps, min_value, max_value, min_distance)
	--: is(steps, List(Number)); is(min_value, Number); is(max_value, Number); is(min_distance, Number)
	--: returns(List(Number))
	local chosen_step = steps[1] or 1
	for _, step in ipairs(steps) do if step >= min_distance then chosen_step = step end end
	local multiples = {} --: is(multiples, List(Number))
	for factor = ceil(min_value / chosen_step), floor(max_value / chosen_step) do multiples[#multiples + 1] = factor * chosen_step end
	return multiples
end

-- The digits of round numbers, the roundest first.
local DIGITS_BY_ROUNDNESS = { { 1 }, { 5 }, { 2 }, { 3, 4, 6, 8 }, { 1.5, 7, 9 } }
local MAX_POWER_OF_TEN = 4

-- Returns the values to label on an axis that isn't linear: round numbers whose positions are at least min_distance apart. Rounder numbers have priority and come first.
function M.list_round_numbers(min_value, max_value, position_from_value, min_distance)
	--: is(min_value, Number); is(max_value, Number); is(position_from_value, Function({ Number }, { Number })); is(min_distance, Number)
	--: returns(List(Number))
	local round_numbers, positions = {}, {} --: is(round_numbers, List(Number)); is(positions, List(Number))
	for _, digits in ipairs(DIGITS_BY_ROUNDNESS) do
		for power = MAX_POWER_OF_TEN, 0, -1 do
			for _, digit in ipairs(digits) do
				local value = digit * 10 ^ power
				if value >= min_value and value <= max_value then
					local position, is_free = position_from_value(value), true
					for _, other_position in ipairs(positions) do
						if abs(other_position - position) < min_distance then
							is_free = false
							break
						end
					end
					if is_free then round_numbers[#round_numbers + 1], positions[#positions + 1] = value, position end
				end
			end
		end
	end
	return round_numbers
end

-- Returns for example "500 Hz" or "16 kHz", with up to three significant digits.
function M.format_frequency(frequency_hz)
	--: is(frequency_hz, Number)
	--: returns(String)
	if frequency_hz < 999.5 then return ("%d Hz"):format(floor(frequency_hz + 0.5)) end
	-- string.format in pages only supports %d and %02d.
	local kilohertz = frequency_hz / 1000
	local parts_per_kilohertz = kilohertz >= 99.95 and 1 or kilohertz >= 9.995 and 10 or 100
	local rounded_parts = floor(kilohertz * parts_per_kilohertz + 0.5)
	local whole_kilohertz, remaining_parts = floor(rounded_parts / parts_per_kilohertz), rounded_parts % parts_per_kilohertz
	if remaining_parts == 0 then return ("%d kHz"):format(whole_kilohertz) end
	if parts_per_kilohertz == 10 or remaining_parts % 10 == 0 then return ("%d.%d kHz"):format(whole_kilohertz, parts_per_kilohertz == 10 and remaining_parts or remaining_parts / 10) end
	-- The compiler for pages only accepts %02d if the value is the remainder of a literal.
	return ("%d.%02d kHz"):format(whole_kilohertz, rounded_parts % 100)
end

-- Returns for example "1:30" or "1:02:03", or "1:30.5" with tenths of a second.
function M.format_time(seconds, has_tenths)
	--: is(seconds, Number); is(has_tenths, Boolean)
	--: returns(String)
	local parts_per_second = has_tenths and 10 or 1
	local rounded_seconds = floor(max(0, seconds) * parts_per_second + 0.5) / parts_per_second
	local whole_seconds = floor(rounded_seconds)
	local hours, minutes = floor(whole_seconds / 3600), floor(whole_seconds / 60) % 60
	local text = hours > 0 and ("%d:%02d:%02d"):format(hours, minutes, whole_seconds % 60) or ("%d:%02d"):format(minutes, whole_seconds % 60)
	return has_tenths and ("%s.%d"):format(text, floor((rounded_seconds - whole_seconds) * 10 + 0.5)) or text
end

return M
