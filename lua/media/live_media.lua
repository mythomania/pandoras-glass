-- Media that only exist at the moment, such as those of a camera, microphone, screen or stream. docs/making.md
local videos = require("media.videos")
local pixel_buffer = require("media.pixel_buffer")
local memories = require("bind.memory")
local audio_mixing = require("media.audio_mixing")
local images = require("media.images")
local results = require("results")
local sounds = require("media.sounds")

local floor, max, min = math.floor, math.max, math.min

local M = {}

-- All images have this size. frames_per_second: nil if unknown.
--: LiveImageFormat = { width_px = Number, height_px = Number, frames_per_second = Optional(Number) }
--: LiveSoundFormat = { channels = Number, samples_per_second = Number }
--: LiveMediaKind = OneOf("images", "sound")
-- timestamp_seconds: since the start of the source, on the same clock as the sound. The image can be kept, because it isn't changed
-- afterward.
--: LiveImage = { image = pixel_buffer.RgbaImage, timestamp_seconds = Number }
--: LiveSound = { samples = sounds.SoundSamples, timestamp_seconds = Number }
-- duration_seconds: how much is missing because the program was too slow or the source delivered nothing.
--: LostSamples = { media_kind = LiveMediaKind, duration_seconds = Number }
-- on_image(live_image), on_sound(live_sound): nil if not needed. The samples have no gaps except those that on_samples_lost() reports.
local LiveMediaListener = {} --: is_interface(LiveMediaListener)
LiveMediaListener.on_image = {} --: is_interface_field(LiveMediaListener.on_image, Optional(Function({ LiveImage }, {})))
LiveMediaListener.on_sound = {} --: is_interface_field(LiveMediaListener.on_sound, Optional(Function({ LiveSound }, {})))
function LiveMediaListener.on_samples_lost(lost_media_samples)
	--: is(lost_media_samples, LostSamples)
	--: returns()
end
-- image_format, sound_format: nil if the source has no images or no sound.
-- receive(listener, callback): receives everything from now on. Succeeds when the source ends by itself, and stops when it is canceled.
local LiveMedia = {} --: is_interface(LiveMedia)
LiveMedia.image_format = {} --: is_interface_field(LiveMedia.image_format, Optional(LiveImageFormat))
LiveMedia.sound_format = {} --: is_interface_field(LiveMedia.sound_format, Optional(LiveSoundFormat))
function LiveMedia.receive(live_media_listener, on_live_media_receive_result)
	--: is(live_media_listener, LiveMediaListener)
	--: is(on_live_media_receive_result, results.ResultCallback(results.NoValue))
	--: returns(results.Operation)
end
-- image_source: its image is always the latest one, regardless of the position. Reading waits until there is one. Use it in a SourcedImage
-- to blur or overlay live images.
-- operation: receives the images until it is canceled.
--: local LatestImageSource = { image_source = images.MediaImageSource, operation = results.Operation }
-- An image takes 8 bytes per pixel, so this is for a few seconds. media.recording writes long recordings to files.
--: local MemoryRecordingLimits = { max_duration_seconds = Number, max_bytes = Number }
--: local MemoryRecordingOptions = { event_loop = results.EventLoop, memory = memories.Memory }
-- cancel(): discards the recording. finish(): ends it, and the callback gets the video so far.
--: local MemoryRecording = { cancel = Function({}, {}), subscribe_to_progress = Optional(Function({ Function({ results.Progress }, {}) }, {})), finish = Function({}, {}) }
--: local RecordedImage = { timestamp_seconds = Number, image = pixel_buffer.RgbaImage }
--: local RecordedSound = { first_sample = Number, samples = sounds.SoundSamples }

-- Returns the data loss to report for images or sound that were dropped during a recording.
function M.create_lost_time_report(media_kind, duration_seconds)
	--: is(media_kind, LiveMediaKind)
	--: is(duration_seconds, Number)
	--: returns(results.DataLoss)
	return { lost_item_description = ("%.2f s of %s"):format(duration_seconds, media_kind == "images" and "pictures" or "sound"), reason = "they didn't come in time" }
end

