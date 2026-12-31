-- Decodes the samples of a sound track by their number, in a sandboxed process (video.sandboxed_video_decoder). Sample 0 is at the start of
-- the video, so there is silence before a track that starts later.
--
-- After a seek, most decoders need some frames until their output is correct, so these are dropped. Files also round the timestamps of
-- frames. Matroska rounds to a millisecond, which is 48 samples. While a track is decoded without a seek, the samples are counted. After a
-- seek, the timestamp only has to tell which frame it is, because all frames have the same length.
local ffmpeg = require("c.ffmpeg")
local memories = require("bind.memory")
local track_decoders = require("video.track_decoder")

-- How much is dropped after a seek (seconds). Opus requires 0.08 (RFC 7845, 4.6). An MP3 frame can depend on the 511 bytes before it
-- (main_data_begin has 9 bits, FFmpeg 9.1, libavcodec/mpegaudiodec_template.c), which are 0.13 at 32 kbit/s.
local SETTLING_SECONDS = 0.5
-- A sample at most this far ahead is reached by decoding, which is likely faster than seeking (seconds).
local MAX_DECODE_AHEAD_SECONDS = 2
-- If a timestamp differs from the counted position by less than this, it was rounded. If it's later by more, there is a gap (seconds).
local MAX_ROUNDING_SECONDS = 0.01
-- The number of seeks to an earlier position, each going twice as far back, before the file is read from the start.
local MAX_SEEKS = 8
-- The number of output channels for each number of input channels. Sound servers support these numbers. Added channels are silent.
local OUTPUT_CHANNELS = { 1, 2, 6, 6, 6, 6, 8, 8 }

-- A decoded frame at its position in the track.
--: SampleBlock = { frame = ffmpeg.AVFrame, first_sample = Number, sample_count = Number }
--: SampleSearch = { first_sample = Number, sample_count = Number, seek_count = Number }

local ceil, floor, max, min = math.ceil, math.floor, math.max, math.min

local SoundDecoder = {}
SoundDecoder.__index = SoundDecoder

local function forget_oldest_blocks(self, block_count)
	--: is(self, SoundDecoder)
	--: is(block_count, Number)
	--: returns()
	for _ = 1, block_count do
		local oldest_block = table.remove(self.blocks, 1)
		if oldest_block then
			self.ffmpeg.av_frame_free(oldest_block.frame)
			self.first_valid_sample = max(self.first_valid_sample, oldest_block.first_sample + oldest_block.sample_count)
		end
	end
end

