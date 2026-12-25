-- The sound of a track by the number of its samples, in a locked process
-- (film.work). Sample 0 is where the film begins, so there is silence before a
-- sound that begins later.
--
--   samples(sys, track, start_us, write) -> Samples; track: film.track's;
--     start_us: where the film begins, in its own time; write(bytes): puts them
--     where the program reads them
--   Samples:
--     rate, channels: of what it gives. channels: 1, 2, 6 or 8
--     want(from, count): what is looked for from now on
--     go_on(is_late) -> its answer, or nil if is_late() was true before it was
--       found, and then go_on goes on. The answer: the number of
--       samples up to the sound's end if that was reached, or else -1. The samples
--       are written as floats, and silence where there are none
--
-- After a jump, most decoders need some frames until what they give is right
-- again, so those are left out. And files round the time of a frame, Matroska
-- to a millisecond, which is 48 samples. While a sound is decoded in one go, they
-- are counted. After a jump, the time only has to say which frame it is: all
-- of them have the same length.
local ffmpeg = require("c.ffmpeg")
local memories = require("bind.memory")
local tracks = require("film.track")

-- How much is left out after a jump (seconds). Opus asks for 0.08 (RFC 7845, 4.6). An MP3 frame can need 511 bytes that come
-- before (main_data_begin in FFmpeg 9.1, libavcodec/mpegaudiodec_template.c, has 9 bits), which is 0.13 with 32 kbit/s.
local SETTLES = 0.5
-- Up to so many seconds ahead, decoding all in between is likely faster than jumping.
local NEAR = 2
-- A time that differs from what was counted by less (seconds) is a rounded one, by more a gap.
local SLACK = 0.01
-- How often it's tried to enter earlier, each time twice as far back, before the film is read from its start.
local TRIES = 8
-- How many channels are given for as many: those that a sound server takes. Those that aren't there stay silent.
local CHANNELS = { 1, 2, 6, 6, 6, 6, 8, 8 }

--: Write = Function({ memories.Bytes }, {})
-- at: its first sample. count: of each channel.
--: Block = { frame = ffmpeg.AVFrame, at = Number, count = Number }
--: Goal = { from = Number, count = Number, tries = Number }

local ceil, floor, max, min = math.ceil, math.floor, math.max, math.min

local Samples = {}
Samples.__index = Samples

local function forget(self, count)
	--: is(self, Samples)
	--: is(count, Number)
	for _ = 1, count do
		local one = table.remove(self.blocks, 1)
		if one then
			self.f.av_frame_free(one.frame)
			self.right_from = max(self.right_from, one.at + one.count)
		end
	end
end

