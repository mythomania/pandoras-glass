-- Opens images and videos with the libraries of this repository (image.image_reader, video.video_reader), which decode with FFmpeg in sandboxed
-- processes.
--
-- Images have 8 bits per channel. EXIF and metadata tags of images and SVG aren't supported.
local temporary_copies = require("media.temporary_copies")
local video_library = require("video.video_reader")
local videos = require("media.videos")
local files = require("files.file")
local pixel_buffer = require("media.pixel_buffer")
local create_library_composition_player = require("media.library_composition_player")
local memories = require("bind.memory")
local audio_mixing = require("media.audio_mixing")
local open_media = require("media.open_media")
local image_reader = require("image.image_reader")
local images = require("media.images")
local video_player = require("video.video_player")
local composition_player = require("media.composition_player")
local results = require("results")
local sounds = require("media.sounds")
local video_source = require("video.media_source")

local max, min = math.max, math.min

--: ImageLibraryOpener = Function({ video_source.MediaSource, Function({ Optional(image_reader.OpenImage), Optional(String) }, {}) }, { image_reader.Request })
--: VideoLibraryOpener = Function({ video_source.MediaSource, Function({ Optional(video_library.OpenVideo), Optional(String) }, {}) }, {})
--: VideoLibraryPlayer = Function({ video_library.OpenVideo }, { video_player.Player })
--: LibraryOpenerOptions = { event_loop = results.EventLoop, memory = memories.Memory, temporary_copies = temporary_copies.TemporaryCopies, open_image = ImageLibraryOpener, open_video = VideoLibraryOpener, create_player = Optional(VideoLibraryPlayer) }

-- The size limit of one response of the library.
local MAX_SAMPLES_PER_READ = 2 ^ 26 / 8
local CLOSED_MESSAGE = "it's closed"

