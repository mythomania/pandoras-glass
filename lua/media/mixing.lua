-- Makes samples of a Sound (media.sounds), one step after the other, each by whichever mixer is wanted for it. docs/making.md says what each means.
--
--   mixing.mix({ tools, memory, mixer }, wanted, told) -> a Running; told gets Samples (media.sounds). wanted: { sound, samples_per_second, channels, first, count }: sample n of
--     what comes out is at (first + n) / samples_per_second seconds. Taken in pieces, it's the same as at once
--   mixing.source(options, sound, samples_per_second, channels) -> a SoundSource, which mixes what is read
--   mixing.with_channels(memory, samples, channels) -> Samples: one channel goes to all, several become their mean
--   mixing.first_of(tools, mixers) -> a Mixer: for each step the first that can do it
--
--   Mixer: what carries out single steps.
--     name: for people. most_off: how far a sample can be from what is meant, for sounds up to 1. Not for "noise", "resampled" and "stretched"
--     why_not(step) -> why it can't do that, or nil. It does nothing
--     mix(step, told): Samples
--   Step:
--     "tone": sample n is sin(2 pi hz (first + n) / samples_per_second). "noise": count samples, the same ones for the same seed and count
--     "louder": times is taken at (first + n) / samples_per_second. "mixed": the sum of all; they have the same count and channels
--     "filtered": it was silent before its first sample. "rearranged": channels[new][old]
--     "resampled": new sample n is what is at from + n * step of the old ones, a whole number or not. What is lower than 0.9 times half of the smaller rate is there within 0.001; what is
--       higher than half of it isn't, within 0.001. Beyond the old ones it's silent
--     "stretched": count samples of the same pitch, from the beginning. There are at least 0.2 s more old ones than that takes
local memories = require("bind.memory")
local results = require("results")
local sounds = require("media.sounds")
local values = require("media.values")

local ceil, floor, max, min = math.ceil, math.floor, math.max, math.min

local M = {}

--: local Samples = sounds.Samples
--: local Sound = sounds.Sound
--: ToneStep = { is = "tone", samples_per_second = Number, first = Number, count = Number, hz = Number }
--: NoiseStep = { is = "noise", samples_per_second = Number, count = Number, seed = Number, standard_deviation = Number }
--: LouderStep = { is = "louder", samples = Samples, first = Number, times = values.Value }
--: MixedStep = { is = "mixed", all = List(Samples) }
--: FilteredStep = { is = "filtered", samples = Samples, kept = sounds.Kept, hz = Number }
--: RearrangedStep = { is = "rearranged", samples = Samples, channels = List(List(Number)) }
--: ResampledStep = { is = "resampled", samples = Samples, samples_per_second = Number, count = Number, from = Number, step = Number }
--: StretchedStep = { is = "stretched", samples = Samples, speed = Number, count = Number }
--: Step = OneOf(ToneStep, NoiseStep, LouderStep, MixedStep, FilteredStep, RearrangedStep, ResampledStep, StretchedStep)
--: Mixer = { name = String, most_off = Number, why_not = Function({ Step }, { Optional(String) }), mix = results.ReadOnly(Function({ Step, results.Told(Samples) }, { results.Running })) }
--: local Wanted = { sound = Sound, samples_per_second = Number, channels = Number, first = Number, count = Number }
--: local Options = { tools = results.Tools, memory = memories.Memory, mixer = Mixer }
--: local Job = { options = Options, steps = results.Steps, fail = Function({ results.Trouble }, {}) }

-- 6 minutes of 48000 Hz with 4 channels.
local MOST = 2 ^ 26
-- A place in samples that is a whole number but for rounding.
local NEARLY = 1e-6
-- Noise is made in pieces of so many samples, so that a time has the same whatever part is wanted.
local PIECE = 65536
-- What is stretched is made in pieces of this length, which begin independently of what is wanted, and overlap (seconds).
local STRETCHED, OVERLAP, MORE = 10, 0.05, 0.25
-- How long a filter is heard after its sound has ended, times hz: the ringing goes down by e^(-4.4) in each 1/hz, and to 1e-9 here.
local RINGING = 4.7
-- The old samples that a resampler may look at on each side, for one of the slower rate.
local AROUND = 96

