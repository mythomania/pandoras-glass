-- Plays a composition as live media in real time, for example a test image. Images that can't be rendered in time are dropped.
local videos = require("media.videos")
local live_media = require("media.live_media")
local memories = require("bind.memory")
local audio_mixing = require("media.audio_mixing")
local rendering = require("media.rendering")
local results = require("results")

local floor, min = math.floor, math.min

--: RenderedLiveMediaOptions = { event_loop = results.EventLoop, memory = memories.Memory, renderer = rendering.StepRenderer, mixer = audio_mixing.StepMixer }
--: RenderedLiveFormats = { frames_per_second = Number, samples_per_second = Number, channels = Number }
-- The duration of the sound that is delivered at once.
local CHUNK_SECONDS = 0.05

-- Returns nil and the error message if the image is unbounded. The composition starts again each time that receive() is called.
return function(options, video, requested_formats)
	--: is(options, RenderedLiveMediaOptions)
	--: is(video, videos.VideoComposition)
	--: is(requested_formats, RenderedLiveFormats)
	--: returns(Optional(live_media.LiveMedia), Optional(String))
	local event_loop, samples_per_second, channels, sound_track = options.event_loop, requested_formats.samples_per_second, requested_formats.channels, video.sound_tracks[1]
	local image_source, sound, image_format = nil, sound_track and sound_track.sound, nil
	--: is(image_format, Optional(live_media.LiveImageFormat))
	if video.image then image_source = rendering.create_image_source({ event_loop = event_loop, memory = options.memory, renderer = options.renderer }, video.image, 1, video.duration_seconds) end
	if video.image and not image_source then return nil, "its picture has no edges" end
	if image_source then image_format = { width_px = image_source.width_px, height_px = image_source.height_px, frames_per_second = requested_formats.frames_per_second } end
	return { image_format = image_format, sound_format = sound and { channels = channels, samples_per_second = samples_per_second } or nil, receive = function(listener, callback)
		--: is(listener, live_media.LiveMediaListener)
		--: is(callback, results.ResultCallback(results.NoValue))
		local start_ms, is_finished, rendering_operation, mixing_operation = event_loop.now_ms(), false, nil, nil
		--: is(rendering_operation, Optional(results.Operation))
		--: is(mixing_operation, Optional(results.Operation))
		local active_media_count = (image_source and listener.on_image and 1 or 0) + (sound and listener.on_sound and 1 or 0)
		local function finish(result)
			--: is(result, results.Result(results.NoValue))
			--: returns()
			if is_finished then return end
			is_finished = true
			if rendering_operation then rendering_operation.cancel() end
			if mixing_operation then mixing_operation.cancel() end
			callback(result)
		end
		local function end_medium()
			--: returns()
			active_media_count = active_media_count - 1
			if active_media_count <= 0 then finish(results.success_without_value) end
		end
		local function get_elapsed_seconds()
			--: returns(Number)
			return (event_loop.now_ms() - start_ms) / 1000
		end

		local function deliver_image(frame_number)
			--: is(frame_number, Number)
			--: returns()
			local on_image = listener.on_image
			if is_finished or not image_source or not on_image then return end
			local timestamp_seconds = frame_number / requested_formats.frames_per_second
			if timestamp_seconds >= video.duration_seconds - 1e-9 then return end_medium() end
			rendering_operation = image_source.read_image(timestamp_seconds, function(result)
				if is_finished then return end
				if result.discriminator ~= "done" then return finish(result) end
				on_image({ image = result.value, timestamp_seconds = timestamp_seconds })
				local next_frame_number = frame_number + 1
				local due_frame_number = floor(min(get_elapsed_seconds(), video.duration_seconds) * requested_formats.frames_per_second)
				if due_frame_number > next_frame_number then
					listener.on_samples_lost({ media_kind = "images", duration_seconds = (due_frame_number - next_frame_number) / requested_formats.frames_per_second })
					next_frame_number = due_frame_number
				end
				event_loop.schedule(function() deliver_image(next_frame_number) end, start_ms + next_frame_number / requested_formats.frames_per_second * 1000)
			end)
		end
		-- Sound is delivered once its time has passed, as from a microphone.
		local function deliver_sound(first_sample)
			--: is(first_sample, Number)
			--: returns()
			local on_sound = listener.on_sound
			if is_finished or not sound or not on_sound then return end
			local sample_count = min(floor(CHUNK_SECONDS * samples_per_second + 0.5), floor(video.duration_seconds * samples_per_second + 0.5) - first_sample)
			if sample_count <= 0 then return end_medium() end
			mixing_operation = audio_mixing.mix_sound({ event_loop = event_loop, memory = options.memory, mixer = options.mixer }, { sound = sound, samples_per_second = samples_per_second, channels = channels, first_sample = first_sample, sample_count = sample_count }, function(result)
				if is_finished then return end
				if result.discriminator ~= "done" then return finish(result) end
				event_loop.schedule(function()
					if is_finished then return end
					on_sound({ samples = result.value, timestamp_seconds = first_sample / samples_per_second })
					deliver_sound(first_sample + sample_count)
				end, start_ms + (first_sample + sample_count) / samples_per_second * 1000)
			end)
		end
		event_loop.schedule(function()
			if active_media_count == 0 then return finish(results.success_without_value) end
			deliver_image(0)
			deliver_sound(0)
		end, event_loop.now_ms())
		return { cancel = function() event_loop.schedule(function() finish({ discriminator = "stopped" }) end, event_loop.now_ms()) end }
	end }, nil
end
