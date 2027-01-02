-- Reads videos, sound files and subtitle files: their tracks, every single frame and every sample. FFmpeg decodes them in sandboxed
-- processes (sandboxed_process.process, video.sandboxed_video_decoder). If a process exits or takes too long, the request fails with an
-- error message. docs/media.md explains the design.
--
-- Nothing here blocks. Each function that takes time calls its callback from the event loop, with the result, or with nil and an error
-- message. It returns a request. After request:cancel(), the callback isn't called anymore. The frames are read one after the other, and so
-- are the samples of each sound track.
--
-- All times are in seconds from the start of the video, which isn't always 0 in the timestamps of the file. A Number has 53 bits, which is
-- enough to identify a frame by its time.
local file_system = require("files.file_system")
local ffmpeg_libraries = require("video.ffmpeg_libraries")
local memories = require("bind.memory")
local sandbox_message = require("sandboxed_process.message")
local pixel_images = require("draw.pixel_image")
local video_frame_planes = require("draw.video_frame_planes")
local sandboxed_process = require("sandboxed_process.process")
local changed_pixels = require("draw.changed_pixels")
local event_loop = require("event_loop")
local open_media_source = require("video.media_source")
local ass_events = require("video.ass_events")
local open_media = require("media.open_media")
local videos = require("media.videos")

-- Limits on the CPU time (ms, all threads together) of a process: for its start, for one step, for one request, and for reading the whole
-- file once.
local MAX_START_CPU_MS, MAX_STEP_CPU_MS, MAX_REQUEST_CPU_MS, MAX_INDEXING_CPU_MS = 20000, 20000, 120000, 600000
-- Limits for a process. Decoding 3840x2160 with 10 bits per sample and four threads takes 1 GB.
local DECODER_LIMITS = { max_memory_bytes = 3 * 2 ^ 30, max_shared_memory_bytes = 2 ^ 28 }
--: is(DECODER_LIMITS, sandboxed_process.SandboxLimits)
-- The maximum size of the file's description, and the maximum number of problems that are kept.
local MAX_INFO_BYTES, MAX_KEPT_PROBLEMS = 2 ^ 24, 100
-- The number of colors in the palette of a subtitle image, and how long painting subtitle images may block the event loop at a time (ms).
local PALETTE_COLORS, PAINTING_SLICE_MS = 256, 4
-- The number of pixel buffers that are kept for later frames.
local MAX_RECYCLED_BUFFERS = 4
-- The same as MAX_PAIRS in video.peak_finder, which can't be required here because it requires the bindings of FFmpeg.
local MAX_PAIRS = 4096

local floor, max = math.floor, math.max

-- Whether the caller still wants a result. One request can lead to several requests to a process.
local Request = {}
Request.__index = Request
local function create_request() return setmetatable({ is_canceled = false }, Request) end
function Request:cancel()
	--: returns()
	self.is_canceled = true
end

-- `root` is the directory that contains `lua` and `native`. `libraries` says which FFmpeg libraries exist. If it's nil, "ffmpeg" reads all
-- files.
--: VideoReaderOptions = { files = file_system.FileSystem, memory = memories.Memory, root = String, event_loop = event_loop.WaitableEventLoop, start_process = Function({ sandboxed_process.SandboxedProcessOptions }, { Optional(sandboxed_process.SandboxedProcess), Optional(String) }), now_ms = Function({}, { Number }), libraries = Optional(ffmpeg_libraries.FfmpegLibraries) }
--: is_data_type(VideoReaderOptions)
--: FrameSize = { width = Number, height = Number }
-- `output_size` is the size of the result, or nil for the size of the track. If `can_return_planes` is true, most frames have `planes` and
-- the size of the track, because the caller converts the colors itself (draw.video_frame_planes).
--: FrameReadOptions = { output_size = Optional(FrameSize), can_return_planes = Boolean }
-- `width` and `height` are the displayed size, with square pixels, before the rotation. `frames_per_second` is the average.
-- `rotation_degrees_clockwise` is 0, 90, 180 or 270 and has to be applied for display. `frame_count` is nil until count_frames() or
-- read_frame_number() has determined it.
--: VideoTrackInfo = { width = Number, height = Number, frames_per_second = Optional(Number), rotation_degrees_clockwise = Number, codec_name = String, frame_count = Optional(Number) }
-- `channels` is 1, 2, 6 or 8, as audio_io.pulse_sound_output supports them. `is_duration_measured`: the duration is where the samples
-- ended, not what the file states.
--: SoundTrackInfo = { samples_per_second = Number, channels = Number, language = String, title = String, codec_name = String, duration_seconds = Optional(Number), is_duration_measured = Boolean }
-- `is_text` is false for subtitles that consist of images, as on DVD and Blu-ray.
--: SubtitleTrackInfo = { language = String, title = String, codec_name = String, is_text = Boolean }
-- The fractions are the position and size within the video frame, from 0 at the left and top to 1 at the right and bottom. They can be
-- outside of this range if the black bars of the video were cropped.
--: SubtitleImage = { pixels = memories.UInt32s, width = Number, height = Number, left_fraction = Number, top_fraction = Number, width_fraction = Number, height_fraction = Number }
--: extends(SubtitleImage, pixel_images.PixelImage)
-- A line of text (see video.ass_events) or, with an empty `text`, a list of images. `duration_seconds` is nil if the file doesn't state it
-- and no other line follows soon after the requested range. In that case, the line is shown beyond the range.
--: DecodedSubtitleLine = { start_seconds = Number, duration_seconds = Optional(Number), text = String, text_runs = List(ass_events.SubtitleTextRun), numpad_alignment = Number, ass_event = String, images = List(SubtitleImage) }
-- `timestamp_ticks` is the time in the unit of the file. `has_alpha`: the frame can have transparent pixels. If there are `planes`,
-- `pixels` contains their samples, and the planes include the rotation of the track.
--: VideoFrame = { pixels = memories.UInt32s, width = Number, height = Number, timestamp_seconds = Number, duration_seconds = Optional(Number), timestamp_ticks = Number, has_alpha = Boolean, planes = Optional(video_frame_planes.VideoFramePlanes) }
--: extends(VideoFrame, pixel_images.PixelImage)
--: DecoderResponseCallback = Function({ Optional(sandbox_message.Message), Optional(String) }, {})
-- A request to a process (see video.sandboxed_video_decoder). It fails when it has used more than `max_cpu_ms`.
--: DecoderRequest = { request_name = String, arguments = List(Number), max_cpu_ms = Number, start_cpu_ms = Number, callback = DecoderResponseCallback, request = Request }
-- A process for one track, which is started when it's needed. `selection_request_name` and `stream_index` tell the process its track before
-- the first request. If the name is nil, the process needs no track. The time base is the duration of a tick in seconds.
--: TrackProcess = { selection_request_name = Optional(String), stream_index = Number, time_base_numerator = Number, time_base_denominator = Number, process = Optional(sandboxed_process.SandboxedProcess), waiting_requests = List(DecoderRequest), is_busy = Boolean, problem_count = Number, is_track_selected = Boolean }

