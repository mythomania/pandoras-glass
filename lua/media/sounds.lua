-- Sounds as values: what is heard and what was done with it, down to what was given. Nothing is calculated here (media.mixing does it). docs/making.md
--
--   Sound: a pressure at every time from 0 seconds on, from -1 to 1, as it's usual; more isn't cut off until it's saved or played. Before 0 and after its end it's silent
--     "given": source: a SoundSource, something that has samples
--     "silence"; "tone": a sine that begins at 0; "noise": independent for each sample and normally distributed. They never end
--     "louder": times as loud; below 1 it's quieter, and a fade is a value that moves. sounds.of_decibels(-6) is about 0.5
--     "mixed": all of them at once, added up
--     "filtered": only what is lower or higher than about hz. A Butterworth filter of the second order through the bilinear transform, 3 dB down at hz
--     "in time": what is at 0 is what sound has at from_seconds. At another speed it's higher or lower, too; below 0 it's backwards
--     "stretched": speed times as fast, at the same pitch. How that sounds depends on who does it
--     "sequence": one after the other. Only the last may be without seconds: it goes on for ever
--     "rearranged": how much of each old channel is in each new one: channels[new][old]
--   A sound with one channel is heard from everywhere; one with several becomes the mean of them where one is wanted. There's nothing between 5 channels and 2: rearrange them.
--
--   SoundSource: channels, samples_per_second; seconds: how long it is, if that's known
--     read({ first, count }, told): Samples from that one on. Beyond its ends there's silence. told is called once, after read has returned
--   Samples: values: those of one moment beside each other. count: moments
--
--   sounds.seconds_of(sound) -> how long, or nil if it never ends or nobody knows. sounds.channels_of(sound) -> how many it has by itself
--   sounds.of_decibels(decibels) -> times. sounds.crossfaded(a, a_seconds, b, for_seconds) -> a until a_seconds, the last for_seconds of it while b already begins, equally loud together
--     if they have nothing in common (the squares of both shares are 1 together)
--   sounds.changed_only(from, to, from_seconds, to_seconds) -> from, but to in between
--   sounds.problem_of(sound) -> why it makes no sense, or nil
local memories = require("bind.memory")
local results = require("results")
local values = require("media.values")

local max, min = math.max, math.min

local M = {}

--: Samples = { samples_per_second = Number, channels = Number, count = Number, values = results.Content(memories.Floats) }
-- first: from 0 on
--: Stretch = { first = Number, count = Number }
--: SoundSource = { channels = Number, samples_per_second = Number, seconds = Optional(Number), read = results.ReadOnly(Function({ Stretch, results.Told(Samples) }, { results.Running })) }
--: Given = { is = "given", source = SoundSource }
--: Silence = { is = "silence" }
--: Tone = { is = "tone", hz = Number }
--: Noise = { is = "noise", seed = Number, standard_deviation = Number }
--: Louder = { is = "louder", sound = Sound, times = values.Value }
--: Mixed = { is = "mixed", sounds = List(Sound) }
--: Kept = OneOf("lower", "higher")
--: Filtered = { is = "filtered", sound = Sound, kept = Kept, hz = Number }
--: InTime = { is = "in time", sound = Sound, from_seconds = Number, speed = Optional(Number) }
--: Stretched = { is = "stretched", sound = Sound, speed = Number }
--: Part = { sound = Sound, seconds = Optional(Number) }
--: Sequence = { is = "sequence", parts = List(Part) }
--: Rearranged = { is = "rearranged", sound = Sound, channels = List(List(Number)) }
--: Sound = OneOf(Given, Silence, Tone, Noise, Louder, Mixed, Filtered, InTime, Stretched, Sequence, Rearranged)

function M.seconds_of(sound)
	--: is(sound, Sound)
	if sound.is == "given" then return sound.source.seconds
	elseif sound.is == "silence" or sound.is == "tone" or sound.is == "noise" then return nil
	elseif sound.is == "mixed" then
		local longest = 0
		for _, one in ipairs(sound.sounds) do
			local seconds = M.seconds_of(one)
			if not seconds then return nil end
			longest = max(longest, seconds)
		end
		return longest
	elseif sound.is == "sequence" then
		local sum = 0
		for _, part in ipairs(sound.parts) do
			local seconds = part.seconds or M.seconds_of(part.sound)
			if not seconds then return nil end
			sum = sum + seconds
		end
		return sum
	else
		local seconds = M.seconds_of(sound.sound)
		if sound.is == "in time" then
			local speed = sound.speed or 1
			if speed < 0 then return max(0, sound.from_seconds / -speed) end
			return seconds and max(0, (seconds - sound.from_seconds) / speed) or nil
		elseif sound.is == "stretched" then return seconds and seconds / sound.speed or nil
		else return seconds end
	end
end
--: is_function(M.seconds_of, { Sound }, { Optional(Number) })

