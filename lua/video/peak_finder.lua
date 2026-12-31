-- Finds the minimum and maximum of each of some thousand stretches of a sound track, for a waveform of the whole file, with all channels
-- mixed to one. This runs in a sandboxed process (video.sandboxed_video_decoder).
--
-- A track of up to MAX_PAIRS * MIN_SKIPPING_RATIO * BURST_SECONDS (34 minutes) is decoded once from the start. In a longer one, a burst of
-- BURST_SECONDS is decoded at an irregular position in each stretch, so that the work doesn't grow with the duration. At most MAX_PAIRS *
-- BURST_SECONDS (17 minutes) are decoded. There are four rounds, each with more of the stretches, so the first response already covers the
-- whole track roughly.
local ffmpeg = require("c.ffmpeg")
local memories = require("bind.memory")
local track_decoders = require("video.track_decoder")

local M = {}

-- The maximum number of pairs, and the number of samples per pair at the start of a file of unknown duration.
local MAX_PAIRS, INITIAL_SAMPLES_PER_PAIR = 4096, 256
-- For how long the decoder works before it responds with what it has (ms).
local RESPONSE_INTERVAL_MS = 250
-- About this many samples per pair are examined, at irregular distances. This process runs without LuaJIT's compiler
-- (sandboxed_process.child_start), so examining each sample of an hour would take 20 s. Regular distances would always meet a tone with
-- that period at the same phase.
local EXAMINED_SAMPLES_PER_PAIR = 256
-- When a track is decoded in bursts, each burst has this many seconds. A track is decoded in bursts if a pair covers at least
-- MIN_SKIPPING_RATIO times as much, because below that, a seek costs more than it saves. A burst is longer than the period of any audible
-- tone (20 Hz: 0.05 s).
local BURST_SECONDS, MIN_SKIPPING_RATIO = 0.25, 2
-- When a track is decoded in bursts, there are several rounds. Each one goes through the pairs with this step and decodes the ones that are
-- still missing.
local ROUND_STEPS = { 64, 16, 4, 1 }
-- If a timestamp is later than the counted position by more than this, there is a gap, which stays silent (seconds).
local MAX_ROUNDING_SECONDS = 0.01
-- A sample at least this far from zero is clipped. This is the same as CLIPPING_THRESHOLD in audio_analysis.spectrogram.
local CLIPPING_THRESHOLD = 0.999
-- The gain of each of two channels in FFmpeg's mix to mono, the square root of 1/2.
local STEREO_MIX_GAIN = 0.5 ^ 0.5

local ceil, floor, max, min = math.ceil, math.floor, math.max, math.min

-- `continue_search` returns the number of pairs, the samples per pair, the progress and the number of decoded pairs. It returns nil if
-- is_slice_over() returned true before there was a response. In that case, the next call continues. The progress is 0 if the pairs are the
-- start of the track, 2 if they cover the whole track roughly, and 1 if they are complete.
-- The written pairs are int8, the minimum and the maximum, from -127 to 127. After them, there is one bit per pair, starting with the
-- lowest bit of the first byte: a sample of a channel was clipped (CLIPPING_THRESHOLD). In a long track, not all samples are examined, so a
-- single clipped sample can be missed. After the bits, there are the same pairs as int16, low byte first, from -32767 to 32767, for
-- displaying a quiet track larger.
--: PeakFinder = {
--:   samples_per_second = Number,
--:   continue_search = Function({ Function({}, { Boolean }) }, { Optional(Number), Optional(Number), Optional(Number), Optional(Number) }),
--: }

