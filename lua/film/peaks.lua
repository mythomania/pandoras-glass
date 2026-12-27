-- The loudest and quietest sample of each of some thousand stretches of an audio track, for a waveform of the whole file, in a locked
-- process (film.work), all channels mixed to one. A track of up to MOST * JUMPS_FROM * BURST seconds (34 minutes) is decoded once from its start. Of a longer
-- one, BURST seconds of each stretch are decoded, at an uneven place in it, so that the work doesn't grow with the length: at most MOST * BURST seconds
-- (17 minutes) of sound are decoded, whatever the file's length. The stretches are gone through four times, each time more of them, so the first answer
-- already covers the whole track, coarsely.
--
--   peaks.new(sys, track, start_us, expected, write, words) -> Peaks; track: film.track's; start_us: where the file begins, in its own time;
--     expected: how many samples the track has, as the file says, or 0; write(bytes): puts them where the app reads them
--   Peaks.go_on(is_late) -> count, per, how far it is, how many stretches were decoded; or nil if is_late() was true before a step's worth was decoded: then
--     go_on goes on. How far: 0: the pairs are the track's beginning; 2: they are the whole track, coarsely; 1: all is done.
--     Written: `count` pairs of int8, the least and the largest sample of each stretch of `per` samples, from -127 to 127. There are
--     at most MOST pairs for any length: when there would be more, each two become one. After them a bit for each pair (the first is the lowest of the
--     first byte): a sample of one of the channels, before they were mixed, was at full scale (FULL or more). In a long file not every sample is looked at,
--     so one clipped sample can be missing; where many are clipped, some are met. After the bits the same pairs as int16 (the low byte first), from -32767
--     to 32767, for whoever shows a quiet file larger.
--     Until all is done, a track that is decoded from its start has the pairs of its beginning, and one that is jumped through has all its pairs, where a
--     stretch that wasn't decoded yet has the values of the last one before it that was. Its first answer comes when the first round is through
--   Peaks.rate: samples a second
local ffmpeg = require("c.ffmpeg")
local memories = require("bind.memory")
local tracks = require("film.track")

local M = {}

-- How many pairs there are at most, and with how many samples in each a file of unknown length begins.
local MOST, FIRST_PER = 4096, 256
-- How long it decodes before it answers with what it has (ms).
local STEP = 250
-- About so many samples of a stretch are looked at, at uneven distances: this process runs without LuaJIT's compiler (locked.start), where each sample of an
-- hour would take 20 s. An even distance would always meet a tone of that period at the same place.
local LOOKED_AT = 256
-- So many seconds of a stretch are decoded where the track is jumped through, and it is jumped through where a stretch is at least so many times as long:
-- below that, a jump saves less than it costs. A burst is longer than the period of any tone that is heard (20 Hz: 0.05 s).
local BURST, JUMPS_FROM = 0.25, 2
-- Every so many-th stretch is decoded in each round through a track that is jumped through.
local ROUNDS = { 64, 16, 4, 1 }
-- A time that is later than what was counted by more (seconds) is a gap, which stays silent.
local SLACK = 0.01
-- A sample this far from zero is at full scale: the same as sound.spectrogram's CLIPPED.
local FULL = 0.999
-- What each of two channels counts in FFmpeg's mix to one: the square root of a half.
local HALF = 0.5 ^ 0.5
M.MOST = MOST

local ceil, floor, max, min = math.ceil, math.floor, math.max, math.min

--: Peaks = {
--:   rate = Number,
--:   go_on = Function({ Function({}, { Boolean }) }, { Optional(Number), Optional(Number), Optional(Number), Optional(Number) }),
--: }

