-- Decodes the frames of a track by their timestamps, in a sandboxed process (video.sandboxed_video_decoder).
--
-- A file can only be decoded from a key frame on. From there, everything up to the requested frame is decoded, so the result is the same
-- frame as in playback. After a seek, the frames that are shown before the key frame but come after it are dropped, because they can depend
-- on frames from before the seek.
--
-- Of an interlaced frame, the first field is shown and the lines between are interpolated, also from the previous and next frames
-- ("Interlaced video" in docs/media.md). For this, the previous frame is decoded too, but not for a key frame.
local ffmpeg = require("c.ffmpeg")
local memories = require("bind.memory")
local video_frame_planes = require("draw.video_frame_planes")
local track_decoders = require("video.track_decoder")

-- Decoded frames are kept up to this size, because after one step back another one is likely.
local MAX_KEPT_BYTES = 128 * 1024 * 1024
-- A frame at most this far ahead is reached by decoding, which is likely faster than seeking (seconds).
local MAX_DECODE_AHEAD_SECONDS = 2
-- The number of seeks to an earlier key frame, each going twice as far back, before the file is read from the start.
local MAX_SEEKS = 8
-- The same as the number of decoder threads in video.track_decoder. The scaler and the decoder take turns.
local SCALER_THREADS = 4

--: DecodedFrame = { frame = ffmpeg.AVFrame, timestamp_ticks = Number }
-- `mode`:
-- - "at": the last frame that starts at or before the time, or the first frame of all.
-- - "after": the first frame that starts later.
-- - "key_frame": a key frame at or before the time, which is found faster.
-- `can_return_planes`: the frame is written as it was decoded, in its own size, if draw.video_frame_planes supports the format.
--: FrameSearch = { mode = OneOf("at", "after", "key_frame"), timestamp_ticks = Number, width = Number, height = Number, can_return_planes = Boolean, seek_count = Number }
-- `duration_ticks` is -1 if it's unknown. "alpha" and "premultiplied_alpha" mean that the frame can have transparent pixels. For "planes",
-- the packed values are those of pack_format() in draw.video_frame_planes. "none" means that there is no frame after the time, and nothing
-- was written.
--: FoundFrame = { timestamp_ticks = Number, duration_ticks = Number, discriminator = OneOf("opaque", "alpha", "premultiplied_alpha", "planes", "none"), packed_format = Number, packed_size = Number }

local FrameDecoder = {}
FrameDecoder.__index = FrameDecoder

local function forget_oldest_frames(self, frame_count)
	--: is(self, FrameDecoder)
	--: is(frame_count, Number)
	--: returns()
	for _ = 1, frame_count do
		local oldest_frame = table.remove(self.decoded_frames, 1)
		if oldest_frame then self.ffmpeg.av_frame_free(oldest_frame.frame) end
	end
	if frame_count > 0 then self.starts_with_first_frame = false end
end

