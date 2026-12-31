-- The mixers: the same tests for each implementation of audio_mixing.StepMixer. What is meant is calculated here; docs/making.md says why it is that.
local mixing = require("media.audio_mixing")
local neighbors = require("pdog_tests.neighbors")
local results = require("results")
local sounds = require("media.sounds")
local support = ...
local memory = support.memory

local sin, pi = math.sin, math.pi

local IMPLS, CHECKS = {}, {}
function IMPLS.of_our_own(world) return require("media.lua_mixer")(world.tools, memory) end
local RATE = 48000
-- A given sound whose sample n in each channel is at(n / rate, channel), channel from 1.
local function given(world, rate, channels, seconds, at)
	return { discriminator = "source", source = { channels = channels, samples_per_second = rate, duration_seconds = seconds, read_samples = function(stretch, told)
		local from, count = stretch.first_sample, stretch.sample_count
		assert(from >= 0 and from % 1 == 0 and count % 1 == 0, "a source is asked for what it can't have")
		local out = mixing.create_samples(memory, rate, channels, count)
		for n = 0, count - 1 do
			for channel = 1, channels do if (from + n) / rate < seconds then out.interleaved_samples:set(n * channels + channel - 1, at((from + n) / rate, channel)) end end
		end
		return results.deliver_later(world.tools, told, results.success(out))
	end } }
end
local function mix(world, mixer, sound, from, count, channels, rate)
	rate = rate or RATE
	return world.value(function(told) return mixing.mix_sound({ event_loop = world.tools, memory = memory, mixer = mixer }, { sound = sound, samples_per_second = rate, channels = channels or 1, first_sample = from * rate, sample_count = count }, told) end)
end
local function compare(world, mixer, name, sound, options, at)
	local count, channels, rate = options.count or 6000, options.channels or 1, options.rate or RATE
	local samples = mix(world, mixer, sound, options.from or 0, count, channels, rate)
	support.eq(samples.sample_count, count)
	local most, where = 0, 0
	for n = 0, count - 1 do
		for channel = 1, channels do
			local off = math.abs(samples.interleaved_samples:get(n * channels + channel - 1) - at((options.from or 0) + n / rate, channel))
			if off > most then most, where = off, n end
		end
	end
	-- Floats of 32 bits are 6e-8 off, beside 1.
	local limit = (options.most or mixer.max_error) + 1e-7
	if most > limit then error(("%s: %s is %.8f off at sample %d, and may be %.8f"):format(name, mixer.name, most, where, limit), 2) end
	return samples
end
local function tone(hz) return { discriminator = "tone", frequency_hz = hz } end

function CHECKS.made_from_nothing(world, mixer)
	compare(world, mixer, "a tone", tone(440), {}, function(t) return sin(2 * pi * 440 * t) end)
	compare(world, mixer, "a tone after an hour", tone(440), { from = 3600.5, channels = 2 }, function(t) return sin(2 * pi * ((440 * t) % 1)) end)
	compare(world, mixer, "silence", { discriminator = "silence" }, {}, function() return 0 end)
	local noise = { discriminator = "noise", seed = 4, standard_deviation = 0.1 }
	local one = mix(world, mixer, noise, 0, 70000)
	-- A piece of it is the same as that piece, across the border of what is made at once.
	local part = mix(world, mixer, noise, 65000 / RATE, 1000)
	for n = 0, 999 do support.eq(part.interleaved_samples:get(n), one.interleaved_samples:get(65000 + n)) end
	local other = mix(world, mixer, { discriminator = "noise", seed = 5, standard_deviation = 0.1 }, 0, 70000)
	local sum, squares, beside, both = 0, 0, 0, 0
	for n = 0, 69999 do
		local value = one.interleaved_samples:get(n)
		sum, squares, both = sum + value, squares + value * value, both + value * other.interleaved_samples:get(n)
		if n > 0 then beside = beside + value * one.interleaved_samples:get(n - 1) end
	end
	-- Four standard deviations of what each of these is for as many numbers that are independent.
	local root = math.sqrt(70000)
	assert(math.abs(sum / 70000) < 4 * 0.1 / root, "the mean")
	assert(math.abs(squares / 70000 - 0.01) < 4 * 0.01 * math.sqrt(2) / root, "the deviation")
	assert(math.abs(beside / 70000) < 4 * 0.01 / root, "each with the next")
	assert(math.abs(both / 70000) < 4 * 0.01 / root, "two seeds")
