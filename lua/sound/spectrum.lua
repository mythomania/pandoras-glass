-- The spectrum of a short piece of sound. sound.bars makes what is shown of it.
--
--   spectrum.new(size) -> measure: size: a power of two, how many samples are looked at.
--     measure(wave) -> decibels: wave: `size` samples from -1 to 1, the last one the newest. decibels: size / 2 values, the i-th for the
--       frequency (i - 1) * rate / size; 0 is a sine as loud as possible. The same list each time. A Hann window, as a piece that is cut out hard has frequencies of its own.
local M = {}

local cos, floor, log, max, min, pi = math.cos, math.floor, math.log, math.max, math.min, math.pi

function M.new(size)
	--: is(size, Number)
	if size < 2 or 2 ^ floor(log(size) / log(2) + 0.5) ~= size then error("a spectrum is of a power of two samples, not " .. size) end
	local half = size / 2
	-- window, and the turns of the unit circle; swapped: the place of each sample when the bits of its index are reversed.
	local window, cosines, sines, swapped = {}, {}, {}, {} --: is(window, List(Number)); is(cosines, List(Number)); is(sines, List(Number)); is(swapped, List(Number))
	local sum = 0
	for i = 1, size do
		window[i] = 0.5 - 0.5 * cos(2 * pi * (i - 1) / (size - 1))
		sum = sum + window[i]
		local n, reversed, bit = i - 1, 0, half
		while bit >= 1 do
			if n % 2 == 1 then reversed = reversed + bit end
			n, bit = floor(n / 2), bit / 2
		end
		swapped[i] = reversed + 1
	end
	for k = 1, half do cosines[k], sines[k] = cos(2 * pi * (k - 1) / size), -math.sin(2 * pi * (k - 1) / size) end
	local re, im, decibels = {}, {}, {} --: is(re, List(Number)); is(im, List(Number)); is(decibels, List(Number))
	for i = 1, size do re[i], im[i] = 0, 0 end
	-- A sine of amplitude 1 has the magnitude sum / 2 in its bin.
	local scale, to_decibels = 2 / sum, 10 / log(10)
	return function(wave)
		--: is(wave, List(Number))
		for i = 1, size do re[swapped[i] or i], im[i] = (wave[i] or 0) * (window[i] or 0), 0 end
		local span = 1
		while span < size do
			local step = half / span
			for start = 1, size, span * 2 do
				local k = 1
				for a = start, start + span - 1 do
					local b = a + span
					local c, s, br, bi = cosines[k] or 1, sines[k] or 0, re[b] or 0, im[b] or 0
					local tr, ti = br * c - bi * s, br * s + bi * c
					local ar, ai = re[a] or 0, im[a] or 0
					re[b], im[b], re[a], im[a] = ar - tr, ai - ti, ar + tr, ai + ti
					k = k + step
				end
			end
			span = span * 2
		end
		for i = 1, half do
			local r, j = re[i] or 0, im[i] or 0
			local power = (r * r + j * j) * scale * scale
			decibels[i] = power > 1e-12 and to_decibels * log(power) or -120
		end
		return decibels
	end
end
--: is_function(M.new, { Number }, { Function({ List(Number) }, { List(Number) }) })

return M