function M.channels_of(sound)
	--: is(sound, Sound)
	if sound.is == "given" then return sound.source.channels
	elseif sound.is == "silence" or sound.is == "tone" or sound.is == "noise" then return 1
	elseif sound.is == "rearranged" then return #sound.channels
	elseif sound.is == "mixed" then
		local most = 1
		for _, one in ipairs(sound.sounds) do most = max(most, M.channels_of(one)) end
		return most
	elseif sound.is == "sequence" then
		local most = 1
		for _, part in ipairs(sound.parts) do most = max(most, M.channels_of(part.sound)) end
		return most
	else return M.channels_of(sound.sound) end
end
--: is_function(M.channels_of, { Sound }, { Number })

function M.of_decibels(decibels) return 10 ^ (decibels / 20) end
--: is_function(M.of_decibels, { Number }, { Number })

-- Straight lines between so many points of a sine are at most 0.0001 beside it.
local POINTS = 64

function M.crossfaded(a, a_seconds, b, for_seconds)
	--: is(a, Sound)
	--: is(a_seconds, Number)
	--: is(b, Sound)
	--: is(for_seconds, Number)
	local start, down, up = max(0, a_seconds - for_seconds), {}, {}
	--: is(down, List(values.Point))
	--: is(up, List(values.Point))
	local long = max(1e-9, min(for_seconds, a_seconds))
	for i = 0, POINTS do
		local share = i / POINTS
		down[i + 1] = { at_seconds = start + share * long, value = i == POINTS and 0 or math.cos(share * math.pi / 2), to_next = "straight" }
		up[i + 1] = { at_seconds = share * long, value = math.sin(share * math.pi / 2), to_next = "straight" }
	end
	local first = { is = "louder", sound = a, times = { is = "moving", points = down } } --: is(first, Louder)
	local second = { is = "louder", sound = b, times = { is = "moving", points = up } } --: is(second, Louder)
	return { is = "mixed", sounds = { first, { is = "sequence", parts = { { sound = { is = "silence" }, seconds = start }, { sound = second, seconds = nil } } } } }
end
--: is_function(M.crossfaded, { Sound, Number, Sound, Number }, { Sound })

function M.changed_only(from, to, from_seconds, to_seconds)
	--: is(from, Sound)
	--: is(to, Sound)
	--: is(from_seconds, Number)
	--: is(to_seconds, Number)
	return { is = "sequence", parts = { { sound = from, seconds = from_seconds }, { sound = { is = "in time", sound = to, from_seconds = from_seconds, speed = nil }, seconds = to_seconds - from_seconds },
		{ sound = { is = "in time", sound = from, from_seconds = to_seconds, speed = nil }, seconds = nil } } }
end
--: is_function(M.changed_only, { Sound, Sound, Number, Number }, { Sound })

local function is_number(value) return value == value and value ~= math.huge and value ~= -math.huge end
--: is_function(is_number, { Number }, { Boolean })

-- What the sounds in it have is found by themselves.
local function own_problem(sound)
	--: is(sound, Sound)
	if sound.is == "tone" then return not (is_number(sound.hz) and sound.hz > 0) and "a tone needs a frequency above 0" or nil
	elseif sound.is == "noise" then return not (is_number(sound.seed) and is_number(sound.standard_deviation) and sound.standard_deviation >= 0) and "noise needs a seed, and a deviation that isn't below 0" or nil
	elseif sound.is == "louder" then return values.problem_of(sound.times)
	elseif sound.is == "filtered" then return not (is_number(sound.hz) and sound.hz > 0) and "a filter needs a frequency above 0" or nil
	elseif sound.is == "in time" then
		local speed = sound.speed or 1
		return not (is_number(sound.from_seconds) and is_number(speed) and speed ~= 0) and "this needs a time, and a speed that isn't 0" or nil
	elseif sound.is == "stretched" then return not (is_number(sound.speed) and sound.speed > 0) and "it can only be stretched to a speed above 0" or nil
	elseif sound.is == "sequence" then
		if #sound.parts == 0 then return "a sequence needs a part" end
		for i, part in ipairs(sound.parts) do
			local seconds = part.seconds
			if seconds and not (is_number(seconds) and seconds >= 0) then return "a part can't be shorter than nothing" end
			if not seconds and i < #sound.parts and not M.seconds_of(part.sound) then return "only the last part can be without an end" end
		end
		return nil
	elseif sound.is == "rearranged" then
		local old = M.channels_of(sound.sound)
		if #sound.channels == 0 then return "a sound needs a channel" end
		for _, row in ipairs(sound.channels) do if #row ~= old then return ("each new channel needs a number for each of the %d old ones"):format(old) end end
		return nil
	else return nil end
end
--: is_function(own_problem, { Sound }, { Optional(String) })

function M.problem_of(sound)
	--: is(sound, Sound)
	local why = own_problem(sound)
	if why then return why end
	local inside = {} --: is(inside, List(Sound))
	if sound.is == "mixed" then inside = sound.sounds
	elseif sound.is == "sequence" then for i, part in ipairs(sound.parts) do inside[i] = part.sound end
	elseif sound.is == "given" or sound.is == "silence" or sound.is == "tone" or sound.is == "noise" then return nil
	else inside[1] = sound.sound end
	for _, one in ipairs(inside) do
		local problem = M.problem_of(one)
		if problem then return problem end
	end
	return nil
end
--: is_function(M.problem_of, { Sound }, { Optional(String) })

return M