function M.new(memory, samples_per_second, channels, count)
	--: is(memory, memories.Memory)
	--: is(samples_per_second, Number)
	--: is(channels, Number)
	--: is(count, Number)
	return { samples_per_second = samples_per_second, channels = channels, count = count, values = memory.Floats(max(1, channels * count)) }
end
--: is_function(M.new, { memories.Memory, Number, Number, Number }, { Samples })

function M.cut(memory, samples, from, count)
	--: is(memory, memories.Memory)
	--: is(samples, Samples)
	--: is(from, Number)
	--: is(count, Number)
	local out = M.new(memory, samples.samples_per_second, samples.channels, count)
	local first, last = max(0, -from), min(count, samples.count - from)
	if last > first then out.values:copy(first * samples.channels, samples.values, (from + first) * samples.channels, (last - first) * samples.channels) end
	return out
end
--: is_function(M.cut, { memories.Memory, Samples, Number, Number }, { Samples })

-- With as many channels as wanted: one goes to all, several become their mean.
function M.with_channels(memory, samples, channels)
	--: is(memory, memories.Memory)
	--: is(samples, Samples)
	--: is(channels, Number)
	local old = samples.channels
	if old == channels then return samples end
	local out, own = M.new(memory, samples.samples_per_second, channels, samples.count), samples.values
	for n = 0, samples.count - 1 do
		local value = 0
		for channel = 0, old - 1 do value = value + own:get(n * old + channel) end
		for channel = 0, channels - 1 do out.values:set(n * channels + channel, value / old) end
	end
	return out
end
--: is_function(M.with_channels, { memories.Memory, Samples, Number }, { Samples })

local function carry_out(job, step, next_)
	--: is(job, Job)
	--: is(step, Step)
	--: is(next_, Function({ Samples }, {}))
	local why = job.options.mixer.why_not(step)
	if why then return job.fail(results.failed(why)) end
	job.steps.now(job.options.mixer.mix(step, function(result)
		if result.is ~= "done" then return job.fail(result) end
		next_(result.value)
	end))
end
--: is_function(carry_out, { Job, Step, Function({ Samples }, {}) }, {})

local mix

