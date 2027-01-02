-- Opens videos with the installed programs FFmpeg and ffprobe.
--
-- Every image and every range of samples starts a program, which takes 50 ms or more. So this isn't suitable for playback.
-- The programs have to be sandboxed (linux.commands), because the files can come from anybody. They get this file alone, read-only, and no
-- network access.
local temporary_copies = require("media.temporary_copies")
local process_runner = require("commands.process_runner")
local ffmpeg = require("commands.made.ffmpeg")
local videos = require("media.videos")
local folders = require("folders.folder")
local pixel_buffer = require("media.pixel_buffer")
local memories = require("bind.memory")
local audio_mixing = require("media.audio_mixing")
local open_media = require("media.open_media")
local images = require("media.images")
local path_capabilities = require("commands.path_capabilities")
local ffprobe_output = require("media.ffprobe_output")
local results = require("results")
local sounds = require("media.sounds")
local srt = require("media.srt")
local media_tool_sandbox = require("media.media_tool_sandbox")

local floor, max = math.floor, math.max

-- path_capability, folder: the same folder, which must not be used for anything else.
--: FfmpegOpenerOptions = { event_loop = results.EventLoop, memory = memories.Memory, ffmpeg_program = process_runner.Program, ffprobe_program = process_runner.Program, path_capability = path_capabilities.PathCapability, folder = folders.Folder, environment = List(String) }
--: Arguments = List(ffmpeg.OfFfmpeg)

local command = ffmpeg.itself
-- From SEEK_THRESHOLD_SECONDS on, sound isn't decoded from its beginning but from SEEK_MARGIN_SECONDS before the requested position.
local SEEK_THRESHOLD_SECONDS, SEEK_MARGIN_SECONDS = 30, 10
-- FFmpeg's subtitle decoders whose output is images.
local IMAGE_SUBTITLE_CODECS = { dvd_subtitle = true, hdmv_pgs_subtitle = true, dvb_subtitle = true, xsub = true, dvb_teletext = true } --: is(IMAGE_SUBTITLE_CODECS, Set(String))

