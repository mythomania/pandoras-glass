-- The lines of a film's subtitles, which are seen at some time, in a locked process. film.work says what the process is for.
--
--   new(sys, track, clock_unit, start, write, times) -> Lines; track: a film.track, just begun; clock_unit: the seconds in a
--     tick of its clock, or nil without one; start: when the film begins (seconds); write(bytes): where the answer
--     goes; times: film.track's packet_times and time_of
--     want(from, to): the lines that are seen at some moment from one tick to before the other, asked for now
--     go_on(is_late) -> how many bytes were written, or nil as long as there's more to do when is_late() says so.
--       Written: what the styles are, as the head of a file of ASS has them; for each line when it begins, how long it's
--       seen (ticks, or -1), and what FFmpeg makes of it, an event of ASS (film.styled). Each is followed by a zero byte
--
-- Subtitles are few, and nothing in a film says where the next one is. So the packets of another track are read as well, a
-- sound's if there's one, and by their times one knows how far the file was read.
local ffmpeg = require("c.ffmpeg")
local memories = require("bind.memory")
local tracks = require("film.track")

-- A line that is seen can have begun this much earlier. What began before that is missing after a jump (seconds).
local BEFORE = 10
-- A line can be so much later in the file than sound and pictures of its time. FFmpeg writes them at most 10 seconds
-- apart (libavformat/options_table.h, max_interleave_delta) (seconds).
local AFTER = 10
-- When it's this far on from what was read, it jumps instead of reading what is in between (seconds).
local FAR = 60
-- The most that is kept of a track (bytes). A film has some 100 KB.
local MOST = 2 ^ 24

--: Line = { at = Number, length = Number, event = String }
--: Times = { packet_times = Function({ ffmpeg.AVPacket }, { Number, Number, Number }), time_of = Function({ Number, Number }, { Optional(Number) }) }

local max = math.max

local Lines = {}
Lines.__index = Lines

local function begin_anew(self, from)
	--: is(self, Lines)
	--: is(from, Number)
	self.lines, self.size, self.from, self.read_to = {}, 0, from, nil
	self.is_at_start, self.is_over = from == -math.huge, false
end

-- Puts it where it belongs by its time, after those of the same time.
local function add(self, line)
	--: is(self, Lines)
	--: is(line, Line)
	self.size = self.size + #line.event
	if self.size > MOST then error("the subtitles are too large", 0) end
	local lines = self.lines
	local place = #lines + 1
	local before = lines[place - 1]
	while before and before.at > line.at do
		place = place - 1
		before = lines[place - 1]
	end
	table.insert(lines, place, line)
end

local function decode(self)
	--: is(self, Lines)
	local f, track = self.f, self.track
	local pts, dts, duration = self.times.packet_times(track.packet)
	local at = self.times.time_of(pts, dts)
	local ok, sub, got, reason = f.avcodec_decode_subtitle2(track.context, track.packet)
	if not ok then return track:trouble("a subtitle can't be read", reason, at) end
	if not sub or not got or got == 0 then return end
	if at then
		-- packet_times() makes 1 of a duration that the file doesn't say.
		local shown = f.AVSubtitle_end_display_time(sub)
		local length = duration > 1 and duration or -1
		if length < 0 and shown > 0 and shown < 2 ^ 32 - 1 then length = max(1, math.floor(shown / 1000 * track.den / track.num + 0.5)) end
		for i = 0, f.AVSubtitle_num_rects(sub) - 1 do
			local event = f.AVSubtitle_rects_ass(sub, i)
			if event and event ~= "" then
				local line = { at = at, length = length, event = event }
				--: is(line, Line)
				add(self, line)
			end
		end
	end
	f.avsubtitle_free(sub)
end

