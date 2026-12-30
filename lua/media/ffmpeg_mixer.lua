-- Mixes with the program FFmpeg (docs/making.md), in floats.
--
--   ffmpeg_mixer(workshop, memory) -> a Mixer (media.audio_mixing). workshop: media.media_tool_sandbox's, with the program `ffmpeg`
--   It resamples only between whole rates, and beginning where both have a sample, as the program knows nothing else.
local ffmpeg = require("commands.made.ffmpeg")
local memories = require("bind.memory")
local mixing = require("media.audio_mixing")
local results = require("results")
local sounds = require("media.sounds")
local values = require("media.animated_values")
local workshops = require("media.media_tool_sandbox")

--: local Samples = sounds.Samples
--: Arguments = List(ffmpeg.OfFfmpeg)
--: Work = { inputs = List(Samples), filters = String, samples_per_second = Number, channels = Number, count = Number }

local command = ffmpeg.itself
-- Each point is a pair of parentheses in others, and FFmpeg's parser goes no deeper than 100.
local MOST_POINTS = 90
local MOST_CHANNELS = 64

local function number(value)
	--: is(value, Number)
	--: returns(String)
	return value < 0 and ("(%.17g)"):format(value) or ("%.17g"):format(value)
end

-- A value at the time that is in variable 0, as an expression.
local function written(value)
	--: is(value, values.Value)
	--: returns(String)
	if type(value) == "number" then return number(value) end
	local points, last = value.points, value.points[#value.points]
	local text = number(last and last.value or 0)
	for i = #points - 1, 1, -1 do
		local a, b = points[i], points[i + 1]
		if a and b then
			local share = ("((ld(0)-%s)/%s)"):format(number(a.at_seconds), number(b.at_seconds - a.at_seconds))
			if a.to_next == "smooth" then share = ("st(1,%s)*0+ld(1)*ld(1)*(3-2*ld(1))"):format(share) end
			text = ("if(lt(ld(0),%s),%s,%s)"):format(number(b.at_seconds), a.to_next == "held" and number(a.value) or ("%s+(%s)*(%s)"):format(number(a.value), number(b.value - a.value), share), text)
		end
	end
	local first = points[1]
	return first and ("if(lt(ld(0),%s),%s,%s)"):format(number(first.at_seconds), number(first.value), text) or text
end

return function(workshop, memory)
	--: is(workshop, workshops.Workshop)
	--: is(memory, memories.Memory)
	local none = {} --: is(none, List(Samples))
	local function whole(rate)
		--: is(rate, Number)
		--: returns(Boolean)
		return rate % 1 == 0
	end
	-- How many new samples there are before the first that is wanted, as it begins with the first old one.
	local function skipped(step)
		--: is(step, mixing.ResampledStep)
		--: returns(Number)
		return step.from * step.samples_per_second / step.samples.samples_per_second
	end

	local function why_not(step)
		--: is(step, mixing.Step)
		--: returns(Optional(String))
		if step.discriminator == "resampled" then
			if not (whole(step.samples.samples_per_second) and whole(step.samples_per_second) and whole(skipped(step))) then return "FFmpeg can only resample between whole rates, and from a sample on" end
			if step.samples.channels > MOST_CHANNELS then return "FFmpeg can't have so many channels" end
			return nil
		elseif step.discriminator == "stretched" then
			return (step.speed > 100 or step.speed < 0.25) and "FFmpeg can only stretch to speeds from 0.25 to 100" or nil
		elseif step.discriminator == "louder" then
			local times = step.times
			return type(times) ~= "number" and #times.points > MOST_POINTS and "FFmpeg can't read a value with so many points" or nil
		end
		return nil
	end

	-- FFmpeg only wants whole rates. For what doesn't resample, any one will do.
	local function rate_of(rate)
		--: is(rate, Number)
		--: returns(Number)
		return math.max(8000, math.floor(rate + 0.5))
	end
	local function through(samples, filters)
		--: is(samples, Samples)
		--: is(filters, String)
		--: returns(Work)
		return { inputs = { samples }, filters = "[0:a]" .. filters, samples_per_second = samples.samples_per_second, channels = samples.channels, count = samples.count }
	end

	local function work_of(step)
		--: is(step, mixing.Step)
		--: returns(Work)
		if step.discriminator == "tone" then
			return { inputs = none, filters = ("aevalsrc=exprs='sin(2*PI*mod((n+%s)*%s,1))':s=48000:n=1024,atrim=end_sample=%d"):format(number(step.first), number(step.hz / step.samples_per_second), step.count), samples_per_second = step.samples_per_second, channels = 1, count = step.count }
		elseif step.discriminator == "noise" then
			-- Its state is a double, and the first number of a small seed is small.
			return { inputs = none, filters = ("aevalsrc=exprs='if(eq(n,0),st(0,%d)*0)+%s*sqrt(-2*log(max(random(0),1e-12)))*cos(2*PI*random(0))':s=48000:n=1024,atrim=end_sample=%d"):format(step.seed + 1, number(step.standard_deviation), step.count),
				samples_per_second = step.samples_per_second, channels = 1, count = step.count }
		elseif step.discriminator == "louder" then
			local old = step.samples
			return through(old, ("aeval=exprs='st(0,(n+%s)/%s)*0+val(ch)*(%s)':c=same"):format(number(step.first), number(old.samples_per_second), written(step.times)))
		elseif step.discriminator == "mixed" then
			local first, heads = step.all[1], {}
			--: is(heads, List(String))
			for i in ipairs(step.all) do heads[i] = ("[%d:a]"):format(i - 1) end
			return { inputs = step.all, filters = table.concat(heads) .. ("amix=inputs=%d:normalize=0:duration=longest"):format(#heads), samples_per_second = first and first.samples_per_second or 1, channels = first and first.channels or 1, count = first and first.count or 0 }
		elseif step.discriminator == "filtered" then
			-- The rate that it's told is another one if that isn't whole, so the frequency has to be, too.
			local old = step.samples
			return through(old, ("%s=f=%s:poles=2:width_type=q:w=%.17g:precision=f64:normalize=0"):format(step.kept == "lower" and "lowpass" or "highpass", number(step.hz * rate_of(old.samples_per_second) / old.samples_per_second), math.sqrt(0.5)))
		elseif step.discriminator == "rearranged" then
			local rows = {} --: is(rows, List(String))
			for i, row in ipairs(step.channels) do
				local parts = {} --: is(parts, List(String))
				for from, much in ipairs(row) do parts[from] = ("%s*val(%d)"):format(number(much), from - 1) end
				rows[i] = table.concat(parts, "+")
			end
			local work = through(step.samples, ("aeval=exprs='%s':c=%dc"):format(table.concat(rows, "|"), #rows))
			work.channels = #rows
			return work
		elseif step.discriminator == "resampled" then
			-- 64 crossings on each side, and falling from 0.95 on. exact_rational: it would take a rate nearby otherwise.
			local old = step.samples
			return { inputs = { old }, filters = ("[0:a]aresample=%d:filter_size=128:cutoff=0.95:exact_rational=1:linear_interp=1:filter_type=kaiser:kaiser_beta=9,atrim=start_sample=%d"):format(step.samples_per_second, skipped(step)),
				samples_per_second = step.samples_per_second, channels = old.channels, count = step.count }
		else
			local filters, left = {}, step.speed
			--: is(filters, List(String))
			while left < 0.5 do filters[#filters + 1], left = "atempo=0.5", left / 0.5 end
			filters[#filters + 1] = "atempo=" .. number(left)
			local work = through(step.samples, table.concat(filters, ","))
			work.count = step.count
			return work
		end
	end

	return { name = "FFmpeg", most_off = 2e-6, why_not = why_not, mix = function(step, told)
		local refused = why_not(step)
		if refused then return results.deliver_later(workshop.tools, told, results.failed(refused)) end
		local work = work_of(step)
		if work.count == 0 then return results.deliver_later(workshop.tools, told, results.success(mixing.new(memory, work.samples_per_second, work.channels, 0))) end
		local inputs = {} --: is(inputs, List(workshops.Input))
		for i, samples in ipairs(work.inputs) do inputs[i] = { ending = "f32", content = samples.values:bytes():text(0, samples.count * samples.channels * 4) } end
		return workshops.work(workshop, inputs, function(bench)
			local list = { command.hide_banner(), command.loglevel("error") } --: is(list, Arguments)
			for i, samples in ipairs(work.inputs) do
				for _, one in ipairs({ command.f("f32le"), command.ar(("%d"):format(rate_of(samples.samples_per_second)), nil), command.ch_layout(("%dc"):format(samples.channels), nil), command.i(bench.names[i] or "") }) do list[#list + 1] = one end
			end
			for _, one in ipairs({ command.filter_complex(work.filters), command.f("f32le"), command.raw("pipe:1") }) do list[#list + 1] = one end
			bench.run(command.call(list), nil, function(output)
				local count = math.floor(#output / 4 / work.channels)
				-- Only stretching leaves open how long it gets, by a few hundredths of a second.
				if count < work.count - (step.discriminator == "stretched" and work.samples_per_second * 0.1 or 0) then return bench.tell(results.failed(("FFmpeg made only %d of %d samples"):format(count, work.count))) end
				local out = mixing.new(memory, work.samples_per_second, work.channels, work.count)
				out.values:bytes():write_string(0, output:sub(1, math.min(count, work.count) * work.channels * 4))
				bench.tell(results.success(out))
			end)
		end, told)
	end }
end
