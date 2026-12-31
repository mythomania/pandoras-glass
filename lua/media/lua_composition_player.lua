-- Plays any composition, including one that was just edited: it renders and mixes shortly before playback. docs/making.md
--
-- Drops images that take longer to render than they are shown, so that images and sound stay together. If the sound can't be mixed, the
-- rest is played without it.
local videos = require("media.videos")
local pixel_buffer = require("media.pixel_buffer")
local memories = require("bind.memory")
local audio_mixing = require("media.audio_mixing")
local sound_output = require("audio_io.sound_output")
local rendering = require("media.rendering")
local images = require("media.images")
local composition_player = require("media.composition_player")
local results = require("results")
local sounds = require("media.sounds")

local floor, max, min = math.floor, math.max, math.min

-- scale: rendered pixels per pixel of the composition.
--: LuaCompositionPlayerOptions = { event_loop = results.EventLoop, memory = memories.Memory, renderer = rendering.StepRenderer, mixer = audio_mixing.StepMixer, sound_output = sound_output.SoundOutput, scale = Number }
--: RenderedFrame = { position_seconds = Number, image = pixel_buffer.RgbaImage }
--: SoundChunk = { first_sample = Number, sample_count = Number, samples = Optional(sounds.SoundSamples) }

-- How much sound is mixed at once, how much is prepared before it's requested, and how much is kept after that.
local CHUNK_SECONDS, MIXED_AHEAD_SECONDS, KEPT_SECONDS = 0.25, 1, 1
-- Sound at a different speed is mixed in blocks of ten seconds (media.audio_mixing), so it's requested in few chunks.
local STRETCHED_CHUNK_SECONDS = 5
-- How many frames are rendered ahead.
local MAX_FRAMES_AHEAD = 3
-- For videos that don't have a frame rate.
local DEFAULT_FRAMES_PER_SECOND = 25
-- After this many consecutive failures, no more frames are requested until the position is changed.
local MAX_FAILURES = 5
-- The duration for which subtitles are read at once.
local SUBTITLE_RANGE_SECONDS = 30
-- How often the player checks whether the end is reached.
local UPDATE_INTERVAL_MS = 50
local MAX_SAMPLES_PER_SECOND = 384000

