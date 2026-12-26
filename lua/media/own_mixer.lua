-- Mixes in Lua, on this program's own processor, a few milliseconds at a time.
--
--   own_mixer(tools, memory) -> a Mixer (media.mixing), which can do every step
local memories = require("bind.memory")
local mixing = require("media.mixing")
local results = require("results")
local sounds = require("media.sounds")
local stretch = require("film.stretch")
local values = require("media.values")

local floor, max, min, sin = math.floor, math.max, math.min, math.sin

--: local Samples = sounds.Samples
--: Pause = Function({}, {})

local SLICE_MS = 4
-- After so many samples it looks at the clock.
local ROW = 4096
-- The kernel of the resampler: how many crossings of 0 it has on each side, how many places are known between two, where it begins to fall (as a share of
-- half the slower rate), and the shape of Kaiser's window. Those of Kaiser's formula for 80 dB, with the fall from 0.9 to 1.
local CROSSINGS, PLACES, FALL, SHAPE = 48, 512, 0.95, 8

return function(tools, memory)
	--: is(tools, results.Tools)
	--: is(memory, memories.Memory)
	local kernel = nil
	--: is(kernel, Optional(memories.Doubles))
	-- The modified Bessel function of order 0, by its series.
	local function bessel(x)
		local sum, term, n = 1, 1, 1
		while term > 1e-14 * sum do
			term = term * (x / 2 / n) ^ 2
			sum, n = sum + term, n + 1
		end
		return sum
	end
	--: is_function(bessel, { Number }, { Number })
	local function kernel_of()
		local known = kernel
		if known then return known end
		local size = CROSSINGS * PLACES
		local all = memory.Doubles(size + 2)
		for i = 0, size do
			local x = i / PLACES
			all:set(i, (x == 0 and 1 or sin(math.pi * x) / (math.pi * x)) * bessel(SHAPE * math.sqrt(1 - (x / CROSSINGS) ^ 2)) / bessel(SHAPE))
		end
		kernel = all
		return all
	end
	--: is_function(kernel_of, {}, { memories.Doubles })

	local function resampled(step, pause)
		--: is(step, mixing.ResampledStep)
		--: is(pause, Pause)
		local old, channels, all = step.samples, step.samples.channels, kernel_of()
		local out, from = mixing.new(memory, step.samples_per_second, channels, step.count), old.values
		-- Where the kernel is 0 for the first time, in old samples.
		local wide = max(1, step.step) / FALL
		local reach = CROSSINGS * wide
		local sums = {} --: is(sums, List(Number))
		for n = 0, step.count - 1 do
			local middle = step.from + n * step.step
			for channel = 1, channels do sums[channel] = 0 end
			for i = max(0, math.ceil(middle - reach)), min(old.count - 1, floor(middle + reach)) do
				local place = math.abs(i - middle) / wide * PLACES
				local at = floor(place)
				local a = all:get(at)
				local weight = (a + (all:get(at + 1) - a) * (place - at)) / wide
				for channel = 1, channels do sums[channel] = (sums[channel] or 0) + weight * from:get(i * channels + channel - 1) end
			end
			for channel = 1, channels do out.values:set(n * channels + channel - 1, sums[channel] or 0) end
			if n % 64 == 0 then pause() end
		end
		return out
	end
	--: is_function(resampled, { mixing.ResampledStep, Pause }, { Samples })

	local function filtered(step, pause)
		--: is(step, mixing.FilteredStep)
		--: is(pause, Pause)
		local old = step.samples
		local channels, out = old.channels, mixing.new(memory, old.samples_per_second, old.channels, old.count)
		-- Bristow-Johnson, "Cookbook formulae for audio equalizer biquad filter coefficients", with Q = 1/sqrt(2): Butterworth's.
		local angle = 2 * math.pi * step.hz / old.samples_per_second
		local cos, alpha = math.cos(angle), sin(angle) / math.sqrt(2)
		local side = (step.kept == "lower" and 1 - cos or 1 + cos) / 2 / (1 + alpha)
		local middle = step.kept == "lower" and 2 * side or -2 * side
		local a1, a2 = -2 * cos / (1 + alpha), (1 - alpha) / (1 + alpha)
		for channel = 0, channels - 1 do
			local x1, x2, y1, y2 = 0, 0, 0, 0
			for n = 0, old.count - 1 do
				local x = old.values:get(n * channels + channel)
				local y = side * x + middle * x1 + side * x2 - a1 * y1 - a2 * y2
				-- Numbers this small would be 30 times as slow.
				if y < 1e-30 and y > -1e-30 then y = 0 end
				x1, x2, y1, y2 = x, x1, y, y1
				out.values:set(n * channels + channel, y)
				if n % ROW == 0 then pause() end
			end
		end
		return out
	end
	--: is_function(filtered, { mixing.FilteredStep, Pause }, { Samples })

	local function calculate(step, pause)
		--: is(step, mixing.Step)
		--: is(pause, Pause)
		if step.is == "resampled" then return resampled(step, pause)
		elseif step.is == "filtered" then return filtered(step, pause)
		elseif step.is == "tone" then
			local out, turn = mixing.new(memory, step.samples_per_second, 1, step.count), step.hz / step.samples_per_second
			for n = 0, step.count - 1 do
				-- Only what is after the point matters, and stays exact for hours.
				local turns = (step.first + n) * turn
				out.values:set(n, sin(2 * math.pi * (turns - floor(turns))))
				if n % ROW == 0 then pause() end
			end
			return out
		elseif step.is == "noise" then
			local out, state = mixing.new(memory, step.samples_per_second, 1, step.count), step.seed % 2147483646 + 1
			-- Park and Miller, "Random number generators: good ones are hard to find", 1988: no number is larger than 2^53.
			local function next_one()
				state = state * 48271 % 2147483647
				return state / 2147483647
			end
			for _ = 1, 10 do next_one() end
			for n = 0, step.count - 1, 2 do
				-- Box and Muller, 1958: two at a time.
				local far, angle = math.sqrt(-2 * math.log(next_one())) * step.standard_deviation, 2 * math.pi * next_one()
				out.values:set(n, far * math.cos(angle))
				if n + 1 < step.count then out.values:set(n + 1, far * sin(angle)) end
				if n % ROW == 0 then pause() end
			end
			return out
		elseif step.is == "louder" then
			local old = step.samples
			local out = mixing.new(memory, old.samples_per_second, old.channels, old.count)
			for n = 0, old.count - 1 do
				local times = values.at(step.times, (step.first + n) / old.samples_per_second)
				for at = n * old.channels, (n + 1) * old.channels - 1 do out.values:set(at, times * old.values:get(at)) end
				if n % ROW == 0 then pause() end
			end
			return out
		elseif step.is == "mixed" then
			local first = step.all[1]
			if not first then error("there is nothing to mix", 0) end
			local out = mixing.new(memory, first.samples_per_second, first.channels, first.count)
			for _, one in ipairs(step.all) do
				for at = 0, first.count * first.channels - 1 do
					out.values:set(at, out.values:get(at) + one.values:get(at))
					if at % ROW == 0 then pause() end
				end
			end
			return out
		elseif step.is == "rearranged" then
			local old = step.samples
			local out = mixing.new(memory, old.samples_per_second, #step.channels, old.count)
			for channel, row in ipairs(step.channels) do
				for n = 0, old.count - 1 do
					local sum = 0
					for from, much in ipairs(row) do sum = sum + much * old.values:get(n * old.channels + from - 1) end
					out.values:set(n * out.channels + channel - 1, sum)
					if n % ROW == 0 then pause() end
				end
			end
			return out
		else
			local old = step.samples
			local out = mixing.new(memory, old.samples_per_second, old.channels, step.count)
			local get = stretch(memory, old.samples_per_second, old.channels, step.speed, function(from, count)
				-- What is wanted from beyond the end is silence.
				return mixing.cut(memory, old, from, count).values
			end)
			for n = 0, step.count - 1, ROW do
				local count = min(ROW, step.count - n)
				local piece = get(n, count)
				if piece then out.values:copy(n * old.channels, piece, 0, count * old.channels) end
				pause()
			end
			return out
		end
	end
	--: is_function(calculate, { mixing.Step, Pause }, { Samples })

	return { name = "our own", most_off = 1e-6, why_not = function() return nil end, mix = function(step, told)
		local made, is_stopped = nil, false
		--: is(made, Optional(Samples))
		local go_on = in_pieces(function(pause) made = calculate(step, pause) end)
		local function slice()
			if is_stopped then return told({ is = "stopped" }) end
			local until_ms, is_done = tools.now_ms() + SLICE_MS, false
			local ran, why = attempt(function()
				repeat is_done = go_on() until is_done or tools.now_ms() >= until_ms
				return true
			end)
			if not ran then return told(results.failed(why or "it can't be calculated")) end
			if not is_done then return tools.wake(slice, tools.now_ms()) end
			local samples = made
			if samples then told(results.done(samples)) else told(results.failed("nothing was mixed")) end
		end
		--: is_function(slice, {}, {})
		tools.wake(slice, tools.now_ms())
		return { stop = function() is_stopped = true end }
	end }
end