local function mixed(job, all, samples_per_second, channels, first, count, next_)
	--: is(job, Job)
	--: is(all, List(Sound))
	--: is(samples_per_second, Number)
	--: is(channels, Number)
	--: is(first, Number)
	--: is(count, Number)
	--: is(next_, Function({ Samples }, {}))
	local list = {} --: is(list, List(Samples))
	local function next_one()
		local sound = all[#list + 1]
		if not sound then return carry_out(job, { is = "mixed", all = list }, next_) end
		mix(job, sound, samples_per_second, channels, first, count, function(samples)
			list[#list + 1] = samples
			next_one()
		end)
	end
	--: is_function(next_one, {}, {})
	next_one()
end
--: is_function(mixed, { Job, List(Sound), Number, Number, Number, Number, Function({ Samples }, {}) }, {})

local function largest_common(a, b)
	while b > 0 do a, b = b, a % b end
	return a
end
--: is_function(largest_common, { Number, Number }, { Number })

local function read(job, source, samples_per_second, first, count, next_)
	--: is(job, Job)
	--: is(source, sounds.SoundSource)
	--: is(samples_per_second, Number)
	--: is(first, Number)
	--: is(count, Number)
	--: is(next_, Function({ Samples }, {}))
	local memory, own = job.options.memory, source.samples_per_second
	local function get(from, many, go_on)
		--: is(from, Number)
		--: is(many, Number)
		--: is(go_on, Function({ Samples }, {}))
		-- Sources only know what is after their beginning.
		local lead = min(many, max(0, -from))
		if lead == many then return go_on(M.new(memory, own, source.channels, many)) end
		job.steps.now(source.read({ first = from + lead, count = many - lead }, function(result)
			if result.is ~= "done" then return job.fail(result) end
			go_on(lead == 0 and result.value.count == many and result.value or M.cut(memory, result.value, -lead, many))
		end))
	end
	--: is_function(get, { Number, Number, Function({ Samples }, {}) }, {})
	local whole = floor(first + 0.5)
	if own == samples_per_second and math.abs(first - whole) < NEARLY then return get(whole, count, next_) end
	local step, begin = own / samples_per_second, first
	local around = ceil(AROUND * max(1, step))
	-- With whole rates, both have a sample at the same time again and again. Beginning at such a one, programs can do it that have no other place to begin.
	if own % 1 == 0 and samples_per_second % 1 == 0 and math.abs(first - whole) < NEARLY then
		local common = largest_common(own, samples_per_second)
		begin = floor(whole * common / samples_per_second) * samples_per_second / common
		around = ceil(around * common / own) * own / common
	end
	local all = floor(first - begin + 0.5) + count
	local old = floor(begin * step + NEARLY)
	get(old - around, ceil(all * step) + 2 * around + 1, function(samples)
		local from = begin * step - old + around
		carry_out(job, { is = "resampled", samples = samples, samples_per_second = samples_per_second, count = all, from = math.abs(from - floor(from + 0.5)) < NEARLY and floor(from + 0.5) or from, step = step }, function(new)
			next_(all == count and new or M.cut(memory, new, all - count, count))
		end)
	end)
end
--: is_function(read, { Job, sounds.SoundSource, Number, Number, Number, Function({ Samples }, {}) }, {})

local function noise(job, sound, samples_per_second, first, count, next_)
	--: is(job, Job)
	--: is(sound, sounds.Noise)
	--: is(samples_per_second, Number)
	--: is(first, Number)
	--: is(count, Number)
	--: is(next_, Function({ Samples }, {}))
	local out, at = M.new(job.options.memory, samples_per_second, 1, count), 0
	local begin = floor(first + 0.5)
	local function next_piece()
		if at >= count then return next_(out) end
		local number = floor((begin + at) / PIECE)
		local from = begin + at - number * PIECE
		carry_out(job, { is = "noise", samples_per_second = samples_per_second, count = PIECE, seed = (sound.seed * 7919 + number) % 2147483647, standard_deviation = sound.standard_deviation }, function(piece)
			local many = min(count - at, PIECE - from)
			out.values:copy(at, piece.values, from, many)
			at = at + many
			next_piece()
		end)
	end
	--: is_function(next_piece, {}, {})
	next_piece()
end
--: is_function(noise, { Job, sounds.Noise, Number, Number, Number, Function({ Samples }, {}) }, {})

local function stretched(job, sound, samples_per_second, channels, first, count, next_)
	--: is(job, Job)
	--: is(sound, sounds.Stretched)
	--: is(samples_per_second, Number)
	--: is(channels, Number)
	--: is(first, Number)
	--: is(count, Number)
	--: is(next_, Function({ Samples }, {}))
	local out, speed = M.new(job.options.memory, samples_per_second, channels, count), sound.speed
	local long, overlap, rest = floor(STRETCHED * samples_per_second), floor(OVERLAP * samples_per_second), first - floor(first)
	local begin = floor(first)
	local number = max(0, floor((begin - overlap) / long))
	local function next_piece()
		local start = number * long
		if start >= begin + count then return next_(out) end
		local many = long + overlap
		mix(job, sound.sound, samples_per_second, channels, (start + rest) * speed, ceil((many + MORE * samples_per_second) * speed + MORE * samples_per_second), function(samples)
			carry_out(job, { is = "stretched", samples = samples, speed = speed, count = many }, function(piece)
				for n = max(0, begin - start), min(many, begin + count - start) - 1 do
					-- One fades out while the next fades in.
					local share = n >= long and 1 - (n - long) / overlap or n < overlap and number > 0 and n / overlap or 1
					for channel = 0, channels - 1 do
						local at = (start + n - begin) * channels + channel
						out.values:set(at, out.values:get(at) + share * piece.values:get(n * channels + channel))
					end
				end
				number = number + 1
				next_piece()
			end)
		end)
	end
	--: is_function(next_piece, {}, {})
	next_piece()
end
--: is_function(stretched, { Job, sounds.Stretched, Number, Number, Number, Number, Function({ Samples }, {}) }, {})

local function sequence(job, sound, samples_per_second, channels, first, count, next_)
	--: is(job, Job)
	--: is(sound, sounds.Sequence)
	--: is(samples_per_second, Number)
	--: is(channels, Number)
	--: is(first, Number)
	--: is(count, Number)
	--: is(next_, Function({ Samples }, {}))
	local out, start, i = M.new(job.options.memory, samples_per_second, channels, count), 0, 0
	local function next_part()
		i = i + 1
		local part = sound.parts[i]
		if not part then return next_(out) end
		local from, seconds = start, part.seconds or sounds.seconds_of(part.sound)
		start = seconds and start + seconds or math.huge
		-- A sample is part of what is heard at its time.
		local low, high = max(0, ceil(from * samples_per_second - first - NEARLY)), min(count, ceil(start * samples_per_second - first - NEARLY))
		if high <= low then return next_part() end
		mix(job, part.sound, samples_per_second, channels, first + low - from * samples_per_second, high - low, function(samples)
			out.values:copy(low * channels, samples.values, 0, (high - low) * channels)
			next_part()
		end)
	end
	--: is_function(next_part, {}, {})
	next_part()
end
--: is_function(sequence, { Job, sounds.Sequence, Number, Number, Number, Number, Function({ Samples }, {}) }, {})

function mix(job, sound, samples_per_second, channels, first, count, next_)
	--: is(job, Job)
	--: is(sound, Sound)
	--: is(samples_per_second, Number)
	--: is(channels, Number)
	--: is(first, Number)
	--: is(count, Number)
	--: is(next_, Function({ Samples }, {}))
	local memory, own = job.options.memory, sounds.channels_of(sound)
	-- There is nothing before the beginning.
	if first < -NEARLY then
		local lead = min(count, ceil(-first - NEARLY))
		if lead == count then return next_(M.new(memory, samples_per_second, channels, count)) end
		return mix(job, sound, samples_per_second, channels, first + lead, count - lead, function(samples) next_(M.cut(memory, samples, -lead, count)) end)
	end
	local function finish(samples) next_(M.with_channels(memory, samples, channels)) end
	--: is_function(finish, { Samples }, {})
	if sound.is == "given" then return read(job, sound.source, samples_per_second, first, count, finish)
	elseif sound.is == "silence" then return next_(M.new(memory, samples_per_second, channels, count))
	elseif sound.is == "tone" then return carry_out(job, { is = "tone", samples_per_second = samples_per_second, first = first, count = count, hz = sound.hz }, finish)
	elseif sound.is == "noise" then return noise(job, sound, samples_per_second, first, count, finish)
	elseif sound.is == "louder" then
		local times = sound.times
		if times == 1 then return mix(job, sound.sound, samples_per_second, channels, first, count, next_) end
		return mix(job, sound.sound, samples_per_second, own, first, count, function(samples) carry_out(job, { is = "louder", samples = samples, first = first, times = times }, finish) end)
	elseif sound.is == "mixed" then
		if #sound.sounds == 0 then return next_(M.new(memory, samples_per_second, channels, count)) end
		return mixed(job, sound.sounds, samples_per_second, own, first, count, finish)
	elseif sound.is == "filtered" then
		-- Nothing is above half of the rate anyway.
		if sound.hz >= samples_per_second / 2 then
			if sound.kept == "higher" then return next_(M.new(memory, samples_per_second, channels, count)) end
			return mix(job, sound.sound, samples_per_second, channels, first, count, next_)
		end
		local before = ceil(RINGING / sound.hz * samples_per_second)
		return mix(job, sound.sound, samples_per_second, own, first - before, count + before, function(samples)
			carry_out(job, { is = "filtered", samples = samples, kept = sound.kept, hz = sound.hz }, function(new) finish(M.cut(memory, new, before, count)) end)
		end)
	elseif sound.is == "rearranged" then
		return mix(job, sound.sound, samples_per_second, sounds.channels_of(sound.sound), first, count, function(samples) carry_out(job, { is = "rearranged", samples = samples, channels = sound.channels }, finish) end)
	elseif sound.is == "in time" then
		-- Faster is the same samples with more time between them.
		local speed = sound.speed or 1
		local rate = samples_per_second / math.abs(speed)
		if speed > 0 then
			return mix(job, sound.sound, rate, own, sound.from_seconds * rate + first, count, function(samples) finish({ samples_per_second = samples_per_second, channels = own, count = count, values = samples.values }) end)
		end
		return mix(job, sound.sound, rate, own, sound.from_seconds * rate - first - (count - 1), count, function(samples)
			local out = M.new(memory, samples_per_second, own, count)
			for n = 0, count - 1 do out.values:copy(n * own, samples.values, (count - 1 - n) * own, own) end
			finish(out)
		end)
	elseif sound.is == "stretched" then
		if sound.speed == 1 then return mix(job, sound.sound, samples_per_second, channels, first, count, next_) end
		return stretched(job, sound, samples_per_second, own, first, count, finish)
	else return sequence(job, sound, samples_per_second, channels, first, count, next_) end
end
--: is_function(mix, { Job, Sound, Number, Number, Number, Number, Function({ Samples }, {}) }, {})

function M.mix(options, wanted, told)
	--: is(options, Options)
	--: is(wanted, Wanted)
	--: is(told, results.Told(Samples))
	local steps, problem = results.steps(), sounds.problem_of(wanted.sound)
	if not (wanted.samples_per_second > 0 and wanted.channels >= 1 and wanted.channels % 1 == 0 and wanted.count >= 0 and wanted.count % 1 == 0) then problem = "samples need a rate, a channel and a whole number of them" end
	if wanted.count * wanted.channels > MOST then problem = "this is too long to be mixed at once" end
	if problem then return results.later(options.tools, told, results.failed(problem)) end
	local is_over, is_back, early = false, false, nil
	--: is(early, Optional(results.Result(Samples)))
	local function tell(result)
		--: is(result, results.Result(Samples))
		if is_over then return end
		is_over = true
		-- Silence needs nobody's help.
		if is_back then told(result) else early = result end
	end
	--: is_function(tell, { results.Result(Samples) }, {})
	mix({ options = options, steps = steps, fail = tell }, wanted.sound, wanted.samples_per_second, wanted.channels, wanted.first, wanted.count, function(samples) tell(results.done(samples)) end)
	is_back = true
	local result = early
	if result then return results.later(options.tools, told, result) end
	return steps.running
end
--: is_function(M.mix, { Options, Wanted, results.Told(Samples) }, { results.Running })

-- Any Sound as something that has samples, for what doesn't want to know how it's made.
function M.source(options, sound, samples_per_second, channels)
	--: is(options, Options)
	--: is(sound, Sound)
	--: is(samples_per_second, Number)
	--: is(channels, Number)
	return { channels = channels, samples_per_second = samples_per_second, seconds = sounds.seconds_of(sound), read = function(stretch, told)
		return M.mix(options, { sound = sound, samples_per_second = samples_per_second, channels = channels, first = stretch.first, count = stretch.count }, told)
	end }
end
--: is_function(M.source, { Options, Sound, Number, Number }, { sounds.SoundSource })

function M.first_of(tools, mixers)
	--: is(tools, results.Tools)
	--: is(mixers, List(Mixer))
	local names, most_off = {}, 0
	--: is(names, List(String))
	for i, one in ipairs(mixers) do
		names[i] = one.name
		most_off = max(most_off, one.most_off)
	end
	local function why_not(step)
		--: is(step, Step)
		local reasons = {} --: is(reasons, List(String))
		for i, one in ipairs(mixers) do
			local why = one.why_not(step)
			if not why then return nil end
			reasons[i] = one.name .. ": " .. why
		end
		return #reasons > 0 and table.concat(reasons, "; ") or "there is no mixer"
	end
	--: is_function(why_not, { Step }, { Optional(String) })
	return { name = table.concat(names, " or "), most_off = most_off, why_not = why_not, mix = function(step, told)
		for _, one in ipairs(mixers) do if not one.why_not(step) then return one.mix(step, told) end end
		return results.later(tools, told, results.failed(why_not(step) or "nobody can do it"))
	end }
end
--: is_function(M.first_of, { results.Tools, List(Mixer) }, { Mixer })

return M