-- Seeks to the key frame before the requested time, or to an earlier one with each call.
local function seek(self, search)
	--: is(self, FrameDecoder)
	--: is(search, FrameSearch)
	--: returns()
	forget_oldest_frames(self, #self.decoded_frames)
	local track_decoder, ticks_per_second = self.track_decoder, self.track_decoder.time_base_denominator / self.track_decoder.time_base_numerator
	local target_ticks = search.timestamp_ticks - (search.seek_count > 0 and math.ceil(2 ^ (search.seek_count - 1) * ticks_per_second) or 0)
	search.seek_count = search.seek_count + 1
	self.is_at_start = target_ticks < (self.first_timestamp_ticks or target_ticks) or search.seek_count > MAX_SEEKS or not track_decoder:seek_to_key_frame(target_ticks)
	if self.is_at_start then track_decoder:restart() end
	self.starts_with_first_frame = self.is_at_start
end

local function keep_frame(self, frame, search)
	--: is(self, FrameDecoder)
	--: is(frame, ffmpeg.AVFrame)
	--: is(search, FrameSearch)
	local f, decoded_frames, track_decoder = self.ffmpeg, self.decoded_frames, self.track_decoder
	local last_frame = decoded_frames[#decoded_frames]
	local timestamp_ticks = track_decoder:get_frame_timestamp(frame)
	-- A timestamp that isn't after the previous one is an error in the file.
	if last_frame and (not timestamp_ticks or timestamp_ticks <= last_frame.timestamp_ticks) then
		timestamp_ticks = last_frame.timestamp_ticks + math.max(1, track_decoder:get_frame_duration(last_frame.frame))
	end
	if not self.is_at_start and (not timestamp_ticks or track_decoder.key_frame_timestamp and timestamp_ticks < track_decoder.key_frame_timestamp) then return f.av_frame_free(frame) end
	timestamp_ticks = timestamp_ticks or 0
	if self.is_at_start and not self.first_timestamp_ticks then self.first_timestamp_ticks = timestamp_ticks end
	local decoded_frame = { frame = frame, timestamp_ticks = timestamp_ticks }
	--: is(decoded_frame, DecodedFrame)
	decoded_frames[#decoded_frames + 1] = decoded_frame
	local frame_bytes = f.av_image_get_buffer_size(frame, 1) or MAX_KEPT_BYTES
	local max_kept_frames = search.mode == "after" and 3 or math.max(3, math.floor(MAX_KEPT_BYTES / math.max(frame_bytes, 1)))
	while #decoded_frames > max_kept_frames do
		local second_frame = decoded_frames[2]
		if not second_frame or second_frame.timestamp_ticks > search.timestamp_ticks then break end
		forget_oldest_frames(self, 1)
	end
end

-- Returns the index at which the result is or would be.
local function find_result_index(decoded_frames, search)
	--: is(decoded_frames, List(DecodedFrame))
	--: is(search, FrameSearch)
	--: returns(Number)
	local last_index_until_target = 0
	for i, decoded_frame in ipairs(decoded_frames) do
		if decoded_frame.timestamp_ticks <= search.timestamp_ticks then last_index_until_target = i end
	end
	return (search.mode == "after" or last_index_until_target == 0) and last_index_until_target + 1 or last_index_until_target
end

local function is_interlaced(f, frame)
	--: is(f, ffmpeg.Library)
	--: is(frame, ffmpeg.AVFrame)
	--: returns(Boolean)
	return f.AVFrame_flags(frame) % (2 * f.AV_FRAME_FLAG_INTERLACED) >= f.AV_FRAME_FLAG_INTERLACED
end

-- Decodes a frame or seeks. Returns whether `decoded_frames` contain the result.
local function search_one_step(self, search)
	--: is(self, FrameDecoder)
	--: is(search, FrameSearch)
	--: returns(Boolean)
	local decoded_frames, track_decoder = self.decoded_frames, self.track_decoder
	local first_frame, last_frame = decoded_frames[1], decoded_frames[#decoded_frames]
	-- The frame after the result has to be known too, because it determines the duration of the result.
	local frame_after_result = search.mode == "after" and decoded_frames[#decoded_frames - 1] or last_frame
	if not first_frame or not last_frame then
		if track_decoder.has_reached_end and self.is_at_start then error("none of its pictures can be decoded", 0) end
		local has_landed_too_late = track_decoder.key_frame_timestamp and track_decoder.key_frame_timestamp > search.timestamp_ticks or track_decoder.is_key_frame_timestamp_unknown
		if not self.is_at_start and (has_landed_too_late or track_decoder.has_reached_end) then
			-- In this case, seeking never helps.
			if track_decoder.is_key_frame_timestamp_unknown then search.seek_count = MAX_SEEKS end
			seek(self, search)
			return false
		end
	elseif first_frame.timestamp_ticks > search.timestamp_ticks and not self.starts_with_first_frame then
		seek(self, search)
		return false
	elseif frame_after_result and frame_after_result.timestamp_ticks > search.timestamp_ticks or track_decoder.has_reached_end or search.mode == "key_frame" and search.seek_count > 0 then
		local result_index = find_result_index(decoded_frames, search)
		local result_frame = decoded_frames[result_index]
		if result_index == 1 and result_frame and not self.starts_with_first_frame and search.mode ~= "key_frame" and is_interlaced(self.ffmpeg, result_frame.frame) then
			seek(self, search)
			return false
		end
		return true
	elseif search.seek_count == 0 and search.timestamp_ticks - last_frame.timestamp_ticks > MAX_DECODE_AHEAD_SECONDS * track_decoder.time_base_denominator / track_decoder.time_base_numerator then
		seek(self, search)
		return false
	end
	local frame = track_decoder:read_next_frame()
	if frame then keep_frame(self, frame, search) end
	return false
end

-- Returns a frame of its own, whose fields can be changed.
local function create_displayed_frame(self, result_index)
	--: is(self, FrameDecoder)
	--: is(result_index, Number)
	--: returns(ffmpeg.AVFrame)
	local f, decoded_frames = self.ffmpeg, self.decoded_frames
	local previous_frame, result_frame, next_frame = decoded_frames[result_index - 1], decoded_frames[result_index], decoded_frames[result_index + 1]
	if not result_frame then error("there is no such picture", 0) end
	local frame = result_frame.frame
	local displayed_frame = is_interlaced(f, frame) and f.comb_remove(previous_frame and previous_frame.frame or frame, frame, next_frame and next_frame.frame or frame, 0)
		or f.av_frame_clone(frame)
	if not displayed_frame then error("there isn't enough memory", 0) end
	return displayed_frame
end

-- Returns the format of the decoded samples, or nil if draw.video_frame_planes doesn't support it. FFmpeg converts everything with
-- transparency, HDR or a wide gamut to the colors of the screen.
local function get_plane_format(f, frame)
	--: is(f, ffmpeg.Library)
	--: is(frame, ffmpeg.AVFrame)
	--: returns(Optional(video_frame_planes.VideoFrameFormat))
	local pixel_format = f.av_pix_fmt_desc_get(f.AVFrame_format(frame))
	local width, height = f.AVFrame_width(frame), f.AVFrame_height(frame)
	if not pixel_format or f.AVPixFmtDescriptor_nb_components(pixel_format) ~= 3 or width > video_frame_planes.MAX_SIDE_LENGTH or height > video_frame_planes.MAX_SIDE_LENGTH then return nil end
	local flags = f.AVPixFmtDescriptor_flags(pixel_format)
	for _, flag in ipairs({ f.AV_PIX_FMT_FLAG_BE, f.AV_PIX_FMT_FLAG_PAL, f.AV_PIX_FMT_FLAG_BITSTREAM, f.AV_PIX_FMT_FLAG_HWACCEL, f.AV_PIX_FMT_FLAG_RGB, f.AV_PIX_FMT_FLAG_ALPHA,
		f.AV_PIX_FMT_FLAG_BAYER, f.AV_PIX_FMT_FLAG_FLOAT, f.AV_PIX_FMT_FLAG_XYZ }) do
		if flags % (2 * flag) >= flag then return nil end
	end
	local transfer, primaries, matrix_index = f.AVFrame_color_trc(frame), f.AVFrame_color_primaries(frame), nil
	if transfer ~= f.AVCOL_TRC_UNSPECIFIED and transfer ~= f.AVCOL_TRC_BT709 and transfer ~= f.AVCOL_TRC_SMPTE170M and transfer ~= f.AVCOL_TRC_IEC61966_2_1 then return nil end
	if primaries ~= f.AVCOL_PRI_UNSPECIFIED and primaries ~= f.AVCOL_PRI_BT709 and primaries ~= f.AVCOL_PRI_SMPTE170M and primaries ~= f.AVCOL_PRI_BT470BG then return nil end
	-- The indexes are those of draw.video_frame_planes. FFmpeg uses BT.601 if the file doesn't state a matrix.
	local color_space = f.AVFrame_colorspace(frame)
	for index, color_spaces in ipairs({ { f.AVCOL_SPC_BT709 }, { f.AVCOL_SPC_UNSPECIFIED, f.AVCOL_SPC_SMPTE170M, f.AVCOL_SPC_BT470BG }, { f.AVCOL_SPC_FCC }, { f.AVCOL_SPC_SMPTE240M }, { f.AVCOL_SPC_BT2020_NCL } }) do
		for _, matching_space in ipairs(color_spaces) do if matching_space == color_space then matrix_index = index end end
	end
	local bits_per_sample, unused_low_bits = f.AVPixFmtDescriptor_comp_depth(pixel_format, 0), f.AVPixFmtDescriptor_comp_shift(pixel_format, 0)
	local bytes_per_sample, get_plane_index = bits_per_sample + unused_low_bits > 8 and 2 or 1, f.AVPixFmtDescriptor_comp_plane
	local chroma_sample_stride = f.AVPixFmtDescriptor_comp_step(pixel_format, 1) / bytes_per_sample
	local second_chroma_offset = f.AVPixFmtDescriptor_comp_offset(pixel_format, 2)
	if not matrix_index or bits_per_sample < 8 or bits_per_sample + unused_low_bits > 16 or f.AVPixFmtDescriptor_comp_step(pixel_format, 0) ~= bytes_per_sample or get_plane_index(pixel_format, 0) ~= 0 or get_plane_index(pixel_format, 1) ~= 1 then return nil end
	if f.AVPixFmtDescriptor_comp_offset(pixel_format, 0) ~= 0 or f.AVPixFmtDescriptor_comp_offset(pixel_format, 1) ~= 0 then return nil end
	if not (chroma_sample_stride == 1 and get_plane_index(pixel_format, 2) == 2 and second_chroma_offset == 0) and not (chroma_sample_stride == 2 and get_plane_index(pixel_format, 2) == 1 and second_chroma_offset == bytes_per_sample) then return nil end
	for i = 1, 2 do
		if f.AVPixFmtDescriptor_comp_depth(pixel_format, i) ~= bits_per_sample or f.AVPixFmtDescriptor_comp_shift(pixel_format, i) ~= unused_low_bits then return nil end
	end
	local chroma_shift_x, chroma_shift_y = f.AVPixFmtDescriptor_log2_chroma_w(pixel_format), f.AVPixFmtDescriptor_log2_chroma_h(pixel_format)
	if chroma_shift_x > 2 or chroma_shift_y > 2 then return nil end
	local format_number, has_full_range = f.AVFrame_format(frame), f.AVFrame_color_range(frame) == f.AVCOL_RANGE_JPEG
	for _, full_range_format in ipairs({ f.AV_PIX_FMT_YUVJ420P, f.AV_PIX_FMT_YUVJ422P, f.AV_PIX_FMT_YUVJ444P, f.AV_PIX_FMT_YUVJ440P, f.AV_PIX_FMT_YUVJ411P }) do has_full_range = has_full_range or full_range_format == format_number end
	-- If the file doesn't state the chroma location, it's the one of MPEG-2, H.264 and most other codecs.
	local chroma_location = f.AVFrame_chroma_location(frame)
	local is_horizontally_centered, is_at_top = chroma_location == f.AVCHROMA_LOC_CENTER or chroma_location == f.AVCHROMA_LOC_TOP, chroma_location == f.AVCHROMA_LOC_TOPLEFT or chroma_location == f.AVCHROMA_LOC_TOP
	return { width = width, height = height, bits_per_sample = bits_per_sample, unused_low_bits = unused_low_bits, chroma_sample_stride = chroma_sample_stride, chroma_shift_x = chroma_shift_x, chroma_shift_y = chroma_shift_y, chroma_siting_x = is_horizontally_centered and 1 or 0, chroma_siting_y = is_at_top and 0 or 1, matrix_index = matrix_index,
		has_full_range = has_full_range }
end

local function get_response_bytes(self, size_bytes)
	--: is(self, FrameDecoder)
	--: is(size_bytes, Number)
	--: returns(memories.Bytes)
	local bytes = self.response_bytes
	if bytes:size() ~= size_bytes then
		bytes = self.memory.Bytes(size_bytes)
		self.response_bytes = bytes
	end
	return bytes
end

-- Writes the frame, either its planes or as BGRA.
local function write_frame(self, frame, search)
	--: is(self, FrameDecoder)
	--: is(frame, ffmpeg.AVFrame)
	--: is(search, FrameSearch)
	--: returns(OneOf("opaque", "alpha", "premultiplied_alpha", "planes"), Number, Number)
	local f = self.ffmpeg
	-- If the file doesn't state a matrix, it's guessed from the size, as mpv does (video/csputils.c, mp_csp_guess_colorspace). FFmpeg would
	-- use the matrix for standard definition for all sizes.
	if f.AVFrame_colorspace(frame) == f.AVCOL_SPC_UNSPECIFIED and (f.AVFrame_width(frame) >= 1280 or f.AVFrame_height(frame) > 576) then
		f.AVFrame_set_colorspace(frame, f.AVCOL_SPC_BT709)
	end
	-- A frame that is still interlaced is shown as it is. FFmpeg would convert each field separately, which fails for some heights.
	f.AVFrame_set_flags(frame, 0)
	local plane_format = search.can_return_planes and get_plane_format(f, frame)
	if plane_format then
		-- The size is rounded up to whole 32-bit integers.
		local response_bytes = get_response_bytes(self, 4 * math.ceil(video_frame_planes.calculate_layout(plane_format).size_bytes / 4))
		local has_succeeded, error_number = f.av_image_copy_to_buffer(response_bytes, frame, 1)
		if not has_succeeded then error(self.describe_error("the picture can't be shown", error_number), 0) end
		self.write_response(response_bytes)
		return "planes", video_frame_planes.pack_format(plane_format)
	end
	local primaries = f.AVFrame_color_primaries(frame)
	-- FFmpeg 9.1 ends the process at the numbers between these two, which have no meaning yet.
	if primaries > f.AVCOL_PRI_SMPTE432 and primaries < f.AVCOL_PRI_JEDEC_P22 then f.AVFrame_set_color_primaries(frame, f.AVCOL_PRI_UNSPECIFIED) end
	local converted_frame = self.converted_frame
	local function convert_frame()
		f.av_frame_unref(converted_frame)
		f.AVFrame_set_width(converted_frame, search.width)
		f.AVFrame_set_height(converted_frame, search.height)
		f.AVFrame_set_format(converted_frame, f.AV_PIX_FMT_BGRA)
		return f.sws_scale_frame(self.scaler, converted_frame, frame)
	end
	local has_succeeded, error_number = convert_frame()
	if not has_succeeded then
		-- Color properties that FFmpeg doesn't support are treated as if the file didn't state any.
		f.AVFrame_set_colorspace(frame, f.AVCOL_SPC_UNSPECIFIED)
		f.AVFrame_set_color_primaries(frame, f.AVCOL_PRI_UNSPECIFIED)
		f.AVFrame_set_color_trc(frame, f.AVCOL_TRC_UNSPECIFIED)
		has_succeeded, error_number = convert_frame()
	end
	if not has_succeeded then error(self.describe_error("the picture can't be shown", error_number), 0) end
	local response_bytes = get_response_bytes(self, search.width * search.height * 4)
	has_succeeded, error_number = f.av_image_copy_to_buffer(response_bytes, converted_frame, 1)
	if not has_succeeded then error(self.describe_error("the picture can't be shown", error_number), 0) end
	self.write_response(response_bytes)
	local pixel_format = f.av_pix_fmt_desc_get(f.AVFrame_format(frame))
	local flags = pixel_format and f.AVPixFmtDescriptor_flags(pixel_format) or 0
	if flags % (2 * f.AV_PIX_FMT_FLAG_ALPHA) < f.AV_PIX_FMT_FLAG_ALPHA then return "opaque", 0, 0 end
	return f.AVFrame_alpha_mode(frame) == f.AVALPHA_MODE_PREMULTIPLIED and "premultiplied_alpha" or "alpha", 0, 0
end

-- Sets what continue_search() searches.
function FrameDecoder:start_search(mode, timestamp_ticks, width, height, can_return_planes)
	--: is(mode, OneOf("at", "after", "key_frame"))
	--: is(timestamp_ticks, Number)
	--: is(width, Number)
	--: is(height, Number)
	--: is(can_return_planes, Boolean)
	--: returns()
	self.search = { mode = mode, timestamp_ticks = timestamp_ticks, width = width, height = height, can_return_planes = can_return_planes, seek_count = 0 }
end

-- Returns the frame after writing it, or nil if is_slice_over() returned true before it was found. In that case, the next call continues.
function FrameDecoder:continue_search(is_slice_over)
	--: is(is_slice_over, Function({}, { Boolean }))
	--: returns(Optional(FoundFrame))
	local search, decoded_frames = self.search, self.decoded_frames
	if not search then error("nothing is looked for", 0) end
	while not search_one_step(self, search) do
		if is_slice_over() then return nil end
	end
	local result_index = find_result_index(decoded_frames, search)
	local result_frame = decoded_frames[result_index]
	if not result_frame then return { timestamp_ticks = 0, duration_ticks = 0, discriminator = "none", packed_format = 0, packed_size = 0 } end
	local displayed_frame = create_displayed_frame(self, result_index)
	local frame_kind, packed_format, packed_size = write_frame(self, displayed_frame, search)
	self.ffmpeg.av_frame_free(displayed_frame)
	local next_frame, declared_duration_ticks = decoded_frames[result_index + 1], self.track_decoder:get_frame_duration(result_frame.frame)
	return { timestamp_ticks = result_frame.timestamp_ticks, duration_ticks = next_frame and next_frame.timestamp_ticks - result_frame.timestamp_ticks or declared_duration_ticks > 0 and declared_duration_ticks or -1, discriminator = frame_kind, packed_format = packed_format, packed_size = packed_size }
end

local function create_frame_decoder(sys, track_decoder, write_response, describe_error)
	--: is(sys, track_decoders.DecoderPlatform)
	--: is(track_decoder, track_decoders.TrackDecoder)
	--: is(write_response, Function({ memories.Bytes }, {}))
	--: is(describe_error, Function({ String, Optional(Number) }, { String }))
	--: returns(FrameDecoder)
	local f = sys.libraries.ffmpeg
	local converted_frame, scaler = f.av_frame_alloc(), f.sws_alloc_context()
	if not converted_frame or not scaler then error("there isn't enough memory", 0) end
	f.SwsContext_set_threads(scaler, SCALER_THREADS)
	local decoded_frames = {}
	--: is(decoded_frames, List(DecodedFrame))
	-- `decoded_frames` are in the order of their timestamps, without gaps. `starts_with_first_frame`: the first of them is the first frame
	-- of the video. `is_at_start`: since the last seek, everything from the start of the video on has been decoded.
	return setmetatable({ ffmpeg = f, memory = sys.memory, track_decoder = track_decoder, write_response = write_response, describe_error = describe_error, converted_frame = converted_frame, scaler = scaler,
		response_bytes = sys.memory.Bytes(4), decoded_frames = decoded_frames, starts_with_first_frame = true, is_at_start = true, first_timestamp_ticks = nil, search = nil }, FrameDecoder)
end

return { create_frame_decoder = create_frame_decoder }