end

function CHECKS.louder_and_together(world, mixer)
	local stereo = given(world, RATE, 2, 10, function(t, channel) return channel == 1 and sin(300 * t) or 0.5 * sin(700 * t) end)
	compare(world, mixer, "half", { discriminator = "amplified", input = stereo, gain = 0.5 }, { channels = 2 }, function(t, channel) return channel == 1 and 0.5 * sin(300 * t) or 0.25 * sin(700 * t) end)
	compare(world, mixer, "its mean", stereo, {}, function(t) return 0.5 * sin(300 * t) + 0.25 * sin(700 * t) end)
	local fade = { discriminator = "keyframes", keyframes = { { at_seconds = 0.02, value = 0, interpolation = "smoothstep" }, { at_seconds = 0.05, value = 1, interpolation = "hold" }, { at_seconds = 0.08, value = -0.5, interpolation = "linear" }, { at_seconds = 0.1, value = 2, interpolation = "linear" } } }
	compare(world, mixer, "a fade", { discriminator = "amplified", input = tone(100), gain = fade }, { from = 0.01 }, function(t)
		-- Which side of a jump a sample is on depends on the last bit of its time.
		local s = (t - 0.02) / 0.03
		local times = t < 0.02 and 0 or t < 0.05 and s * s * (3 - 2 * s) or t < 0.08 - 1e-9 and 1 or t < 0.1 and -0.5 + 2.5 * (t - 0.08) / 0.02 or 2
		return times * sin(2 * pi * 100 * t)
	end)
	-- Nothing is made quieter or cut off, and a short one is followed by silence.
	local short = given(world, RATE, 1, 0.05, function() return 0.9 end)
	compare(world, mixer, "added up", { discriminator = "mixed", inputs = { tone(200), short, stereo } }, { channels = 2 }, function(t, channel)
		return sin(2 * pi * 200 * t) + (t < 0.05 - 1e-9 and 0.9 or 0) + (channel == 1 and sin(300 * t) or 0.5 * sin(700 * t))
	end)
	compare(world, mixer, "exchanged", { discriminator = "channels mapped", input = stereo, channel_gains = { { 0, 1 }, { 1, 0 }, { 0.5, -0.5 } } }, { channels = 3 }, function(t, channel)
		local a, b = sin(300 * t), 0.5 * sin(700 * t)
		return channel == 1 and b or channel == 2 and a or 0.5 * a - 0.5 * b
	end)
end

function CHECKS.in_order(world, mixer)
	local ramp = given(world, RATE, 1, 1, function(t) return t end)
	local sequence = { discriminator = "sequence", parts = { { input = ramp, duration_seconds = 0.03 }, { input = { discriminator = "retimed", input = ramp, start_seconds = 0.5, speed = 1 }, duration_seconds = 0.04 }, { input = { discriminator = "retimed", input = ramp, start_seconds = 0.3, speed = -1 }, duration_seconds = nil } } }
	local function at(t)
		if t < 0.03 - 1e-9 then return t elseif t < 0.07 - 1e-9 then return t - 0.03 + 0.5 end
		return t - 0.07 <= 0.3 + 1e-9 and 0.3 - (t - 0.07) or 0
	end
	-- The last begins with what is at its 0.3 s and runs back to its beginning.
	support.eq(sounds.get_duration_seconds(sequence), 0.03 + 0.04 + 0.3)
	compare(world, mixer, "one after the other", sequence, { count = 20000 }, at)
	compare(world, mixer, "from the middle", sequence, { from = 0.05, count = 3000 }, at)
	local changed = sounds.replace_between(ramp, { discriminator = "amplified", input = ramp, gain = 0 }, 0.01, 0.02)
	compare(world, mixer, "only then", changed, {}, function(t) return (t < 0.01 - 1e-9 or t >= 0.02 - 1e-9) and t or 0 end)
	-- Both shares squared are 1 together, up to the straight lines between the points.
	local one = given(world, RATE, 1, 1, function() return 1 end)
	compare(world, mixer, "a crossfade", sounds.create_crossfade(one, 0.1, { discriminator = "silence" }, 0.05), { most = 1e-4 }, function(t) return t < 0.05 and 1 or t < 0.1 and math.cos((t - 0.05) / 0.05 * pi / 2) or 0 end)
	compare(world, mixer, "the other side of it", sounds.create_crossfade({ discriminator = "silence" }, 0.1, one, 0.05), { most = 1e-4 }, function(t) return t < 0.05 and 0 or t < 0.1 and sin((t - 0.05) / 0.05 * pi / 2) or 1 end)
