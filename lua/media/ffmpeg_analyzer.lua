-- Analyzes sounds and scenes with the program FFmpeg. It has no ImageAnalyzer: FFmpeg's cropdetect only detects black borders, and its ssim
-- uses blocks of 8 px instead of a Gaussian window.
local ffmpeg = require("commands.made.ffmpeg")
local media_analysis = require("media.media_analysis")
local pixel_buffer = require("media.pixel_buffer")
local memories = require("bind.memory")
local images = require("media.images")
local results = require("results")
local sounds = require("media.sounds")
local media_tool_sandbox = require("media.media_tool_sandbox")

local abs, min = math.abs, math.min

local command = ffmpeg.itself
-- How much sound is read at once.
local SECONDS_PER_READ = 5

-- tool_sandbox: with the program ffmpeg.
return function(tool_sandbox, memory)
	--: is(tool_sandbox, media_tool_sandbox.ToolSandbox)
	--: is(memory, memories.Memory)
	--: returns({ sound_analyzer = media_analysis.SoundAnalyzer, scene_analyzer = media_analysis.SceneAnalyzer })
	local event_loop = tool_sandbox.event_loop

	-- Sends the whole source through the filters, and provides the log that FFmpeg writes.
	local function run_sound_filters(source, filters, callback)
		--: is(source, sounds.SoundSource)
		--: is(filters, String)
		--: is(callback, results.ResultCallback(String))
		--: returns(results.Operation)
		local duration_seconds, samples_per_second = source.duration_seconds or 0, source.samples_per_second
		local total_samples, read_samples, operation_sequence = math.floor(duration_seconds * samples_per_second + 0.5), 0, results.create_operation_sequence_with_progress()
		operation_sequence.set_current_operation(media_tool_sandbox.run_in_temporary_folder(tool_sandbox, {}, function(session)
			session.run_tool_with_streamed_input(command.call({ command.hide_banner(), command.raw("-nostats"), command.f("f32le"), command.ar(("%d"):format(samples_per_second), nil), command.ch_layout(("%dc"):format(source.channels), nil), command.i("pipe:0"), command.af(filters), command.f("null"), command.raw("-") }), function(provide_chunk)
				if read_samples >= total_samples then return provide_chunk(nil) end
				local sample_count = min(total_samples - read_samples, math.floor(SECONDS_PER_READ * samples_per_second))
				session.operation_sequence.set_current_operation(source.read_samples({ first_sample = read_samples, sample_count = sample_count }, function(result)
					if result.discriminator ~= "done" then return session.finish(result) end
					read_samples = read_samples + sample_count
					operation_sequence.report_progress({ completed_count = read_samples / samples_per_second, total_count = duration_seconds, unit = "seconds" })
					provide_chunk(result.value.interleaved_samples:bytes():text(0, sample_count * source.channels * 4))
				end))
			end, function(_, error_output) session.finish(results.success(error_output)) end)
		end, callback))
		return operation_sequence.operation
	end

	local function find_source_error(source)
		--: is(source, sounds.SoundSource)
		--: returns(Optional(String))
		if not source.duration_seconds then return "its duration is unknown" end
		if source.samples_per_second % 1 ~= 0 then return "FFmpeg only knows whole rates" end
		return nil
	end

	local function find_silence(search, callback)
		--: is(search, media_analysis.SilenceSearch)
		--: is(callback, results.ResultCallback(List(media_analysis.SilentRange)))
		--: returns(results.Operation)
		local source = search.source
		local error_message = find_source_error(source)
		if error_message then return results.deliver_later(event_loop, callback, results.failed(error_message)) end
		local samples_per_second = source.samples_per_second
		-- Slightly above the threshold, because FFmpeg only detects samples below it. It also omits ranges that are exactly as long as the
		-- minimum.
		return run_sound_filters(source, ("silencedetect=noise=%.12g:duration=%.6f"):format(search.max_amplitude * (1 + 1e-6) + 1e-12, math.max(0, search.min_duration_seconds - 1 / samples_per_second)), function(result)
			--: is(result, results.Result(String))
			if result.discriminator ~= "done" then return callback(result) end
			local silent_ranges, silence_start_seconds = {}, nil
			--: is(silent_ranges, List(media_analysis.SilentRange))
			--: is(silence_start_seconds, Optional(Number))
			for event, value in result.value:gmatch("silence_(%a+): (%-?[%d.e+-]+)") do
				local event_seconds, silence_start = tonumber(value), silence_start_seconds
				-- The times are sample positions except for rounding.
				if event_seconds then event_seconds = math.floor(event_seconds * samples_per_second + 0.5) / samples_per_second end
				if event == "start" then silence_start_seconds = event_seconds
				elseif event_seconds and silence_start then
					if event_seconds - silence_start >= search.min_duration_seconds - 1e-9 then silent_ranges[#silent_ranges + 1] = { start_seconds = math.max(0, silence_start), duration_seconds = event_seconds - math.max(0, silence_start) } end
					silence_start_seconds = nil
				end
			end
			callback(results.success(silent_ranges))
		end)
	end

	local function measure_loudness(source, callback)
		--: is(source, sounds.SoundSource)
		--: is(callback, results.ResultCallback(media_analysis.LoudnessMeasurement))
		--: returns(results.Operation)
		local error_message = media_analysis.find_loudness_error(source)
		if error_message then return results.deliver_later(event_loop, callback, results.failed(error_message)) end
		return run_sound_filters(source, "astats=measure_perchannel=none:measure_overall=Peak_level,ebur128=framelog=quiet:metadata=1,ametadata=print:key=lavfi.r128.I:file=/dev/stderr", function(result)
			--: is(result, results.Result(String))
			if result.discriminator ~= "done" then return callback(result) end
			-- FFmpeg repeatedly logs the integrated loudness so far. Its summary has only one decimal place.
			local integrated_lufs = nil
			--: is(integrated_lufs, Optional(Number))
			for value in result.value:gmatch("r128%.I=(%-?[%d.]+)") do integrated_lufs = tonumber(value) end
			local peak_text = result.value:match("Peak level dB: (%-?[%w.]+)")
			local peak_decibels = tonumber(peak_text or "")
			-- FFmpeg reports -70 if nothing is louder than that.
			local measurement = { integrated_lufs = integrated_lufs and integrated_lufs > -70 and integrated_lufs or nil, peak_amplitude = peak_decibels and peak_decibels > -math.huge and 10 ^ (peak_decibels / 20) or 0 } --: is(measurement, media_analysis.LoudnessMeasurement)
			callback(results.success(measurement))
		end)
	end

	local function find_scene_changes(search, callback)
		--: is(search, media_analysis.SceneSearch)
		--: is(callback, results.ResultCallback(List(media_analysis.SceneChange)))
		--: returns(results.Operation)
		local source = search.source
		local duration_seconds = source.duration_seconds
		if not duration_seconds then return results.deliver_later(event_loop, callback, results.failed("its duration is unknown")) end
		local image_count, image_number, operation_sequence, pixel_count = math.ceil(duration_seconds * search.frames_per_second - 1e-6), 0, results.create_operation_sequence_with_progress(), source.width_px * source.height_px
		if image_count < 2 then
			local no_changes = {} --: is(no_changes, List(media_analysis.SceneChange))
			return results.deliver_later(event_loop, callback, results.success(no_changes))
		end
		operation_sequence.set_current_operation(media_tool_sandbox.run_in_temporary_folder(tool_sandbox, {}, function(session)
			local image_size = ("%dx%d"):format(source.width_px, source.height_px)
			session.run_tool_with_streamed_input(command.call({ command.hide_banner(), command.loglevel("error"), command.f("rawvideo"), command.pix_fmt("gray16le", nil), command.s(image_size, nil), command.i("pipe:0"),
				command.vf("scale=in_range=pc:out_range=pc,format=yuv444p16le,tblend=c0_mode=difference:c1_mode=normal:c2_mode=normal,signalstats,metadata=print:key=lavfi.signalstats.YAVG:file=-"), command.f("null"), command.raw("-") }), function(provide_chunk)
				if image_number >= image_count then return provide_chunk(nil) end
				session.operation_sequence.set_current_operation(source.read_image(image_number / search.frames_per_second, function(result)
					if result.discriminator ~= "done" then return session.finish(result) end
					local luma, luma16 = pixel_buffer.measure_luma(memory, result.value), memory.UInt16s(pixel_count)
					for i = 0, pixel_count - 1 do luma16:set(i, math.floor(luma:get(i) * 65535 + 0.5)) end
					image_number = image_number + 1
					operation_sequence.report_progress({ completed_count = image_number, total_count = image_count, unit = "pictures" })
					provide_chunk(luma16:bytes():text(0, pixel_count * 2))
				end))
			end, function(output)
				local scene_changes, previous_difference, compared_count = {}, 0, 0
				--: is(scene_changes, List(media_analysis.SceneChange))
				-- The first value compares the second frame with the first.
				for value in output:gmatch("YAVG=([%d.e+-]+)") do
					compared_count = compared_count + 1
					local mean_difference = (tonumber(value) or 0) / 65535
					local difference = min(mean_difference, abs(mean_difference - previous_difference))
					if difference > search.min_difference then scene_changes[#scene_changes + 1] = { at_seconds = compared_count / search.frames_per_second, difference = difference } end
					previous_difference = mean_difference
				end
				session.finish(results.success(scene_changes))
			end)
		end, callback))
		return operation_sequence.operation
	end

	return { sound_analyzer = { name = "FFmpeg", max_error_seconds = 1e-6, max_error_decibels = 0.01, find_silence = find_silence, measure_loudness = measure_loudness }, scene_analyzer = { name = "FFmpeg", max_error = 5e-5, find_scene_changes = find_scene_changes } }
end
