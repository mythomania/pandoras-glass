-- Records live media (media.live_media) for any length of time. docs/making.md
--
-- A recording is a folder with numbered segments, "000001.mkv" and so on. Each one is a complete file that appears only when it is
-- finished, so a crash costs at most the last segment, and no more than that is in memory. VideoCutter.join() makes a single file of them.
local files = require("files.file")
local folders = require("folders.folder")
local pixel_buffer = require("media.pixel_buffer")
local live_media = require("media.live_media")
local memories = require("bind.memory")
local audio_mixing = require("media.audio_mixing")
local results = require("results")
local saving = require("media.saving")
local sounds = require("media.sounds")

local ceil, floor, max, min = math.ceil, math.floor, math.max, math.min

local M = {}

-- The average bitrate of the images.
--: ImageBitrate = { discriminator = "bitrate", image_bits_per_second = Number }
--: RecordingQuality = OneOf(saving.LosslessQuality, ImageBitrate)
-- folder: only for this recording. It fails if files with the names of the segments exist.
-- segment_duration_seconds: rounded up to whole frames.
-- quality: of the images. Sound is always lossless.
-- frames_per_second: that of the source if nil. If a frame is missed, the previous one is repeated.
--: RecordingOptions = { live_media = live_media.LiveMedia, folder = folders.Folder, segment_duration_seconds = Number, quality = RecordingQuality, frames_per_second = Optional(Number) }
--: RecordingSummary = { duration_seconds = Number, segment_count = Number }
-- supports_images: if false, images are lost, and only the sound is recorded.
-- record(recording_options, callback): canceling the operation is the normal way to end a recording. It then succeeds with what was
-- recorded so far, as it does when the source ends. If it fails after the first segment, it also succeeds and reports the rest as a data
-- loss. The progress is in seconds.
local Recorder = {} --: is_interface(Recorder)
Recorder.name = {} --: is_interface_field(Recorder.name, String)
Recorder.supports_images = {} --: is_interface_field(Recorder.supports_images, Boolean)
function Recorder.record(recording_options, on_recorder_record_result)
	--: is(recording_options, RecordingOptions)
	--: is(on_recorder_record_result, results.ResultCallback(results.WithDataLosses(RecordingSummary)))
	--: returns(results.Operation)
end

--: local LiveImageFormat = live_media.LiveImageFormat
--: local LiveSoundFormat = live_media.LiveSoundFormat
-- destination: the file to write.
--: local SegmentOptions = { destination = folders.EntryDestination, image_format = Optional(LiveImageFormat), frames_per_second = Number, sound_format = Optional(LiveSoundFormat), quality = RecordingQuality }
-- add_image(image, frame_number): shows the image from this frame of the segment on. The first frame_number is 0, and each one is larger
-- than the previous one. The last one is the last frame of the segment.
-- add_samples(samples): appends samples.
-- is_full(): whether the writer can't keep up. Images are dropped until it can.
-- finish(callback): called when the file is complete. discard(callback): called when the file is gone.
--: local SegmentWriter = { add_image = Function({ pixel_buffer.RgbaImage, Number }, {}), add_samples = Function({ sounds.SoundSamples }, {}), is_full = Function({}, { Boolean }), finish = Function({ results.ResultCallback(files.File) }, {}), discard = Function({ results.ResultCallback(results.NoValue) }, {}) }
-- What an implementation gives to record_segments().
--: local SegmentFormat = { file_extension = String, supports_images = Boolean, create_writer = Function({ SegmentOptions }, { SegmentWriter }) }
-- frame_count: how many frames have an image so far. last_image: the latest of these.
--: local OpenSegment = { segment_index = Number, writer = SegmentWriter, frame_count = Number, last_image = Optional(pixel_buffer.RgbaImage) }

-- How much later images or sound can be than the other before they are given up for this segment.
local MAX_DELAY_SECONDS = 2
-- How many segments can be unfinished before images are dropped.
local MAX_OPEN_SEGMENTS = 3