-- Returns nil and the error message if the video is invalid.
return function(options, video)
	--: is(options, LuaCompositionPlayerOptions)
	--: is(video, videos.VideoComposition)
	--: returns(Optional(composition_player.CompositionPlayer), Optional(String))
	local video_error = videos.find_video_error(video)
	if video_error then return nil, video_error end
	local event_loop, memory, rendered_source = options.event_loop, options.memory, nil
	--: is(rendered_source, Optional(images.MediaImageSource))
	if video.image then
		rendered_source = rendering.create_image_source({ event_loop = event_loop, memory = memory, renderer = options.renderer }, video.image, options.scale, video.duration_seconds)
		if not rendered_source then return nil, "its picture has no edges" end
	end
	local frames_per_second = video.frames_per_second or DEFAULT_FRAMES_PER_SECOND
	local paused_position_seconds, speed, volume, is_playing, has_ended, is_closed, error_message = 0, 1, 1, false, false, false, nil
	--: is(error_message, Optional(String))
	local sound_track_number, subtitle_track_number = video.sound_tracks[1] and 1 or nil, nil
	--: is(sound_track_number, Optional(Number))
	--: is(subtitle_track_number, Optional(Number))
	-- During playback: the sound stream, or when playback without sound started.
	local sound_stream, start_ms, samples_per_second = nil, 0, 48000
	--: is(sound_stream, Optional(sound_output.Playback))
	-- Incremented to invalidate everything that was requested before.
	local sound_generation, image_generation, subtitle_generation = 0, 0, 0

	local function get_position_seconds()
		--: returns(Number)
		local current_stream = sound_stream
		if not is_playing then return paused_position_seconds end
		if current_stream then return min(video.duration_seconds, current_stream:get_position_samples() / samples_per_second * speed) end
		return min(video.duration_seconds, paused_position_seconds + (event_loop.now_ms() - start_ms) / 1000 * speed)
	end

	-- Images --------------------------------------------------------------------
	local rendered_frame, frames_ahead, last_requested_seconds, rendering_operation, failure_count = nil, {}, nil, nil, 0
	--: is(rendered_frame, Optional(RenderedFrame))
	--: is(frames_ahead, List(RenderedFrame))
	--: is(last_requested_seconds, Optional(Number))
	--: is(rendering_operation, Optional(results.Operation))
	local rendering_duration_ms = 0
	-- Whether playback continues after scrubbing, and which frame was rendered last.
	local is_scrubbing, resumes_after_scrubbing, scrubbed_frame_seconds = false, false, nil
	--: is(scrubbed_frame_seconds, Optional(Number))
	local function show_due_frames()
		--: returns()
		local position_seconds = get_position_seconds()
		while true do
			local next_frame = frames_ahead[1]
			if not next_frame or next_frame.position_seconds > position_seconds + 1e-6 then break end
			rendered_frame = next_frame
			table.remove(frames_ahead, 1)
		end
	end
	local render_ahead
	function render_ahead()
		--: returns()
		local image_source = rendered_source
		if not image_source or rendering_operation or is_closed or is_scrubbing or #frames_ahead >= MAX_FRAMES_AHEAD or failure_count >= MAX_FAILURES then return end
		local position_seconds, previous_request_seconds = get_position_seconds(), last_requested_seconds
		local frame_seconds = floor(position_seconds * frames_per_second + 1e-6) / frames_per_second
		if previous_request_seconds then
			if not is_playing and #frames_ahead > 0 then return end
			frame_seconds = floor(previous_request_seconds * frames_per_second + 1.5) / frames_per_second
			-- The frame is already late, so this estimates where playback will be once it's rendered.
			if is_playing and frame_seconds < position_seconds - 1 / frames_per_second * speed then frame_seconds = floor((position_seconds + min(rendering_duration_ms, 1000) / 1000 * speed) * frames_per_second + 1e-6) / frames_per_second end
		end
		if frame_seconds >= video.duration_seconds - 1e-9 and previous_request_seconds then return end
		frame_seconds = max(0, min(frame_seconds, video.duration_seconds - 1e-9))
		local generation, request_ms = image_generation, event_loop.now_ms()
		last_requested_seconds = frame_seconds
		-- Reads in the middle of the frame's display time, because files round the timestamps.
		rendering_operation = image_source.read_image(min(frame_seconds + 0.5 / frames_per_second, video.duration_seconds), function(result)
			if generation ~= image_generation or is_closed then return end
			rendering_operation, rendering_duration_ms = nil, event_loop.now_ms() - request_ms
			if result.discriminator == "done" then
				local frame = { position_seconds = frame_seconds, image = result.value } --: is(frame, RenderedFrame)
				frames_ahead[#frames_ahead + 1] = frame
				failure_count = 0
				-- Wakes up whoever waits for events once the frame is due.
				if is_playing then event_loop.schedule(function() end, event_loop.now_ms() + max(0, frame_seconds - get_position_seconds()) / speed * 1000) end
			else error_message, failure_count = results.error_message_from_result(result), failure_count + 1 end
			show_due_frames()
			render_ahead()
		end)
	end
	local function discard_frames()
		--: returns()
		image_generation = image_generation + 1
		if rendering_operation then rendering_operation.cancel() end
		rendering_operation, frames_ahead, last_requested_seconds, failure_count = nil, {}, nil, 0
	end
	-- Renders one frame after the other, each for the current position. If each change restarted the rendering, no frame would be finished
	-- while the user is scrubbing.
	local function render_scrubbed_frame()
		--: returns()
		local image_source, frame_seconds, generation = rendered_source, max(0, min(floor(paused_position_seconds * frames_per_second + 1e-6) / frames_per_second, video.duration_seconds - 1e-9)), image_generation
		if not image_source or rendering_operation or not is_scrubbing or scrubbed_frame_seconds == frame_seconds then return end
		scrubbed_frame_seconds = frame_seconds
		rendering_operation = image_source.read_image(min(frame_seconds + 0.5 / frames_per_second, video.duration_seconds), function(result)
			if generation ~= image_generation or is_closed then return end
			rendering_operation = nil
			if result.discriminator == "done" then rendered_frame = { position_seconds = frame_seconds, image = result.value } else error_message = results.error_message_from_result(result) end
			render_scrubbed_frame()
		end)
	end

	-- Sound ---------------------------------------------------------------------
	local function stop_sound()
		--: returns()
		sound_generation = sound_generation + 1
		if sound_stream then sound_stream:stop() end
		sound_stream = nil
	end
	-- One sample of the stream corresponds to `speed` samples of the video, from its beginning on.
	local function start_sound(sound_track)
		--: is(sound_track, videos.SoundTrack)
		--: returns()
		local original_sound, sound_speed, generation, is_mixing = sound_track.sound, speed, sound_generation, false
		if original_sound.discriminator == "source" and original_sound.source.samples_per_second <= MAX_SAMPLES_PER_SECOND and original_sound.source.samples_per_second % 1 == 0 then samples_per_second = original_sound.source.samples_per_second else samples_per_second = 48000 end
		local stretched_sound = { discriminator = "time-stretched", input = original_sound, speed = sound_speed } --: is(stretched_sound, sounds.SoundComposition)
		local sound = sound_speed == 1 and original_sound or stretched_sound
		local channels, start_sample = min(2, sounds.get_channels(sound_track.sound)), floor(paused_position_seconds / sound_speed * samples_per_second + 0.5)
		local total_samples, chunks, requested_until_sample = floor(video.duration_seconds / sound_speed * samples_per_second + 0.5), {}, start_sample
		--: is(chunks, List(SoundChunk))
		local mix_ahead
		function mix_ahead()
			--: returns()
			local last_chunk = chunks[#chunks]
			local first_sample = last_chunk and last_chunk.first_sample + last_chunk.sample_count or start_sample
			if is_mixing or generation ~= sound_generation or first_sample >= total_samples or first_sample >= requested_until_sample + MIXED_AHEAD_SECONDS * samples_per_second then return end
			is_mixing = true
			local sample_count = min(total_samples - first_sample, floor((sound_speed == 1 and CHUNK_SECONDS or STRETCHED_CHUNK_SECONDS) * samples_per_second))
			audio_mixing.mix_sound({ event_loop = event_loop, memory = memory, mixer = options.mixer }, { sound = sound, samples_per_second = samples_per_second, channels = channels, first_sample = first_sample, sample_count = sample_count }, function(result)
				if generation ~= sound_generation then return end
				is_mixing = false
				local samples = nil --: is(samples, Optional(sounds.SoundSamples))
				if result.discriminator == "done" then samples = result.value else error_message = results.error_message_from_result(result) end
				chunks[#chunks + 1] = { first_sample = first_sample, sample_count = sample_count, samples = samples }
				mix_ahead()
			end)
		end
		mix_ahead()
		sound_stream = options.sound_output:play({ samples_per_second = samples_per_second, channels = channels, sample_count = total_samples, read_samples = function(first_sample, sample_count)
			requested_until_sample = max(requested_until_sample, first_sample + sample_count)
			while true do
				local oldest_chunk = chunks[1]
				if not oldest_chunk or oldest_chunk.first_sample + oldest_chunk.sample_count >= first_sample - KEPT_SECONDS * samples_per_second then break end
				table.remove(chunks, 1)
			end
			mix_ahead()
			local result, filled_count = memory.Floats(max(1, sample_count * channels)), 0
			for _, chunk in ipairs(chunks) do
				local offset_in_chunk = first_sample + filled_count - chunk.first_sample
				if filled_count < sample_count and offset_in_chunk >= 0 and offset_in_chunk < chunk.sample_count then
					local copied_count = min(sample_count - filled_count, chunk.sample_count - offset_in_chunk)
					if chunk.samples then result:copy(filled_count * channels, chunk.samples.interleaved_samples, offset_in_chunk * channels, copied_count * channels) end
					filled_count = filled_count + copied_count
				end
			end
			return filled_count == sample_count and result or nil
		end }, { volume = volume, start_sample = start_sample })
	end

	-- Subtitles -----------------------------------------------------------------
	local loaded_lines, loaded_start_seconds, loaded_end_seconds, reading_operation = {}, 0, 0, nil
	--: is(loaded_lines, List(videos.SubtitleLine))
	--: is(reading_operation, Optional(results.Operation))
	local function discard_lines()
		--: returns()
		subtitle_generation = subtitle_generation + 1
		if reading_operation then reading_operation.cancel() end
		loaded_lines, loaded_start_seconds, loaded_end_seconds, reading_operation = {}, 0, 0, nil
	end
	local function load_lines()
		--: returns()
		local subtitle_track, position_seconds, generation = video.subtitle_tracks[subtitle_track_number or 0], get_position_seconds(), subtitle_generation
		if not subtitle_track or reading_operation or is_closed or position_seconds >= loaded_start_seconds and position_seconds + SUBTITLE_RANGE_SECONDS / 3 < loaded_end_seconds then return end
		reading_operation = videos.read_subtitle_lines(event_loop, subtitle_track.subtitles, position_seconds, position_seconds + SUBTITLE_RANGE_SECONDS, function(result)
			if generation ~= subtitle_generation then return end
			reading_operation = nil
			-- Subtitles that can't be read aren't requested again and again.
			loaded_start_seconds, loaded_end_seconds = position_seconds, position_seconds + SUBTITLE_RANGE_SECONDS
			if result.discriminator == "done" then loaded_lines = result.value else error_message = results.error_message_from_result(result) end
		end)
	end

	-- Clock ---------------------------------------------------------------------
	local function stop_playback()
		--: returns()
		paused_position_seconds = get_position_seconds()
		is_playing = false
		stop_sound()
	end
	local is_update_scheduled = false
	local update
	local function schedule_update()
		--: returns()
		if is_update_scheduled then return end
		is_update_scheduled = true
		event_loop.schedule(update, event_loop.now_ms() + UPDATE_INTERVAL_MS)
	end
	function update()
		--: returns()
		is_update_scheduled = false
		if is_closed or not is_playing then return end
		if get_position_seconds() >= video.duration_seconds - 1e-6 then
			stop_playback()
			paused_position_seconds, has_ended = video.duration_seconds, true
			return show_due_frames()
		end
		show_due_frames()
		render_ahead()
		load_lines()
		schedule_update()
	end
	local function start_playback()
		--: returns()
		is_playing, start_ms = true, event_loop.now_ms()
		local sound_track = video.sound_tracks[sound_track_number or 0]
		if sound_track then start_sound(sound_track) end
		render_ahead()
		schedule_update()
	end
	-- Stops playback, calls change, and continues playback if it was playing.
	local function change_while_stopped(change)
		--: is(change, Function({}, {}))
		--: returns()
		if is_closed then return end
		local was_playing = is_playing
		if was_playing then stop_playback() end
		change()
		if was_playing then start_playback() end
	end
	local function seek_to(position_seconds)
		--: is(position_seconds, Number)
		--: returns()
		local resumes = is_scrubbing and resumes_after_scrubbing
		is_scrubbing, resumes_after_scrubbing, scrubbed_frame_seconds = false, false, nil
		change_while_stopped(function()
			paused_position_seconds, has_ended, rendered_frame, error_message = max(0, min(video.duration_seconds, position_seconds)), false, nil, nil
			discard_frames()
		end)
		if resumes then start_playback() end
		render_ahead()
		load_lines()
	end
	local function scrub_to(position_seconds)
		--: is(position_seconds, Number)
		--: returns()
		if is_closed then return end
		if not is_scrubbing then
			resumes_after_scrubbing = is_playing
			if is_playing then stop_playback() end
			discard_frames()
			is_scrubbing = true
		end
		paused_position_seconds, has_ended = max(0, min(video.duration_seconds, position_seconds)), false
		render_scrubbed_frame()
		load_lines()
	end
	local function step_frames(frame_count)
		--: is(frame_count, Number)
		--: returns()
		if is_closed then return end
		if is_scrubbing then seek_to(paused_position_seconds) end
		if is_playing then stop_playback() end
		local last_frame = max(0, math.ceil(video.duration_seconds * frames_per_second - 1e-6) - 1)
		local frame_number = min(last_frame, floor(paused_position_seconds * frames_per_second + 1e-6)) + floor(frame_count + 0.5)
		paused_position_seconds, has_ended = max(0, min(last_frame, frame_number)) / frames_per_second, false
		discard_frames()
		render_ahead()
		load_lines()
	end

	render_ahead()
	local sound_tracks, subtitle_tracks = composition_player.describe_tracks(video)
	local player = { duration_seconds = video.duration_seconds, sound_tracks = sound_tracks, subtitle_tracks = subtitle_tracks, chapters = video.chapters, get_snapshot = function()
		show_due_frames()
		render_ahead()
		local position_seconds, subtitle_lines, frame = get_position_seconds(), {}, rendered_frame
		--: is(subtitle_lines, List(videos.SubtitleLine))
		for i, line in ipairs(loaded_lines) do
			local next_line = loaded_lines[i + 1]
			local end_seconds = line.start_seconds + (line.duration_seconds or next_line and next_line.start_seconds - line.start_seconds or math.huge)
			if subtitle_track_number and line.start_seconds <= position_seconds + 1e-6 and end_seconds > position_seconds + 1e-6 then subtitle_lines[#subtitle_lines + 1] = line end
		end
		return { image = frame and frame.image, subtitle_lines = subtitle_lines, position_seconds = position_seconds, is_playing = is_playing or is_scrubbing and resumes_after_scrubbing, has_ended = has_ended, error_message = error_message or sound_stream and sound_stream.error_message or nil }
	end, play = function()
		if is_closed or is_playing then return end
		if is_scrubbing then
			resumes_after_scrubbing = true
			return
		end
		if has_ended then seek_to(0) end
		start_playback()
	end, pause = function()
		resumes_after_scrubbing = false
		if not is_playing then return end
		stop_playback()
		show_due_frames()
		-- The current frame may have been skipped because it was late.
		local frame, due_seconds = rendered_frame, floor(paused_position_seconds * frames_per_second + 1e-6) / frames_per_second
		if frame and frame.position_seconds < due_seconds - 1e-6 then discard_frames() end
		render_ahead()
	end, seek_to = seek_to, scrub_to = scrub_to, step_frames = rendered_source and step_frames or nil, set_speed = function(new_speed) change_while_stopped(function()
		speed = max(composition_player.MIN_SPEED, min(composition_player.MAX_SPEED, new_speed))
	end) end, set_volume = function(new_volume)
		volume = max(0, min(1, new_volume))
		if sound_stream then sound_stream:set_volume(volume) end
	end, select_sound_track = function(track_number) change_while_stopped(function() sound_track_number = track_number end) end, select_subtitle_track = function(track_number)
		discard_lines()
		subtitle_track_number = track_number
		load_lines()
	end, close = function()
		if is_closed then return end
		stop_playback()
		discard_frames()
		discard_lines()
		is_closed = true
	end } --: is(player, composition_player.CompositionPlayer)
	return player, nil
end
