-- Plays a video file with video.video_player as a CompositionPlayer.
local videos = require("media.videos")
local pixel_buffer = require("media.pixel_buffer")
local video_library = require("video.video_reader")
local memories = require("bind.memory")
local video_player = require("video.video_player")
local composition_player = require("media.composition_player")

local function rotate_image(memory, image, degrees)
	--: is(memory, memories.Memory)
	--: is(image, pixel_buffer.RgbaImage)
	--: is(degrees, Number)
	--: returns(pixel_buffer.RgbaImage)
	local quarter_turns = math.floor(degrees / 90 + 0.5) % 4
	if quarter_turns == 0 then return image end
	local width_px, height_px, old_values = image.bounds.width_px, image.bounds.height_px, image.rgba_values
	local new_width_px, new_height_px = width_px, height_px
	if quarter_turns ~= 2 then new_width_px, new_height_px = height_px, width_px end
	local rgba_image = pixel_buffer.create_image(memory, { left_px = 0, top_px = 0, width_px = new_width_px, height_px = new_height_px })
	for y = 0, height_px - 1 do
		for x = 0, width_px - 1 do
			local new_x_px, new_y_px = width_px - 1 - x, height_px - 1 - y
			if quarter_turns == 1 then new_x_px, new_y_px = height_px - 1 - y, x elseif quarter_turns == 3 then new_x_px, new_y_px = y, width_px - 1 - x end
			for channel = 0, 3 do rgba_image.rgba_values:set((new_y_px * new_width_px + new_x_px) * 4 + channel, old_values:get((y * width_px + x) * 4 + channel)) end
		end
	end
	return rgba_image
end

-- player: for the file that the composition was opened from.
-- rotation_degrees_clockwise: how to rotate the images, which the player returns as they are stored in the file.
-- subtitle_numbers: the numbers in the file of the composition's subtitle tracks.
return function(memory, player, video, rotation_degrees_clockwise, subtitle_numbers)
	--: is(memory, memories.Memory)
	--: is(player, video_player.Player)
	--: is(video, videos.VideoComposition)
	--: is(rotation_degrees_clockwise, Number)
	--: is(subtitle_numbers, List(Number))
	--: returns(composition_player.CompositionPlayer)
	local last_frame, image, last_library_lines, subtitle_lines = nil, nil, nil, {}
	--: is(last_frame, Optional(video_library.VideoFrame))
	--: is(image, Optional(pixel_buffer.RgbaImage))
	--: is(last_library_lines, Optional(List(video_library.DecodedSubtitleLine)))
	--: is(subtitle_lines, List(videos.SubtitleLine))
	local sound_tracks, subtitle_tracks = composition_player.describe_tracks(video)
	local player_for_composition = { duration_seconds = video.duration_seconds, sound_tracks = sound_tracks, subtitle_tracks = subtitle_tracks, chapters = video.chapters, get_snapshot = function()
		local frame, position_seconds = player:get_current_frame()
		if frame and frame ~= last_frame then last_frame, image = frame, rotate_image(memory, pixel_buffer.image_from_pixel_image(memory, frame, 0, 0), rotation_degrees_clockwise) end
		local library_lines = player:get_subtitle_lines()
		if library_lines ~= last_library_lines then
			last_library_lines, subtitle_lines = library_lines, {}
			for i, line in ipairs(library_lines) do subtitle_lines[i] = { start_seconds = line.start_seconds, duration_seconds = line.duration_seconds, text = line.text } end
		end
		return { image = image, subtitle_lines = subtitle_lines, position_seconds = position_seconds, is_playing = player.is_playing, has_ended = player.has_playback_ended, error_message = player.error_message }
	end, play = function() player:play() end, pause = function() player:pause() end, seek_to = function(position_seconds)
		last_frame, image = nil, nil
		player:seek(math.max(0, math.min(video.duration_seconds, position_seconds)))
	end, scrub_to = function(position_seconds) player:scrub_to(math.max(0, math.min(video.duration_seconds, position_seconds))) end, step_frames = video.image and function(frame_count) player:step_frames(math.floor(frame_count + 0.5)) end or nil, set_speed = function(speed) player:set_speed(math.max(composition_player.MIN_SPEED, math.min(composition_player.MAX_SPEED, speed))) end, set_volume = function(share) player:set_volume(math.max(0, math.min(1, share))) end,
		select_sound_track = function(track_number) player:select_sound_track(track_number) end, select_subtitle_track = function(track_number) player:select_subtitle_track(track_number and subtitle_numbers[track_number], nil) end, close = function() player:close() end } --: is(player_for_composition, composition_player.CompositionPlayer)
	return player_for_composition
end
