-- Changes the speed of sound without changing its pitch. Pieces of the input overlap each other at a different distance. Each piece is
-- taken from a position near the ideal one, where it best continues the previous piece (WSOLA, Verhelst and Hendriks, "Waveform similarity
-- based synchronized overlap-add", ICASSP 1993).
--
-- That alone would repeat drum beats at low speed, because consecutive pieces come from nearly the same position, and skip beats at high
-- speed. So at an onset, a sudden start of a sound, the input continues unchanged until the onset is over. A piece never starts before an
-- onset that was already played and never reaches beyond one that wasn't. For a moment, the sound is then further away from its ideal
-- position.
local memories = require("bind.memory")

local floor, max, min, abs = math.floor, math.max, math.min, math.abs

-- Receives the first sample and the number of samples. Returns interleaved values, or nil if the samples aren't there yet.
--: SampleReader = Function({ Number, Number }, { Optional(memories.Floats) })

-- The length of a piece, and how far around its ideal start the best one is searched (seconds). Together, they cover a period of the lowest
-- voices (70 Hz).
local PIECE_SECONDS, SEARCH_RADIUS_SECONDS = 0.015, 0.015
-- The coarse search only examines this many samples per second.
local COARSE_SAMPLES_PER_SECOND = 12000
-- An onset is a frame of LOUDNESS_FRAME_SECONDS that is ONSET_LOUDNESS_RATIO times as loud as the average of the PRECEDING_FRAMES before
-- it, and louder than MIN_ONSET_LOUDNESS (squared amplitude, full scale is 1). It lasts ONSET_SECONDS. The sound may be at most
-- MAX_OFFSET_SECONDS away from its ideal position to protect an onset.
local LOUDNESS_FRAME_SECONDS, PRECEDING_FRAMES, ONSET_LOUDNESS_RATIO, MIN_ONSET_LOUDNESS, ONSET_SECONDS, MAX_OFFSET_SECONDS = 0.0025, 8, 8, 0.0004, 0.005, 0.2

-- Returns a SampleReader for the stretched sound, which returns nil if `read_input_samples` did. Its sample n is what the input has near n
-- * speed, at most 15 ms away, or 200 ms around an onset.
return function(memory, samples_per_second, channels, speed, read_input_samples)
	--: is(memory, memories.Memory)
	--: is(samples_per_second, Number)
	--: is(channels, Number)
	--: is(speed, Number)
	--: is(read_input_samples, SampleReader)
	--: returns(Function({ Number, Number }, { Optional(memories.Floats) }))
	local piece_samples, search_radius, coarse_step = max(1, floor(samples_per_second * PIECE_SECONDS)), floor(samples_per_second * SEARCH_RADIUS_SECONDS), max(1, floor(samples_per_second / COARSE_SAMPLES_PER_SECOND))
	local frame_samples, onset_samples, max_offset = max(1, floor(samples_per_second * LOUDNESS_FRAME_SECONDS)), floor(samples_per_second * ONSET_SECONDS), floor(samples_per_second * MAX_OFFSET_SECONDS)
	-- The gain of the new piece for each sample. The previous piece fades out with the remaining gain.
	local fade_in_gains = memory.Floats(piece_samples)
	for i = 0, piece_samples - 1 do fade_in_gains:set(i, 0.5 - 0.5 * math.cos(math.pi * (i + 0.5) / piece_samples)) end
	-- The finished pieces by number, from `first_piece` to before `next_piece`. `continuation_sample` is the input position at which the
	-- last piece would continue.
	local pieces, first_piece, next_piece, continuation_sample = {}, 0, 0, 0
	--: is(pieces, Map(Number, memories.Floats))

	-- Compares the input at two positions, using every `sample_step`-th sample of all channels. Mixed to one, the channels could cancel
	-- each other out.
	local function calculate_similarity(input_samples, first_position, second_position, sample_step)
		--: is(input_samples, memories.Floats)
		--: is(first_position, Number)
		--: is(second_position, Number)
		--: is(sample_step, Number)
		--: returns(Number)
		local product_sum, energy = 0, 1e-9
		for i = 0, piece_samples - 1, sample_step do
			for value_index = i * channels, i * channels + channels - 1 do
				local value = input_samples:get(second_position * channels + value_index)
				product_sum, energy = product_sum + input_samples:get(first_position * channels + value_index) * value, energy + value * value
			end
		end
		return product_sum / math.sqrt(energy)
	end

	-- Returns the last onset that is over before `played_until`, and the first one that isn't. `input_samples` starts at `first_sample` of
	-- the input. The frames start at the same input samples for every `first_sample`, so that an onset is always found at the same
	-- position.
	local function find_onsets(input_samples, first_sample, sample_count, played_until)
		--: is(input_samples, memories.Floats)
		--: is(first_sample, Number)
		--: is(sample_count, Number)
		--: is(played_until, Number)
		--: returns(Optional(Number), Optional(Number))
		local last_onset, next_onset = nil, nil --: is(last_onset, Optional(Number)); is(next_onset, Optional(Number))
		local loudness_by_frame, frame_count = {}, 0 --: is(loudness_by_frame, List(Number))
		local position = floor((first_sample + frame_samples - 1) / frame_samples) * frame_samples - first_sample
		local first_frame_start = position
		while position + frame_samples <= sample_count do
			local energy = 0
			for value_index = position * channels, (position + frame_samples) * channels - 1 do
				local value = input_samples:get(value_index)
				energy = energy + value * value
			end
			frame_count = frame_count + 1
			loudness_by_frame[frame_count] = energy / (frame_samples * channels)
			position = position + frame_samples
		end
		local last_onset_frame = -PRECEDING_FRAMES
		-- Before the start of the input, there is silence.
		for frame_number = first_sample == 0 and 1 or PRECEDING_FRAMES + 1, frame_count do
			local preceding_loudness = 0
			for preceding_frame = max(1, frame_number - PRECEDING_FRAMES), frame_number - 1 do preceding_loudness = preceding_loudness + (loudness_by_frame[preceding_frame] or 0) end
			local loudness = loudness_by_frame[frame_number] or 0
			if loudness > MIN_ONSET_LOUDNESS and loudness > ONSET_LOUDNESS_RATIO * preceding_loudness / PRECEDING_FRAMES and frame_number - last_onset_frame > PRECEDING_FRAMES then
				last_onset_frame = frame_number
				-- This is the position of the onset within the frame.
				local frame_start, frame_peak = first_frame_start + (frame_number - 1) * frame_samples, 0
				for value_index = frame_start * channels, (frame_start + frame_samples) * channels - 1 do frame_peak = max(frame_peak, abs(input_samples:get(value_index))) end
				local onset_position = frame_start
				for i = frame_start, frame_start + frame_samples - 1 do
					local sample_peak = 0
					for channel = 0, channels - 1 do sample_peak = max(sample_peak, abs(input_samples:get(i * channels + channel))) end
					if sample_peak > frame_peak / 2 then
						onset_position = i
						break
					end
				end
				local onset = first_sample + onset_position
				if onset + onset_samples <= played_until then last_onset = onset elseif not next_onset then next_onset = onset end
			end
		end
		return last_onset, next_onset
	end

	local function create_next_piece()
		--: returns(Boolean)
		local ideal_start = floor(next_piece * piece_samples * speed)
		local earliest_start, latest_start = ideal_start - search_radius, ideal_start + search_radius
		local first_sample = max(0, min(continuation_sample, earliest_start) - (PRECEDING_FRAMES + 1) * frame_samples)
		local end_sample = max(continuation_sample, latest_start) + 2 * piece_samples
		local input_samples = read_input_samples(first_sample, end_sample - first_sample)
		if not input_samples then return false end
		local played_onset, coming_onset = find_onsets(input_samples, first_sample, end_sample - first_sample, continuation_sample)
		-- A piece starts after the onset that was already played (`min_start`) and ends before the coming one (`max_start`).
		local min_start, max_start = played_onset and played_onset + onset_samples or -math.huge, coming_onset and coming_onset - frame_samples - piece_samples or math.huge
		local continues_unchanged = false
		if coming_onset and continuation_sample > max_start then continues_unchanged = true
		-- The piece after this one then reaches the onset.
		elseif coming_onset and ideal_start >= max_start then earliest_start, latest_start = max_start - piece_samples + 1, max_start
		else latest_start = min(latest_start, max_start) end
		if not continues_unchanged then
			earliest_start = max(earliest_start, min_start)
			if earliest_start > latest_start then earliest_start, latest_start = min_start, min(min_start + 2 * search_radius, max_start) end
			if earliest_start > latest_start then continues_unchanged = true end
		end
		if abs((continues_unchanged and continuation_sample or (earliest_start + latest_start) / 2) - ideal_start) > max_offset then continues_unchanged, earliest_start, latest_start = false, ideal_start - search_radius, ideal_start + search_radius end
		earliest_start, latest_start = max(earliest_start, first_sample), min(latest_start, end_sample - piece_samples)
		local best_start = continuation_sample
		if not continues_unchanged and earliest_start <= latest_start then
			local greatest_similarity = -math.huge
			for candidate_start = earliest_start, latest_start, coarse_step do
				local similarity = calculate_similarity(input_samples, continuation_sample - first_sample, candidate_start - first_sample, coarse_step)
				if similarity > greatest_similarity then best_start, greatest_similarity = candidate_start, similarity end
			end
			if coarse_step > 1 then
				local coarse_start = best_start
				greatest_similarity = -math.huge
				for candidate_start = max(earliest_start, coarse_start - coarse_step + 1), min(latest_start, coarse_start + coarse_step - 1) do
					local similarity = calculate_similarity(input_samples, continuation_sample - first_sample, candidate_start - first_sample, 1)
					if similarity > greatest_similarity then best_start, greatest_similarity = candidate_start, similarity end
				end
			end
		end
		local piece = memory.Floats(piece_samples * channels)
		local continuation_offset, new_offset = (continuation_sample - first_sample) * channels, (best_start - first_sample) * channels
		for i = 0, piece_samples - 1 do
			local fade_in_gain = fade_in_gains:get(i)
			for channel = 0, channels - 1 do
				local value_index = i * channels + channel
				piece:set(value_index, input_samples:get(continuation_offset + value_index) * (1 - fade_in_gain) + input_samples:get(new_offset + value_index) * fade_in_gain)
			end
		end
		pieces[next_piece] = piece
		next_piece, continuation_sample = next_piece + 1, best_start + piece_samples
		return true
	end

	local function read_stretched_samples(first_sample, sample_count)
		--: is(first_sample, Number)
		--: is(sample_count, Number)
		--: returns(Optional(memories.Floats))
		local wanted_piece = floor(first_sample / piece_samples)
		if wanted_piece < first_piece or wanted_piece > next_piece then
			pieces, first_piece, next_piece, continuation_sample = {}, wanted_piece, wanted_piece, floor(wanted_piece * piece_samples * speed)
		end
		while next_piece * piece_samples < first_sample + sample_count do
			if not create_next_piece() then return nil end
		end
		while first_piece < wanted_piece do
			pieces[first_piece] = nil
			first_piece = first_piece + 1
		end
		local output_samples = memory.Floats(sample_count * channels)
		for i = 0, sample_count - 1 do
			local piece_number = floor((first_sample + i) / piece_samples)
			local piece = pieces[piece_number]
			if not piece then error("piece " .. piece_number .. " is missing") end
			local piece_offset = (first_sample + i - piece_number * piece_samples) * channels
			for channel = 0, channels - 1 do output_samples:set(i * channels + channel, piece:get(piece_offset + channel)) end
		end
		return output_samples
	end
	return read_stretched_samples
end