-- Caches the result of read_once, and shares a running operation among all callers.
local function create_cached_reader(event_loop, read_once)
	--: is(event_loop, results.EventLoop)
	--: is(read_once, Function({ results.ResultCallback(T) }, { results.Operation }))
	--: returns(Function({ results.ResultCallback(T) }, { results.Operation }))
	local cached_result, waiting_callbacks = nil, {}
	--: is(cached_result, Optional(results.Success(T)))
	--: is(waiting_callbacks, List(results.ResultCallback(T)))
	return function(callback)
		--: is(callback, results.ResultCallback(T))
		local known_result = cached_result
		if known_result then return results.deliver_later(event_loop, callback, known_result) end
		local is_finished = false
		waiting_callbacks[#waiting_callbacks + 1] = function(result)
			if is_finished then return end
			is_finished = true
			callback(result)
		end
		if #waiting_callbacks == 1 then
			read_once(function(result)
				if result.discriminator == "done" then cached_result = result else cached_result = nil end
				local callbacks = waiting_callbacks
				waiting_callbacks = {}
				for _, waiting_callback in ipairs(callbacks) do waiting_callback(result) end
			end)
		end
		return { cancel = function()
			if is_finished then return end
			is_finished = true
			event_loop.schedule(function() callback({ discriminator = "stopped" }) end, event_loop.now_ms())
		end }
	end
end

return function(options)
	--: is(options, FfmpegOpenerOptions)
	--: returns(open_media.VideoOpener)
	local event_loop, memory = options.event_loop, options.memory
	local copies = temporary_copies.create_temporary_copies({ event_loop = event_loop, path_capability = options.path_capability, folder = options.folder })
	local ffmpeg_sandbox = media_tool_sandbox.create_tool_sandbox({ event_loop = event_loop, program = options.ffmpeg_program, path_capability = options.path_capability, folder = options.folder, environment = options.environment })
	local ffprobe_sandbox = media_tool_sandbox.create_tool_sandbox({ event_loop = event_loop, program = options.ffprobe_program, path_capability = options.path_capability, folder = options.folder, environment = options.environment })

	-- Runs FFmpeg, and collects its error messages in error_lines.
	local function run_ffmpeg(temporary_copy, arguments, error_lines, callback)
		--: is(temporary_copy, temporary_copies.TemporaryCopy)
		--: is(arguments, Arguments)
		--: is(error_lines, List(String))
		--: is(callback, results.ResultCallback(String))
		--: returns(results.Operation)
		local call_arguments = { command.hide_banner(), command.loglevel("error") } --: is(call_arguments, Arguments)
		for _, argument in ipairs(arguments) do call_arguments[#call_arguments + 1] = argument end
		call_arguments[#call_arguments + 1] = command.raw("pipe:1")
		return media_tool_sandbox.run_tool(ffmpeg_sandbox, temporary_copy.path_capability, command.call(call_arguments), function(result)
			if result.discriminator ~= "done" then return callback(result) end
			for line in result.value.error_output:gmatch("[^\n]+") do if #error_lines < 100 then error_lines[#error_lines + 1] = line end end
			callback(results.success(result.value.output))
		end)
	end

	local function create_image(temporary_copy, probed_file, stream, width_px, height_px, error_lines)
		--: is(temporary_copy, temporary_copies.TemporaryCopy)
		--: is(probed_file, ffprobe_output.ProbedFile)
		--: is(stream, ffprobe_output.ProbedStream)
		--: is(width_px, Number)
		--: is(height_px, Number)
		--: is(error_lines, List(String))
		--: returns(images.ImageComposition)
		local read_packet_times = create_cached_reader(event_loop, function(callback) return ffprobe_output.read_packet_times(ffprobe_sandbox, temporary_copy, stream.index, callback) end)
		return { discriminator = "source", source = { width_px = width_px, height_px = height_px, duration_seconds = not stream.is_cover_image and probed_file.duration_seconds or nil, read_image = function(position_seconds, callback)
			local operation_sequence = results.create_operation_sequence()
			operation_sequence.set_current_operation(read_packet_times(function(result)
				--: is(result, results.Result(List(Number)))
				if result.discriminator ~= "done" then return callback(result) end
				if operation_sequence.is_canceled() then return callback({ discriminator = "stopped" }) end
				-- Finds the last frame that is displayed at this position, because -ss selects the first frame at or after a position.
				local packet_seconds = 0
				for _, packet_time in ipairs(result.value) do
					local shown_seconds = packet_time - probed_file.start_seconds
					if shown_seconds <= position_seconds + 1e-6 then packet_seconds = shown_seconds end
				end
				local arguments = {} --: is(arguments, Arguments)
				if packet_seconds > 0.0005 and not stream.is_cover_image then arguments[#arguments + 1] = command.ss(("%.6f"):format(packet_seconds - 0.0005)) end
				for _, argument in ipairs({ command.i(temporary_copy.name), command.map(("0:%d"):format(stream.index)), command.frames("1", "v"), command.vf(("scale=%d:%d:flags=bicubic+accurate_rnd+full_chroma_int+full_chroma_inp,format=rgba64le"):format(width_px, height_px)), command.f("rawvideo") }) do arguments[#arguments + 1] = argument end
				operation_sequence.set_current_operation(run_ffmpeg(temporary_copy, arguments, error_lines, function(output)
					--: is(output, results.Result(String))
					if output.discriminator ~= "done" then return callback(output) end
					local image = pixel_buffer.image_from_rgba16_bytes(memory, { left_px = 0, top_px = 0, width_px = width_px, height_px = height_px }, output.value)
					callback(image and results.success(image) or results.failed("this picture can't be read"))
				end))
			end))
			return operation_sequence.operation
		end } }
	end

	local function create_sound(temporary_copy, probed_file, stream, error_lines)
		--: is(temporary_copy, temporary_copies.TemporaryCopy)
		--: is(probed_file, ffprobe_output.ProbedFile)
		--: is(stream, ffprobe_output.ProbedStream)
		--: is(error_lines, List(String))
		--: returns(sounds.SoundComposition)
		local samples_per_second, channels = stream.samples_per_second, stream.channels
		return { discriminator = "source", source = { channels = channels, samples_per_second = samples_per_second, duration_seconds = stream.duration_seconds or probed_file.duration_seconds, read_samples = function(sample_range, callback)
			local first_sample, sample_count = sample_range.first_sample, sample_range.sample_count
			local seek_seconds = first_sample / samples_per_second > SEEK_THRESHOLD_SECONDS and floor(first_sample / samples_per_second - SEEK_MARGIN_SECONDS) or 0
			local arguments = {} --: is(arguments, Arguments)
			if seek_seconds > 0 then arguments[1] = command.ss(("%d"):format(seek_seconds)) end
			local first_after_seek = first_sample - seek_seconds * samples_per_second
			-- Fills gaps in the file with silence, also before its first sample.
			for _, argument in ipairs({ command.i(temporary_copy.name), command.map(("0:%d"):format(stream.index)), command.af(("aresample=async=1:first_pts=0,atrim=start_sample=%d:end_sample=%d"):format(first_after_seek, first_after_seek + sample_count)), command.f("f32le") }) do arguments[#arguments + 1] = argument end
			return run_ffmpeg(temporary_copy, arguments, error_lines, function(output)
				--: is(output, results.Result(String))
				if output.discriminator ~= "done" then return callback(output) end
				local result, sample_bytes = audio_mixing.create_samples(memory, samples_per_second, channels, sample_count), output.value
				-- After its end, the sound is silent.
				result.interleaved_samples:bytes():write_string(0, sample_bytes:sub(1, floor(#sample_bytes / 4 / channels) * 4 * channels):sub(1, sample_count * channels * 4))
				callback(results.success(result))
			end)
		end } }
	end

	local function create_subtitles(temporary_copy, stream, error_lines)
		--: is(temporary_copy, temporary_copies.TemporaryCopy)
		--: is(stream, ffprobe_output.ProbedStream)
		--: is(error_lines, List(String))
		--: returns(videos.SubtitleComposition)
		local read_all_lines = create_cached_reader(event_loop, function(callback)
			--: is(callback, results.ResultCallback(List(videos.SubtitleLine)))
			return run_ffmpeg(temporary_copy, { command.i(temporary_copy.name), command.map(("0:%d"):format(stream.index)), command.f("srt") }, error_lines, function(output)
				--: is(output, results.Result(String))
				if output.discriminator ~= "done" then return callback(output) end
				callback(results.success(srt.parse_srt(output.value)))
			end)
		end)
		return { discriminator = "source", read_lines = function(time_range, callback)
			local start_seconds, end_seconds = time_range.start_seconds, time_range.end_seconds
			return read_all_lines(function(result)
				--: is(result, results.Result(List(videos.SubtitleLine)))
				if result.discriminator ~= "done" then return callback(result) end
				local subtitle_lines = {} --: is(subtitle_lines, List(videos.SubtitleLine))
				for _, line in ipairs(result.value) do if line.start_seconds < end_seconds and line.start_seconds + (line.duration_seconds or math.huge) > start_seconds then subtitle_lines[#subtitle_lines + 1] = line end end
				callback(results.success(subtitle_lines))
			end)
		end }
	end

	-- Returns the size as displayed: with square pixels, without losing any, and rotated.
	local function get_displayed_size(stream)
		--: is(stream, ffprobe_output.ProbedStream)
		--: returns(Number, Number)
		local width_px, height_px, pixel_aspect_ratio = stream.width_px, stream.height_px, stream.pixel_aspect_ratio
		if pixel_aspect_ratio > 1 then width_px = max(1, floor(width_px * pixel_aspect_ratio + 0.5)) elseif pixel_aspect_ratio < 1 then height_px = max(1, floor(height_px / pixel_aspect_ratio + 0.5)) end
		if floor(stream.rotation_degrees_counterclockwise / 90 + 0.5) % 2 == 1 then return height_px, width_px end
		return width_px, height_px
	end

	local function create_video(temporary_copy, probed_file, error_lines, losses)
		--: is(temporary_copy, temporary_copies.TemporaryCopy)
		--: is(probed_file, ffprobe_output.ProbedFile)
		--: is(error_lines, List(String))
		--: is(losses, List(results.DataLoss))
		--: returns(Optional(videos.VideoComposition), Optional(String))
		local image, frames_per_second, cover_image, duration_seconds, sound_tracks, subtitle_tracks = nil, nil, nil, probed_file.duration_seconds, {}, {}
		--: is(image, Optional(images.ImageComposition))
		--: is(frames_per_second, Optional(Number))
		--: is(cover_image, Optional(images.ImageComposition))
		--: is(sound_tracks, List(videos.SoundTrack))
		--: is(subtitle_tracks, List(videos.SubtitleTrack))
		for _, stream in ipairs(probed_file.streams) do
			if stream.codec_type == "video" and stream.width_px > 0 then
				local width_px, height_px = get_displayed_size(stream)
				if stream.is_cover_image then cover_image = cover_image or create_image(temporary_copy, probed_file, stream, width_px, height_px, error_lines)
				elseif image then losses[#losses + 1] = { lost_item_description = "another picture beside the first", reason = "a film has one" }
				else
					image, frames_per_second = create_image(temporary_copy, probed_file, stream, width_px, height_px, error_lines), stream.frames_per_second
					if stream.color_transfer == "smpte2084" or stream.color_transfer == "arib-std-b67" or stream.color_primaries == "bt2020" then losses[#losses + 1] = { lost_item_description = "what is brighter than white, and colors that sRGB doesn't have", reason = "a picture has the colors of sRGB" } end
				end
			elseif stream.codec_type == "audio" and stream.channels > 0 and stream.samples_per_second > 0 then
				sound_tracks[#sound_tracks + 1] = { sound = create_sound(temporary_copy, probed_file, stream, error_lines), language = stream.language, title = stream.title }
				if not duration_seconds then duration_seconds = stream.duration_seconds end
			elseif stream.codec_type == "subtitle" then
				if IMAGE_SUBTITLE_CODECS[stream.codec_name] then losses[#losses + 1] = { lost_item_description = "the subtitles" .. (stream.language and " in " .. stream.language or ""), reason = "they are pictures, and not text" }
				else subtitle_tracks[#subtitle_tracks + 1] = { subtitles = create_subtitles(temporary_copy, stream, error_lines), language = stream.language, title = stream.title } end
			end
		end
		if not image and #sound_tracks == 0 then return nil, "there is neither a picture nor a sound in it" end
		if not duration_seconds then return nil, "nobody can say how long this is" end
		return { duration_seconds = duration_seconds, image = image, frames_per_second = frames_per_second, sound_tracks = sound_tracks, subtitle_tracks = subtitle_tracks, chapters = probed_file.chapters, metadata_tags = probed_file.metadata_tags, cover_image = cover_image }, nil
	end

	return { open_video = function(file, callback)
		local operation_sequence = results.create_operation_sequence()
		operation_sequence.set_current_operation(temporary_copies.copy_file(copies, file, function(copy_result)
			if copy_result.discriminator ~= "done" then return callback(copy_result) end
			local temporary_copy = copy_result.value
			operation_sequence.set_current_operation(ffprobe_output.probe_file(ffprobe_sandbox, temporary_copy, function(probe_result)
				if probe_result.discriminator ~= "done" then
					temporary_copy.remove()
					return callback(probe_result)
				end
				local error_lines, losses = {}, {}
				--: is(error_lines, List(String))
				--: is(losses, List(results.DataLoss))
				local video, error_message = create_video(temporary_copy, probe_result.value, error_lines, losses)
				if not video then
					temporary_copy.remove()
					return callback(results.failed(error_message or "this is no film"))
				end
				local opened_video = { video = video, list_decoding_problems = function(on_listed)
					local call_arguments = {} --: is(call_arguments, List(open_media.DecodingProblem))
					for i, line in ipairs(error_lines) do call_arguments[i] = { position_seconds = nil, error_message = line } end
					return results.deliver_later(event_loop, on_listed, results.success_with_list_page(call_arguments, nil))
				end, close = temporary_copy.remove } --: is(opened_video, open_media.OpenedVideoComposition)
				callback(results.success_with_data_losses(opened_video, losses))
			end))
		end))
		return operation_sequence.operation
	end }
end