local OpenVideo = {}
OpenVideo.__index = OpenVideo

-- Requests ------------------------------------------------------------------

local start_next_request

local function stop_process(track_process)
	--: is(track_process, TrackProcess)
	--: returns()
	local process = track_process.process
	track_process.process = nil
	if process then process:close() end
end

local function finish_request(self, track_process, decoder_request, response, error_message)
	--: is(self, OpenVideo)
	--: is(track_process, TrackProcess)
	--: is(decoder_request, DecoderRequest)
	--: is(response, Optional(sandbox_message.Message))
	--: is(error_message, Optional(String))
	--: returns()
	table.remove(track_process.waiting_requests, 1)
	track_process.is_busy = false
	-- This happens before the next request is sent, because its response overwrites the shared memory. The next request is sent even if the
	-- callback raises an error.
	local has_succeeded, callback_error = pcall(function()
		if not decoder_request.request.is_canceled then decoder_request.callback(response, error_message) end
	end)
	start_next_request(self, track_process)
	if not has_succeeded then error(callback_error, 0) end
end

local function handle_response(self, track_process, decoder_request, response, error_message)
	--: is(self, OpenVideo)
	--: is(track_process, TrackProcess)
	--: is(decoder_request, DecoderRequest)
	--: is(response, Optional(sandbox_message.Message))
	--: is(error_message, Optional(String))
	--: returns()
	if self.is_closed then return end
	local process = track_process.process
	if not response or not process then
		-- The next request starts a new process.
		if process and process:find_exit_error_message() then track_process.process = nil end
		return finish_request(self, track_process, decoder_request, nil, error_message)
	end
	local response_numbers = response.numbers
	local problem_count, problem_ticks = response_numbers[7] or 0, response_numbers[8] or -1
	if problem_count > track_process.problem_count then
		self.problem_count = self.problem_count + problem_count - track_process.problem_count
		if #self.problems < MAX_KEPT_PROBLEMS then
			local problem = { position_seconds = problem_ticks ~= -1 and problem_ticks * track_process.time_base_numerator / track_process.time_base_denominator - self.start_seconds or nil, error_message = response.text }
			--: is(problem, open_media.DecodingProblem)
			self.problems[#self.problems + 1] = problem
		end
	end
	track_process.problem_count = problem_count
	if response_numbers[1] == 1 then return finish_request(self, track_process, decoder_request, response) end
	if decoder_request.request.is_canceled then return finish_request(self, track_process, decoder_request) end
	if process:get_cpu_ms() - decoder_request.start_cpu_ms > decoder_request.max_cpu_ms then
		stop_process(track_process)
		return finish_request(self, track_process, decoder_request, nil, "it took too long")
	end
	process:send_request({}, "continue", MAX_STEP_CPU_MS, function(next_response, next_error_message) handle_response(self, track_process, decoder_request, next_response, next_error_message) end)
end

-- Sends the request to the running process, after the selection of its track if that is still missing.
local function send_request(self, track_process, decoder_request)
	--: is(self, OpenVideo)
	--: is(track_process, TrackProcess)
	--: is(decoder_request, DecoderRequest)
	local process = track_process.process
	if not process then return end
	local selection_request_name = track_process.selection_request_name
	if track_process.is_track_selected or not selection_request_name then
		return process:send_request(decoder_request.arguments, decoder_request.request_name, MAX_STEP_CPU_MS, function(response, error_message) handle_response(self, track_process, decoder_request, response, error_message) end)
	end
	process:send_request({ track_process.stream_index }, selection_request_name, MAX_STEP_CPU_MS, function(response, error_message)
		if not response then return handle_response(self, track_process, decoder_request, nil, error_message) end
		track_process.is_track_selected = true
		send_request(self, track_process, decoder_request)
	end)
end

function start_next_request(self, track_process)
	--: is(self, OpenVideo)
	--: is(track_process, TrackProcess)
	--: returns()
	local file, options = self.file, self.options
	if not file or track_process.is_busy or self.is_closed then return end
	local decoder_request = track_process.waiting_requests[1]
	while decoder_request and decoder_request.request.is_canceled do
		table.remove(track_process.waiting_requests, 1)
		decoder_request = track_process.waiting_requests[1]
	end
	if not decoder_request then return end
	track_process.is_busy = true
	local process, error_message = track_process.process, nil
	if not process then
		local process_options = { module_folder_path = options.root .. "/lua/", module_name = "video/sandboxed_video_decoder", libraries = { self.ffmpeg_library }, input_file = file, readable_file_paths = {},
			limits = DECODER_LIMITS, max_start_cpu_ms = MAX_START_CPU_MS }
		--: is(process_options, sandboxed_process.SandboxedProcessOptions)
		process, error_message = options.start_process(process_options)
		if not process then return finish_request(self, track_process, decoder_request, nil, error_message) end
		track_process.process, track_process.problem_count, track_process.is_track_selected = process, 0, false
	end
	decoder_request.start_cpu_ms = process:get_cpu_ms()
	send_request(self, track_process, decoder_request)
end

local function add_request(self, track_process, request, request_name, arguments, max_cpu_ms, callback)
	--: is(self, OpenVideo)
	--: is(track_process, TrackProcess)
	--: is(request, Request)
	--: is(request_name, String)
	--: is(arguments, List(Number))
	--: is(max_cpu_ms, Number)
	--: is(callback, DecoderResponseCallback)
	--: returns()
	if self.is_closed then error("the film is closed") end
	local decoder_request = { request_name = request_name, arguments = arguments, max_cpu_ms = max_cpu_ms, start_cpu_ms = 0, callback = callback, request = request }
	--: is(decoder_request, DecoderRequest)
	track_process.waiting_requests[#track_process.waiting_requests + 1] = decoder_request
	-- This is delayed so that the callback is never called before the caller has the request.
	self.options.event_loop.schedule(function() start_next_request(self, track_process) end, 0)
end

local function create_track_process(selection_request_name, stream_index, time_base_numerator, time_base_denominator)
	--: is(selection_request_name, Optional(String)); is(stream_index, Number); is(time_base_numerator, Number); is(time_base_denominator, Number)
	--: returns(TrackProcess)
	local track_process = { selection_request_name = selection_request_name, stream_index = stream_index, time_base_numerator = time_base_numerator, time_base_denominator = time_base_denominator, process = nil, waiting_requests = {}, is_busy = false, problem_count = 0, is_track_selected = false }
	--: is(track_process, TrackProcess)
	return track_process
end

-- Frames --------------------------------------------------------------------

-- Multiplies the colors by their alpha, as draw.raster requires.
local function premultiply_alpha(pixels, pixel_count)
	--: is(pixels, memories.UInt32s)
	--: is(pixel_count, Number)
	--: returns()
	for i = 0, pixel_count - 1 do
		local color = pixels:get(i)
		local alpha = floor(color / 2 ^ 24)
		if alpha < 255 then
			local red, green, blue = floor(color / 65536) % 256, floor(color / 256) % 256, color % 256
			pixels:set(i, alpha * 2 ^ 24 + floor(red * alpha / 255 + 0.5) * 65536 + floor(green * alpha / 255 + 0.5) * 256 + floor(blue * alpha / 255 + 0.5))
		end
	end
end

--: VideoFrameCallback = Function({ Optional(VideoFrame), Optional(String) }, {})

local function request_frame(self, track_process, request, request_name, timestamp_ticks, output_size, can_return_planes, callback)
	--: is(self, OpenVideo)
	--: is(track_process, TrackProcess)
	--: is(request, Request)
	--: is(request_name, String)
	--: is(timestamp_ticks, Number)
	--: is(output_size, FrameSize)
	--: is(can_return_planes, Boolean)
	--: is(callback, VideoFrameCallback)
	--: returns(Request)
	local width, height = output_size.width, output_size.height
	if not (width >= 1 and height >= 1 and width % 1 == 0 and height % 1 == 0 and width * height * 4 <= DECODER_LIMITS.max_shared_memory_bytes) then
		error("a picture can't be " .. width .. "x" .. height .. " large")
	end
	-- A time beyond all possible timestamps is before or after all frames.
	timestamp_ticks = max(-sandbox_message.MAX_INTEGER, math.min(sandbox_message.MAX_INTEGER, timestamp_ticks))
	add_request(self, track_process, request, request_name, { timestamp_ticks, width, height, can_return_planes and 1 or 0 }, MAX_REQUEST_CPU_MS, function(response, error_message)
		local process = track_process.process
		if not response or not process then return callback(nil, error_message) end
		local response_numbers = response.numbers
		local frame_kind = response_numbers[4]
		if frame_kind == 2 then return callback(nil) end
		local format, frame_planes, size_bytes = nil, nil, width * height * 4
		--: is(format, Optional(video_frame_planes.VideoFrameFormat)); is(frame_planes, Optional(video_frame_planes.VideoFramePlanes))
		if frame_kind == 3 then
			format = video_frame_planes.unpack_format(response_numbers[5] or 0, response_numbers[6] or 0)
			size_bytes = format and video_frame_planes.calculate_layout(format).size_bytes or math.huge
			if not can_return_planes or size_bytes > DECODER_LIMITS.max_shared_memory_bytes then return callback(nil, "the frame can't be read") end
		end
		local pixels = self:allocate_pixels(math.ceil(size_bytes / 4))
		if not process:read_from_shared_memory(0, pixels:bytes()) then return callback(nil, "the frame can't be read") end
		if frame_kind == 1 then premultiply_alpha(pixels, width * height) end
		if format then
			frame_planes = { sample_data = pixels, clockwise_quarter_turns = (self.video_track and self.video_track.rotation_degrees_clockwise or 0) / 90, width = format.width, height = format.height, bits_per_sample = format.bits_per_sample, unused_low_bits = format.unused_low_bits, chroma_sample_stride = format.chroma_sample_stride, chroma_shift_x = format.chroma_shift_x,
				chroma_shift_y = format.chroma_shift_y, chroma_siting_x = format.chroma_siting_x, chroma_siting_y = format.chroma_siting_y, matrix_index = format.matrix_index, has_full_range = format.has_full_range }
		end
		local frame_ticks, duration_ticks = response_numbers[2] or 0, response_numbers[3] or -1
		callback({ pixels = pixels, width = format and format.width or width, height = format and format.height or height, planes = frame_planes, has_alpha = frame_kind == 1 or frame_kind == 4, timestamp_ticks = frame_ticks, timestamp_seconds = frame_ticks * track_process.time_base_numerator / track_process.time_base_denominator - self.start_seconds,
			duration_seconds = duration_ticks >= 0 and duration_ticks * track_process.time_base_numerator / track_process.time_base_denominator or nil })
	end)
	return request
end

-- Returns the process for the video track and the size of its frames.
local function get_video_process(self, output_size)
	--: is(self, OpenVideo)
	--: is(output_size, Optional(FrameSize))
	--: returns(TrackProcess, FrameSize)
	local video_track, track_process = self.video_track, self.video_process
	if not video_track or not track_process then error("this film has no pictures") end
	return track_process, output_size or { width = video_track.width, height = video_track.height }
end

local function get_timestamp_ticks(self, track_process, position_seconds)
	--: is(self, OpenVideo)
	--: is(track_process, TrackProcess)
	--: is(position_seconds, Number)
	--: returns(Number)
	local ticks = (position_seconds + self.start_seconds) * track_process.time_base_denominator / track_process.time_base_numerator
	-- The tolerance makes up for rounding, so that the timestamp of a frame finds this frame.
	return floor(ticks + 1e-6 + math.abs(ticks) * 1e-15)
end

-- Reads the frame that is shown at this time, or the first frame for an earlier time.
function OpenVideo:read_frame_at(position_seconds, options, callback)
	--: is(position_seconds, Number)
	--: is(options, FrameReadOptions)
	--: is(callback, VideoFrameCallback)
	--: returns(Request)
	local video_process, output_size = get_video_process(self, options.output_size)
	return request_frame(self, video_process, create_request(), "read_frame_at", get_timestamp_ticks(self, video_process, position_seconds), output_size, options.can_return_planes, callback)
end

-- Reads the closest key frame at or before this time. This is faster than read_frame_at(), for example while the user is scrubbing.
function OpenVideo:read_key_frame_at_or_before(position_seconds, options, callback)
	--: is(position_seconds, Number)
	--: is(options, FrameReadOptions)
	--: is(callback, VideoFrameCallback)
	--: returns(Request)
	local video_process, output_size = get_video_process(self, options.output_size)
	return request_frame(self, video_process, create_request(), "read_key_frame", get_timestamp_ticks(self, video_process, position_seconds), output_size, options.can_return_planes, callback)
end

-- Reads the frame after this one. At the end, the callback receives neither a frame nor an error message.
function OpenVideo:read_next_frame(frame, options, callback)
	--: is(frame, VideoFrame)
	--: is(options, FrameReadOptions)
	--: is(callback, VideoFrameCallback)
	--: returns(Request)
	local video_process, output_size = get_video_process(self, options.output_size)
	return request_frame(self, video_process, create_request(), "read_frame_after", frame.timestamp_ticks, output_size, options.can_return_planes, callback)
end

-- Reads the frame before this one. At the start, the callback receives neither a frame nor an error message.
function OpenVideo:read_previous_frame(frame, options, callback)
	--: is(frame, VideoFrame)
	--: is(options, FrameReadOptions)
	--: is(callback, VideoFrameCallback)
	--: returns(Request)
	local video_process, output_size = get_video_process(self, options.output_size)
	return request_frame(self, video_process, create_request(), "read_frame_at", frame.timestamp_ticks - 1, output_size, options.can_return_planes, function(previous_frame, error_message)
		-- For a time before the first frame, the process returns the first frame.
		if previous_frame and previous_frame.timestamp_ticks >= frame.timestamp_ticks then return callback(nil) end
		callback(previous_frame, error_message)
	end)
end

-- Reads the cover image, such as the one of an album. A file has one if `cover_image_size` isn't nil.
function OpenVideo:read_cover_image(output_size, callback)
	--: is(output_size, Optional(FrameSize))
	--: is(callback, VideoFrameCallback)
	--: returns(Request)
	local cover_process, cover_image_size = self.cover_process, self.cover_image_size
	if not cover_process or not cover_image_size then error("this file has no cover image") end
	return request_frame(self, cover_process, create_request(), "read_frame_at", 0, output_size or cover_image_size, false, callback)
end

-- Index ---------------------------------------------------------------------

--: FrameCountCallback = Function({ Optional(Number), Optional(String) }, {})

-- Reads the timestamps of all frames, in ticks and in ascending order.
local function read_frame_timestamps(self, request, callback)
	--: is(self, OpenVideo)
	--: is(request, Request)
	--: is(callback, Function({ Optional(memories.Doubles), Optional(String) }, {}))
	--: returns()
	local video_process, video_track = self.video_process, self.video_track
	if not video_process or not video_track then error("this film has no pictures") end
	if self.frame_timestamps then
		-- The callback is never called before the caller has the request.
		self.options.event_loop.schedule(function()
			if not request.is_canceled then callback(self.frame_timestamps) end
		end, 0)
		return
	end
	local index_process = self.index_process or create_track_process(nil, video_process.stream_index, video_process.time_base_numerator, video_process.time_base_denominator)
	self.index_process = index_process
	add_request(self, index_process, request, "read_frame_timestamps", { index_process.stream_index }, MAX_INDEXING_CPU_MS, function(response, error_message)
		-- Another request that was waiting may have read them already.
		if self.frame_timestamps then return callback(self.frame_timestamps) end
		local process = index_process.process
		if not response or not process then return callback(nil, error_message) end
		local frame_count = response.numbers[2] or 0
		local is_valid = frame_count >= 0 and frame_count * 8 <= DECODER_LIMITS.max_shared_memory_bytes
		local frame_timestamps = self.options.memory.Doubles(is_valid and frame_count or 0)
		if not is_valid or not process:read_from_shared_memory(0, frame_timestamps:bytes()) then return callback(nil, "the frame timestamps can't be read") end
		stop_process(index_process)
		self.frame_timestamps, video_track.frame_count = frame_timestamps, frame_count
		callback(frame_timestamps)
	end)
end

-- Counts the frames. This reads the whole file once.
function OpenVideo:count_frames(callback)
	--: is(callback, FrameCountCallback)
	--: returns(Request)
	local request = create_request()
	read_frame_timestamps(self, request, function(frame_timestamps, error_message) callback(frame_timestamps and frame_timestamps:size(), error_message) end)
	return request
end

-- Reads the frame with this number. The first one is 0. This reads the whole file once.
function OpenVideo:read_frame_number(frame_number, options, callback)
	--: is(frame_number, Number)
	--: is(options, FrameReadOptions)
	--: is(callback, VideoFrameCallback)
	--: returns(Request)
	local video_process, output_size = get_video_process(self, options.output_size)
	local request = create_request()
	read_frame_timestamps(self, request, function(frame_timestamps, error_message)
		if not frame_timestamps then return callback(nil, error_message) end
		if not (frame_number >= 0 and frame_number < frame_timestamps:size() and frame_number % 1 == 0) then return callback(nil, "there is no frame " .. frame_number) end
		local timestamp_ticks = frame_timestamps:get(frame_number)
		if timestamp_ticks % 1 ~= 0 then return callback(nil, "the frame timestamps are invalid") end
		request_frame(self, video_process, request, "read_frame_at", timestamp_ticks, output_size, options.can_return_planes, callback)
	end)
	return request
end

-- Sound ---------------------------------------------------------------------

--: SamplesCallback = Function({ Optional(memories.Floats), Optional(String) }, {})

-- Reads the samples from `first_sample` on. The values of all channels at one time are next to each other, from -1 to 1. Sample 0 is at the
-- start of the video. Where the track has no sound, there is silence.
function OpenVideo:read_samples(track_number, first_sample, sample_count, callback)
	--: is(track_number, Number)
	--: is(first_sample, Number)
	--: is(sample_count, Number)
	--: is(callback, SamplesCallback)
	--: returns(Request)
	local sound_track, track_process = self.sound_tracks[track_number], self.sound_processes[track_number]
	if not sound_track or not track_process then error("this film has no sound " .. track_number) end
	local value_count = sample_count * sound_track.channels
	if not (first_sample >= 0 and first_sample % 1 == 0 and first_sample < 2 ^ 50) then error("there is no sample " .. first_sample) end
	if not (sample_count >= 1 and sample_count % 1 == 0 and value_count * 4 <= DECODER_LIMITS.max_shared_memory_bytes) then error("samples can't be given " .. sample_count .. " at once") end
	local request = create_request()
	add_request(self, track_process, request, "read_samples", { first_sample, sample_count }, MAX_REQUEST_CPU_MS, function(response, error_message)
		local process = track_process.process
		if not response or not process then return callback(nil, error_message) end
		local samples = self.options.memory.Floats(value_count)
		if not process:read_from_shared_memory(0, samples:bytes()) then return callback(nil, "the audio can't be read") end
		local track_end_sample = response.numbers[2] or -1
		if track_end_sample >= 0 then sound_track.duration_seconds, sound_track.is_duration_measured = track_end_sample / sound_track.samples_per_second, true end
		callback(samples)
	end)
	return request
end

-- The minimum and maximum of each stretch of `samples_per_pair` samples, with the channels mixed to one. `int8_pairs` has two bytes per
-- pair, from -127 to 127. `int16_pairs` has the same with four bytes per pair, low byte first, from -32767 to 32767. There are at most 4096
-- pairs.
-- `clipped_bits` has one bit per pair, starting with the lowest bit of the first byte: one of the examined samples was clipped in a channel
-- (CLIPPING_THRESHOLD in video.peak_finder). pdog.sound_peaks.is_clipped() reads it.
-- Until `is_complete`, a short track only has the pairs of its beginning. A long track has all pairs, which `covers_whole_track` says, but
-- only `decoded_pair_count` of them are decoded. The others repeat the previous one.
--: WaveformPeaks = {
--:   int8_pairs = String,
--:   clipped_bits = String,
--:   int16_pairs = String,
--:   pair_count = Number,
--:   samples_per_pair = Number,
--:   samples_per_second = Number,
--:   is_complete = Boolean,
--:   covers_whole_track = Boolean,
--:   decoded_pair_count = Number,
--: }
--: WaveformPeaksCallback = Function({ Optional(WaveformPeaks), Optional(String) }, {})

-- Reads the peaks of a whole sound track, in a process of its own so that playback goes on. The callback is called several times, each time
-- with more of the track, until `is_complete`, or once with an error message.
function OpenVideo:read_waveform_peaks(track_number, callback)
	--: is(track_number, Number)
	--: is(callback, WaveformPeaksCallback)
	--: returns(Request)
	local sound_track, sound_process = self.sound_tracks[track_number], self.sound_processes[track_number]
	if not sound_track or not sound_process then error("this film has no sound " .. track_number) end
	local track_process = self.peak_processes[track_number] or create_track_process("select_sound_track", sound_process.stream_index, sound_process.time_base_numerator, sound_process.time_base_denominator)
	self.peak_processes[track_number] = track_process
	local request = create_request()
	local expected_sample_count = floor((sound_track.duration_seconds or self.duration_seconds or 0) * sound_track.samples_per_second)
	local function request_next_peaks()
		add_request(self, track_process, request, "read_peaks", { expected_sample_count }, MAX_REQUEST_CPU_MS, function(response, error_message)
			local process = track_process.process
			if not response or not process then return callback(nil, error_message) end
			local response_numbers = response.numbers
			local pair_count, samples_per_pair, samples_per_second = response_numbers[2] or 0, response_numbers[3] or 0, response_numbers[5] or 0
			local is_valid = pair_count >= 0 and pair_count <= MAX_PAIRS and pair_count % 1 == 0 and samples_per_pair >= 1 and samples_per_second >= 1
			local clipped_byte_count = math.ceil(pair_count / 8)
			local response_bytes = self.options.memory.Bytes(is_valid and 6 * pair_count + clipped_byte_count or 0)
			if not is_valid or pair_count > 0 and not process:read_from_shared_memory(0, response_bytes) then
				stop_process(track_process)
				return callback(nil, "the audio can't be read")
			end
			local is_complete = response_numbers[4] == 1
			if is_complete then stop_process(track_process) end
			callback({ int8_pairs = response_bytes:text(0, 2 * pair_count), clipped_bits = response_bytes:text(2 * pair_count, clipped_byte_count), int16_pairs = response_bytes:text(2 * pair_count + clipped_byte_count, 4 * pair_count), pair_count = pair_count, samples_per_pair = samples_per_pair, samples_per_second = samples_per_second, is_complete = is_complete, covers_whole_track = is_complete or response_numbers[4] == 2, decoded_pair_count = response_numbers[6] or pair_count })
			if not is_complete and not request.is_canceled then request_next_peaks() end
		end)
	end
	request_next_peaks()
	return request
end


-- Subtitles -----------------------------------------------------------------

--: SubtitleLinesCallback = Function({ Optional(List(DecodedSubtitleLine)), Optional(String) }, {})

-- An image whose pixels are still missing. Its color indexes and palette start at `first_byte` of the response.
--: UnpaintedImage = { subtitle_image = SubtitleImage, first_byte = Number }

-- Parses the response to "read_subtitles" of video.sandboxed_video_decoder. The images have `placeholder_pixels` until paint_images() has
-- replaced them. Returns nil if the response is invalid.
local function parse_subtitle_lines(response_bytes, text_size, video_start_seconds, track_process, placeholder_pixels)
	--: is(placeholder_pixels, memories.UInt32s)
	--: is(response_bytes, memories.Bytes)
	--: is(text_size, Number)
	--: is(video_start_seconds, Number)
	--: is(track_process, TrackProcess)
	--: returns(Optional(List(DecodedSubtitleLine)), Optional(List(UnpaintedImage)))
	local subtitle_lines, unpainted_images, text = {}, {}, response_bytes:text(0, text_size)
	local next_image_byte = text_size
	--: is(subtitle_lines, List(DecodedSubtitleLine))
	--: is(unpainted_images, List(UnpaintedImage))
	local ass_header, next_position = text:match("^(%Z*)%z()")
	local styles = ass_events.parse_styles(ass_header or "")
	while next_position and next_position <= #text do
		local start_text, duration_text, ass_event, image_count_text, next_image_position = text:match("^(%-?%d+)%z(%-?%d+)%z(%Z*)%z(%d+)%z()", next_position)
		local start_ticks, duration_ticks, image_count = tonumber(start_text), tonumber(duration_text), tonumber(image_count_text)
		if not start_ticks or not duration_ticks or not ass_event or not image_count then return nil end
		local parsed_event = image_count == 0 and ass_events.parse_event(ass_event, styles) or { text = "", text_runs = {}, numpad_alignment = 2, ass_event = "" }
		--: is(parsed_event, ass_events.ParsedAssEvent)
		local subtitle_line = { start_seconds = start_ticks * track_process.time_base_numerator / track_process.time_base_denominator - video_start_seconds, duration_seconds = duration_ticks >= 0 and duration_ticks * track_process.time_base_numerator / track_process.time_base_denominator or nil,
			text = parsed_event.text, text_runs = parsed_event.text_runs, numpad_alignment = parsed_event.numpad_alignment, ass_event = ass_event, images = {} }
		--: is(subtitle_line, DecodedSubtitleLine)
		for _ = 1, image_count do
			local left_text, top_text, width_text, height_text, pixel_width_text, pixel_height_text, following_position = text:match("^(%-?%d+%.%d+)%z(%-?%d+%.%d+)%z(%-?%d+%.%d+)%z(%-?%d+%.%d+)%z(%d+)%z(%d+)%z()", next_image_position)
			local image_width, image_height = tonumber(pixel_width_text), tonumber(pixel_height_text)
			if not image_width or not image_height or image_width < 1 or image_height < 1 or next_image_byte + image_width * image_height + PALETTE_COLORS * 4 > response_bytes:size() then return nil end
			local subtitle_image = { pixels = placeholder_pixels, width = image_width, height = image_height, left_fraction = tonumber(left_text) or 0, top_fraction = tonumber(top_text) or 0, width_fraction = tonumber(width_text) or 0,
				height_fraction = tonumber(height_text) or 0 }
			--: is(subtitle_image, SubtitleImage)
			local unpainted_image = { subtitle_image = subtitle_image, first_byte = next_image_byte }
			--: is(unpainted_image, UnpaintedImage)
			subtitle_line.images[#subtitle_line.images + 1], unpainted_images[#unpainted_images + 1] = subtitle_image, unpainted_image
			next_image_byte, next_image_position = next_image_byte + image_width * image_height + PALETTE_COLORS * 4, following_position
		end
		-- Events that only draw shapes have no text.
		if subtitle_line.text ~= "" or image_count > 0 then subtitle_lines[#subtitle_lines + 1] = subtitle_line end
		next_position = next_image_position
	end
	return next_position and subtitle_lines or nil, unpainted_images
end

-- Creates the pixels of all images, a few rows at a time.
local function paint_images(self, response_bytes, unpainted_images, request, callback)
	--: is(self, OpenVideo)
	--: is(response_bytes, memories.Bytes)
	--: is(unpainted_images, List(UnpaintedImage))
	--: is(request, Request)
	--: is(callback, Function({}, {}))
	--: returns()
	local options, image_number, row = self.options, 1, 0
	local palette = options.memory.UInt32s(PALETTE_COLORS)
	local function paint_some_rows()
		if request.is_canceled or self.is_closed then return end
		local slice_end_ms = options.now_ms() + PAINTING_SLICE_MS
		while true do
			local unpainted_image = unpainted_images[image_number]
			if not unpainted_image then return callback() end
			local subtitle_image = unpainted_image.subtitle_image
			local width, height, first_byte = subtitle_image.width, subtitle_image.height, unpainted_image.first_byte
			if row == 0 then
				subtitle_image.pixels = options.memory.UInt32s(width * height)
				palette:bytes():copy(0, response_bytes, first_byte + width * height, PALETTE_COLORS * 4)
				premultiply_alpha(palette, PALETTE_COLORS)
			end
			local pixels = subtitle_image.pixels
			while row < height do
				local row_start = row * width
				for i = row_start, row_start + width - 1 do pixels:set(i, palette:get(response_bytes:get(first_byte + i))) end
				row = row + 1
				if row % 16 == 0 and row < height and options.now_ms() >= slice_end_ms then return options.event_loop.schedule(paint_some_rows, 0) end
			end
			image_number, row = image_number + 1, 0
		end
	end
	paint_some_rows()
end

-- Reads the lines that are shown at any time from `start_seconds` to before `end_seconds`, in order. A line that started more than 10
-- seconds before `start_seconds` can be missing, because the file doesn't say that it exists.
function OpenVideo:read_subtitle_lines(track_number, start_seconds, end_seconds, callback)
	--: is(track_number, Number)
	--: is(start_seconds, Number)
	--: is(end_seconds, Number)
	--: is(callback, SubtitleLinesCallback)
	--: returns(Request)
	local subtitle_track, track_process = self.subtitle_tracks[track_number], self.subtitle_processes[track_number]
	if not subtitle_track or not track_process then error("this film has no subtitles " .. track_number) end
	if not (start_seconds <= end_seconds) then error("there is nothing from " .. start_seconds .. " to " .. end_seconds) end
	local function get_clamped_ticks(position_seconds)
		--: is(position_seconds, Number)
		--: returns(Number)
		return max(-sandbox_message.MAX_INTEGER, math.min(sandbox_message.MAX_INTEGER, get_timestamp_ticks(self, track_process, position_seconds)))
	end
	local request = create_request()
	-- One more tick, because `end_seconds` can be between two ticks.
	add_request(self, track_process, request, "read_subtitles", { get_clamped_ticks(start_seconds), get_clamped_ticks(end_seconds) + 1 }, MAX_REQUEST_CPU_MS, function(response, error_message)
		local process = track_process.process
		if not response or not process then return callback(nil, error_message) end
		local size_bytes, text_size = response.numbers[2] or -1, response.numbers[3] or -1
		local is_valid = text_size >= 0 and size_bytes >= text_size and size_bytes <= DECODER_LIMITS.max_shared_memory_bytes and size_bytes % 1 == 0 and text_size % 1 == 0
		local response_bytes = self.options.memory.Bytes(is_valid and size_bytes or 0)
		local decoded_lines, unpainted_images = nil, nil
		if is_valid and process:read_from_shared_memory(0, response_bytes) then decoded_lines, unpainted_images = parse_subtitle_lines(response_bytes, text_size, self.start_seconds, track_process, self.options.memory.UInt32s(0)) end
		if not decoded_lines then return callback(nil, "the subtitles can't be read") end
		local requested_lines = {}
		--: is(requested_lines, List(DecodedSubtitleLine))
		for _, line in ipairs(decoded_lines) do
			if line.start_seconds < end_seconds and (not line.duration_seconds or line.start_seconds + line.duration_seconds > start_seconds) then requested_lines[#requested_lines + 1] = line end
		end
		paint_images(self, response_bytes, unpainted_images or {}, request, function() callback(requested_lines) end)
	end)
	return request
end

-- Opening -------------------------------------------------------------------

-- Hands over the pixels of a frame that nothing uses anymore. The next frame of the same size is written into them, because allocating
-- memory of this size takes longer than filling it.
function OpenVideo:recycle_pixels(pixels)
	--: is(pixels, memories.UInt32s)
	--: returns()
	local first_buffer = self.recycled_pixels[1]
	if first_buffer and first_buffer:size() ~= pixels:size() then self.recycled_pixels = {} end
	if #self.recycled_pixels < MAX_RECYCLED_BUFFERS then self.recycled_pixels[#self.recycled_pixels + 1] = pixels end
end

-- Returns recycled or new memory with undefined content.
function OpenVideo:allocate_pixels(pixel_count)
	--: is(pixel_count, Number)
	--: returns(memories.UInt32s)
	local first_buffer = self.recycled_pixels[1]
	if first_buffer and first_buffer:size() == pixel_count then
		local recycled_buffer = table.remove(self.recycled_pixels) or first_buffer
		changed_pixels.mark_changed(recycled_buffer)
		return recycled_buffer
	end
	return self.options.memory.UInt32s(pixel_count)
end

-- Stops the processes without a request, which frees their memory. The next request starts them again, which takes about 0.1 s.
function OpenVideo:stop_idle_processes()
	--: returns()
	self.recycled_pixels = {}
	for _, track_processes in ipairs({ { self.info_process, self.video_process or self.info_process, self.cover_process or self.info_process, self.index_process or self.info_process }, self.sound_processes, self.subtitle_processes }) do
		for _, track_process in ipairs(track_processes) do
			if not track_process.is_busy and not track_process.waiting_requests[1] then stop_process(track_process) end
		end
	end
end

-- Stops all processes and closes the file. No callback is called afterward.
function OpenVideo:close()
	--: returns()
	if self.is_closed then return end
	self.is_closed = true
	for _, track_process in ipairs({ self.info_process, self.video_process or self.info_process, self.cover_process or self.info_process, self.index_process or self.info_process }) do stop_process(track_process) end
	for _, track_process in ipairs(self.sound_processes) do stop_process(track_process) end
	for _, track_process in ipairs(self.subtitle_processes) do stop_process(track_process) end
	for _, track_process in pairs(self.peak_processes) do stop_process(track_process) end
	local file = self.file
	if file then file:close() end
	self.file = nil
end

-- Reads the response to "read_info" of video.sandboxed_video_decoder, one value after the other.
local InfoParser = {}
InfoParser.__index = InfoParser

function InfoParser:read_text()
	--: returns(String)
	local text, next_position = self.info_bytes:match("^(%Z*)%z()", self.next_position)
	if not text or not next_position then error("the decoder returned invalid data", 0) end
	self.next_position = next_position
	return text
end

-- Returns an integer, which can be too large to be exact.
function InfoParser:read_number()
	--: returns(Number)
	local text = self:read_text()
	if not text:match("^%-?%d+$") or #text > 20 then error("the decoder returned invalid data", 0) end
	return tonumber(text) or 0
end

-- AV_NOPTS_VALUE of FFmpeg.
local UNKNOWN_TIMESTAMP = -2 ^ 63

local function parse_info(self, info_bytes)
	--: is(self, OpenVideo)
	--: is(info_bytes, String)
	--: returns()
	local parser = setmetatable({ info_bytes = info_bytes, next_position = 1 }, InfoParser)
	local function get_seconds(ticks, numerator, denominator)
		--: is(ticks, Number); is(numerator, Number); is(denominator, Number)
		--: returns(Optional(Number))
		if ticks == UNKNOWN_TIMESTAMP or numerator <= 0 or denominator <= 0 then return nil end
		return ticks * numerator / denominator
	end
	local function create_checked_track_process(selection_request_name, stream_index, time_base_numerator, time_base_denominator)
		--: is(selection_request_name, String); is(stream_index, Number); is(time_base_numerator, Number); is(time_base_denominator, Number)
		--: returns(TrackProcess)
		if time_base_numerator <= 0 or time_base_denominator <= 0 or stream_index < 0 then error("the decoder returned invalid data", 0) end
		return create_track_process(selection_request_name, stream_index, time_base_numerator, time_base_denominator)
	end
	local function fits_shared_memory(width, height)
		--: is(width, Number); is(height, Number)
		--: returns(Boolean)
		return width >= 1 and height >= 1 and width * height * 4 <= DECODER_LIMITS.max_shared_memory_bytes
	end
	local function add_problem(error_message)
		--: is(error_message, String)
		--: returns()
		local decoding_problem = { position_seconds = nil, error_message = error_message }
		--: is(decoding_problem, open_media.DecodingProblem)
		self.problems[#self.problems + 1] = decoding_problem
		self.problem_count = self.problem_count + 1
	end
	while parser.next_position <= #info_bytes do
		local record_kind = parser:read_text()
		if record_kind == "container" then
			self.start_seconds = get_seconds(parser:read_number(), 1, 1e6) or 0
			self.duration_seconds = get_seconds(parser:read_number(), 1, 1e6)
			self.format_name = parser:read_text()
		elseif record_kind == "video_track" then
			local track_process = create_checked_track_process("select_video_track", parser:read_number(), parser:read_number(), parser:read_number())
			local width, height, sample_aspect_numerator, sample_aspect_denominator = parser:read_number(), parser:read_number(), parser:read_number(), parser:read_number()
			local frame_rate_numerator, frame_rate_denominator = parser:read_number(), parser:read_number()
			local duration_seconds, rotation_degrees_clockwise, codec_name = get_seconds(parser:read_number(), track_process.time_base_numerator, track_process.time_base_denominator), parser:read_number(), parser:read_text()
			-- For pixels that aren't square, one side is enlarged so that no detail is lost. A ratio of more than 8 is considered wrong.
			if sample_aspect_numerator > 0 and sample_aspect_denominator > 0 and sample_aspect_numerator / sample_aspect_denominator <= 8 and sample_aspect_denominator / sample_aspect_numerator <= 8 then
				local display_width, display_height = max(width, floor(width * sample_aspect_numerator / sample_aspect_denominator + 0.5)), max(height, floor(height * sample_aspect_denominator / sample_aspect_numerator + 0.5))
				if fits_shared_memory(display_width, display_height) then width, height = display_width, display_height end
			end
			if fits_shared_memory(width, height) then
				self.video_process = track_process
				self.video_track = { width = width, height = height, frames_per_second = frame_rate_numerator > 0 and frame_rate_denominator > 0 and frame_rate_numerator / frame_rate_denominator or nil, rotation_degrees_clockwise = rotation_degrees_clockwise,
					codec_name = codec_name, frame_count = nil }
				self.duration_seconds = self.duration_seconds or duration_seconds
			else
				add_problem("a resolution of " .. width .. " × " .. height .. " px isn't supported")
			end
		elseif record_kind == "cover_image" then
			local track_process = create_checked_track_process("select_video_track", parser:read_number(), parser:read_number(), parser:read_number())
			local width, height = parser:read_number(), parser:read_number()
			if not self.cover_process and fits_shared_memory(width, height) then
				self.cover_process, self.cover_image_size = track_process, { width = width, height = height }
			end
		elseif record_kind == "sound_track" then
			local track_process = create_checked_track_process("select_sound_track", parser:read_number(), parser:read_number(), parser:read_number())
			local sound_track = { samples_per_second = parser:read_number(), channels = parser:read_number(), duration_seconds = get_seconds(parser:read_number(), track_process.time_base_numerator, track_process.time_base_denominator) or self.duration_seconds,
				language = parser:read_text(), title = parser:read_text(), codec_name = parser:read_text(), is_duration_measured = false }
			--: is(sound_track, SoundTrackInfo)
			local channels = sound_track.channels
			if sound_track.samples_per_second >= 1 and sound_track.samples_per_second <= 2 ^ 24 and (channels == 1 or channels == 2 or channels == 6 or channels == 8) then
				self.sound_tracks[#self.sound_tracks + 1] = sound_track
				self.sound_processes[#self.sound_processes + 1] = track_process
			else
				add_problem("a sample rate of " .. sound_track.samples_per_second .. " Hz isn't supported")
			end
		elseif record_kind == "subtitle_track" then
			local stream_index, time_base_numerator, time_base_denominator = parser:read_number(), parser:read_number(), parser:read_number()
			local subtitle_track = { is_text = parser:read_number() == 1, language = parser:read_text(), title = parser:read_text(), codec_name = parser:read_text() }
			--: is(subtitle_track, SubtitleTrackInfo)
			self.subtitle_tracks[#self.subtitle_tracks + 1] = subtitle_track
			self.subtitle_processes[#self.subtitle_processes + 1] = create_checked_track_process("select_subtitle_track", stream_index, time_base_numerator, time_base_denominator)
		elseif record_kind == "chapter" then
			local start_seconds = get_seconds(parser:read_number(), parser:read_number(), parser:read_number())
			local chapter = { start_seconds = (start_seconds or 0) - self.start_seconds, title = parser:read_text() }
			--: is(chapter, videos.VideoChapter)
			self.chapters[#self.chapters + 1] = chapter
		elseif record_kind == "metadata_tag" then
			local tag_name = parser:read_text()
			self.metadata_tags[tag_name] = parser:read_text()
		else
			error("the decoder returned invalid data", 0)
		end
	end
	if not self.video_track and not self.sound_tracks[1] then
		if not self.subtitle_tracks[1] then error("it contains no pictures, sounds or subtitles", 0) end
		-- The times in a subtitle file count from the beginning of the video, not from the first line.
		self.start_seconds = 0
	end
end

-- Receives the open video, which has to be closed, or nil and an error message.
--: VideoOpenedCallback = Function({ Optional(OpenVideo), Optional(String) }, {})

local function create_video_reader(options)
	--: is(options, VideoReaderOptions)
	--: returns(Function({ open_media_source.MediaSource, VideoOpenedCallback }, {}))
	local memory = options.memory
	local function find_full_library(libraries)
		--: is(libraries, Optional(ffmpeg_libraries.FfmpegLibraries))
		--: returns(Optional(String), Optional(String))
		if not libraries then return "ffmpeg" end
		return libraries.find_full_library()
	end
	local function open_video(media_source, callback)
		--: is(media_source, open_media_source.MediaSource)
		--: is(callback, VideoOpenedCallback)
		--: returns()
		local file, open_error_message = open_media_source(options.files, media_source)
		if not file then
			options.event_loop.schedule(function() callback(nil, open_error_message) end, 0)
			return
		end
		-- The minimal library is tried first because most files only have sound or aren't videos at all. If the full library is missing,
		-- whatever the minimal one can decode has to be enough.
		local full_library, missing_library_message = find_full_library(options.libraries)
		local minimal_library = options.libraries and options.libraries.minimal_library
		local function open_with_library(ffmpeg_library)
			--: is(ffmpeg_library, String)
			--: returns()
			-- `start_seconds` is where the video begins in the timestamps of the file. `info_process` reads the file's description and then
			-- becomes the process for the video track. `peak_processes` and `index_process` are separate, so that they don't hold up
			-- playback.
			local self = setmetatable({ options = options, ffmpeg_library = ffmpeg_library, file = file, is_closed = false, start_seconds = 0, duration_seconds = nil, format_name = "", recycled_pixels = {}, video_track = nil, sound_tracks = {}, subtitle_tracks = {},
				chapters = {}, metadata_tags = {}, cover_image_size = nil, problems = {}, problem_count = 0, info_process = create_track_process(nil, -1, 1, 1),
				video_process = nil, cover_process = nil, index_process = nil, sound_processes = {}, subtitle_processes = {}, peak_processes = {}, frame_timestamps = nil }, OpenVideo)
			--: is(self.duration_seconds, Optional(Number)); is(self.video_track, Optional(VideoTrackInfo)); is(self.sound_tracks, List(SoundTrackInfo))
			--: is(self.subtitle_tracks, List(SubtitleTrackInfo)); is(self.chapters, List(videos.VideoChapter)); is(self.metadata_tags, Map(String, String)); is(self.problems, List(open_media.DecodingProblem))
			--: is(self.cover_image_size, Optional(FrameSize)); is(self.video_process, Optional(TrackProcess)); is(self.cover_process, Optional(TrackProcess))
			--: is(self.index_process, Optional(TrackProcess)); is(self.sound_processes, List(TrackProcess)); is(self.subtitle_processes, List(TrackProcess)); is(self.peak_processes, Map(Number, TrackProcess)); is(self.frame_timestamps, Optional(memories.Doubles))
			local info_process = self.info_process
			local is_minimal_library = ffmpeg_library == minimal_library
			add_request(self, info_process, create_request(), "read_info", { is_minimal_library and 1 or 0 }, MAX_REQUEST_CPU_MS, function(response, error_message)
				local sandboxed_info_process, missing_support = info_process.process, response and response.numbers[3] or 0
				if is_minimal_library and full_library and (not response or missing_support > 0) then
					self.file = nil
					self:close()
					return open_with_library(full_library)
				end
				if missing_support == 2 then
					error_message = missing_library_message
				elseif not response and is_minimal_library then
					error_message = (error_message or "it can't be read") .. ". " .. (missing_library_message or "")
				elseif not response and options.libraries then
					error_message = options.libraries.explain_failure(ffmpeg_library, error_message or "") or error_message
				elseif response and sandboxed_info_process then
					local info_size = response.numbers[2] or 0
					local is_valid = info_size >= 0 and info_size <= MAX_INFO_BYTES
					local info_bytes = memory.Bytes(is_valid and info_size or 0)
					is_valid = is_valid and sandboxed_info_process:read_from_shared_memory(0, info_bytes)
					local has_parsed, parse_error = pcall(function()
						if not is_valid then error("the decoder returned invalid data", 0) end
						parse_info(self, info_bytes:text(0, info_size))
					end)
					local video_process = self.video_process
					if has_parsed and video_process then
						-- This process has already opened the file.
						video_process.process, info_process.process = sandboxed_info_process, nil
					elseif has_parsed then
						stop_process(info_process)
					end
					if has_parsed then return callback(self) end
					error_message = parse_error
				end
				self:close()
				callback(nil, error_message)
			end)
		end
		local first_library = minimal_library or full_library
		if first_library then return open_with_library(first_library) end
		file:close()
		options.event_loop.schedule(function() callback(nil, missing_library_message) end, 0)
	end
	return open_video
end

return create_video_reader