-- Reads one packet.
local function read(self)
	--: is(self, Lines)
	local f, track = self.f, self.track
	local packet = track.packet
	local is_there, reason = f.av_read_frame(track.film, packet)
	if not is_there then
		if reason ~= f.AVERROR_EOF then track:trouble("the file can't be read any further", reason, self.read_to) end
		self.is_over = true
		return
	end
	local number = f.AVPacket_stream_index(packet)
	if number == track.clock then
		local pts, dts = self.times.packet_times(packet)
		local at = self.times.time_of(dts, pts)
		if at then
			at = at * self.per_clock
			-- A jump that ended after what was asked for: then from the start.
			if not self.read_to and not self.is_at_start and at > self.from then
				track:restart()
				begin_anew(self, -math.huge)
			else
				self.read_to = max(self.read_to or at, at)
			end
		end
	elseif number == track.number then
		decode(self)
	else
		-- Not every format leaves the others out.
	end
	f.av_packet_unref(packet)
end

function Lines:want(from, to)
	local track = self.track
	self.goal = { from = from, to = to }
	-- Without a clock, everything is read, which is a file of subtitles.
	if not track.clock then return end
	local read_to = self.read_to or max(self.from, self.start)
	if from >= self.from and (self.is_over or from <= read_to + FAR * self.second) then return end
	if track:enter(math.floor((from - BEFORE * self.second) / self.per_clock)) then
		begin_anew(self, from)
	else
		track:restart()
		begin_anew(self, -math.huge)
	end
end

function Lines:go_on(is_late)
	--: is(is_late, Function({}, { Boolean }))
	local goal, second = self.goal, self.second
	if not goal then error("nothing is looked for", 0) end
	while not self.is_over and not (self.track.clock and self.read_to and self.read_to >= goal.to + AFTER * second) do
		if is_late() then return nil end
		read(self)
	end
	local f = self.f
	local head = f.AVCodecContext_subtitle_header(self.track.context)
	local out, lines, next_at = {}, self.lines, nil
	--: is(out, List(String))
	--: is(next_at, Optional(Number))
	-- Backwards, as a line whose length the file doesn't say is seen until the next one.
	for i = #lines, 1, -1 do
		local line, after = lines[i], lines[i + 1]
		if after and line and after.at > line.at then next_at = after.at end
		if line then
			local length = line.length
			if length < 0 and next_at then length = next_at - line.at end
			if line.at < goal.to and (length < 0 or line.at + length > goal.from) then
				out[#out + 1] = ("%.0f\0%.0f\0%s\0"):format(line.at, length, line.event)
			end
		end
	end
	for i = 1, math.floor(#out / 2) do out[i], out[#out + 1 - i] = out[#out + 1 - i] or "", out[i] or "" end
	-- Up to a zero byte, which FFmpeg may count too.
	local text = (head and head:text(0, head:size()):match("^%Z*") or "") .. "\0" .. table.concat(out)
	local bytes = self.memory.Bytes(#text)
	bytes:put(0, text)
	self.write(bytes)
	return #text
end
--: is_function(Lines.go_on, { Lines, Function({}, { Boolean }) }, { Optional(Number) })

local function lines(sys, track, clock_unit, start, write, times)
	--: is(sys, tracks.System)
	--: is(track, tracks.Track)
	--: is(clock_unit, Optional(Number))
	--: is(write, Function({ memories.Bytes }, {}))
	--: is(start, Number)
	--: is(times, Times)
	local second = track.den / track.num
	local found = {}
	--: is(found, List(Line))
	-- lines: those of the film from the tick `from` on, as far as it was read; size: bytes of them. read_to: how far that is, by the
	-- clock; nil: nothing yet. second: ticks in one; per_clock: ticks in one of the clock's. is_at_start: read from the
	-- first packet on.
	return setmetatable({ f = sys.libraries.ffmpeg, memory = sys.memory, track = track, write = write, times = times,
		start = start * second, lines = found, size = 0, from = -math.huge, read_to = nil, second = second,
		per_clock = clock_unit and clock_unit * second or 1, is_at_start = true, is_over = false, goal = nil }, Lines)
end

return { new = lines }