end

-- How strong this frequency is, by correlation with it over a whole number of its waves.
local function strength(samples, hz, from, count)
	local a, b = 0, 0
	for n = from, from + count - 1 do
		local window = 1 - math.cos(2 * pi * (n - from) / count)
		local value, angle = samples.interleaved_samples:get(n) * window, 2 * pi * ((hz * n / samples.samples_per_second) % 1)
		a, b = a + value * math.cos(angle), b + value * sin(angle)
	end
	return 2 * math.sqrt(a * a + b * b) / count
end

function CHECKS.filtering(world, mixer)
	-- Butterworth's own curve, bent by the bilinear transform: 1 / sqrt(1 + (tan(pi f / rate) / tan(pi hz / rate))^4).
	for _, kept in ipairs({ "low-pass", "high-pass" }) do
		for _, hz in ipairs({ 100, 1000, 3000, 15000 }) do
			local samples = mix(world, mixer, { discriminator = "filtered", input = tone(hz), filter_type = kept, cutoff_hz = 1000 }, 1, 9600)
			local far = (math.tan(pi * hz / RATE) / math.tan(pi * 1000 / RATE)) ^ (kept == "low-pass" and 4 or -4)
			local wanted = 1 / math.sqrt(1 + far)
			local got = strength(samples, hz, 0, 9600)
			assert(math.abs(got - wanted) < 1e-5, ("%s at 1000 Hz, at %d Hz: %.6f, not %.6f"):format(kept, hz, got, wanted))
		end
	end
	-- It begins with silence, sample by sample as the equations say, and is the same in pieces.
	local step = { discriminator = "filtered", input = given(world, RATE, 2, 1, function(_, channel) return channel == 1 and 1 or -0.5 end), filter_type = "low-pass", cutoff_hz = 500 }
	local angle = 2 * pi * 500 / RATE
	local alpha, cos = sin(angle) / math.sqrt(2), math.cos(angle)
	local b = (1 - cos) / 2 / (1 + alpha)
	local all, x1, x2, y1, y2 = {}, 0, 0, 0, 0
	for n = 0, 5999 do
		local y = b * (1 + 2 * x1 + x2) + (2 * cos * y1 - (1 - alpha) * y2) / (1 + alpha)
		all[n], x1, x2, y1, y2 = y, 1, x1, y, y1
	end
	local function at(t, channel) return all[math.floor(t * RATE + 0.5)] * (channel == 1 and 1 or -0.5) end
	compare(world, mixer, "from the beginning", step, { channels = 2 }, at)
	compare(world, mixer, "from later on", step, { from = 0.05, count = 3000, channels = 2 }, at)
end

function CHECKS.other_rates(world, mixer)
	for _, rates in ipairs({ { 44100, 48000 }, { 48000, 44100 }, { 48000, 8000 }, { 8000, 48000 } }) do
		local old, new = rates[1], rates[2]
		local half = math.min(old, new) / 2
		for _, share in ipairs({ 0.01, 0.5, 0.9, 1.0 }) do
			local hz = share * half
			local function wave(t) return sin(2 * pi * ((hz * t) % 1)) end
			local sound = given(world, old, 1, 10, wave)
			if share < 1 then
				-- As it is, in the same place.
				compare(world, mixer, ("%d Hz from %d to %d"):format(hz, old, new), sound, { from = 1, count = 3000, rate = new, most = 0.001 }, wave)
			elseif old > new then
				-- What the new rate can't have doesn't come back as something else.
				compare(world, mixer, ("nothing of %d Hz from %d to %d"):format(1.05 * hz, old, new), given(world, old, 1, 10, function(t) return sin(2 * pi * ((1.05 * hz * t) % 1)) end), { from = 1, count = 3000, rate = new, most = 0.001 }, function() return 0 end)
			end
		end
	end
	-- Faster, and so higher. This needs a place between two samples.
	local faster = { discriminator = "retimed", input = given(world, RATE, 1, 10, function(t) return sin(2 * pi * ((300 * t) % 1)) end), start_seconds = 0.70003, speed = 1.5 }
	local result = world.ask(function(told) return mixing.mix_sound({ event_loop = world.tools, memory = memory, mixer = mixer }, { sound = faster, samples_per_second = RATE, channels = 1, first_sample = 0, sample_count = 3000 }, told) end)
	if result.discriminator == "failed" then return assert(result.error_message:match("^FFmpeg can only resample"), result.error_message) end
	for n = 0, 2999 do assert(math.abs(result.value.interleaved_samples:get(n) - sin(2 * pi * ((300 * (0.70003 + 1.5 * n / RATE)) % 1))) < 0.001, "it's elsewhere") end
