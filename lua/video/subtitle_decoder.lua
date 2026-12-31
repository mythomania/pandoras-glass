-- Decodes the subtitles that are shown at a certain time, in a sandboxed process (video.sandboxed_video_decoder).
--
-- Subtitles are rare, and nothing in a file says where the next one is. Therefore the packets of another track are read too, preferably a
-- sound track. This is the clock track: its timestamps say how far the file was read.
--
-- An event with images replaces the previous event, even if it has no images. That is how Blu-ray ends an event.
local ffmpeg = require("c.ffmpeg")
local memories = require("bind.memory")
local track_decoders = require("video.track_decoder")

-- A line that starts at most this long before the requested time is found. After a seek, lines that start earlier are missing (seconds).
local MAX_DURATION_BEFORE_SECONDS = 10
-- In the file, a line can be this much later than the sound and frames of the same time: FFmpeg interleaves tracks with at most 10 seconds
-- between them (libavformat/options_table.h, max_interleave_delta) (seconds).
local MAX_INTERLEAVE_DELAY_SECONDS = 10
-- If the requested time is more than this after the last read position, the decoder seeks instead of reading what is in between (seconds).
local MAX_READ_AHEAD_SECONDS = 60
-- The maximum size that is kept per track (bytes). The text of a movie has about 100 KB. Images have more than fits, so the ones before the
-- requested time are dropped.
local MAX_TEXT_BYTES, MAX_IMAGE_BYTES = 2 ^ 24, 2 ^ 26
-- The number of palette colors of an image, with 4 bytes each.
local PALETTE_COLORS = 256

-- The fractions are the position and size within the video frame. `color_indexes` has one byte per pixel, and `palette` has 256 colors as
-- 0xAARRGGBB.
--: DecodedSubtitleImage = { left_fraction = Number, top_fraction = Number, width_fraction = Number, height_fraction = Number, width = Number, height = Number, color_indexes = memories.Bytes, palette = memories.Bytes }
-- `duration_ticks` is -1 if the file doesn't state it. `images` is nil for text. An empty list only ends the previous event.
--: SubtitleEvent = { timestamp_ticks = Number, duration_ticks = Number, ass_event = String, images = Optional(List(DecodedSubtitleImage)) }
-- The size of the video frames in the file, or 0 and 0 if there is no video.
--: StoredFrameSize = { width = Number, height = Number }

local max = math.max

local SubtitleDecoder = {}
SubtitleDecoder.__index = SubtitleDecoder

local function reset_events(self, start_ticks)
	--: is(self, SubtitleDecoder)
	--: is(start_ticks, Number)
	--: returns()
	self.events, self.events_size_bytes, self.events_start_ticks, self.read_until_ticks = {}, 0, start_ticks, nil
	self.is_at_start, self.has_reached_end, self.error_message = start_ticks == -math.huge, false, nil
end

local function get_event_size(event)
	--: is(event, SubtitleEvent)
	--: returns(Number)
	local size_bytes = #event.ass_event
	for _, image in ipairs(event.images or {}) do size_bytes = size_bytes + image.color_indexes:size() + image.palette:size() end
	return size_bytes
end

-- Inserts the event by its time, after the ones with the same time. An error is only recorded here and raised after FFmpeg has its packet
-- back, so that the next request still works.
local function add_event(self, event)
	--: is(self, SubtitleDecoder)
	--: is(event, SubtitleEvent)
	--: returns()
	local events, search = self.events, self.search
	self.events_size_bytes = self.events_size_bytes + get_event_size(event)
	if event.images then
		local first_event, second_event = events[1], events[2]
		while self.events_size_bytes > MAX_IMAGE_BYTES and first_event and second_event and search and second_event.timestamp_ticks <= search.start_ticks do
			self.events_size_bytes = self.events_size_bytes - get_event_size(first_event)
			table.remove(events, 1)
			self.events_start_ticks = max(self.events_start_ticks, second_event.timestamp_ticks)
			first_event, second_event = second_event, events[2]
		end
	end
	if self.events_size_bytes > (event.images and MAX_IMAGE_BYTES or MAX_TEXT_BYTES) then
		self.error_message = "the subtitles are too large"
		return
	end
	local insert_position = #events + 1
	local previous_event = events[insert_position - 1]
	while previous_event and previous_event.timestamp_ticks > event.timestamp_ticks do
		insert_position = insert_position - 1
		previous_event = events[insert_position - 1]
	end
	table.insert(events, insert_position, event)