-- Returns nil if the source has no images.
function M.create_latest_image_source(event_loop, live_media, callback)
	--: is(event_loop, results.EventLoop)
	--: is(live_media, LiveMedia)
	--: is(callback, results.ResultCallback(results.NoValue))
	--: returns(Optional(LatestImageSource))
	local image_format = live_media.image_format
	if not image_format then return nil end
	local latest_image, end_result, waiting_callbacks = nil, nil, {}
	--: is(latest_image, Optional(pixel_buffer.RgbaImage))
	--: is(end_result, Optional(results.ErrorResult))
	--: is(waiting_callbacks, Map(Number, results.ResultCallback(pixel_buffer.RgbaImage)))
	local request_count = 0
	local function answer_all(result)
		--: is(result, results.Result(pixel_buffer.RgbaImage))
		--: returns()
		local callbacks = waiting_callbacks
		waiting_callbacks = {}
		for _, waiting_callback in pairs(callbacks) do waiting_callback(result) end
	end
	local operation = live_media.receive({ on_image = function(live_image)
		local image = live_image.image
		latest_image = image
		answer_all(results.success(image))
	end, on_sound = nil, on_samples_lost = function() end }, function(result)
		local result_error = result
		if result_error.discriminator == "done" then end_result = results.failed("it ended before there was a picture") else end_result = result_error end
		local end_error = end_result
		if end_error then answer_all(end_error) end
		callback(result)
	end)
	return { operation = operation, image_source = { width_px = image_format.width_px, height_px = image_format.height_px, duration_seconds = nil, read_image = function(_, on_read)
		local rgba_image, ended_result = latest_image, end_result
		if rgba_image then return results.deliver_later(event_loop, on_read, results.success(rgba_image)) end
		if ended_result then return results.deliver_later(event_loop, on_read, ended_result) end
		request_count = request_count + 1
		local request_number = request_count
		waiting_callbacks[request_number] = on_read
		return { cancel = function()
			if not waiting_callbacks[request_number] then return end
			waiting_callbacks[request_number] = nil
			event_loop.schedule(function() on_read({ discriminator = "stopped" }) end, event_loop.now_ms())
		end }
	end } }
end