-- Divides live media into segments. For implementations.
function M.record_segments(event_loop, memory, recording_options, segment_format, callback)
	--: is(event_loop, results.EventLoop)
	--: is(memory, memories.Memory)
	--: is(recording_options, RecordingOptions)
	--: is(segment_format, SegmentFormat)
	--: is(callback, results.ResultCallback(results.WithDataLosses(RecordingSummary)))
	--: returns(results.Operation)
	local live_source, operation_sequence, losses = recording_options.live_media, results.create_operation_sequence_with_progress(), {}
	--: is(losses, List(results.DataLoss))
	local image_format, sound_format = live_source.image_format, live_source.sound_format
	if image_format and not segment_format.supports_images then
		losses[1] = { lost_item_description = "the pictures", reason = "this recorder has only sound" }
		image_format = nil
	end
	local frames_per_second = image_format and (recording_options.frames_per_second or image_format.frames_per_second) or 0
	local error_message = not image_format and not sound_format and "there is nothing to record" or image_format and frames_per_second <= 0 and "its frame rate is missing"
		or not (recording_options.segment_duration_seconds > 0) and "a piece needs some time" or nil
	if error_message then return results.deliver_later(event_loop, callback, results.failed(error_message)) end
	local samples_per_second = sound_format and sound_format.samples_per_second or 0
	-- Without images, a segment has a whole number of samples.
	local frames_per_segment = image_format and max(1, ceil(recording_options.segment_duration_seconds * frames_per_second - 1e-6)) or 0
	local segment_duration_seconds = image_format and frames_per_segment / frames_per_second or max(1, floor(recording_options.segment_duration_seconds * samples_per_second + 0.5)) / samples_per_second
	local function get_first_sample(segment_index)
		--: is(segment_index, Number)
		--: returns(Number)
		return floor(segment_index * segment_duration_seconds * samples_per_second + 0.5)
	end

	local open_segments, first_open_index, open_count = {}, 0, 0
	--: is(open_segments, Map(Number, OpenSegment))
	-- next_frame, next_sample: counted from the beginning. last_image: the newest one, which is displayed until the next.
	-- last_finished_image: the newest one in the finished segments.
	local next_frame, next_sample, last_image, last_finished_image, lost_seconds, failure_message = 0, 0, nil, nil, {}, nil
	--: is(last_image, Optional(pixel_buffer.RgbaImage))
	--: is(last_finished_image, Optional(pixel_buffer.RgbaImage))
	--: is(lost_seconds, Map(live_media.LiveMediaKind, Number))
	--: is(failure_message, Optional(String))
	local is_ending, has_ended, finished_count, failed_segment_index, cancel_source, has_received = false, false, 0, nil, nil, false
	--: is(failed_segment_index, Optional(Number))
	--: is(cancel_source, Optional(Function({}, {})))

	local function add_lost_time(media_kind, duration_seconds)
		--: is(media_kind, live_media.LiveMediaKind); is(duration_seconds, Number)
		--: returns()
		lost_seconds[media_kind] = (lost_seconds[media_kind] or 0) + duration_seconds
	end
	local function get_recorded_seconds()
		--: returns(Number)
		return max(image_format and next_frame / frames_per_second or 0, sound_format and next_sample / samples_per_second or 0)
	end
	local function complete_if_ended()
		--: returns()
		if not is_ending or open_count > 0 or has_ended then return end
		has_ended = true
		for media_kind, duration_seconds in pairs(lost_seconds) do if duration_seconds > 0 then losses[#losses + 1] = live_media.create_lost_time_report(media_kind, duration_seconds) end end
		local failed_index = failed_segment_index
		local recorded_seconds = failed_index and failed_index * segment_duration_seconds or get_recorded_seconds()
		local reason = failure_message
		if reason then losses[#losses + 1] = { lost_item_description = ("what came after %.2f s"):format(recorded_seconds), reason = reason } end
		local summary = { duration_seconds = recorded_seconds, segment_count = failed_index or finished_count } --: is(summary, RecordingSummary)
		if summary.segment_count == 0 then return callback(results.failed(reason or "nothing came")) end
		callback(results.success_with_data_losses(summary, losses))
	end

	local function get_segment(segment_index)
		--: is(segment_index, Number)
		--: returns(OpenSegment)
		local open_segment = open_segments[segment_index]
		if open_segment then return open_segment end
		open_count = open_count + 1
		local segment = { segment_index = segment_index, frame_count = 0, writer = segment_format.create_writer({ destination = { folder = recording_options.folder, name = ("%06d.%s"):format(segment_index + 1, segment_format.file_extension) }, image_format = image_format, frames_per_second = frames_per_second, sound_format = sound_format, quality = recording_options.quality }) } --: is(segment, OpenSegment)
		open_segments[segment_index] = segment
		return segment
	end
	local function add_image(segment, image, frame_number)
		--: is(segment, OpenSegment)
		--: is(image, pixel_buffer.RgbaImage)
		--: is(frame_number, Number)
		--: returns()
		-- A segment starts with the image that was displayed before.
		if segment.frame_count == 0 and frame_number > 0 then segment.writer.add_image(last_image or image, 0) end
		segment.writer.add_image(image, frame_number)
		segment.frame_count, segment.last_image = frame_number + 1, image
	end
	local function add_silence(segment, sample_count)
		--: is(segment, OpenSegment)
		--: is(sample_count, Number)
		--: returns()
		if sound_format and sample_count > 0 then segment.writer.add_samples(audio_mixing.create_samples(memory, samples_per_second, sound_format.channels, sample_count)) end
	end

	-- frame_count, end_sample: where the segment ends.
	local function finish_segment(segment_index, frame_count, end_sample)
		--: is(segment_index, Number)
		--: is(frame_count, Number)
		--: is(end_sample, Number)
		--: returns()
		local segment = get_segment(segment_index)
		if image_format and segment.frame_count < frame_count then
			local image = segment.last_image or last_finished_image
			if not image then
				local width, height = image_format.width_px, image_format.height_px
				image = pixel_buffer.create_image(memory, { left_px = 0, top_px = 0, width_px = width, height_px = height })
				for i = 0, width * height - 1 do image.rgba_values:set(i * 4 + 3, 65535) end
			end
			add_image(segment, image, frame_count - 1)
		end
		last_finished_image = segment.last_image or last_finished_image
		if sound_format and next_sample < end_sample then
			add_silence(segment, end_sample - next_sample)
			if not is_ending then add_lost_time("sound", (end_sample - next_sample) / samples_per_second) end
			next_sample = end_sample
		end
		next_frame = max(next_frame, segment_index * frames_per_segment + frame_count)
		open_segments[segment_index] = nil
		first_open_index = segment_index + 1
		segment.writer.finish(function(result)
			--: is(result, results.Result(files.File))
			open_count = open_count - 1
			if result.discriminator == "done" then finished_count = finished_count + 1
			else
				-- The segments after a missing one can't be joined to the ones before it.
				if not failed_segment_index or segment_index < failed_segment_index then failed_segment_index, failure_message = segment_index, results.error_message_from_result(result) end
				is_ending = true
				if cancel_source then cancel_source() end
				for other_index, other_segment in pairs(open_segments) do
					open_segments[other_index] = nil
					other_segment.writer.discard(function()
						open_count = open_count - 1
						complete_if_ended()
					end)
				end
			end
			complete_if_ended()
		end)
	end
	-- Finishes the segments that both the images and the sound have passed.
	local function finish_complete_segments()
		--: returns()
		while not is_ending do
			local end_seconds = (first_open_index + 1) * segment_duration_seconds
			local has_all_images = not image_format or next_frame >= (first_open_index + 1) * frames_per_segment
			local has_all_samples = not sound_format or next_sample >= get_first_sample(first_open_index + 1)
			if not (has_all_images and has_all_samples) and get_recorded_seconds() < end_seconds + MAX_DELAY_SECONDS then return end
			finish_segment(first_open_index, frames_per_segment, get_first_sample(first_open_index + 1))
		end
	end

	local function end_recording()
		--: returns()
		if is_ending then return end
		is_ending = true
		local recorded_seconds = get_recorded_seconds()
		if has_received then
			local total_frame_count = image_format and max(1, ceil(recorded_seconds * frames_per_second - 1e-6)) or 0
			while next(open_segments) ~= nil or image_format and first_open_index * frames_per_segment < total_frame_count or sound_format and next_sample < floor(recorded_seconds * samples_per_second + 0.5) do
				local previous_frame_count = first_open_index * frames_per_segment
				local end_seconds = min(recorded_seconds, (first_open_index + 1) * segment_duration_seconds)
				finish_segment(first_open_index, min(frames_per_segment, total_frame_count - previous_frame_count), sound_format and min(floor(end_seconds * samples_per_second + 0.5), get_first_sample(first_open_index + 1)) or 0)
			end
		end
		complete_if_ended()
	end

	local listener = { on_image = nil, on_sound = nil, on_samples_lost = function(lost_samples) add_lost_time(lost_samples.media_kind, lost_samples.duration_seconds) end } --: is(listener, live_media.LiveMediaListener)
	if image_format then
		listener.on_image = function(live_image)
			if is_ending then return end
			has_received = true
			local frame_number = floor(live_image.timestamp_seconds * frames_per_second + 0.5)
			-- Two images for the same frame: the first one stays. An image for a finished segment is too late.
			if frame_number < max(next_frame, first_open_index * frames_per_segment) then return end
			local segment = get_segment(floor(frame_number / frames_per_segment))
			if segment.writer.is_full() or open_count > MAX_OPEN_SEGMENTS then add_lost_time("images", 1 / frames_per_second)
			else
				add_image(segment, live_image.image, frame_number % frames_per_segment)
				last_image = live_image.image
			end
			next_frame = frame_number + 1
			finish_complete_segments()
			operation_sequence.report_progress({ completed_count = get_recorded_seconds(), total_count = nil, unit = "seconds" })
		end
	end
	if sound_format then
		listener.on_sound = function(live_sound)
			if is_ending then return end
			has_received = true
			local samples, start_sample = live_sound.samples, floor(live_sound.timestamp_seconds * samples_per_second + 0.5)
			-- Tolerates rounded timestamps.
			if math.abs(start_sample - next_sample) <= samples_per_second * 0.005 then start_sample = next_sample end
			while next_sample < start_sample and not is_ending do
				local segment_index = first_open_index
				while get_first_sample(segment_index + 1) <= next_sample do segment_index = segment_index + 1 end
				local sample_count = min(start_sample, get_first_sample(segment_index + 1)) - next_sample
				add_silence(get_segment(segment_index), sample_count)
				next_sample = next_sample + sample_count
				finish_complete_segments()
			end
			local offset = next_sample - start_sample
			while offset < samples.sample_count and not is_ending do
				local segment_index = first_open_index
				while get_first_sample(segment_index + 1) <= next_sample do segment_index = segment_index + 1 end
				local sample_count = min(samples.sample_count - offset, get_first_sample(segment_index + 1) - next_sample)
				local part = samples
				if offset > 0 or sample_count < samples.sample_count then
					part = audio_mixing.create_samples(memory, samples_per_second, samples.channels, sample_count)
					part.interleaved_samples:copy(0, samples.interleaved_samples, offset * samples.channels, sample_count * samples.channels)
				end
				get_segment(segment_index).writer.add_samples(part)
				offset, next_sample = offset + sample_count, next_sample + sample_count
				finish_complete_segments()
			end
			operation_sequence.report_progress({ completed_count = get_recorded_seconds(), total_count = nil, unit = "seconds" })
		end
	end
	local source_operation = live_source.receive(listener, function(result)
		if result.discriminator == "failed" or result.discriminator == "not now" or result.discriminator == "unclear" then failure_message = failure_message or results.error_message_from_result(result) else return end_recording() end
		end_recording()
	end)
	cancel_source = source_operation.cancel
	operation_sequence.set_current_operation(source_operation)
	return { subscribe_to_progress = operation_sequence.operation.subscribe_to_progress, cancel = function()
		source_operation.cancel()
		event_loop.schedule(end_recording, event_loop.now_ms())
	end }
end

-- Returns the files of a recording in their order, also if it was interrupted. Stops at the first missing number.
function M.list_segments(folder, callback)
	--: is(folder, folders.Folder)
	--: is(callback, results.ResultCallback(List(files.File)))
	--: returns(results.Operation)
	return results.list_all_ignoring_data_losses(folder.list, function(listing_result)
		--: is(listing_result, results.Result(List(folders.Entry)))
		if listing_result.discriminator ~= "done" then return callback(listing_result) end
		local segment_entries, segment_files = {}, {}
		--: is(segment_entries, List(folders.FileEntry))
		--: is(segment_files, List(files.File))
		for _, entry in ipairs(listing_result.value) do
			if entry.discriminator == "file" then
				if entry.name:find("^%d%d%d%d%d%d%d*%.%w+$") then segment_entries[#segment_entries + 1] = entry end
			else continue end
		end
		table.sort(segment_entries, function(a, b) return (tonumber(a.name:match("^%d+")) or 0) < (tonumber(b.name:match("^%d+")) or 0) end)
		-- Segments after a missing one don't belong to the recording.
		for i, entry in ipairs(segment_entries) do
			if tonumber(entry.name:match("^%d+")) ~= i then break end
			segment_files[i] = entry.file
		end
		callback(results.success(segment_files))
	end)
end

M.Recorder = Recorder

return M
