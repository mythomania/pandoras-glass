-- The loudest and quietest sample of each of some thousand stretches of an audio track, for a waveform of the whole file, in a locked
-- process (film.work). The track is decoded once from its start, all channels mixed to one.
--
--   peaks.new(sys, track, start_us, expected, write, words) -> Peaks; track: film.track's; start_us: where the file begins, in its own time;
--     expected: how many samples the track has, as the file says, or 0; write(bytes): puts them where the app reads them
--   Peaks.go_on(is_late) -> count, per, is_complete, or nil if is_late() was true before a step's worth was decoded: then go_on goes on.
--     Written: `count` pairs of int8, the least and the largest sample of each stretch of `per` samples, from -127 to 127. There are
--     at most MOST pairs for any length: when there would be more, each two become one. In a long file not every sample is looked at, so one clipped sample
--     can be missing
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
-- A time that is later than what was counted by more (seconds) is a gap, which stays silent.
local SLACK = 0.01
M.MOST = MOST

local ceil, floor, max, min = math.ceil, math.floor, math.max, math.min

--: Peaks = {
--:   rate = Number,
--:   go_on = Function({ Function({}, { Boolean }) }, { Optional(Number), Optional(Number), Optional(Boolean) }),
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
	-- looked_at: the next sample that is looked at. seed: of the steps between them.
	local looked_at, seed = 0, 1
	local until_ms = nil --: is(until_ms, Optional(Number))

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

	local function halve()
		local count = #least
		for i = 1, ceil(count / 2) do
			least[i] = min(least[2 * i - 1] or 0, least[2 * i] or least[2 * i - 1] or 0)
			most[i] = max(most[2 * i - 1] or 0, most[2 * i] or most[2 * i - 1] or 0)
		end
		for i = count, ceil(count / 2) + 1, -1 do least[i], most[i] = nil, nil end
		per = per * 2
	end

	local function take(frame)
		--: is(frame, ffmpeg.AVFrame)
		local tick = track:tick_of(frame)
		local told = tick and (tick * track.num / track.den - start) * rate
		local floats = mixed(frame)
		if not floats then return end
		local count, data = f.AVFrame_nb_samples(floats), f.AVFrame_data(floats, 0)
		if count > 0 and data then
			if told and told - at > SLACK * rate then at = floor(told) end
			if room:size() < count then room = memory.Floats(count) end
			room:bytes():copy(0, data, 0, count * 4)
			if looked_at < at then looked_at = at end
			while looked_at < at + count do
				local index = floor(looked_at / per) + 1
				if index > MOST then
					halve()
					index = floor(looked_at / per) + 1
				end
				-- A gap before this stretch was silent.
				for i = #least + 1, index - 1 do least[i], most[i] = 0, 0 end
				local v, low, high = room:get(looked_at - at), least[index], most[index]
				if not low or v < low then least[index] = v end
				if not high or v > high then most[index] = v end
				local stride = floor(per / LOOKED_AT)
				if stride > 1 then
					seed = (seed * 1103515245 + 12345) % 2147483648
					looked_at = looked_at + 1 + seed % (2 * stride - 1)
				else
					looked_at = looked_at + 1
				end
			end
			at = at + count
		end
		f.av_frame_free(floats)
	end

	local function answer()
		local count = #least
		local bytes = memory.Bytes(max(1, 2 * count))
		for i = 1, count do
			-- Rounded away from zero, so that a clipped sample is seen at the edge; NaN, which a broken file can give, is 0.
			local low, high = least[i] or 0, most[i] or 0
			if low ~= low then low = 0 end
			if high ~= high then high = 0 end
			bytes:set(2 * i - 2, max(-127, min(127, floor(low * 127))) % 256)
			bytes:set(2 * i - 1, max(-127, min(127, ceil(high * 127))) % 256)
		end
		write(bytes)
		return count, per, track.is_over
	end
	--: is_function(answer, {}, { Number, Number, Boolean })

	local own = { rate = rate, go_on = function(is_late)
		local now = sys.now_ms()
		local ends = until_ms or now + STEP
		until_ms = ends
		while not track.is_over and sys.now_ms() < ends do
			if is_late() then return nil, nil, nil end
			local frame = track:step()
			if frame then take(frame) end
		end
		until_ms = nil
		return answer()
	end } --: is(own, Peaks)
	return own
end
--: is_function(M.new, { tracks.System, tracks.Track, Number, Number, Function({ memories.Bytes }, {}), Function({ String, Optional(Number) }, { String }) }, { Peaks })

return M