end

-- Converts an image from FFmpeg. Returns nil if it's empty.
local function decode_image(self, subtitle, rectangle_index)
	--: is(self, SubtitleDecoder)
	--: is(subtitle, ffmpeg.AVSubtitle)
	--: is(rectangle_index, Number)
	--: returns(Optional(DecodedSubtitleImage))
	local f = self.ffmpeg
	local width, height, bytes_per_row = f.AVSubtitle_rects_w(subtitle, rectangle_index) or 0, f.AVSubtitle_rects_h(subtitle, rectangle_index) or 0, f.AVSubtitle_rects_linesize(subtitle, rectangle_index, 0) or 0
	if width < 1 or height < 1 or bytes_per_row < width then return nil end
	local color_indexes, palette = f.AVSubtitle_rects_data_0(subtitle, rectangle_index), f.AVSubtitle_rects_data_1(subtitle, rectangle_index)
	if not color_indexes or not palette then return nil end
	if bytes_per_row > width then
		local padded_indexes = color_indexes
		color_indexes = self.memory.Bytes(width * height)
		for row = 0, height - 1 do color_indexes:copy(row * width, padded_indexes, row * bytes_per_row, width) end
	end
	-- The canvas is the frame size that the subtitles were made for. Blu-ray and DVB subtitles state it. For other formats, it's the size
	-- of the video.
	local stored_frame_size, codec_context = self.stored_frame_size, self.track_decoder.codec_context
	local canvas_width, canvas_height = f.AVCodecContext_width(codec_context), f.AVCodecContext_height(codec_context)
	if canvas_width < 1 or canvas_height < 1 then canvas_width, canvas_height = stored_frame_size.width, stored_frame_size.height end
	if canvas_width < 1 or canvas_height < 1 then
		self.error_message = "the picture size for these subtitles is missing"
		return nil
	end
	-- If the video has the same width but a smaller height, or the other way round, its black bars were cropped equally on both sides.
	local cropped_left, cropped_top = 0, 0
	if stored_frame_size.width > 0 and stored_frame_size.height > 0 and (canvas_width == stored_frame_size.width or canvas_height == stored_frame_size.height) then
		cropped_left, cropped_top = (canvas_width - stored_frame_size.width) / 2, (canvas_height - stored_frame_size.height) / 2
		canvas_width, canvas_height = stored_frame_size.width, stored_frame_size.height
	end
	local image = { left_fraction = ((f.AVSubtitle_rects_x(subtitle, rectangle_index) or 0) - cropped_left) / canvas_width, top_fraction = ((f.AVSubtitle_rects_y(subtitle, rectangle_index) or 0) - cropped_top) / canvas_height,
		width_fraction = width / canvas_width, height_fraction = height / canvas_height, width = width, height = height, color_indexes = color_indexes, palette = palette }
	--: is(image, DecodedSubtitleImage)
	return image
end

