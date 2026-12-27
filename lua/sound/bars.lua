-- What a display of a spectrum shows: bars over frequency that fall slowly, with marks that hold the peaks. For a window and for a page.
--
--   bars.of(decibels, rate, count, scale) -> `count` levels from 0 to 1, from LOW Hz to HIGH Hz or as far as the rate allows; scale: "log" or "mel".
--     decibels: sound.spectrum's, or what a browser's AnalyserNode gives: the i-th of n is for the frequency (i - 1) * rate / 2 / n; 0 is a sine as loud as possible
--   bars.falling() -> Shown; Shown.take(levels, ms, fall_ms, hold_ms): after `ms` more; Shown.levels(), Shown.peaks(): what is drawn.
--     fall_ms: how long a bar takes from the top to nothing. hold_ms: how long a peak's mark stays before it falls
local M = {}

local floor, log, max, min = math.floor, math.log, math.max, math.min

-- The frequencies that are shown (Hz), and the level that counts as nothing (dB): music's bass begins at about 40 Hz, and little is heard above 16 kHz.
M.LOW, M.HIGH, M.QUIET = 40, 16000, -72

--: Shown = {
--:   levels = Function({}, { List(Number) }),
--:   peaks = Function({}, { List(Number) }),
--:   take = Function({ List(Number), Number, Number, Number }, {}),
--: }

local function mel(hz) return log(1 + hz / 700) end
--: is_function(mel, { Number }, { Number })

function M.of(decibels, rate, count, scale)
	--: is(decibels, List(Number)); is(rate, Number); is(count, Number); is(scale, String)
	local out = {} --: is(out, List(Number))
	local bins = #decibels
	local low, high = M.LOW, min(M.HIGH, rate / 2)
	local per_bin = rate / 2 / max(1, bins)
	local from = low
	for i = 1, count do
		local to = low * (high / low) ^ (i / count)
		if scale == "mel" then to = 700 * (math.exp(mel(low) + (mel(high) - mel(low)) * i / count) - 1) end
		local first = floor(from / per_bin + 0.5) + 1
		local most = -120
		for bin = max(1, first), min(bins, max(first, floor(to / per_bin + 0.5))) do most = max(most, decibels[bin] or -120) end
		out[#out + 1] = max(0, min(1, 1 - most / M.QUIET))
		from = to
	end
	return out
end
--: is_function(M.of, { List(Number), Number, Number, String }, { List(Number) })

function M.falling()
	local levels, peaks, held = {}, {}, {} --: is(levels, List(Number)); is(peaks, List(Number)); is(held, List(Number))
	local own = { levels = function() return levels end, peaks = function() return peaks end, take = function(new, ms, fall_ms, hold_ms)
		local fall = fall_ms > 0 and ms / fall_ms or 1
		local next_levels, next_peaks, next_held = {}, {}, {} --: is(next_levels, List(Number)); is(next_peaks, List(Number)); is(next_held, List(Number))
		for i = 1, #new > 0 and #new or #levels do
			local level, peak, waited = max(new[i] or 0, (levels[i] or 0) - fall), peaks[i] or 0, (held[i] or 0) + ms
			if level >= peak then peak, waited = level, 0 elseif waited > hold_ms then peak = max(level, peak - fall) end
			next_levels[#next_levels + 1], next_peaks[#next_peaks + 1], next_held[#next_held + 1] = level, peak, waited
		end
		levels, peaks, held = next_levels, next_peaks, next_held
	end } --: is(own, Shown)
	return own
end
--: is_function(M.falling, {}, { Shown })

return M