function M.new(sys, track, start_us, expected, write, words)
	--: is(sys, tracks.System)
	--: is(track, tracks.Track)
	--: is(start_us, Number)
	--: is(expected, Number)
	--: is(write, Function({ memories.Bytes }, {}))
	--: is(words, Function({ String, Optional(Number) }, { String }))
	local f, memory = sys.libraries.ffmpeg, sys.memory
	local stream = f.AVFormatContext_streams(track.film, track.number)
	local about = stream and f.AVStream_codecpar(stream)
	local first = f.swr_alloc()
	if not about or not first then error("there isn't enough memory", 0) end
	local changer = first --: is(changer, ffmpeg.SwrContext)
	local rate = f.AVCodecParameters_sample_rate(about)
	if rate < 1 then error("the sample rate of the sound is missing", 0) end
	local start = start_us / 1e6
	-- least[i], most[i]: of the stretch that begins at sample (i - 1) * per. at: how many samples were taken, with gaps.
	local least, most, per, at = {}, {}, max(1, ceil(expected / MOST)), 0
	--: is(least, List(Number)); is(most, List(Number))
	if expected <= 0 then per = FIRST_PER end
	local room = memory.Floats(1)
	-- full[i]: a sample of the i-th stretch was at full scale. second: makes floats of each channel. beside: those of the current frame.
	local full, second, beside = {}, nil, memory.Floats(1) --: is(full, Map(Number, Boolean)); is(second, Optional(ffmpeg.SwrContext))
	-- looked_at: the next sample that is looked at. seed: of the steps between them.
	local looked_at, seed = 0, 1
	local until_ms = nil --: is(until_ms, Optional(Number))
	-- burst: BURST in samples. jumps: the track is jumped through, which takes its length and a file that finds a time. Then, all: how many stretches there
	-- are; done[i]: the i-th was decoded; round, coming: the next one that is looked for is `coming`, in ROUNDS[round]; target: the stretch that is decoded
	-- now, `at` samples of it so far; is_settling: its first frame, which can be wrong after a jump (film.samples' SETTLES), is still to come.
	local burst = max(1, floor(BURST * rate))
	local jumps = expected > 0 and per >= JUMPS_FROM * burst
	local all, done, round, coming = jumps and ceil(expected / per) or 0, {}, 1, 1 --: is(done, Map(Number, Boolean))
	local target, is_settling = nil, false --: is(target, Optional(Number))
	-- sought: the sample that the last jump went to. is_forward: the stretches are gone through once, from the first on, in a file that was opened anew:
	-- FFmpeg finds a time in a file without an index (an MP3 without a header, raw AAC) by reading on from the last place it knows, which is right, and
	-- keeps ever fewer of the places it has passed, so that a jump back lands hours early (seen: a 7 hour MP3 without a header; libavformat/seek.c,
	-- seek_frame_generic and ff_reduce_index).
	local sought, is_forward = 0, false
	-- How many stretches of a track that is jumped through were decoded.
	local decoded = 0
	-- Of the frame that is looked at: whether its samples are in `room`, mixed, and else how many channels `beside` has of it, and whether of all its samples.
	local is_mixed, beside_channels, is_whole = false, 0, false

	-- FFmpeg's frame as floats of one channel.
	local function mixed(frame)
		--: is(frame, ffmpeg.AVFrame)
		local target = f.av_frame_alloc()
		if not target then error("there isn't enough memory", 0) end
		local ok, reason = false, nil
		--: is(ok, Boolean); is(reason, Optional(Number))
		-- The second time with a new one, as each is only for one kind of frames.
		for _ = 1, 2 do
			f.av_frame_unref(target)
			f.AVFrame_set_format(target, f.AV_SAMPLE_FMT_FLT)
			f.AVFrame_set_sample_rate(target, rate)
			f.av_channel_layout_default(target, 1)
			ok, reason = f.swr_convert_frame(changer, target, frame)
			if ok then break end
			local new = f.swr_alloc()
			if not new then error("there isn't enough memory", 0) end
			f.swr_free(changer)
			changer = new
		end
		f.av_frame_free(frame)
		if ok then return target end
		f.av_frame_free(target)
		track.problems = track.problems + 1
		track.problem = words("a sound can't be converted", reason)
		return nil
	end
	--: is_function(mixed, { ffmpeg.AVFrame }, { Optional(ffmpeg.AVFrame) })

	-- FFmpeg's frame, which stays, as floats of its channels alternately in `beside` -> how many channels and samples; nil: it has one channel, or it can't be done.
	local function apart(frame)
		--: is(frame, ffmpeg.AVFrame)
		local channels = f.AVFrame_ch_layout_nb_channels(frame)
		if channels < 2 then return nil, nil end
		local target = f.av_frame_alloc()
		if not target then error("there isn't enough memory", 0) end
		local ok = false
		-- The second time with a new one, as each is only for one kind of frames.
		for _ = 1, 2 do
			local now = second or f.swr_alloc()
			if not now then error("there isn't enough memory", 0) end
			second = now
			f.av_frame_unref(target)
			f.AVFrame_set_format(target, f.AV_SAMPLE_FMT_FLT)
			f.AVFrame_set_sample_rate(target, rate)
			f.av_channel_layout_default(target, channels)
			ok = f.swr_convert_frame(now, target, frame)
			if ok then break end
			f.swr_free(now)
			second = nil
		end
		local count, data = f.AVFrame_nb_samples(target), f.AVFrame_data(target, 0)
		if ok and count > 0 and data then
			if beside:size() < count * channels then beside = memory.Floats(count * channels) end
			beside:bytes():copy(0, data, 0, count * channels * 4)
		else count = 0 end
		f.av_frame_free(target)
		if count == 0 then return nil, nil end
		return channels, count
	end
	--: is_function(apart, { ffmpeg.AVFrame }, { Optional(Number), Optional(Number) })

	local function halve()
		local count = #least
		for i = 1, ceil(count / 2) do
			least[i] = min(least[2 * i - 1] or 0, least[2 * i] or least[2 * i - 1] or 0)
			most[i] = max(most[2 * i - 1] or 0, most[2 * i] or most[2 * i - 1] or 0)
			full[i] = (full[2 * i - 1] or full[2 * i]) and true or nil
		end
		for i = count, ceil(count / 2) + 1, -1 do least[i], most[i], full[i] = nil, nil, nil end
		per = per * 2
	end

	-- FFmpeg's frame, which is freed, for look() -> how many samples it has, or 0 if it can't be used, and where it begins by its time (in samples), or nil.
	local function unpack_frame(frame)
		--: is(frame, ffmpeg.AVFrame)
		local tick = track:tick_of(frame)
		local told = tick and (tick * track.num / track.den - start) * rate
		local channels, had = apart(frame)
		-- Two channels are mixed here as FFmpeg mixes them to floats (their sum times HALF, seen: the same bytes for a file as before), which saves making the
		-- frame a second time: for a WAV file that took half as long again.
		local count = had or 0
		is_mixed, beside_channels = channels ~= 2, channels or 0
		if not is_mixed then
			f.av_frame_free(frame)
		else
			local floats = mixed(frame)
			if not floats then return 0, nil end
			local data = f.AVFrame_data(floats, 0)
			count = f.AVFrame_nb_samples(floats)
			if count > 0 and data then
				if room:size() < count then room = memory.Floats(count) end
				room:bytes():copy(0, data, 0, count * 4)
			else count = 0 end
			f.av_frame_free(floats)
		end
		is_whole = had == count
		return count, told
	end
	--: is_function(unpack_frame, { ffmpeg.AVFrame }, { Number, Optional(Number) })

	-- Counts the i-th sample of the unpacked frame (0 is its first) for the stretch `index`.
	local function look(index, i)
		--: is(index, Number); is(i, Number)
		local v, low, high = 0, least[index], most[index]
		if is_mixed then v = room:get(i) else v = (beside:get(2 * i) + beside:get(2 * i + 1)) * HALF end
		if not low or v < low then least[index] = v end
		if not high or v > high then most[index] = v end
		if v >= FULL or v <= -FULL then
			full[index] = true
		elseif beside_channels > 0 and is_whole and not full[index] then
			local first = i * beside_channels
			for channel = 0, beside_channels - 1 do
				local one = beside:get(first + channel)
				if one >= FULL or one <= -FULL then full[index] = true end
			end
		end
	end

	-- The next sample that is looked at after `looked_at`, where about every stride-th is.
	local function advance(stride)
		--: is(stride, Number)
		if stride > 1 then
			seed = (seed * 1103515245 + 12345) % 2147483648
			looked_at = looked_at + 1 + seed % (2 * stride - 1)
		else
			looked_at = looked_at + 1
		end
	end

	-- A frame of a track that is decoded from its start.
	local function take(frame)
		--: is(frame, ffmpeg.AVFrame)
		local count, told = unpack_frame(frame)
		if count == 0 then return end
		if told and told - at > SLACK * rate then at = floor(told) end
		if looked_at < at then looked_at = at end
		while looked_at < at + count do
			local index = floor(looked_at / per) + 1
			if index > MOST then
				halve()
				index = floor(looked_at / per) + 1
			end
			-- A gap before this stretch was silent.
			for i = #least + 1, index - 1 do least[i], most[i] = 0, 0 end
			look(index, looked_at - at)
			advance(floor(per / LOOKED_AT))
		end
		at = at + count
	end

	-- The stretch that is decoded next, in a track that is jumped through, or nil when all are.
	local function choose()
		while round <= #ROUNDS do
			local step = ROUNDS[round] or 1
			while coming <= all do
				local i = coming
				coming = coming + step
				if not done[i] then return i end
			end
			round, coming = round + 1, 1
		end
		return nil
	end
	--: is_function(choose, {}, { Optional(Number) })

	-- Goes to an uneven place in the i-th stretch -> whether the file found it.
	local function jump(i)
		--: is(i, Number)
		seed = (seed * 1103515245 + 12345) % 2147483648
		local from = (i - 1) * per + seed % max(1, per - burst)
		if not track:enter(floor((from / rate + start) * track.den / track.num)) then return false end
		target, sought, at, looked_at, is_settling = i, from, 0, 0, true
		return true
	end
	--: is_function(jump, { Number }, { Boolean })

	local function settle()
		local i = target
		if not i then return end
		if not least[i] then least[i], most[i] = 0, 0 end
		if not done[i] then decoded = decoded + 1 end
		done[i], target = true, nil
	end

	-- A file that finds no time is decoded from its start after all.
	local function give_up_jumping()
		jumps, target, decoded = false, nil, 0
		least, most, full = {}, {}, {}
		at, looked_at = 0, 0
		track:restart()
	end

	-- A jump has landed elsewhere, by the time of the frame that came: the rest is gone through forward once, and decoded from its start if that fails too.
	local function go_forward()
		target = nil
		if is_forward then return give_up_jumping() end
		is_forward, round, coming = true, #ROUNDS, 1
		track:restart()
	end

	-- One step in a track that is jumped through -> whether a round has just ended.
	local function jump_on()
		local i = target
		if not i then
			local before = round
			local new = choose()
			if new and not jump(new) then give_up_jumping() end
			return round ~= before
		end
		local frame = track:step()
		if frame and is_settling then
			is_settling = false
			local tick = track:tick_of(frame)
			local told = tick and (tick * track.num / track.den - start) * rate
			f.av_frame_free(frame)
			if told and math.abs(told - sought) > per then go_forward() end
		elseif frame then
			local count = unpack_frame(frame)
			while looked_at < at + count and looked_at < burst do
				look(i, looked_at - at)
				advance(floor(burst / LOOKED_AT))
			end
			at = at + count
			if at >= burst then settle() end
		elseif track.is_over then
			-- The file ends here: what it says of its length was too much.
			settle()
		end
		return false
	end
	--: is_function(jump_on, {}, { Boolean })

	local function is_complete()
		if jumps then return round > #ROUNDS end
		return track.is_over
	end
	--: is_function(is_complete, {}, { Boolean })

	local function answer()
		local count = jumps and all or #least
		local bits = ceil(count / 8)
		local bytes = memory.Bytes(max(1, 6 * count + bits))
		local low, high, fine = 0, 0, 2 * count + bits
		for i = 1, count do
			-- A stretch that wasn't decoded yet has the values of the last one that was.
			if not jumps or done[i] then low, high = least[i] or 0, most[i] or 0 end
			-- Rounded away from zero, so that a clipped sample is seen at the edge; NaN, which a broken file can give, is 0.
			if low ~= low then low = 0 end
			if high ~= high then high = 0 end
			bytes:set(2 * i - 2, max(-127, min(127, floor(low * 127))) % 256)
			bytes:set(2 * i - 1, max(-127, min(127, ceil(high * 127))) % 256)
			local below, above = max(-32767, min(32767, floor(low * 32767))) % 65536, max(-32767, min(32767, ceil(high * 32767))) % 65536
			bytes:set(fine + 4 * i - 4, below % 256)
			bytes:set(fine + 4 * i - 3, floor(below / 256))
			bytes:set(fine + 4 * i - 2, above % 256)
			bytes:set(fine + 4 * i - 1, floor(above / 256))
		end
		for i = 0, ceil(count / 8) - 1 do
			local bits = 0
			for bit = 0, 7 do if full[8 * i + bit + 1] then bits = bits + 2 ^ bit end end
			bytes:set(2 * count + i, bits)
		end
		write(bytes)
		return count, per, is_complete() and 1 or jumps and 2 or 0, jumps and decoded or count
	end
	--: is_function(answer, {}, { Number, Number, Number, Number })

	local own = { rate = rate, go_on = function(is_late)
		local now = sys.now_ms()
		local ends = until_ms or now + STEP
		until_ms = ends
		-- The first round through a track that is jumped through isn't answered before its end: until then, most pairs would be those of the beginning.
		while not is_complete() and (sys.now_ms() < ends or jumps and round == 1 and not is_forward) do
			if is_late() then return nil, nil, nil, nil end
			if jumps then
				-- Each round is answered when it ends: the first one after 64 jumps.
				if jump_on() then break end
			else
				local frame = track:step()
				if frame then take(frame) end
			end
		end
		until_ms = nil
		return answer()
	end } --: is(own, Peaks)
	return own
end
--: is_function(M.new, { tracks.System, tracks.Track, Number, Number, Function({ memories.Bytes }, {}), Function({ String, Optional(Number) }, { String }) }, { Peaks })

return M