-- `start_microseconds` is where the video starts, in the timestamps of the file. `expected_sample_count` is the length that the file
-- states, or 0. `write_response` writes the bytes to the shared memory.
function M.create_peak_finder(sys, track_decoder, start_microseconds, expected_sample_count, write_response, describe_error)
	--: is(sys, track_decoders.DecoderPlatform)
	--: is(track_decoder, track_decoders.TrackDecoder)
	--: is(start_microseconds, Number)
	--: is(expected_sample_count, Number)
	--: is(write_response, Function({ memories.Bytes }, {}))
	--: is(describe_error, Function({ String, Optional(Number) }, { String }))
	--: returns(PeakFinder)
	local f, memory = sys.libraries.ffmpeg, sys.memory
	local stream = f.AVFormatContext_streams(track_decoder.format_context, track_decoder.stream_index)
	local codec_parameters = stream and f.AVStream_codecpar(stream)
	local first_resampler = f.swr_alloc()
	if not codec_parameters or not first_resampler then error("there isn't enough memory", 0) end
	local mono_resampler = first_resampler --: is(mono_resampler, ffmpeg.SwrContext)
	local samples_per_second = f.AVCodecParameters_sample_rate(codec_parameters)
	if samples_per_second < 1 then error("the sample rate of the sound is missing", 0) end
	local start_seconds = start_microseconds / 1e6
	-- `minimums[i]` and `maximums[i]` belong to the pair that starts at sample `(i - 1) * samples_per_pair`. `taken_sample_count` includes
	-- gaps.
	local minimums, maximums, samples_per_pair, taken_sample_count = {}, {}, max(1, ceil(expected_sample_count / MAX_PAIRS)), 0
	--: is(minimums, List(Number)); is(maximums, List(Number))
	if expected_sample_count <= 0 then samples_per_pair = INITIAL_SAMPLES_PER_PAIR end
	local mono_samples = memory.Floats(1)
	-- `is_clipped_by_pair[i]`: a sample of pair `i` was clipped. `channel_resampler` converts to floats without mixing. `channel_samples`
	-- are those of the current frame.
	local is_clipped_by_pair, channel_resampler, channel_samples = {}, nil, memory.Floats(1) --: is(is_clipped_by_pair, Map(Number, Boolean)); is(channel_resampler, Optional(ffmpeg.SwrContext))
	-- `random_state` generates the distances between examined samples.
	local next_examined_sample, random_state = 0, 1
	local response_ms = nil --: is(response_ms, Optional(Number))
	-- `is_skipping`: the track is decoded in bursts, which requires a known duration and a file that can seek. In that case,
	-- `expected_pair_count` is the number of pairs, `next_pair` is the next candidate in round `round_number`, and `current_pair` is the
	-- one that is being decoded, with `taken_sample_count` samples so far. `is_settling`: the first frame after a seek is still to come,
	-- which can be wrong (SETTLING_SECONDS in video.sound_decoder).
	local burst_samples = max(1, floor(BURST_SECONDS * samples_per_second))
	local is_skipping = expected_sample_count > 0 and samples_per_pair >= MIN_SKIPPING_RATIO * burst_samples
	local expected_pair_count, is_decoded_by_pair, round_number, next_pair = is_skipping and ceil(expected_sample_count / samples_per_pair) or 0, {}, 1, 1 --: is(is_decoded_by_pair, Map(Number, Boolean))
	local current_pair, is_settling = nil, false --: is(current_pair, Optional(Number))
	-- `is_reading_forward`: the pairs are decoded once, in ascending order, from a file that was opened again. In a file without an index
	-- (MP3 without a header, raw AAC), FFmpeg seeks by reading on from the last position that it knows, which is correct. But it keeps
	-- fewer and fewer of the positions it has passed, so a seek backward lands hours early (observed with an MP3 of 7 hours without a
	-- header; libavformat/seek.c, seek_frame_generic and ff_reduce_index).
	local sought_sample, is_reading_forward = 0, false
	local decoded_pair_count = 0
	-- `is_mixed`: the current frame is in `mono_samples`. Otherwise, it's in `channel_samples`. `examined_channels` is the number of
	-- channels that `channel_samples` has of it, and `has_all_channel_samples` says whether these are as many samples as in the frame.
	local is_mixed, examined_channels, has_all_channel_samples = false, 0, false

	-- Converts the frame to floats of one channel and frees it.
	local function convert_to_mono(frame)
		--: is(frame, ffmpeg.AVFrame)
		--: returns(Optional(ffmpeg.AVFrame))
		local mono_frame = f.av_frame_alloc()
		if not mono_frame then error("there isn't enough memory", 0) end
		local has_succeeded, error_number = false, nil
		--: is(has_succeeded, Boolean); is(error_number, Optional(Number))
		-- The second attempt uses a new resampler, because a resampler only accepts one input format.
		for _ = 1, 2 do
			f.av_frame_unref(mono_frame)
			f.AVFrame_set_format(mono_frame, f.AV_SAMPLE_FMT_FLT)
			f.AVFrame_set_sample_rate(mono_frame, samples_per_second)
			f.av_channel_layout_default(mono_frame, 1)
			has_succeeded, error_number = f.swr_convert_frame(mono_resampler, mono_frame, frame)
			if has_succeeded then break end
			local new_resampler = f.swr_alloc()
			if not new_resampler then error("there isn't enough memory", 0) end
			f.swr_free(mono_resampler)
			mono_resampler = new_resampler
		end
		f.av_frame_free(frame)
		if has_succeeded then return mono_frame end
		f.av_frame_free(mono_frame)
		track_decoder.problem_count = track_decoder.problem_count + 1
		track_decoder.last_error_message = describe_error("a sound can't be converted", error_number)
		return nil
	end

	-- Converts the frame to interleaved floats in `channel_samples` without freeing it. Returns the number of channels and samples, or nil
	-- if there is only one channel or the conversion failed.
	local function separate_channels(frame)
		--: is(frame, ffmpeg.AVFrame)
		--: returns(Optional(Number), Optional(Number))
		local channels = f.AVFrame_ch_layout_nb_channels(frame)
		if channels < 2 then return nil, nil end
		local float_frame = f.av_frame_alloc()
		if not float_frame then error("there isn't enough memory", 0) end
		local has_succeeded = false
		-- The second attempt uses a new resampler, because a resampler only accepts one input format.
		for _ = 1, 2 do
			local resampler = channel_resampler or f.swr_alloc()
			if not resampler then error("there isn't enough memory", 0) end
			channel_resampler = resampler
			f.av_frame_unref(float_frame)
			f.AVFrame_set_format(float_frame, f.AV_SAMPLE_FMT_FLT)
			f.AVFrame_set_sample_rate(float_frame, samples_per_second)
			f.av_channel_layout_default(float_frame, channels)
			has_succeeded = f.swr_convert_frame(resampler, float_frame, frame)
			if has_succeeded then break end
			f.swr_free(resampler)
			channel_resampler = nil
		end
		local sample_count, frame_bytes = f.AVFrame_nb_samples(float_frame), f.AVFrame_data(float_frame, 0)
		if has_succeeded and sample_count > 0 and frame_bytes then
			if channel_samples:size() < sample_count * channels then channel_samples = memory.Floats(sample_count * channels) end
			channel_samples:bytes():copy(0, frame_bytes, 0, sample_count * channels * 4)
		else sample_count = 0 end
		f.av_frame_free(float_frame)
		if sample_count == 0 then return nil, nil end
		return channels, sample_count
	end

	-- Combines each two pairs into one.
	local function merge_pairs()
		local pair_count = #minimums
		for i = 1, ceil(pair_count / 2) do
			minimums[i] = min(minimums[2 * i - 1] or 0, minimums[2 * i] or minimums[2 * i - 1] or 0)
			maximums[i] = max(maximums[2 * i - 1] or 0, maximums[2 * i] or maximums[2 * i - 1] or 0)
			is_clipped_by_pair[i] = (is_clipped_by_pair[2 * i - 1] or is_clipped_by_pair[2 * i]) and true or nil
		end
		for i = pair_count, ceil(pair_count / 2) + 1, -1 do minimums[i], maximums[i], is_clipped_by_pair[i] = nil, nil, nil end
		samples_per_pair = samples_per_pair * 2
	end

	-- Converts the frame for examine_sample() and frees it. Returns the number of samples, or 0 if the frame can't be used, and its
	-- position in samples according to its timestamp, or nil.
	local function unpack_frame(frame)
		--: is(frame, ffmpeg.AVFrame)
		--: returns(Number, Optional(Number))
		local timestamp_ticks = track_decoder:get_frame_timestamp(frame)
		local timestamp_samples = timestamp_ticks and (timestamp_ticks * track_decoder.time_base_numerator / track_decoder.time_base_denominator - start_seconds) * samples_per_second
		local channels, channel_sample_count = separate_channels(frame)
		-- Two channels are mixed here in the same way as FFmpeg mixes them (their sum times STEREO_MIX_GAIN, verified to give the same
		-- bytes). That saves converting the frame twice, which made a WAV file take 1.5 times as long.
		local sample_count = channel_sample_count or 0
		is_mixed, examined_channels = channels ~= 2, channels or 0
		if not is_mixed then
			f.av_frame_free(frame)
		else
			local mono_frame = convert_to_mono(frame)
			if not mono_frame then return 0, nil end
			local frame_bytes = f.AVFrame_data(mono_frame, 0)
			sample_count = f.AVFrame_nb_samples(mono_frame)
			if sample_count > 0 and frame_bytes then
				if mono_samples:size() < sample_count then mono_samples = memory.Floats(sample_count) end
				mono_samples:bytes():copy(0, frame_bytes, 0, sample_count * 4)
			else sample_count = 0 end
			f.av_frame_free(mono_frame)
		end
		has_all_channel_samples = channel_sample_count == sample_count
		return sample_count, timestamp_samples
	end

	-- Adds a sample of the unpacked frame to a pair. The first sample of the frame is 0.
	local function examine_sample(pair, frame_sample)
		--: is(pair, Number); is(frame_sample, Number)
		--: returns()
		local sample, minimum, maximum = 0, minimums[pair], maximums[pair]
		if is_mixed then sample = mono_samples:get(frame_sample) else sample = (channel_samples:get(2 * frame_sample) + channel_samples:get(2 * frame_sample + 1)) * STEREO_MIX_GAIN end
		if not minimum or sample < minimum then minimums[pair] = sample end
		if not maximum or sample > maximum then maximums[pair] = sample end
		if sample >= CLIPPING_THRESHOLD or sample <= -CLIPPING_THRESHOLD then
			is_clipped_by_pair[pair] = true
		elseif examined_channels > 0 and has_all_channel_samples and not is_clipped_by_pair[pair] then
			local first_value = frame_sample * examined_channels
			for channel = 0, examined_channels - 1 do
				local channel_value = channel_samples:get(first_value + channel)
				if channel_value >= CLIPPING_THRESHOLD or channel_value <= -CLIPPING_THRESHOLD then is_clipped_by_pair[pair] = true end
			end
		end
	end

	-- Chooses the next sample to examine, on average `average_step` later.
	local function advance_examined_sample(average_step)
		--: is(average_step, Number)
		--: returns()
		if average_step > 1 then
			random_state = (random_state * 1103515245 + 12345) % 2147483648
			next_examined_sample = next_examined_sample + 1 + random_state % (2 * average_step - 1)
		else
			next_examined_sample = next_examined_sample + 1
		end
	end

	-- Adds a frame of a track that is decoded from the start.
	local function add_frame(frame)
		--: is(frame, ffmpeg.AVFrame)
		--: returns()
		local sample_count, timestamp_samples = unpack_frame(frame)
		if sample_count == 0 then return end
		if timestamp_samples and timestamp_samples - taken_sample_count > MAX_ROUNDING_SECONDS * samples_per_second then taken_sample_count = floor(timestamp_samples) end
		if next_examined_sample < taken_sample_count then next_examined_sample = taken_sample_count end
		while next_examined_sample < taken_sample_count + sample_count do
			local pair = floor(next_examined_sample / samples_per_pair) + 1
			if pair > MAX_PAIRS then
				merge_pairs()
				pair = floor(next_examined_sample / samples_per_pair) + 1
			end
			-- If there was a gap before this pair, it's silent.
			for i = #minimums + 1, pair - 1 do minimums[i], maximums[i] = 0, 0 end
			examine_sample(pair, next_examined_sample - taken_sample_count)
			advance_examined_sample(floor(samples_per_pair / EXAMINED_SAMPLES_PER_PAIR))
		end
		taken_sample_count = taken_sample_count + sample_count
	end

	-- Returns the next pair to decode in bursts, or nil if all are decoded.
	local function choose_next_pair()
		--: returns(Optional(Number))
		while round_number <= #ROUND_STEPS do
			local round_step = ROUND_STEPS[round_number] or 1
			while next_pair <= expected_pair_count do
				local pair = next_pair
				next_pair = next_pair + round_step
				if not is_decoded_by_pair[pair] then return pair end
			end
			round_number, next_pair = round_number + 1, 1
		end
		return nil
	end

	-- Seeks to an irregular position in the pair. Returns whether the seek succeeded.
	local function seek_to_pair(pair)
		--: is(pair, Number)
		--: returns(Boolean)
		random_state = (random_state * 1103515245 + 12345) % 2147483648
		local first_sample = (pair - 1) * samples_per_pair + random_state % max(1, samples_per_pair - burst_samples)
		if not track_decoder:seek_to_key_frame(floor((first_sample / samples_per_second + start_seconds) * track_decoder.time_base_denominator / track_decoder.time_base_numerator)) then return false end
		current_pair, sought_sample, taken_sample_count, next_examined_sample, is_settling = pair, first_sample, 0, 0, true
		return true
	end

	local function finish_current_pair()
		local pair = current_pair
		if not pair then return end
		if not minimums[pair] then minimums[pair], maximums[pair] = 0, 0 end
		if not is_decoded_by_pair[pair] then decoded_pair_count = decoded_pair_count + 1 end
		is_decoded_by_pair[pair], current_pair = true, nil
	end

	-- Starts over without bursts, for a file that can't seek.
	local function decode_from_start()
		is_skipping, current_pair, decoded_pair_count = false, nil, 0
		minimums, maximums, is_clipped_by_pair = {}, {}, {}
		taken_sample_count, next_examined_sample = 0, 0
		track_decoder:restart()
	end

	-- Handles a seek that landed elsewhere according to the timestamp: the pairs are decoded once more in ascending order. If that fails
	-- too, the track is decoded from the start.
	local function read_forward()
		current_pair = nil
		if is_reading_forward then return decode_from_start() end
		is_reading_forward, round_number, next_pair = true, #ROUND_STEPS, 1
		track_decoder:restart()
	end

	-- Does one step of decoding in bursts. Returns whether a round has ended.
	local function skip_one_step()
		--: returns(Boolean)
		local pair = current_pair
		if not pair then
			local previous_round = round_number
			local next_pair_to_decode = choose_next_pair()
			if next_pair_to_decode and not seek_to_pair(next_pair_to_decode) then decode_from_start() end
			return round_number ~= previous_round
		end
		local frame = track_decoder:read_next_frame()
		if frame and is_settling then
			is_settling = false
			local timestamp_ticks = track_decoder:get_frame_timestamp(frame)
			local timestamp_samples = timestamp_ticks and (timestamp_ticks * track_decoder.time_base_numerator / track_decoder.time_base_denominator - start_seconds) * samples_per_second
			f.av_frame_free(frame)
			if timestamp_samples and math.abs(timestamp_samples - sought_sample) > samples_per_pair then read_forward() end
		elseif frame then
			local sample_count = unpack_frame(frame)
			while next_examined_sample < taken_sample_count + sample_count and next_examined_sample < burst_samples do
				examine_sample(pair, next_examined_sample - taken_sample_count)
				advance_examined_sample(floor(burst_samples / EXAMINED_SAMPLES_PER_PAIR))
			end
			taken_sample_count = taken_sample_count + sample_count
			if taken_sample_count >= burst_samples then finish_current_pair() end
		elseif track_decoder.has_reached_end then
			-- The track ends here, so its stated duration was too long.
			finish_current_pair()
		end
		return false
	end

	local function is_complete()
		--: returns(Boolean)
		if is_skipping then return round_number > #ROUND_STEPS end
		return track_decoder.has_reached_end
	end

	local function send_response()
		--: returns(Number, Number, Number, Number)
		local pair_count = is_skipping and expected_pair_count or #minimums
		local clipped_byte_count = ceil(pair_count / 8)
		local response_bytes = memory.Bytes(max(1, 6 * pair_count + clipped_byte_count))
		local minimum, maximum, int16_start = 0, 0, 2 * pair_count + clipped_byte_count
		for pair = 1, pair_count do
			-- A pair that wasn't decoded yet repeats the last one that was.
			if not is_skipping or is_decoded_by_pair[pair] then minimum, maximum = minimums[pair] or 0, maximums[pair] or 0 end
			-- Rounding goes away from zero, so that a clipped sample is shown at the edge. NaN, which a damaged file can contain, becomes
			-- 0.
			if minimum ~= minimum then minimum = 0 end
			if maximum ~= maximum then maximum = 0 end
			response_bytes:set(2 * pair - 2, max(-127, min(127, floor(minimum * 127))) % 256)
			response_bytes:set(2 * pair - 1, max(-127, min(127, ceil(maximum * 127))) % 256)
			local int16_minimum, int16_maximum = max(-32767, min(32767, floor(minimum * 32767))) % 65536, max(-32767, min(32767, ceil(maximum * 32767))) % 65536
			response_bytes:set(int16_start + 4 * pair - 4, int16_minimum % 256)
			response_bytes:set(int16_start + 4 * pair - 3, floor(int16_minimum / 256))
			response_bytes:set(int16_start + 4 * pair - 2, int16_maximum % 256)
			response_bytes:set(int16_start + 4 * pair - 1, floor(int16_maximum / 256))
		end
		for byte_index = 0, ceil(pair_count / 8) - 1 do
			local byte = 0
			for bit = 0, 7 do if is_clipped_by_pair[8 * byte_index + bit + 1] then byte = byte + 2 ^ bit end end
			response_bytes:set(2 * pair_count + byte_index, byte)
		end
		write_response(response_bytes)
		return pair_count, samples_per_pair, is_complete() and 1 or is_skipping and 2 or 0, is_skipping and decoded_pair_count or pair_count
	end

	local peak_finder = { samples_per_second = samples_per_second, continue_search = function(is_slice_over)
		local now = sys.now_ms()
		local response_due_ms = response_ms or now + RESPONSE_INTERVAL_MS
		response_ms = response_due_ms
		-- The first round isn't interrupted for a response, because most pairs would still repeat the first ones.
		while not is_complete() and (sys.now_ms() < response_due_ms or is_skipping and round_number == 1 and not is_reading_forward) do
			if is_slice_over() then return nil, nil, nil, nil end
			if is_skipping then
				-- There is a response at the end of each round. The first one comes after 64 seeks at most.
				if skip_one_step() then break end
			else
				local frame = track_decoder:read_next_frame()
				if frame then add_frame(frame) end
			end
		end
		response_ms = nil
		return send_response()
	end } --: is(peak_finder, PeakFinder)
	return peak_finder
end

return M