local function enter(self, goal)
	--: is(self, Samples)
	--: is(goal, Goal)
	forget(self, #self.blocks)
	local track = self.track
	local back = SETTLES + (goal.tries > 0 and 2 ^ (goal.tries - 1) or 0)
	local second = goal.from / self.rate - back
	goal.tries = goal.tries + 1
	self.is_at_start = second <= (self.first_at or 0) / self.rate or goal.tries > TRIES
		or not track:enter(floor((second + self.start) * track.den / track.num))
	if self.is_at_start then track:restart() end
	self.right_from = self.is_at_start and -math.huge or math.huge
	self.ends_at = nil
end

-- FFmpeg's frame as floats, of all channels alternately.
local function as_floats(self, frame)
	--: is(self, Samples)
	--: is(frame, ffmpeg.AVFrame)
	local f = self.f
	local target = f.av_frame_alloc()
	if not target then error("there isn't enough memory", 0) end
	local ok, reason
	-- The second time with a new one, as each is only for one kind of frames.
	for _ = 1, 2 do
		f.av_frame_unref(target)
		f.AVFrame_set_format(target, f.AV_SAMPLE_FMT_FLT)
		f.AVFrame_set_sample_rate(target, self.rate)
		f.av_channel_layout_default(target, self.channels)
		ok, reason = f.swr_convert_frame(self.changer, target, frame)
		if ok then break end
		local changer = f.swr_alloc()
		if not changer then error("there isn't enough memory", 0) end
		f.swr_free(self.changer)
		self.changer = changer
	end
	f.av_frame_free(frame)
	if ok then return target end
	f.av_frame_free(target)
	self.track.problems = self.track.problems + 1
	self.track.problem = self.words("a sound can't be converted", reason)
	return nil
end
--: is_function(as_floats, { Samples, ffmpeg.AVFrame }, { Optional(ffmpeg.AVFrame) })

-- Where a frame begins whose time says `told`, after a jump. All frames end at self.first_end and whole numbers of self.step from it.
local function placed(self, told, count)
	--: is(self, Samples)
	--: is(told, Number)
	--: is(count, Number)
	local first_end, each = self.first_end, self.step
	if first_end and each then
		local ends_at = first_end + floor((told + count - first_end) / each + 0.5) * each
		-- What the unit of the file's times can't say. If that's finer than a sample, it says where it is: PCM can be entered anywhere.
		local is_fine = self.track.num * self.rate <= self.track.den
		if math.abs(ends_at - count - told) <= (is_fine and 2 or min(each / 2, SLACK * self.rate)) then return ends_at - count end
	end
	return floor(told + 0.5)
end

local function take(self, frame)
	--: is(self, Samples)
	--: is(frame, ffmpeg.AVFrame)
	local track = self.track
	local tick = track:tick_of(frame)
	local told = tick and (tick * track.num / track.den - self.start) * self.rate
	-- After a jump, a file may say first with a later one where it is (Ogg).
	if not told and not self.ends_at and not self.is_at_start then return self.f.av_frame_free(frame) end
	local floats = as_floats(self, frame)
	if not floats then return end
	local count, last_end = self.f.AVFrame_nb_samples(floats), self.ends_at
	if count == 0 then return self.f.av_frame_free(floats) end
	local at = last_end or told and placed(self, told, count) or 0
	-- Times that go back are a mistake of the file.
	if last_end and told then
		if told - last_end > SLACK * self.rate then
			at = placed(self, told, count)
			self.off, self.offs = 0, 0
		elseif not self.is_at_start and last_end < self.right_from then
			-- Rounded up as often as down, so all of them together say it better than one.
			self.off, self.offs = self.off + told - last_end, self.offs + 1
			if last_end + count >= self.right_from then at = placed(self, last_end + self.off / self.offs, count) end
		end
	end
	local blocks = self.blocks
	if self.is_at_start then
		if not self.first_at then
			self.first_at, self.first_end = at, at + count
		elseif not self.step then
			-- Vorbis has blocks of two lengths, which are powers of two; with those that its encoders use, 256 and 2048, each frame has
			-- a multiple of 64 samples (Vorbis I, 4.3.8).
			self.step = self.is_vorbis and 64 or count
		end
	elseif not last_end then
		self.right_from = at + ceil(SETTLES * self.rate)
		self.off, self.offs = 0, 0
	end
	local block = { frame = floats, at = at, count = count }
	--: is(block, Block)
	blocks[#blocks + 1] = block
	self.ends_at = at + count
end

-- Decodes or jumps, a small step. Returns whether what is kept has the answer.
local function step(self, goal)
	--: is(self, Samples)
	--: is(goal, Goal)
	local track, ends_at = self.track, self.ends_at
	if not ends_at then
		if track.is_over and self.is_at_start then return true end
		if track.is_over or track.has_no_time then
			if track.has_no_time then goal.tries = TRIES end
			enter(self, goal)
			return false
		end
	elseif self.right_from > goal.from then
		enter(self, goal)
		return false
	elseif track.is_over or ends_at >= goal.from + goal.count then
		return true
	elseif goal.tries == 0 and goal.from - ends_at > NEAR * self.rate and (self.step or not self.is_at_start) then
		enter(self, goal)
		return false
	end
	local frame = track:step()
	if frame then take(self, frame) end
	local blocks = self.blocks
	while #blocks > 1 do
		local first = blocks[1]
		if not first or first.at + first.count > goal.from then break end
		forget(self, 1)
	end
	return false
end

function Samples:want(from, count) self.goal = { from = from, count = count, tries = 0 } end

function Samples:go_on(is_late)
	--: is(is_late, Function({}, { Boolean }))
	local goal = self.goal
	if not goal then error("nothing is looked for", 0) end
	while not step(self, goal) do
		if is_late() then return nil end
	end
	local size, from, to = 4 * self.channels, goal.from, goal.from + goal.count
	local bytes = self.memory.Bytes(goal.count * size)
	for _, block in ipairs(self.blocks) do
		local first, last = max(from, block.at), min(to, block.at + block.count)
		local data = self.f.AVFrame_data(block.frame, 0)
		if data and last > first then bytes:copy((first - from) * size, data, (first - block.at) * size, (last - first) * size) end
	end
	self.write(bytes)
	return self.track.is_over and (self.ends_at or 0) or -1
end
--: is_function(Samples.go_on, { Samples, Function({}, { Boolean }) }, { Optional(Number) })

local function samples(sys, track, start_us, write, words)
	--: is(sys, tracks.System)
	--: is(track, tracks.Track)
	--: is(start_us, Number)
	--: is(write, Write)
	--: is(words, Function({ String, Optional(Number) }, { String }))
	local f = sys.libraries.ffmpeg
	local stream = f.AVFormatContext_streams(track.film, track.number)
	local about = stream and f.AVStream_codecpar(stream)
	local changer = f.swr_alloc()
	if not about or not changer then error("there isn't enough memory", 0) end
	local rate, count = f.AVCodecParameters_sample_rate(about), f.AVCodecParameters_ch_layout_nb_channels(about)
	if rate < 1 then error("the sound doesn't say how many samples a second has", 0) end
	local blocks = {}
	--: is(blocks, List(Block))
	-- blocks: what was decoded without a jump in between, up to ends_at; right from sample right_from on. first_at, first_end,
	-- step: the place of the first frame, and how long the others are.
	-- off, offs: how much later the file says that the frames since the jump are than they were counted, added up, and of how many.
	return setmetatable({ f = f, memory = sys.memory, track = track, write = write, words = words, changer = changer, rate = rate,
		channels = CHANNELS[count] or 8, start = start_us / 1e6, is_vorbis = f.AVCodecParameters_codec_id(about) == f.AV_CODEC_ID_VORBIS,
		blocks = blocks, ends_at = nil, right_from = -math.huge, is_at_start = true, first_at = nil, first_end = nil, step = nil,
		off = 0, offs = 0,
		goal = nil }, Samples)
end

return { new = samples, CHANNELS = CHANNELS }