end

function CHECKS.stretching(world, mixer)
	-- 0.2 s of 400 Hz in each second.
	local beeps = given(world, RATE, 1, 40, function(t) return t % 1 < 0.2 and 0.5 * sin(2 * pi * 400 * t) or 0 end)
	for _, speed in ipairs({ 0.4, 0.8, 1.7 }) do
		local sound = { discriminator = "time-stretched", input = beeps, speed = speed }
		support.eq(sounds.get_duration_seconds(sound), 40 / speed)
		-- Across the border of what is stretched at once, at 10 s.
		local from = 8
		local samples = mix(world, mixer, sound, from, 4 * RATE)
		local size, wrong = 480, 0
		for at = 0, 4 * RATE - size, size do
			local loud = 0
			for n = at, at + size - 1 do loud = math.max(loud, math.abs(samples.interleaved_samples:get(n))) end
			local old = ((from + (at + size / 2) / RATE) * speed) % 1
			local is_beep = old < 0.2
			-- At most 0.05 s of the old ones beside where it should be.
			if (loud > 0.25) ~= is_beep and math.min(math.abs(old - 0.2), old, 1 - old) > 0.05 * math.max(1, speed) then wrong = wrong + 1 end
		end
		support.eq(wrong, 0, ("speed %s: pieces of 10 ms that are somewhere else"):format(speed))
		-- The pitch is the old one: strong at 400 Hz, and nearly nothing at what another speed would make of it.
		local begin = math.ceil(from * speed) / speed + 0.05 / speed
		local first = math.floor((begin - from) * RATE)
		local count = math.floor(0.1 / math.max(1, speed) * RATE)
		assert(strength(samples, 400, first, count) > 0.4 and strength(samples, 400 * speed, first, count) < 0.15, "another pitch")
	end
end

function CHECKS.what_makes_no_sense(world, mixer)
	for _, wrong in ipairs({ { discriminator = "tone", frequency_hz = 0 }, { discriminator = "sequence", parts = {} }, { discriminator = "sequence", parts = { { input = { discriminator = "silence" } }, { input = tone(3), duration_seconds = 1 } } }, { discriminator = "time-stretched", input = tone(5), speed = 0 }, { discriminator = "channels mapped", input = tone(5), channel_gains = { { 1, 1 } } },
		{ discriminator = "amplified", input = { discriminator = "amplified", input = tone(1), gain = 0 / 0 }, gain = 1 } }) do
		support.eq(world.ask(function(told) return mixing.mix_sound({ event_loop = world.tools, memory = memory, mixer = mixer }, { sound = wrong, samples_per_second = RATE, channels = 1, first_sample = 0, sample_count = 10 }, told) end).discriminator, "failed")
	end
	local running
	local result = world.ask(function(told)
		running = mixing.mix_sound({ event_loop = world.tools, memory = memory, mixer = mixer }, { sound = { discriminator = "filtered", input = { discriminator = "noise", seed = 1, standard_deviation = 1 }, filter_type = "low-pass", cutoff_hz = 100 }, samples_per_second = RATE, channels = 1, first_sample = 0, sample_count = 5000000 }, told)
		world.tools.schedule(function() running.cancel() end, world.tools.now_ms() + 20)
	end)
	support.eq(result.discriminator, "stopped", result.error_message)
end

return neighbors.each(support, neighbors.watched(IMPLS, require("media.audio_mixing_observer").StepMixer), CHECKS)
