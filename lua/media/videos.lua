-- Videos as values: an image that changes over time, sounds, subtitles and metadata. Opened and edited videos have the same type, and so do
-- audio files, which have no image. docs/making.md
local pixel_buffer = require("media.pixel_buffer")
local images = require("media.images")
local results = require("results")
local sounds = require("media.sounds")

local max, min = math.max, math.min

local M = {}

-- duration_seconds: nil if the line is shown until the next one.
--: SubtitleLine = { start_seconds = Number, duration_seconds = Optional(Number), text = results.Content(String) }
--: SubtitleLineList = { discriminator = "lines", lines = List(SubtitleLine) }
--: SubtitleTimeRange = { start_seconds = Number, end_seconds = Number }
-- read_lines(time_range, callback): returns the lines that are visible at any time in the range, in their order.
local SubtitleSource = {} --: is_interface(SubtitleSource)
SubtitleSource.discriminator = {} --: is_interface_field(SubtitleSource.discriminator, "source")
function SubtitleSource.read_lines(subtitle_time_range, on_subtitle_source_read_lines_result)
	--: is(subtitle_time_range, SubtitleTimeRange)
	--: is(on_subtitle_source_read_lines_result, results.ResultCallback(List(SubtitleLine)))
	--: returns(results.Operation)
end
-- Starts at start_seconds of the input.
--: RetimedSubtitles = { discriminator = "retimed", input = SubtitleComposition, start_seconds = Number }
--: SubtitleSequencePart = { input = SubtitleComposition, duration_seconds = Number }
--: SubtitleSequence = { discriminator = "sequence", parts = List(SubtitleSequencePart) }
--: SubtitleComposition = OneOf(SubtitleLineList, SubtitleSource, RetimedSubtitles, SubtitleSequence)
-- language: as in the file, usually an ISO 639-2 code. Only one track is played at a time.
--: SoundTrack = { sound = sounds.SoundComposition, language = Optional(String), title = Optional(String) }
--: SubtitleTrack = { subtitles = SubtitleComposition, language = Optional(String), title = Optional(String) }
--: VideoChapter = { start_seconds = Number, title = String }
-- By lowercase names such as "title" and "artist".
--: MetadataTags = Map(String, results.Content(String))
-- image: nil if there is only sound.
-- frames_per_second: the average, nil if unknown. Needed for saving a video that has no file as its source.
-- chapters: in ascending order of time.
-- cover_image: such as an album cover.
--: VideoComposition = { duration_seconds = Number, image = Optional(images.ImageComposition), frames_per_second = Optional(Number), sound_tracks = List(SoundTrack), subtitle_tracks = List(SubtitleTrack), chapters = List(VideoChapter), metadata_tags = MetadataTags, cover_image = Optional(images.ImageComposition) }