return function(options)
	--: is(options, LibraryOpenerOptions)
	--: returns({ image_opener = open_media.ImageOpener, video_opener = open_media.VideoOpener })
	local event_loop, memory = options.event_loop, options.memory

	-- Reports what the library calls back with as a result. The library doesn't call back after a cancellation.
	local function run_request(callback, start_request)
		--: is(callback, results.ResultCallback(T))
		--: is(start_request, Function({ Function({ Optional(T), Optional(String) }, {}) }, { Function({}, {}) }))
		--: returns(results.Operation)
		local is_finished = false
		local cancel = start_request(function(value, error_message)
			if is_finished then return end
			is_finished = true
			if value then callback(results.success(value)) else callback(results.failed(error_message or "there is nothing")) end
		end)
		return { cancel = function()
			if is_finished then return end
			is_finished = true
			cancel()
			event_loop.schedule(function() callback({ discriminator = "stopped" }) end, event_loop.now_ms())
		end }
	end

	local function create_image(open_image)
		--: is(open_image, image_reader.OpenImage)
		--: returns(images.ImageComposition)
		local duration_seconds, frame_start_seconds, frame_durations_seconds = nil, { 0 }, open_image.frame_durations_seconds
		--: is(duration_seconds, Optional(Number))
		--: is(frame_start_seconds, List(Number))
		if frame_durations_seconds and open_image.frame_count > 1 then
			local total_seconds = 0
			for i, frame_duration_seconds in ipairs(frame_durations_seconds) do
				total_seconds = total_seconds + frame_duration_seconds
				frame_start_seconds[i + 1] = total_seconds
			end
			duration_seconds = total_seconds
		end
		return { discriminator = "source", source = { width_px = open_image.width, height_px = open_image.height, duration_seconds = duration_seconds, read_image = function(position_seconds, callback)
			local frame_number = 0
			for i = 2, open_image.frame_count do if position_seconds >= (frame_start_seconds[i] or math.huge) then frame_number = i - 1 end end
			return run_request(callback, function(on_answer)
				if open_image.is_closed then
					event_loop.schedule(function() on_answer(nil, CLOSED_MESSAGE) end, event_loop.now_ms())
					return function() end
				end
				local request = open_image:read({ frame_number = frame_number }, function(image, error_message) on_answer(image and pixel_buffer.image_from_pixel_image(memory, image, 0, 0) or nil, error_message) end)
				return function() request:cancel() end
			end)
		end } }
	end

	local function open_image(file, callback)
		--: is(file, files.File)
		--: is(callback, results.ResultCallback(results.WithDataLosses(open_media.OpenedImageComposition)))
		--: returns(results.Operation)
		local operation_sequence = results.create_operation_sequence()
		operation_sequence.set_current_operation(file.read(function(read_result)
			if read_result.discriminator ~= "done" then return callback(read_result) end
			operation_sequence.set_current_operation(run_request(function(result)
				if result.discriminator ~= "done" then return callback(result) end
				local library_image, losses = result.value, {}
				--: is(losses, List(results.DataLoss))
				if library_image.display_warning then losses[#losses + 1] = { lost_item_description = "a part of the picture, or of its colors", reason = library_image.display_warning } end
				local opened_media = { image = create_image(library_image), icc_profile = library_image.icc_profile_bytes, exif = nil, metadata_tags = nil, close = function() library_image:close() end } --: is(opened_media, open_media.OpenedImageComposition)
				callback(results.success_with_data_losses(opened_media, losses))
			end, function(on_answer)
				local is_canceled = false
				options.open_image({ bytes = read_result.value }, function(library_image, error_message)
					if is_canceled then
						if library_image then library_image:close() end
						return
					end
					on_answer(library_image, error_message)
				end)
				return function() is_canceled = true end
			end))
		end))
		return operation_sequence.operation
	end

	local function create_sound(library_video, sound_number, sound_info)
		--: is(library_video, video_library.OpenVideo)
		--: is(sound_number, Number)
		--: is(sound_info, video_library.SoundTrackInfo)
		--: returns(sounds.SoundComposition)
		return { discriminator = "source", source = { channels = sound_info.channels, samples_per_second = sound_info.samples_per_second, duration_seconds = sound_info.duration_seconds, read_samples = function(sample_range, callback)
			local first_sample, sample_count = sample_range.first_sample, sample_range.sample_count
			local samples_read, operation_sequence, read_count = audio_mixing.create_samples(memory, sound_info.samples_per_second, sound_info.channels, sample_count), results.create_operation_sequence(), 0
			local function read_next_part()
				--: returns()
				if read_count >= sample_count then return callback(results.success(samples_read)) end
				if operation_sequence.is_canceled() then return callback({ discriminator = "stopped" }) end
				local part_samples = min(sample_count - read_count, math.floor(MAX_SAMPLES_PER_READ / sound_info.channels))
				operation_sequence.set_current_operation(run_request(function(result)
					--: is(result, results.Result(memories.Floats))
					if result.discriminator ~= "done" then return callback(result) end
					samples_read.interleaved_samples:copy(read_count * sound_info.channels, result.value, 0, part_samples * sound_info.channels)
					read_count = read_count + part_samples
					read_next_part()
				end, function(on_answer)
					local request = library_video:read_samples(sound_number, first_sample + read_count, part_samples, function(samples, error_message) on_answer(samples, error_message) end)
					return function() request:cancel() end
				end))
			end
			if sample_count == 0 then return results.deliver_later(event_loop, callback, results.success(samples_read)) end
			read_next_part()
			return operation_sequence.operation
		end } }
	end

	local function create_subtitles(library_video, subtitle_number)
		--: is(library_video, video_library.OpenVideo)
		--: is(subtitle_number, Number)
		--: returns(videos.SubtitleComposition)
		return { discriminator = "source", read_lines = function(time_range, callback)
			local start_seconds, end_seconds = time_range.start_seconds, time_range.end_seconds
			return run_request(function(result)
				--: is(result, results.Result(List(video_library.DecodedSubtitleLine)))
				if result.discriminator ~= "done" then return callback(result) end
				local subtitle_lines = {} --: is(subtitle_lines, List(videos.SubtitleLine))
				for i, line in ipairs(result.value) do subtitle_lines[i] = { start_seconds = line.start_seconds, duration_seconds = line.duration_seconds, text = line.text } end
				callback(results.success(subtitle_lines))
			end, function(on_answer)
				local request = library_video:read_subtitle_lines(subtitle_number, start_seconds, end_seconds, function(lines, error_message) on_answer(lines, error_message) end)
				return function() request:cancel() end
			end)
		end }
	end

	local function get_known_text(subtitle_info)
		--: is(subtitle_info, String)
		--: returns(Optional(String))
		return subtitle_info ~= "" and subtitle_info or nil
	end

	-- duration_seconds: once it's known.
	local function create_video(library_video, duration_seconds, cover_image, losses)
		--: is(library_video, video_library.OpenVideo)
		--: is(duration_seconds, Number)
		--: is(cover_image, Optional(pixel_buffer.RgbaImage))
		--: is(losses, List(results.DataLoss))
		--: returns(videos.VideoComposition)
		local image_info, composition, frames_per_second = library_video.video_track, nil, nil
		--: is(composition, Optional(images.ImageComposition))
		--: is(frames_per_second, Optional(Number))
		if image_info then
			composition, frames_per_second = { discriminator = "source", source = { width_px = image_info.width, height_px = image_info.height, duration_seconds = duration_seconds, read_image = function(position_seconds, callback)
				return run_request(callback, function(on_answer)
					local request = library_video:read_frame_at(position_seconds, { output_size = nil, can_return_planes = false }, function(image, error_message) on_answer(image and pixel_buffer.image_from_pixel_image(memory, image, 0, 0) or nil, error_message) end)
					return function() request:cancel() end
				end)
			end } }, image_info.frames_per_second
			if image_info.rotation_degrees_clockwise ~= 0 then composition = { discriminator = "rotated", input = composition, degrees_clockwise = image_info.rotation_degrees_clockwise, mixing_space = nil } end
		end
		local sound_tracks, subtitle_tracks = {}, {}
		--: is(sound_tracks, List(videos.SoundTrack))
		--: is(subtitle_tracks, List(videos.SubtitleTrack))
		for i, sound_info in ipairs(library_video.sound_tracks) do sound_tracks[i] = { sound = create_sound(library_video, i, sound_info), language = get_known_text(sound_info.language), title = get_known_text(sound_info.title) } end
		for i, subtitle_info in ipairs(library_video.subtitle_tracks) do
			if subtitle_info.is_text then subtitle_tracks[#subtitle_tracks + 1] = { subtitles = create_subtitles(library_video, i), language = get_known_text(subtitle_info.language), title = get_known_text(subtitle_info.title) }
			else losses[#losses + 1] = { lost_item_description = "the subtitles" .. (subtitle_info.language ~= "" and " in " .. subtitle_info.language or ""), reason = "they are pictures, and not text" } end
		end
		local cover_composition = nil
		--: is(cover_composition, Optional(images.ImageComposition))
		if cover_image then
			local image = cover_image
			cover_composition = { discriminator = "source", source = { width_px = image.bounds.width_px, height_px = image.bounds.height_px, duration_seconds = nil, read_image = function(_, callback) return results.deliver_later(event_loop, callback, results.success(image)) end } }
		end
		return { duration_seconds = duration_seconds, image = composition, frames_per_second = frames_per_second, sound_tracks = sound_tracks, subtitle_tracks = subtitle_tracks, chapters = library_video.chapters, metadata_tags = library_video.metadata_tags, cover_image = cover_composition }
	end

	local function open_video(file, callback)
		--: is(file, files.File)
		--: is(callback, results.ResultCallback(results.WithDataLosses(open_media.OpenedVideoComposition)))
		--: returns(results.Operation)
		local operation_sequence = results.create_operation_sequence()
		operation_sequence.set_current_operation(temporary_copies.copy_file(options.temporary_copies, file, function(copy_result)
			if copy_result.discriminator ~= "done" then return callback(copy_result) end
			local temporary_copy = copy_result.value
			local function fail(error_result)
				--: is(error_result, results.ErrorResult)
				--: returns()
				temporary_copy.remove()
				callback(error_result)
			end
			operation_sequence.set_current_operation(run_request(function(result)
				--: is(result, results.Result(video_library.OpenVideo))
				if result.discriminator ~= "done" then return fail(result) end
				local library_video, losses = result.value, {}
				--: is(losses, List(results.DataLoss))
				local function close_and_fail(error_result)
					--: is(error_result, results.ErrorResult)
					--: returns()
					library_video:close()
					fail(error_result)
				end
				local function finish(duration_seconds, cover_image)
					--: is(duration_seconds, Number)
					--: is(cover_image, Optional(pixel_buffer.RgbaImage))
					--: returns()
					local is_closed = false
					local video, create_library_player, create_player = create_video(library_video, duration_seconds, cover_image, losses), options.create_player, nil
					--: is(create_player, Optional(Function({}, { composition_player.CompositionPlayer })))
					if create_library_player then
						local subtitle_numbers = {} --: is(subtitle_numbers, List(Number))
						for i, subtitle_info in ipairs(library_video.subtitle_tracks) do if subtitle_info.is_text then subtitle_numbers[#subtitle_numbers + 1] = i end end
						create_player = function() return create_library_composition_player(memory, create_library_player(library_video), video, library_video.video_track and library_video.video_track.rotation_degrees_clockwise or 0, subtitle_numbers) end
					end
					local opened_media = { video = video, create_player = create_player, list_decoding_problems = function(on_listed)
						-- A copy, because the list grows while the file is read.
						local problems = {} --: is(problems, List(open_media.DecodingProblem))
						for i, problem in ipairs(library_video.problems) do problems[i] = problem end
						return results.deliver_later(event_loop, on_listed, results.success_with_list_page(problems, nil))
					end, close = function()
						if is_closed then return end
						is_closed = true
						library_video:close()
						temporary_copy.remove()
					end } --: is(opened_media, open_media.OpenedVideoComposition)
					callback(results.success_with_data_losses(opened_media, losses))
				end
				local function read_cover_image(duration_seconds)
					--: is(duration_seconds, Number)
					--: returns()
					if not library_video.cover_image_size then return finish(duration_seconds, nil) end
					operation_sequence.set_current_operation(run_request(function(cover_result)
						--: is(cover_result, results.Result(pixel_buffer.RgbaImage))
						if cover_result.discriminator == "stopped" then return close_and_fail(cover_result) end
						if cover_result.discriminator ~= "done" then
							losses[#losses + 1] = { lost_item_description = "its cover", reason = results.error_message_from_result(cover_result) }
							return finish(duration_seconds, nil)
						end
						finish(duration_seconds, cover_result.value)
					end, function(on_answer)
						local request = library_video:read_cover_image(nil, function(image, error_message) on_answer(image and pixel_buffer.image_from_pixel_image(memory, image, 0, 0) or nil, error_message) end)
						return function() request:cancel() end
					end))
				end
				local duration_seconds, image_info = library_video.duration_seconds, library_video.video_track
				for _, sound_info in ipairs(library_video.sound_tracks) do if not library_video.duration_seconds and sound_info.duration_seconds then duration_seconds = max(duration_seconds or 0, sound_info.duration_seconds) end end
				if duration_seconds then return read_cover_image(duration_seconds) end
				local frames_per_second = image_info and image_info.frames_per_second or nil
				if not frames_per_second then return close_and_fail(results.failed("nobody can say how long this is")) end
				operation_sequence.set_current_operation(run_request(function(count_result)
					--: is(count_result, results.Result(Number))
					if count_result.discriminator ~= "done" then return close_and_fail(count_result) end
					read_cover_image(count_result.value / frames_per_second)
				end, function(on_answer)
					local request = library_video:count_frames(function(frame_count, error_message) on_answer(frame_count, error_message) end)
					return function() request:cancel() end
				end))
			end, function(on_answer)
				local is_canceled = false
				options.open_video({ path = temporary_copy.path }, function(library_video, error_message)
					if is_canceled then
						if library_video then library_video:close() end
						return
					end
					on_answer(library_video, error_message)
				end)
				return function() is_canceled = true end
			end))
		end))
		return operation_sequence.operation
	end

	return { image_opener = { open_image = open_image }, video_opener = { open_video = open_video } }
end