-- Records until finish() is called, a limit is reached or the source ends.
function M.record_to_memory(options, live_media, limits, callback)
	--: is(options, MemoryRecordingOptions)
	--: is(live_media, LiveMedia)
	--: is(limits, MemoryRecordingLimits)
	--: is(callback, results.ResultCallback(results.WithDataLosses(videos.VideoComposition)))
	--: returns(MemoryRecording)
	local event_loop, memory = options.event_loop, options.memory
	local recorded_images, recorded_sounds, byte_count, end_seconds, losses, lost_seconds = {}, {}, 0, 0, {}, {}
	--: is(recorded_images, List(RecordedImage))
	--: is(recorded_sounds, List(RecordedSound))
	--: is(losses, List(results.DataLoss))
	--: is(lost_seconds, Map(LiveMediaKind, Number))
	local operation_sequence, is_finished = results.create_operation_sequence_with_progress(), false
	local image_format, sound_format = live_media.image_format, live_media.sound_format

	local function finish()
		--: returns()
		if is_finished then return end
		is_finished = true
		operation_sequence.operation.cancel()
		for media_kind, duration_seconds in pairs(lost_seconds) do losses[#losses + 1] = M.create_lost_time_report(media_kind, duration_seconds) end
		if #recorded_images == 0 and #recorded_sounds == 0 then return callback(results.failed("nothing came")) end
		local video = { duration_seconds = end_seconds, image = nil, frames_per_second = image_format and image_format.frames_per_second, sound_tracks = {}, subtitle_tracks = {}, chapters = {}, metadata_tags = {}, cover_image = nil } --: is(video, videos.VideoComposition)
		local first_image = recorded_images[1]
		if image_format and first_image then
			video.image = { discriminator = "source", source = { width_px = image_format.width_px, height_px = image_format.height_px, duration_seconds = end_seconds, read_image = function(position_seconds, on_read)
				-- Finds the latest image at this position.
				local low_index, high_index, latest = 1, #recorded_images, first_image
				while low_index <= high_index do
					local middle_index = floor((low_index + high_index) / 2)
					local recorded_image = recorded_images[middle_index]
					if recorded_image and recorded_image.timestamp_seconds <= position_seconds + 1e-6 then latest, low_index = recorded_image, middle_index + 1 else high_index = middle_index - 1 end
				end
				return results.deliver_later(event_loop, on_read, results.success(latest.image))
			end } }
		end
		if sound_format and #recorded_sounds > 0 then
			local samples_per_second, channels = sound_format.samples_per_second, sound_format.channels
			local sound = { discriminator = "source", source = { channels = channels, samples_per_second = samples_per_second, duration_seconds = end_seconds, read_samples = function(sample_range, on_read)
				local first_sample, sample_count = sample_range.first_sample, sample_range.sample_count
				local result = audio_mixing.create_samples(memory, samples_per_second, channels, sample_count)
				for _, recorded_sound in ipairs(recorded_sounds) do
					local start_sample, end_sample = max(first_sample, recorded_sound.first_sample), min(first_sample + sample_count, recorded_sound.first_sample + recorded_sound.samples.sample_count)
					if end_sample > start_sample then result.interleaved_samples:copy((start_sample - first_sample) * channels, recorded_sound.samples.interleaved_samples, (start_sample - recorded_sound.first_sample) * channels, (end_sample - start_sample) * channels) end
				end
				return results.deliver_later(event_loop, on_read, results.success(result))
			end } } --: is(sound, sounds.SoundComposition)
			video.sound_tracks[1] = { sound = sound, language = nil, title = nil }
		end
		callback(results.success_with_data_losses(video, losses))
	end

	local function add_recorded(size_bytes, until_seconds)
		--: is(size_bytes, Number)
		--: is(until_seconds, Number)
		--: returns()
		byte_count, end_seconds = byte_count + size_bytes, max(end_seconds, until_seconds)
		operation_sequence.report_progress({ completed_count = min(end_seconds, limits.max_duration_seconds), total_count = limits.max_duration_seconds, unit = "seconds" })
		if end_seconds >= limits.max_duration_seconds or byte_count >= limits.max_bytes then
			if end_seconds < limits.max_duration_seconds then losses[#losses + 1] = { lost_item_description = ("what came after %.2f s"):format(end_seconds), reason = "there's no more room for it" } end
			-- Later, because the source is still in the middle of calling the listener.
			end_seconds = min(end_seconds, limits.max_duration_seconds)
			event_loop.schedule(finish, event_loop.now_ms())
		end
	end
	local listener = { on_image = nil, on_sound = nil, on_samples_lost = function(lost_samples) lost_seconds[lost_samples.media_kind] = (lost_seconds[lost_samples.media_kind] or 0) + lost_samples.duration_seconds end } --: is(listener, LiveMediaListener)
	if image_format then
		listener.on_image = function(live_image)
			local image, position_seconds = live_image.image, live_image.timestamp_seconds
			if is_finished or position_seconds >= limits.max_duration_seconds or byte_count >= limits.max_bytes then return end
			recorded_images[#recorded_images + 1] = { timestamp_seconds = position_seconds, image = image }
			add_recorded(image.bounds.width_px * image.bounds.height_px * 8, position_seconds + (image_format.frames_per_second and 1 / image_format.frames_per_second or 0))
		end
	end
	if sound_format then
		listener.on_sound = function(live_sound)
			local samples, position_seconds = live_sound.samples, live_sound.timestamp_seconds
			if is_finished or position_seconds >= limits.max_duration_seconds or byte_count >= limits.max_bytes then return end
			recorded_sounds[#recorded_sounds + 1] = { first_sample = floor(position_seconds * samples.samples_per_second + 0.5), samples = samples }
			add_recorded(samples.sample_count * samples.channels * 4, position_seconds + samples.sample_count / samples.samples_per_second)
		end
	end
	operation_sequence.set_current_operation(live_media.receive(listener, function(result)
		if is_finished then return end
		if result.discriminator == "done" then return finish() end
		if result.discriminator == "stopped" or #recorded_images == 0 and #recorded_sounds == 0 then
			is_finished = true
			return callback(result)
		end
		losses[#losses + 1] = { lost_item_description = ("what came after %.2f s"):format(end_seconds), reason = results.error_message_from_result(result) }
		finish()
	end))
	return { cancel = operation_sequence.operation.cancel, subscribe_to_progress = operation_sequence.operation.subscribe_to_progress, finish = function() event_loop.schedule(finish, event_loop.now_ms()) end }
end

M.LiveMediaListener, M.LiveMedia = LiveMediaListener, LiveMedia

return M