local function collect_lines(event_loop, operation_sequence, subtitles, start_seconds, end_seconds, on_error, on_success)
	--: is(event_loop, results.EventLoop)
	--: is(operation_sequence, results.OperationSequence)
	--: is(subtitles, SubtitleComposition)
	--: is(start_seconds, Number)
	--: is(end_seconds, Number)
	--: is(on_error, Function({ results.ErrorResult }, {}))
	--: is(on_success, Function({ List(SubtitleLine) }, {}))
	--: returns()
	if subtitles.discriminator == "lines" then
		local subtitle_lines = {} --: is(subtitle_lines, List(SubtitleLine))
		for i, line in ipairs(subtitles.lines) do
			local next_line = subtitles.lines[i + 1]
			local duration_seconds = line.duration_seconds or next_line and next_line.start_seconds - line.start_seconds or math.huge
			if line.start_seconds < end_seconds and line.start_seconds + duration_seconds > start_seconds then subtitle_lines[#subtitle_lines + 1] = line end
		end
		return on_success(subtitle_lines)
	elseif subtitles.discriminator == "source" then
		operation_sequence.set_current_operation(subtitles.read_lines({ start_seconds = start_seconds, end_seconds = end_seconds }, function(result)
			if result.discriminator ~= "done" then return on_error(result) end
			on_success(result.value)
		end))
	elseif subtitles.discriminator == "retimed" then
		local offset_seconds = subtitles.start_seconds
		collect_lines(event_loop, operation_sequence, subtitles.input, start_seconds + offset_seconds, end_seconds + offset_seconds, on_error, function(lines)
			local subtitle_lines = {} --: is(subtitle_lines, List(SubtitleLine))
			for i, line in ipairs(lines) do subtitle_lines[i] = { start_seconds = line.start_seconds - offset_seconds, duration_seconds = line.duration_seconds, text = line.text } end
			on_success(subtitle_lines)
		end)
	else
		local subtitle_lines, next_start_seconds, part_index = {}, 0, 0
		--: is(subtitle_lines, List(SubtitleLine))
		local function next_part()
			--: returns()
			part_index = part_index + 1
			local part = subtitles.parts[part_index]
			if not part or next_start_seconds >= end_seconds then return on_success(subtitle_lines) end
			local part_start_seconds = next_start_seconds
			next_start_seconds = next_start_seconds + part.duration_seconds
			if next_start_seconds <= start_seconds or part.duration_seconds <= 0 then return next_part() end
			collect_lines(event_loop, operation_sequence, part.input, max(0, start_seconds - part_start_seconds), min(part.duration_seconds, end_seconds - part_start_seconds), on_error, function(lines)
				for _, line in ipairs(lines) do
					-- Subtitles that extend beyond their part are cut off.
					local line_start_seconds, line_end_seconds = max(0, line.start_seconds), min(part.duration_seconds, line.duration_seconds and line.start_seconds + line.duration_seconds or math.huge)
					subtitle_lines[#subtitle_lines + 1] = { start_seconds = part_start_seconds + line_start_seconds, duration_seconds = (line.duration_seconds or part_index < #subtitles.parts) and line_end_seconds - line_start_seconds or nil, text = line.text }
				end
				next_part()
			end)
		end
		next_part()
	end
end

-- Returns the lines that are visible at any time in the range. Never calls back before it has returned.
function M.read_subtitle_lines(event_loop, subtitles, start_seconds, end_seconds, callback)
	--: is(event_loop, results.EventLoop)
	--: is(subtitles, SubtitleComposition)
	--: is(start_seconds, Number)
	--: is(end_seconds, Number)
	--: is(callback, results.ResultCallback(List(SubtitleLine)))
	--: returns(results.Operation)
	local operation_sequence, is_finished = results.create_operation_sequence(), false
	-- Even if the lines are available, this calls back only after the function has returned.
	operation_sequence.set_current_operation(results.deliver_later(event_loop, function(start_result)
		if start_result.discriminator ~= "done" then return callback(start_result) end
		collect_lines(event_loop, operation_sequence, subtitles, start_seconds, end_seconds, function(error_result) callback(error_result) end, function(lines)
			if is_finished then return end
			is_finished = true
			callback(results.success(lines))
		end)
	end, results.success_without_value))
	return operation_sequence.operation
end

-- Returns the part from start_seconds until end_seconds. The chapter that has begun before it starts at 0.
function M.trim_video(video, requested_start_seconds, requested_end_seconds)
	--: is(video, VideoComposition)
	--: is(requested_start_seconds, Number)
	--: is(requested_end_seconds, Number)
	--: returns(VideoComposition)
	local start_seconds, end_seconds = max(0, requested_start_seconds), min(video.duration_seconds, requested_end_seconds)
	local duration_seconds, image = max(0, end_seconds - start_seconds), video.image
	local sound_tracks, subtitle_tracks, chapters, current_chapter = {}, {}, {}, nil
	--: is(sound_tracks, List(SoundTrack))
	--: is(subtitle_tracks, List(SubtitleTrack))
	--: is(chapters, List(VideoChapter))
	--: is(current_chapter, Optional(VideoChapter))
	for i, track in ipairs(video.sound_tracks) do
		sound_tracks[i] = { sound = { discriminator = "sequence", parts = { { input = { discriminator = "retimed", input = track.sound, start_seconds = start_seconds, speed = 1 }, duration_seconds = duration_seconds } } }, language = track.language, title = track.title }
	end
	for i, subtitle_track in ipairs(video.subtitle_tracks) do
		subtitle_tracks[i] = { subtitles = { discriminator = "sequence", parts = { { input = { discriminator = "retimed", input = subtitle_track.subtitles, start_seconds = start_seconds }, duration_seconds = duration_seconds } } }, language = subtitle_track.language, title = subtitle_track.title }
	end
	for _, chapter in ipairs(video.chapters) do
		if chapter.start_seconds <= start_seconds then current_chapter = chapter elseif chapter.start_seconds < end_seconds then chapters[#chapters + 1] = { start_seconds = chapter.start_seconds - start_seconds, title = chapter.title } end
	end
	if current_chapter then table.insert(chapters, 1, { start_seconds = 0, title = current_chapter.title }) end
	return { duration_seconds = duration_seconds, image = image and { discriminator = "sequence", parts = { { input = { discriminator = "retimed", input = image, start_seconds = start_seconds, speed = 1 }, duration_seconds = duration_seconds } } } or nil,
		frames_per_second = video.frames_per_second, sound_tracks = sound_tracks, subtitle_tracks = subtitle_tracks, chapters = chapters, metadata_tags = video.metadata_tags, cover_image = video.cover_image }
end

-- Scales the image to the largest size that fits into the bounds, and centers it. The rest is transparent.
local function fit_into_bounds(image, bounds)
	--: is(image, images.ImageComposition)
	--: is(bounds, pixel_buffer.ImageBounds)
	--: returns(images.ImageComposition)
	local image_bounds = images.get_initial_bounds(image)
	if not image_bounds or image_bounds.width_px == bounds.width_px and image_bounds.height_px == bounds.height_px and image_bounds.left_px == bounds.left_px and image_bounds.top_px == bounds.top_px then return image end
	local scale = min(bounds.width_px / image_bounds.width_px, bounds.height_px / image_bounds.height_px)
	local width, height = max(1, math.floor(image_bounds.width_px * scale + 0.5)), max(1, math.floor(image_bounds.height_px * scale + 0.5))
	local resized = scale == 1 and image or { discriminator = "resized", input = image, width_px = width, height_px = height, kernel = nil, mixing_space = nil } --: is(resized, images.ImageComposition)
	local resized_bounds = images.get_initial_bounds(resized) or bounds
	return { discriminator = "cropped", left_px = bounds.left_px, top_px = bounds.top_px, width_px = bounds.width_px, height_px = bounds.height_px, input = { discriminator = "translated", input = resized, mixing_space = nil,
		x_offset_px = math.floor(bounds.left_px + (bounds.width_px - width) / 2 - resized_bounds.left_px + 0.5), y_offset_px = math.floor(bounds.top_px + (bounds.height_px - height) / 2 - resized_bounds.top_px + 0.5) } }
end

local function concatenate_two(first_video, second_video, fade_seconds)
	--: is(first_video, VideoComposition)
	--: is(second_video, VideoComposition)
	--: is(fade_seconds, Number)
	--: returns(VideoComposition)
	fade_seconds = max(0, min(fade_seconds, first_video.duration_seconds, second_video.duration_seconds))
	local second_start_seconds, sound_tracks, subtitle_tracks, chapters = first_video.duration_seconds - fade_seconds, {}, {}, {}
	--: is(sound_tracks, List(SoundTrack))
	--: is(subtitle_tracks, List(SubtitleTrack))
	--: is(chapters, List(VideoChapter))
	local silence = { discriminator = "silence" } --: is(silence, sounds.SoundComposition)
	for i = 1, max(#first_video.sound_tracks, #second_video.sound_tracks) do
		local first_track, second_track = first_video.sound_tracks[i], second_video.sound_tracks[i]
		local first_sound, second_sound = first_track and first_track.sound or silence, second_track and second_track.sound or silence
		local sound = fade_seconds > 0 and sounds.create_crossfade(first_sound, first_video.duration_seconds, second_sound, fade_seconds) or { discriminator = "sequence", parts = { { input = first_sound, duration_seconds = first_video.duration_seconds }, { input = second_sound, duration_seconds = nil } } } --: is(sound, sounds.SoundComposition)
		sound_tracks[i] = { sound = sound, language = first_track and first_track.language or second_track and second_track.language or nil, title = first_track and first_track.title or second_track and second_track.title or nil }
	end
	for i = 1, max(#first_video.subtitle_tracks, #second_video.subtitle_tracks) do
		local first_track, second_track = first_video.subtitle_tracks[i], second_video.subtitle_tracks[i]
		local no_lines = { discriminator = "lines", lines = {} } --: is(no_lines, SubtitleComposition)
		subtitle_tracks[i] = { subtitles = { discriminator = "sequence", parts = { { input = first_track and first_track.subtitles or no_lines, duration_seconds = second_start_seconds }, { input = second_track and second_track.subtitles or no_lines, duration_seconds = second_video.duration_seconds } } },
			language = first_track and first_track.language or second_track and second_track.language or nil, title = first_track and first_track.title or second_track and second_track.title or nil }
	end
	for _, chapter in ipairs(first_video.chapters) do if chapter.start_seconds < second_start_seconds then chapters[#chapters + 1] = chapter end end
	for _, chapter in ipairs(second_video.chapters) do chapters[#chapters + 1] = { start_seconds = second_start_seconds + chapter.start_seconds, title = chapter.title } end
	local first_image, second_image, image = first_video.image, second_video.image, nil
	--: is(image, Optional(images.ImageComposition))
	if first_image or second_image then
		local black = { discriminator = "color", color = { red = 0, green = 0, blue = 0, opacity = 1 } } --: is(black, images.ImageComposition)
		local bounds = first_image and images.get_initial_bounds(first_image) or second_image and images.get_initial_bounds(second_image) or nil
		local shown_first, shown_second = first_image or black, second_image or black
		if bounds then shown_second = fit_into_bounds(shown_second, bounds) end
		image = fade_seconds > 0 and images.create_crossfade(shown_first, first_video.duration_seconds, shown_second, fade_seconds) or { discriminator = "sequence", parts = { { input = shown_first, duration_seconds = first_video.duration_seconds }, { input = shown_second, duration_seconds = nil } } } --: is(image, images.ImageComposition)
	end
	return { duration_seconds = second_start_seconds + second_video.duration_seconds, image = image, frames_per_second = first_video.frames_per_second or second_video.frames_per_second, sound_tracks = sound_tracks, subtitle_tracks = subtitle_tracks, chapters = chapters, metadata_tags = first_video.metadata_tags, cover_image = first_video.cover_image }
end

-- Returns the videos one after the other. Each one fades in during the last fade_seconds of the previous one, which can be 0.
-- The result has the size, metadata and cover of the first video. The first sound tracks follow each other, then the second ones, and so
-- on. Missing tracks are silent.
function M.concatenate_videos(videos, fade_seconds)
	--: is(videos, List(VideoComposition))
	--: is(fade_seconds, Number)
	--: returns(VideoComposition)
	local result = videos[1] or { duration_seconds = 0, image = nil, frames_per_second = nil, sound_tracks = {}, subtitle_tracks = {}, chapters = {}, metadata_tags = {}, cover_image = nil } --: is(result, VideoComposition)
	for i = 2, #videos do
		local video = videos[i]
		if video then result = concatenate_two(result, video, fade_seconds) end
	end
	return result
end

-- Returns the error message if the video can't be rendered, otherwise nil. Videos have to be finite.
function M.find_video_error(video)
	--: is(video, VideoComposition)
	--: returns(Optional(String))
	if not (video.duration_seconds >= 0 and video.duration_seconds < math.huge) then return "a film needs an end" end
	local frames_per_second, image = video.frames_per_second, video.image
	if frames_per_second and not (frames_per_second > 0 and frames_per_second < math.huge) then return "a film needs more than 0 pictures a second" end
	if image then
		local error_message = images.find_image_error(image)
		if error_message then return error_message end
		if not images.get_initial_bounds(image) then return "the picture goes on for ever: frame it first" end
	end
	local cover = video.cover_image
	if cover then
		local error_message = images.find_image_error(cover)
		if error_message then return error_message end
		if not images.get_initial_bounds(cover) then return "the cover goes on for ever: frame it first" end
	end
	for _, track in ipairs(video.sound_tracks) do
		local error_message = sounds.find_sound_error(track.sound)
		if error_message then return error_message end
	end
	return nil
end

M.SubtitleSource = SubtitleSource
M.videos_interface_function_effects = {
	[SubtitleSource.read_lines] = { changes_nothing_observable = true },
}
--: is(M.videos_interface_function_effects, Map(InterfaceMember, results.InterfaceFunctionEffects))

return M