-- Adds the images that are shown from this time on. For images, FFmpeg has the exact times in the subtitle itself, in milliseconds.
local function add_image_event(self, subtitle, timestamp_ticks, packet_duration_ticks)
	--: is(self, SubtitleDecoder)
	--: is(subtitle, ffmpeg.AVSubtitle)
	--: is(timestamp_ticks, Number)
	--: is(packet_duration_ticks, Number)
	--: returns()
	local f, ticks_per_second = self.ffmpeg, self.ticks_per_second
	local display_start_ms, display_end_ms = f.AVSubtitle_start_display_time(subtitle), f.AVSubtitle_end_display_time(subtitle)
	local images, duration_ticks = {}, -1
	--: is(images, List(DecodedSubtitleImage))
	for i = 0, f.AVSubtitle_num_rects(subtitle) - 1 do
		local image = decode_image(self, subtitle, i)
		if image then images[#images + 1] = image end
	end
	if display_end_ms > display_start_ms and display_end_ms < 2 ^ 32 - 1 then
		duration_ticks = max(1, math.floor((display_end_ms - display_start_ms) / 1000 * ticks_per_second + 0.5))
	elseif packet_duration_ticks > 1 then
		duration_ticks = packet_duration_ticks
	end
	local event = { timestamp_ticks = timestamp_ticks + math.floor(display_start_ms / 1000 * ticks_per_second + 0.5), duration_ticks = duration_ticks, ass_event = "", images = images }
	--: is(event, SubtitleEvent)
	add_event(self, event)
end

local function decode_packet(self)
	--: is(self, SubtitleDecoder)
	local f, track_decoder = self.ffmpeg, self.track_decoder
	local pts, dts, packet_duration_ticks = self.track_opener.read_packet_timestamps(track_decoder.packet)
	local timestamp_ticks = self.track_opener.get_known_timestamp(pts, dts)
	local has_succeeded, subtitle, subtitle_count, error_number = f.avcodec_decode_subtitle2(track_decoder.codec_context, track_decoder.packet)
	if not has_succeeded then return track_decoder:record_problem("a subtitle can't be read", error_number, timestamp_ticks) end
	if not subtitle or not subtitle_count or subtitle_count == 0 then return end
	if timestamp_ticks and f.AVSubtitle_format(subtitle) == 0 then
		add_image_event(self, subtitle, timestamp_ticks, packet_duration_ticks)
	elseif timestamp_ticks then
		-- read_packet_timestamps() returns 1 if the file doesn't state a duration.
		local display_end_ms = f.AVSubtitle_end_display_time(subtitle)
		local duration_ticks = packet_duration_ticks > 1 and packet_duration_ticks or -1
		if duration_ticks < 0 and display_end_ms > 0 and display_end_ms < 2 ^ 32 - 1 then duration_ticks = max(1, math.floor(display_end_ms / 1000 * track_decoder.time_base_denominator / track_decoder.time_base_numerator + 0.5)) end
		for i = 0, f.AVSubtitle_num_rects(subtitle) - 1 do
			local ass_event = f.AVSubtitle_rects_ass(subtitle, i)
			if ass_event and ass_event ~= "" then
				local subtitle_event = { timestamp_ticks = timestamp_ticks, duration_ticks = duration_ticks, ass_event = ass_event }
				--: is(subtitle_event, SubtitleEvent)
				add_event(self, subtitle_event)
			end
		end
	end
	f.avsubtitle_free(subtitle)
end

-- Reads one packet of the subtitle or clock track.
local function read_packet(self)
	--: is(self, SubtitleDecoder)
	--: returns()
	local f, track_decoder = self.ffmpeg, self.track_decoder
	local packet = track_decoder.packet
	local has_packet, error_number = f.av_read_frame(track_decoder.format_context, packet)
	if not has_packet then
		if error_number ~= f.AVERROR_EOF then track_decoder:record_problem("the rest of the file can't be read", error_number, self.read_until_ticks) end
		self.has_reached_end = true
		return
	end
	local stream_index = f.AVPacket_stream_index(packet)
	if stream_index == track_decoder.clock_stream_index then
		local pts, dts = self.track_opener.read_packet_timestamps(packet)
		local timestamp_ticks = self.track_opener.get_known_timestamp(dts, pts)
		if timestamp_ticks then
			timestamp_ticks = timestamp_ticks * self.ticks_per_clock_tick
			-- The seek landed after the requested time, so the file is read from the start.
			if not self.read_until_ticks and not self.is_at_start and timestamp_ticks > self.events_start_ticks then
				track_decoder:restart()
				reset_events(self, -math.huge)
			else
				self.read_until_ticks = max(self.read_until_ticks or timestamp_ticks, timestamp_ticks)
			end
		end
	elseif stream_index == track_decoder.stream_index then
		decode_packet(self)
	else
		-- Not every format can skip the other tracks.
	end
	f.av_packet_unref(packet)
end

-- Sets the range that continue_search() searches: the lines that are shown at any time from `start_ticks` to before `end_ticks`.
function SubtitleDecoder:start_search(start_ticks, end_ticks)
	--: is(start_ticks, Number)
	--: is(end_ticks, Number)
	--: returns()
	local track_decoder = self.track_decoder
	self.search = { start_ticks = start_ticks, end_ticks = end_ticks }
	-- Without a clock track, the file is a subtitle file and all of it is read. For images, the first events may have been dropped.
	if not track_decoder.clock_stream_index then
		if start_ticks < self.events_start_ticks or self.error_message then
			track_decoder:restart()
			reset_events(self, -math.huge)
		end
		return
	end
	local read_until_ticks = self.read_until_ticks or max(self.events_start_ticks, self.start_ticks)
	if not self.error_message and start_ticks >= self.events_start_ticks and (self.has_reached_end or start_ticks <= read_until_ticks + MAX_READ_AHEAD_SECONDS * self.ticks_per_second) then return end
	if track_decoder:seek_to_key_frame(math.floor((start_ticks - MAX_DURATION_BEFORE_SECONDS * self.ticks_per_second) / self.ticks_per_clock_tick)) then
		reset_events(self, start_ticks)
	else
		track_decoder:restart()
		reset_events(self, -math.huge)
	end
end

-- Writes the lines and returns the number of written bytes and how many of them are text. Returns nil if is_slice_over() returned true
-- before all lines were found. In that case, the next call continues.
-- The text consists of values that are each followed by a zero byte. It starts with the header of an ASS file, which contains the styles.
-- For each line, it contains the start, the duration (both in ticks, the latter can be -1), the ASS event and the number of images, and for
-- each image the four fractions and the width and height in pixels. After the text, there are the color indexes and the palette of each
-- image.
function SubtitleDecoder:continue_search(is_slice_over)
	--: is(is_slice_over, Function({}, { Boolean }))
	--: returns(Optional(Number), Optional(Number))
	local search, ticks_per_second = self.search, self.ticks_per_second
	if not search then error("nothing is looked for", 0) end
	while not self.has_reached_end and not (self.track_decoder.clock_stream_index and self.read_until_ticks and self.read_until_ticks >= search.end_ticks + MAX_INTERLEAVE_DELAY_SECONDS * ticks_per_second) do
		-- Image events are in order, and reading further could exceed the size limit.
		local newest_event = self.events[#self.events]
		if newest_event and newest_event.images and newest_event.timestamp_ticks >= search.end_ticks then break end
		if is_slice_over() then return nil end
		read_packet(self)
		local error_message = self.error_message
		if error_message then error(error_message, 0) end
	end
	local f = self.ffmpeg
	local ass_header = f.AVCodecContext_subtitle_header(self.track_decoder.codec_context)
	local event_texts, events, next_event_ticks = {}, self.events, nil
	local image_lists, image_bytes = {}, 0
	--: is(event_texts, List(String))
	--: is(next_event_ticks, Optional(Number))
	--: is(image_lists, List(List(DecodedSubtitleImage)))
	-- The loop goes backward because a line without a stated duration is shown until the next one.
	for i = #events, 1, -1 do
		local event, next_event = events[i], events[i + 1]
		if next_event and event and next_event.timestamp_ticks > event.timestamp_ticks then next_event_ticks = next_event.timestamp_ticks end
		if event then
			local duration_ticks = event.duration_ticks
			local images = event.images
			if next_event_ticks and (duration_ticks < 0 or images and event.timestamp_ticks + duration_ticks > next_event_ticks) then duration_ticks = next_event_ticks - event.timestamp_ticks end
			if event.timestamp_ticks < search.end_ticks and (duration_ticks < 0 or event.timestamp_ticks + duration_ticks > search.start_ticks) and not (images and #images == 0) then
				local text_parts = { ("%.0f\0%.0f\0%s\0%d\0"):format(event.timestamp_ticks, duration_ticks, event.ass_event, images and #images or 0) }
				for _, image in ipairs(images or {}) do
					text_parts[#text_parts + 1] = ("%.9f\0%.9f\0%.9f\0%.9f\0%d\0%d\0"):format(image.left_fraction, image.top_fraction, image.width_fraction, image.height_fraction, image.width, image.height)
					image_bytes = image_bytes + image.width * image.height + PALETTE_COLORS * 4
				end
				event_texts[#event_texts + 1] = table.concat(text_parts)
				table.insert(image_lists, 1, images or {})
			end
		end
	end
	for i = 1, math.floor(#event_texts / 2) do event_texts[i], event_texts[#event_texts + 1 - i] = event_texts[#event_texts + 1 - i] or "", event_texts[i] or "" end
	-- The header ends at a zero byte, which FFmpeg may include in the size.
	local text = (ass_header and ass_header:text(0, ass_header:size()):match("^%Z*") or "") .. "\0" .. table.concat(event_texts)
	local response_bytes = self.memory.Bytes(#text + image_bytes)
	response_bytes:write_string(0, text)
	local write_position = #text
	for _, images in ipairs(image_lists) do
		for _, image in ipairs(images) do
			response_bytes:copy(write_position, image.color_indexes, 0, image.width * image.height)
			response_bytes:copy(write_position + image.width * image.height, image.palette, 0, PALETTE_COLORS * 4)
			write_position = write_position + image.width * image.height + PALETTE_COLORS * 4
		end
	end
	self.write_response(response_bytes)
	return write_position, #text
end

-- `track_decoder` has to be new. `clock_tick_seconds` is the time base of the clock track, or nil without one. `start_seconds` is where the
-- video starts, in the timestamps of the file.
local function create_subtitle_decoder(sys, track_decoder, clock_tick_seconds, start_seconds, write_response, track_opener, stored_frame_size)
	--: is(sys, track_decoders.DecoderPlatform)
	--: is(track_decoder, track_decoders.TrackDecoder)
	--: is(clock_tick_seconds, Optional(Number))
	--: is(write_response, Function({ memories.Bytes }, {}))
	--: is(start_seconds, Number)
	--: is(track_opener, track_decoders.TrackOpener)
	--: is(stored_frame_size, StoredFrameSize)
	--: returns(SubtitleDecoder)
	local ticks_per_second = track_decoder.time_base_denominator / track_decoder.time_base_numerator
	local events = {}
	--: is(events, List(SubtitleEvent))
	-- `events` are the events from `events_start_ticks` on, as far as the file was read. `read_until_ticks` is that position by the clock
	-- track, or nil if nothing was read yet. `is_at_start`: the file was read from the first packet on.
	return setmetatable({ ffmpeg = sys.libraries.ffmpeg, memory = sys.memory, track_decoder = track_decoder, write_response = write_response, track_opener = track_opener, stored_frame_size = stored_frame_size,
		start_ticks = start_seconds * ticks_per_second, events = events, events_size_bytes = 0, events_start_ticks = -math.huge, read_until_ticks = nil, ticks_per_second = ticks_per_second,
		ticks_per_clock_tick = clock_tick_seconds and clock_tick_seconds * ticks_per_second or 1, is_at_start = true, has_reached_end = false, search = nil, error_message = nil }, SubtitleDecoder)
end

return { create_subtitle_decoder = create_subtitle_decoder }