local function seek(self, search)
	--: is(self, SoundDecoder)
	--: is(search, SampleSearch)
	--: returns()
	forget_oldest_blocks(self, #self.blocks)
	local track_decoder = self.track_decoder
	local seconds_before = SETTLING_SECONDS + (search.seek_count > 0 and 2 ^ (search.seek_count - 1) or 0)
	local target_seconds = search.first_sample / self.samples_per_second - seconds_before
	search.seek_count = search.seek_count + 1
	self.is_at_start = target_seconds <= (self.first_block_start or 0) / self.samples_per_second or search.seek_count > MAX_SEEKS
		or not track_decoder:seek_to_key_frame(floor((target_seconds + self.start_seconds) * track_decoder.time_base_denominator / track_decoder.time_base_numerator))
	if self.is_at_start then track_decoder:restart() end
	self.first_valid_sample = self.is_at_start and -math.huge or math.huge
	self.decoded_end = nil
end

-- Converts the frame to interleaved floats and frees it.
local function convert_to_floats(self, frame)
	--: is(self, SoundDecoder)
	--: is(frame, ffmpeg.AVFrame)
	--: returns(Optional(ffmpeg.AVFrame))
	local f = self.ffmpeg
	local float_frame = f.av_frame_alloc()
	if not float_frame then error("there isn't enough memory", 0) end
	local has_succeeded, error_number
	-- The second attempt uses a new resampler, because a resampler only accepts one input format.
	for _ = 1, 2 do
		f.av_frame_unref(float_frame)
		f.AVFrame_set_format(float_frame, f.AV_SAMPLE_FMT_FLT)
		f.AVFrame_set_sample_rate(float_frame, self.samples_per_second)
		f.av_channel_layout_default(float_frame, self.channels)
		has_succeeded, error_number = f.swr_convert_frame(self.resampler, float_frame, frame)
		if has_succeeded then break end
		local new_resampler = f.swr_alloc()
		if not new_resampler then error("there isn't enough memory", 0) end
		f.swr_free(self.resampler)
		self.resampler = new_resampler
	end
	f.av_frame_free(frame)
	if has_succeeded then return float_frame end
	f.av_frame_free(float_frame)
	self.track_decoder.problem_count = self.track_decoder.problem_count + 1
	self.track_decoder.last_error_message = self.describe_error("a sound can't be converted", error_number)
	return nil
end

-- Returns the exact position of a frame after a seek. All frames end at `first_block_end` or at a multiple of `block_step` from it.
local function find_first_sample(self, approximate_first_sample, sample_count)
	--: is(self, SoundDecoder)
	--: is(approximate_first_sample, Number)
	--: is(sample_count, Number)
	--: returns(Number)
	local first_end, block_step = self.first_block_end, self.block_step
	if first_end and block_step then
		local block_end = first_end + floor((approximate_first_sample + sample_count - first_end) / block_step + 0.5) * block_step
		-- This is the precision of the file's timestamps. If their unit is finer than a sample, they are exact: PCM can be read from any
		-- position.
		local has_exact_timestamps = self.track_decoder.time_base_numerator * self.samples_per_second <= self.track_decoder.time_base_denominator
		if math.abs(block_end - sample_count - approximate_first_sample) <= (has_exact_timestamps and 2 or min(block_step / 2, MAX_ROUNDING_SECONDS * self.samples_per_second)) then return block_end - sample_count end
	end
	return floor(approximate_first_sample + 0.5)
end

local function add_frame(self, frame)
	--: is(self, SoundDecoder)
	--: is(frame, ffmpeg.AVFrame)
	local track_decoder = self.track_decoder
	local timestamp_ticks = track_decoder:get_frame_timestamp(frame)
	local timestamp_samples = timestamp_ticks and (timestamp_ticks * track_decoder.time_base_numerator / track_decoder.time_base_denominator - self.start_seconds) * self.samples_per_second
	-- After a seek, the first frames may have no timestamp (Ogg).
	if not timestamp_samples and not self.decoded_end and not self.is_at_start then return self.ffmpeg.av_frame_free(frame) end
	local float_frame = convert_to_floats(self, frame)
	if not float_frame then return end
	local sample_count, decoded_end = self.ffmpeg.AVFrame_nb_samples(float_frame), self.decoded_end
	if sample_count == 0 then return self.ffmpeg.av_frame_free(float_frame) end
	local first_sample = decoded_end or timestamp_samples and find_first_sample(self, timestamp_samples, sample_count) or 0
	-- A timestamp that goes back is an error in the file.
	if decoded_end and timestamp_samples then
		if timestamp_samples - decoded_end > MAX_ROUNDING_SECONDS * self.samples_per_second then
			first_sample = find_first_sample(self, timestamp_samples, sample_count)
			self.drift_sum, self.drift_count = 0, 0
		elseif not self.is_at_start and decoded_end < self.first_valid_sample then
			-- Timestamps are rounded up as often as down, so their average is more precise than a single one.
			self.drift_sum, self.drift_count = self.drift_sum + timestamp_samples - decoded_end, self.drift_count + 1
			if decoded_end + sample_count >= self.first_valid_sample then first_sample = find_first_sample(self, decoded_end + self.drift_sum / self.drift_count, sample_count) end
		end
	end
	local blocks = self.blocks
	if self.is_at_start then
		if not self.first_block_start then
			self.first_block_start, self.first_block_end = first_sample, first_sample + sample_count
		elseif not self.block_step then
			-- Vorbis has blocks of two lengths, both powers of two. With the ones that its encoders use, 256 and 2048, the number of
			-- samples in each frame is a multiple of 64 (Vorbis I, 4.3.8).
			self.block_step = self.is_vorbis and 64 or sample_count
		end
	elseif not decoded_end then
		self.first_valid_sample = first_sample + ceil(SETTLING_SECONDS * self.samples_per_second)
		self.drift_sum, self.drift_count = 0, 0
	end
	local block = { frame = float_frame, first_sample = first_sample, sample_count = sample_count }
	--: is(block, SampleBlock)
	blocks[#blocks + 1] = block
	self.decoded_end = first_sample + sample_count
end

-- Decodes a frame or seeks. Returns whether `blocks` contain the requested samples, as far as the track has them.
local function search_one_step(self, search)
	--: is(self, SoundDecoder)
	--: is(search, SampleSearch)
	--: returns(Boolean)
	local track_decoder, decoded_end = self.track_decoder, self.decoded_end
	if not decoded_end then
		if track_decoder.has_reached_end and self.is_at_start then return true end
		if track_decoder.has_reached_end or track_decoder.is_key_frame_timestamp_unknown then
			if track_decoder.is_key_frame_timestamp_unknown then search.seek_count = MAX_SEEKS end
			seek(self, search)
			return false
		end
	elseif self.first_valid_sample > search.first_sample then
		seek(self, search)
		return false
	elseif track_decoder.has_reached_end or decoded_end >= search.first_sample + search.sample_count then
		return true
	elseif search.seek_count == 0 and search.first_sample - decoded_end > MAX_DECODE_AHEAD_SECONDS * self.samples_per_second and (self.block_step or not self.is_at_start) then
		seek(self, search)
		return false
	end
	local frame = track_decoder:read_next_frame()
	if frame then add_frame(self, frame) end
	local blocks = self.blocks
	while #blocks > 1 do
		local first_block = blocks[1]
		if not first_block or first_block.first_sample + first_block.sample_count > search.first_sample then break end
		forget_oldest_blocks(self, 1)
	end
	return false
end

-- Sets the samples that continue_search() searches.
function SoundDecoder:start_search(first_sample, sample_count)
	--: is(first_sample, Number)
	--: is(sample_count, Number)
	--: returns()
	self.search = { first_sample = first_sample, sample_count = sample_count, seek_count = 0 }
end

-- Writes the samples as floats, with silence where there are none. Returns the number of samples up to the end of the track, or -1 if the
-- end wasn't reached. Returns nil if is_slice_over() returned true before the samples were found. In that case, the next call continues.
function SoundDecoder:continue_search(is_slice_over)
	--: is(is_slice_over, Function({}, { Boolean }))
	--: returns(Optional(Number))
	local search = self.search
	if not search then error("nothing is looked for", 0) end
	while not search_one_step(self, search) do
		if is_slice_over() then return nil end
	end
	local bytes_per_sample, first_sample, end_sample = 4 * self.channels, search.first_sample, search.first_sample + search.sample_count
	local response_bytes = self.memory.Bytes(search.sample_count * bytes_per_sample)
	for _, block in ipairs(self.blocks) do
		local copy_start, copy_end = max(first_sample, block.first_sample), min(end_sample, block.first_sample + block.sample_count)
		local block_bytes = self.ffmpeg.AVFrame_data(block.frame, 0)
		if block_bytes and copy_end > copy_start then response_bytes:copy((copy_start - first_sample) * bytes_per_sample, block_bytes, (copy_start - block.first_sample) * bytes_per_sample, (copy_end - copy_start) * bytes_per_sample) end
	end
	self.write_response(response_bytes)
	return self.track_decoder.has_reached_end and (self.decoded_end or 0) or -1
end

-- `start_microseconds` is where the video starts, in the timestamps of the file. `write_response` writes the bytes to the shared memory.
local function create_sound_decoder(sys, track_decoder, start_microseconds, write_response, describe_error)
	--: is(sys, track_decoders.DecoderPlatform)
	--: is(track_decoder, track_decoders.TrackDecoder)
	--: is(start_microseconds, Number)
	--: is(write_response, Function({ memories.Bytes }, {}))
	--: is(describe_error, Function({ String, Optional(Number) }, { String }))
	--: returns(SoundDecoder)
	local f = sys.libraries.ffmpeg
	local stream = f.AVFormatContext_streams(track_decoder.format_context, track_decoder.stream_index)
	local codec_parameters = stream and f.AVStream_codecpar(stream)
	local resampler = f.swr_alloc()
	if not codec_parameters or not resampler then error("there isn't enough memory", 0) end
	local samples_per_second, channels = f.AVCodecParameters_sample_rate(codec_parameters), f.AVCodecParameters_ch_layout_nb_channels(codec_parameters)
	if samples_per_second < 1 then error("the sample rate of the sound is missing", 0) end
	local blocks = {}
	--: is(blocks, List(SampleBlock))
	-- `blocks` were decoded without a seek in between and end at `decoded_end`. Their samples are correct from `first_valid_sample` on.
	-- `first_block_start` and `first_block_end` are the position of the first frame of the track, and `block_step` is the length of the
	-- others. `drift_sum` adds up how much later the timestamps since the seek are than the counted positions, for `drift_count` frames.
	return setmetatable({ ffmpeg = f, memory = sys.memory, track_decoder = track_decoder, write_response = write_response, describe_error = describe_error, resampler = resampler, samples_per_second = samples_per_second,
		channels = OUTPUT_CHANNELS[channels] or 8, start_seconds = start_microseconds / 1e6, is_vorbis = f.AVCodecParameters_codec_id(codec_parameters) == f.AV_CODEC_ID_VORBIS,
		blocks = blocks, decoded_end = nil, first_valid_sample = -math.huge, is_at_start = true, first_block_start = nil, first_block_end = nil, block_step = nil,
		drift_sum = 0, drift_count = 0,
		search = nil }, SoundDecoder)
end

return { create_sound_decoder = create_sound_decoder, OUTPUT_CHANNELS = OUTPUT_CHANNELS }
