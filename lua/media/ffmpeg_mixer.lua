-- Mixes with the program FFmpeg (docs/making.md), with floats. It can only resample between integer sample rates, and only from a position
-- at which both have a sample.
local ffmpeg = require("commands.made.ffmpeg")
local memories = require("bind.memory")
local audio_mixing = require("media.audio_mixing")
local results = require("results")
local sounds = require("media.sounds")
local animated_values = require("media.animated_values")
local media_tool_sandbox = require("media.media_tool_sandbox")

--: local SoundSamples = sounds.SoundSamples
--: Arguments = List(ffmpeg.OfFfmpeg)
--: FfmpegMixingCommand = { inputs = List(SoundSamples), filter_graph = String, samples_per_second = Number, channels = Number, sample_count = Number }

local command = ffmpeg.itself
-- Each keyframe nests a pair of parentheses, and FFmpeg's expression parser supports a depth of at most 100.
local MAX_KEYFRAMES = 90
local MAX_CHANNELS = 64

local function format_number(value)
	--: is(value, Number)
	--: returns(String)
	return value < 0 and ("(%.17g)"):format(value) or ("%.17g"):format(value)
end

-- Formats an animated value as an expression of the time, which is in variable 0.
local function format_value(value)
	--: is(value, animated_values.AnimatedNumber)
	--: returns(String)
	if type(value) == "number" then return format_number(value) end
	local keyframes, last_keyframe = value.keyframes, value.keyframes[#value.keyframes]
	local expression = format_number(last_keyframe and last_keyframe.value or 0)
	for i = #keyframes - 1, 1, -1 do
		local keyframe, next_keyframe = keyframes[i], keyframes[i + 1]
		if keyframe and next_keyframe then
			local share = ("((ld(0)-%s)/%s)"):format(format_number(keyframe.at_seconds), format_number(next_keyframe.at_seconds - keyframe.at_seconds))
			if keyframe.interpolation == "smoothstep" then share = ("st(1,%s)*0+ld(1)*ld(1)*(3-2*ld(1))"):format(share) end
			expression = ("if(lt(ld(0),%s),%s,%s)"):format(format_number(next_keyframe.at_seconds), keyframe.interpolation == "hold" and format_number(keyframe.value) or ("%s+(%s)*(%s)"):format(format_number(keyframe.value), format_number(next_keyframe.value - keyframe.value), share), expression)
		end
	end
	local first_keyframe = keyframes[1]
	return first_keyframe and ("if(lt(ld(0),%s),%s,%s)"):format(format_number(first_keyframe.at_seconds), format_number(first_keyframe.value), expression) or expression
end

-- tool_sandbox: with the program ffmpeg.
return function(tool_sandbox, memory)
	--: is(tool_sandbox, media_tool_sandbox.ToolSandbox)
	--: is(memory, memories.Memory)
	--: returns(audio_mixing.StepMixer)
	local no_inputs = {} --: is(no_inputs, List(SoundSamples))
	local function is_integer(samples_per_second)
		--: is(samples_per_second, Number)
		--: returns(Boolean)
		return samples_per_second % 1 == 0
	end
	-- Returns how many output samples precede the first requested one, because FFmpeg starts at the first input sample.
	local function count_skipped_samples(step)
		--: is(step, audio_mixing.ResamplingStep)
		--: returns(Number)
		return step.input_start * step.samples_per_second / step.samples.samples_per_second
	end

	local function find_unsupported_reason(step)
		--: is(step, audio_mixing.MixingStep)
		--: returns(Optional(String))
		if step.discriminator == "resampled" then
			if not (is_integer(step.samples.samples_per_second) and is_integer(step.samples_per_second) and is_integer(count_skipped_samples(step))) then return "FFmpeg can only resample between whole rates, and from a sample on" end
			if step.samples.channels > MAX_CHANNELS then return "FFmpeg can't have so many channels" end
			return nil
		elseif step.discriminator == "time-stretched" then
			return (step.speed > 100 or step.speed < 0.25) and "FFmpeg can only stretch to speeds from 0.25 to 100" or nil
		elseif step.discriminator == "amplified" then
			local gain = step.gain
			return type(gain) ~= "number" and #gain.keyframes > MAX_KEYFRAMES and "FFmpeg can't read a value with so many points" or nil
		end
		return nil
	end

	-- FFmpeg only accepts integer sample rates. For steps that don't resample, any rate works.
	local function get_nominal_rate(samples_per_second)
		--: is(samples_per_second, Number)
		--: returns(Number)
		return math.max(8000, math.floor(samples_per_second + 0.5))
	end
	local function create_command(samples, filter_graph)
		--: is(samples, SoundSamples)
		--: is(filter_graph, String)
		--: returns(FfmpegMixingCommand)
		return { inputs = { samples }, filter_graph = "[0:a]" .. filter_graph, samples_per_second = samples.samples_per_second, channels = samples.channels, sample_count = samples.sample_count }
	end

	local function create_mixing_command(step)
		--: is(step, audio_mixing.MixingStep)
		--: returns(FfmpegMixingCommand)
		if step.discriminator == "tone" then
			return { inputs = no_inputs, filter_graph = ("aevalsrc=exprs='sin(2*PI*mod((n+%s)*%s,1))':s=48000:n=1024,atrim=end_sample=%d"):format(format_number(step.first_sample), format_number(step.frequency_hz / step.samples_per_second), step.sample_count), samples_per_second = step.samples_per_second, channels = 1, sample_count = step.sample_count }
		elseif step.discriminator == "noise" then
			-- The state of the random number generator is a double, and the first number after a small seed is small.
			return { inputs = no_inputs, filter_graph = ("aevalsrc=exprs='if(eq(n,0),st(0,%d)*0)+%s*sqrt(-2*log(max(random(0),1e-12)))*cos(2*PI*random(0))':s=48000:n=1024,atrim=end_sample=%d"):format(step.seed + 1, format_number(step.standard_deviation), step.sample_count),
				samples_per_second = step.samples_per_second, channels = 1, sample_count = step.sample_count }
		elseif step.discriminator == "amplified" then
			local input = step.samples
			return create_command(input, ("aeval=exprs='st(0,(n+%s)/%s)*0+val(ch)*(%s)':c=same"):format(format_number(step.first_sample), format_number(input.samples_per_second), format_value(step.gain)))
		elseif step.discriminator == "mixed" then
			local first_input, input_labels = step.inputs[1], {}
			--: is(input_labels, List(String))
			for i in ipairs(step.inputs) do input_labels[i] = ("[%d:a]"):format(i - 1) end
			return { inputs = step.inputs, filter_graph = table.concat(input_labels) .. ("amix=inputs=%d:normalize=0:duration=longest"):format(#input_labels), samples_per_second = first_input and first_input.samples_per_second or 1, channels = first_input and first_input.channels or 1, sample_count = first_input and first_input.sample_count or 0 }
		elseif step.discriminator == "filtered" then
			-- If the sample rate isn't an integer, FFmpeg gets a different one, so the frequency has to be scaled, too.
			local input = step.samples
			return create_command(input, ("%s=f=%s:poles=2:width_type=q:w=%.17g:precision=f64:normalize=0"):format(step.filter_type == "low-pass" and "lowpass" or "highpass", format_number(step.cutoff_hz * get_nominal_rate(input.samples_per_second) / input.samples_per_second), math.sqrt(0.5)))
		elseif step.discriminator == "channels mapped" then
			local channel_expressions = {} --: is(channel_expressions, List(String))
			for i, input_gains in ipairs(step.channel_gains) do
				local terms = {} --: is(terms, List(String))
				for input_channel, gain in ipairs(input_gains) do terms[input_channel] = ("%s*val(%d)"):format(format_number(gain), input_channel - 1) end
				channel_expressions[i] = table.concat(terms, "+")
			end
			local mixing_command = create_command(step.samples, ("aeval=exprs='%s':c=%dc"):format(table.concat(channel_expressions, "|"), #channel_expressions))
			mixing_command.channels = #channel_expressions
			return mixing_command
		elseif step.discriminator == "resampled" then
			-- 64 zero crossings on each side, with the cutoff at 0.95. Without exact_rational, FFmpeg would use a nearby ratio.
			local input = step.samples
			return { inputs = { input }, filter_graph = ("[0:a]aresample=%d:filter_size=128:cutoff=0.95:exact_rational=1:linear_interp=1:filter_type=kaiser:kaiser_beta=9,atrim=start_sample=%d"):format(step.samples_per_second, count_skipped_samples(step)),
				samples_per_second = step.samples_per_second, channels = input.channels, sample_count = step.sample_count }
		else
			local tempo_filters, remaining_speed = {}, step.speed
			--: is(tempo_filters, List(String))
			while remaining_speed < 0.5 do tempo_filters[#tempo_filters + 1], remaining_speed = "atempo=0.5", remaining_speed / 0.5 end
			tempo_filters[#tempo_filters + 1] = "atempo=" .. format_number(remaining_speed)
			local mixing_command = create_command(step.samples, table.concat(tempo_filters, ","))
			mixing_command.sample_count = step.sample_count
			return mixing_command
		end
	end

	return { name = "FFmpeg", max_error = 2e-6, find_unsupported_reason = find_unsupported_reason, mix_step = function(step, callback)
		local unsupported_reason = find_unsupported_reason(step)
		if unsupported_reason then return results.deliver_later(tool_sandbox.event_loop, callback, results.failed(unsupported_reason)) end
		local mixing_command = create_mixing_command(step)
		if mixing_command.sample_count == 0 then return results.deliver_later(tool_sandbox.event_loop, callback, results.success(audio_mixing.create_samples(memory, mixing_command.samples_per_second, mixing_command.channels, 0))) end
		local inputs = {} --: is(inputs, List(media_tool_sandbox.ToolInput))
		for i, samples in ipairs(mixing_command.inputs) do inputs[i] = { file_extension = "f32", content = samples.interleaved_samples:bytes():text(0, samples.sample_count * samples.channels * 4) } end
		return media_tool_sandbox.run_in_temporary_folder(tool_sandbox, inputs, function(session)
			local call_arguments = { command.hide_banner(), command.loglevel("error") } --: is(call_arguments, Arguments)
			for i, samples in ipairs(mixing_command.inputs) do
				for _, call_argument in ipairs({ command.f("f32le"), command.ar(("%d"):format(get_nominal_rate(samples.samples_per_second)), nil), command.ch_layout(("%dc"):format(samples.channels), nil), command.i(session.input_names[i] or "") }) do call_arguments[#call_arguments + 1] = call_argument end
			end
			for _, call_argument in ipairs({ command.filter_complex(mixing_command.filter_graph), command.f("f32le"), command.raw("pipe:1") }) do call_arguments[#call_arguments + 1] = call_argument end
			session.run_tool(command.call(call_arguments), nil, function(output)
				local sample_count = math.floor(#output / 4 / mixing_command.channels)
				-- Only time stretching can change the duration by a few hundredths of a second.
				if sample_count < mixing_command.sample_count - (step.discriminator == "time-stretched" and mixing_command.samples_per_second * 0.1 or 0) then return session.finish(results.failed(("FFmpeg made only %d of %d samples"):format(sample_count, mixing_command.sample_count))) end
				local result = audio_mixing.create_samples(memory, mixing_command.samples_per_second, mixing_command.channels, mixing_command.sample_count)
				result.interleaved_samples:bytes():write_string(0, output:sub(1, math.min(sample_count, mixing_command.sample_count) * mixing_command.channels * 4))
				session.finish(results.success(result))
			end)
		end, callback)
	end }
end
