-- The scales of a spectrogram's picture, and round values to label them with. Without anything of the computer's, so a page has it too.
--
-- scale: "linear" from 0 Hz, "log" from LOWEST Hz, "mel" from 0 Hz (O'Shaughnessy's formula, 2595 * log10(1 + f / 700)); all up to rate / 2.
--
--   scales.frequency(scale, rate, height) -> Hz: what is shown at this height of the picture, 0 at its bottom and 1 at its top. scales.height(scale, rate, hz):
--     the other way round; below 0 for what is below the picture
--   scales.even(steps, from, to, gap) -> the values to label between `from` and `to` on a scale with even steps: the multiples of the smallest of `steps` that
--     is at least `gap`. FREQUENCIES (Hz), TIMES (seconds): round steps, from the largest
--   scales.rounds(from, to, place, gap) -> the same on a scale whose steps aren't even: numbers with one digit that counts (or 15), the rounder ones first,
--     as long as place(value) is at least `gap` from that of all there are
--   scales.hertz(hz) -> "16 kHz", "500 Hz", with three digits that count. scales.clock(seconds, tenths) -> "1:30", "1:02:03", with tenths: "1:30.5"
local M = {}

local abs, ceil, floor, log, max, min = math.abs, math.ceil, math.floor, math.log, math.max, math.min

-- Where the logarithmic scale begins (Hz): what bass begins at.
local LOWEST = 40
M.LOWEST = LOWEST

local function mel(hz) return 2595 * log(1 + hz / 700) / log(10) end
--: is_function(mel, { Number }, { Number })

function M.frequency(scale, rate, height)
	--: is(scale, String); is(rate, Number); is(height, Number)
	local top, lowest = rate / 2, min(LOWEST, rate / 8)
	if scale == "linear" then return height * top end
	if scale == "mel" then return 700 * (10 ^ (height * mel(top) / 2595) - 1) end
	return lowest * (top / lowest) ^ height
end
--: is_function(M.frequency, { String, Number, Number }, { Number })

function M.height(scale, rate, hz)
	--: is(scale, String); is(rate, Number); is(hz, Number)
	local top, lowest = rate / 2, min(LOWEST, rate / 8)
	if scale == "linear" then return hz / top end
	if scale == "mel" then return mel(hz) / mel(top) end
	return hz > 0 and log(hz / lowest) / log(top / lowest) or -1
end
--: is_function(M.height, { String, Number, Number }, { Number })

M.FREQUENCIES = { 20000, 10000, 5000, 2000, 1000, 500, 200, 100, 50, 20, 10, 5, 2, 1 } --: is(M.FREQUENCIES, List(Number))
M.TIMES = { 3600, 1800, 600, 300, 120, 60, 30, 10, 5, 2, 1, 0.5, 0.2, 0.1 } --: is(M.TIMES, List(Number))
function M.even(steps, from, to, gap)
	--: is(steps, List(Number)); is(from, Number); is(to, Number); is(gap, Number)
	local step = steps[1] or 1
	for _, one in ipairs(steps) do if one >= gap then step = one end end
	local values = {} --: is(values, List(Number))
	for n = ceil(from / step), floor(to / step) do values[#values + 1] = n * step end
	return values
end
--: is_function(M.even, { List(Number), Number, Number, Number }, { List(Number) })

-- The digits of round numbers, the rounder first.
local DIGITS = { { 1 }, { 5 }, { 2 }, { 3, 4, 6, 8 }, { 1.5, 7, 9 } }

function M.rounds(from, to, place, gap)
	--: is(from, Number); is(to, Number); is(place, Function({ Number }, { Number })); is(gap, Number)
	local values, places = {}, {} --: is(values, List(Number)); is(places, List(Number))
	for _, digits in ipairs(DIGITS) do
		for power = 4, 0, -1 do
			for _, digit in ipairs(digits) do
				local value = digit * 10 ^ power
				if value >= from and value <= to then
					local at, is_free = place(value), true
					for _, other in ipairs(places) do
						if abs(other - at) < gap then
							is_free = false
							break
						end
					end
					if is_free then values[#values + 1], places[#places + 1] = value, at end
				end
			end
		end
	end
	return values
end
--: is_function(M.rounds, { Number, Number, Function({ Number }, { Number }), Number }, { List(Number) })

function M.hertz(hz)
	--: is(hz, Number)
	if hz < 999.5 then return ("%d Hz"):format(floor(hz + 0.5)) end
	-- Only %d and %02d are there in a page.
	local thousands = hz / 1000
	local by = thousands >= 99.95 and 1 or thousands >= 9.995 and 10 or 100
	local all = floor(thousands * by + 0.5)
	local whole, rest = floor(all / by), all % by
	if rest == 0 then return ("%d kHz"):format(whole) end
	if by == 10 or rest % 10 == 0 then return ("%d.%d kHz"):format(whole, by == 10 and rest or rest / 10) end
	return ("%d.%02d kHz"):format(whole, all % 100)
end
--: is_function(M.hertz, { Number }, { String })

function M.clock(seconds, tenths)
	--: is(seconds, Number); is(tenths, Boolean)
	local all = floor(max(0, seconds) * (tenths and 10 or 1) + 0.5) / (tenths and 10 or 1)
	local whole = floor(all)
	local hours, minutes = floor(whole / 3600), floor(whole / 60) % 60
	local text = hours > 0 and ("%d:%02d:%02d"):format(hours, minutes, whole % 60) or ("%d:%02d"):format(minutes, whole % 60)
	return tenths and ("%s.%d"):format(text, floor((all - whole) * 10 + 0.5)) or text
end
--: is_function(M.clock, { Number, Boolean }, { String })

return M
