-- The lines of a film's subtitles, which are seen at some time, in a locked process. video.sandboxed_video_decoder says what the process is for.
--
--   new(sys, track, clock_unit, start, write, times, stored) -> Lines; track: a video.track_decoder, just begun; clock_unit: the
--     seconds in a tick of its clock, or nil without one; start: when the film begins (seconds); write(bytes): where the
--     answer goes; times: video.track_decoder's packet_times and time_of; stored: how large the film's pictures are in the file:
--     { width, height }, both 0 without any
--     want(from, to): the lines that are seen at some moment from one tick to before the other, asked for now
--     go_on(is_late) -> how many bytes were written, and how many of them are text, or nil as long as there's more to do
--       when is_late() says so. Written: what the styles are, as the head of a file of ASS has them; for each line when it
--       begins, how long it's seen (ticks, or -1), what FFmpeg makes of it, an event of ASS (video.ass_events), and how many
--       pictures it is; for each of these where it is on the film's, from 0 to 1: left, top, width and height, and its
--       width and height in pixels. Each is followed by a zero byte. After all of that, for each picture a byte for
--       each pixel, and the 256 colors that these stand for, as 0xAARRGGBB
--
-- A line of pictures replaces what was seen before, also if there's nothing in it, which is how Blu-ray ends one.
--
-- Subtitles are few, and nothing in a film says where the next one is. So the packets of another track are read as well, a
-- sound's if there's one, and by their times one knows how far the file was read.
local ffmpeg = require("c.ffmpeg")
local memories = require("bind.memory")
local tracks = require("video.track_decoder")

-- A line that is seen can have begun this much earlier. What began before that is missing after a jump (seconds).
local BEFORE = 10
-- A line can be so much later in the file than sound and pictures of its time. FFmpeg writes them at most 10 seconds
-- apart (libavformat/options_table.h, max_interleave_delta) (seconds).
local AFTER = 10
-- When it's this far on from what was read, it jumps instead of reading what is in between (seconds).
local FAR = 60
-- The most that is kept of a track (bytes). A film has some 100 KB of text. Of pictures, it has more than that, and then those
-- before what is asked for are forgotten.
local MOST, MOST_PICTURES = 2 ^ 24, 2 ^ 26
-- How many colors a picture has, with 4 bytes each.
local COLORS = 256

--: Drawn = { left = Number, top = Number, width = Number, height = Number, w = Number, h = Number, pixels = memories.Bytes, colors = memories.Bytes }
--: Line = { at = Number, length = Number, event = String, drawn = Optional(List(Drawn)) }
--   drawn: of a track of pictures. An empty one only ends what was seen before
--: Stored = { width = Number, height = Number }
--: Times = { packet_times = Function({ ffmpeg.AVPacket }, { Number, Number, Number }), time_of = Function({ Number, Number }, { Optional(Number) }) }

local max = math.max

local Lines = {}
Lines.__index = Lines

local function begin_anew(self, from)
	--: is(self, Lines)
	--: is(from, Number)
	--: returns()
	self.lines, self.size, self.from, self.read_to = {}, 0, from, nil
	self.is_at_start, self.is_over, self.trouble = from == -math.huge, false, nil
end

local function size_of(line)
	--: is(line, Line)
	--: returns(Number)
	local size = #line.event
	for _, one in ipairs(line.drawn or {}) do size = size + one.pixels:size() + one.colors:size() end
	return size
end

-- Puts it where it belongs by its time, after those of the same time. What goes wrong in here is only an error once FFmpeg has
-- its packet back, so that the next question can be answered.
local function add(self, line)
	--: is(self, Lines)
	--: is(line, Line)
	--: returns()
	local lines, goal = self.lines, self.goal
	self.size = self.size + size_of(line)
	if line.drawn then
		local first, second = lines[1], lines[2]
		while self.size > MOST_PICTURES and first and second and goal and second.at <= goal.from do
			self.size = self.size - size_of(first)
			table.remove(lines, 1)
			self.from = max(self.from, second.at)
			first, second = second, lines[2]
		end
	end
	if self.size > (line.drawn and MOST_PICTURES or MOST) then
		self.trouble = "the subtitles are too large"
		return
	end
	local place = #lines + 1
	local before = lines[place - 1]
	while before and before.at > line.at do
		place = place - 1
		before = lines[place - 1]
	end
	table.insert(lines, place, line)
end

-- One of the pictures that FFmpeg made, or nil if there's nothing to see.
local function drawn_of(self, sub, i)
	--: is(self, Lines)
	--: is(sub, ffmpeg.AVSubtitle)
	--: is(i, Number)
	--: returns(Optional(Drawn))
	local f = self.f
	local w, h, line = f.AVSubtitle_rects_w(sub, i) or 0, f.AVSubtitle_rects_h(sub, i) or 0, f.AVSubtitle_rects_linesize(sub, i, 0) or 0
	if w < 1 or h < 1 or line < w then return nil end
	local pixels, colors = f.AVSubtitle_rects_data_0(sub, i), f.AVSubtitle_rects_data_1(sub, i)
	if not pixels or not colors then return nil end
	if line > w then
		local all = pixels
		pixels = self.memory.Bytes(w * h)
		for y = 0, h - 1 do pixels:copy(y * w, all, y * line, w) end
	end
	-- The size of the picture that it was made for. Blu-ray and DVB say it in the subtitles, and others mean that of the film.
	local stored, context = self.stored, self.track.context
	local wide, high = f.AVCodecContext_width(context), f.AVCodecContext_height(context)
	if wide < 1 or high < 1 then wide, high = stored.width, stored.height end
	if wide < 1 or high < 1 then
		self.trouble = "the picture size for these subtitles is missing"
		return nil
	end
	-- If a film has the same width and is less high, or the other way round, its black edges were cut off, as many above as below.
	local left, top = 0, 0
	if stored.width > 0 and stored.height > 0 and (wide == stored.width or high == stored.height) then
		left, top = (wide - stored.width) / 2, (high - stored.height) / 2
		wide, high = stored.width, stored.height
	end
	local drawn = { left = ((f.AVSubtitle_rects_x(sub, i) or 0) - left) / wide, top = ((f.AVSubtitle_rects_y(sub, i) or 0) - top) / high,
		width = w / wide, height = h / high, w = w, h = h, pixels = pixels, colors = colors }
	--: is(drawn, Drawn)
	return drawn
end

-- What is seen from that tick on. FFmpeg has the times of pictures in the subtitle itself, in ms.
local function add_drawn(self, sub, at, duration)
	--: is(self, Lines)
	--: is(sub, ffmpeg.AVSubtitle)
	--: is(at, Number)
	--: is(duration, Number)
	--: returns()
	local f, second = self.f, self.second
	local from, to = f.AVSubtitle_start_display_time(sub), f.AVSubtitle_end_display_time(sub)
	local drawn, length = {}, -1
	--: is(drawn, List(Drawn))
	for i = 0, f.AVSubtitle_num_rects(sub) - 1 do
		local one = drawn_of(self, sub, i)
		if one then drawn[#drawn + 1] = one end
	end
	if to > from and to < 2 ^ 32 - 1 then
		length = max(1, math.floor((to - from) / 1000 * second + 0.5))
	elseif duration > 1 then
		length = duration
	end
	local line = { at = at + math.floor(from / 1000 * second + 0.5), length = length, event = "", drawn = drawn }
	--: is(line, Line)
	add(self, line)
end

local function decode(self)
	--: is(self, Lines)
	local f, track = self.f, self.track
	local pts, dts, duration = self.times.packet_times(track.packet)
	local at = self.times.time_of(pts, dts)
	local ok, sub, got, reason = f.avcodec_decode_subtitle2(track.context, track.packet)
	if not ok then return track:trouble("a subtitle can't be read", reason, at) end
	if not sub or not got or got == 0 then return end
	if at and f.AVSubtitle_format(sub) == 0 then
		add_drawn(self, sub, at, duration)
	elseif at then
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
	--: returns()
	local f, track = self.f, self.track
	local packet = track.packet
	local is_there, reason = f.av_read_frame(track.film, packet)
	if not is_there then
		if reason ~= f.AVERROR_EOF then track:trouble("the rest of the file can't be read", reason, self.read_to) end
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
	-- Without a clock, everything is read, which is a file of subtitles. Of pictures, the first ones may be forgotten by now.
	if not track.clock then
		if from < self.from or self.trouble then
			track:restart()
			begin_anew(self, -math.huge)
		end
		return
	end
	local read_to = self.read_to or max(self.from, self.start)
	if not self.trouble and from >= self.from and (self.is_over or from <= read_to + FAR * self.second) then return end
	if track:enter(math.floor((from - BEFORE * self.second) / self.per_clock)) then
		begin_anew(self, from)
	else
		track:restart()
		begin_anew(self, -math.huge)
	end
end

function Lines:go_on(is_late)
	--: is(is_late, Function({}, { Boolean }))
	--: returns(Optional(Number), Optional(Number))
	local goal, second = self.goal, self.second
	if not goal then error("nothing is looked for", 0) end
	while not self.is_over and not (self.track.clock and self.read_to and self.read_to >= goal.to + AFTER * second) do
		-- Pictures are in their order, and what comes later could be too much to keep.
		local newest = self.lines[#self.lines]
		if newest and newest.drawn and newest.at >= goal.to then break end
		if is_late() then return nil end
		read(self)
		local trouble = self.trouble
		if trouble then error(trouble, 0) end
	end
	local f = self.f
	local head = f.AVCodecContext_subtitle_header(self.track.context)
	local out, lines, next_at = {}, self.lines, nil
	local all_drawn, pixels = {}, 0
	--: is(out, List(String))
	--: is(next_at, Optional(Number))
	--: is(all_drawn, List(List(Drawn)))
	-- Backwards, as a line whose length the file doesn't say is seen until the next one.
	for i = #lines, 1, -1 do
		local line, after = lines[i], lines[i + 1]
		if after and line and after.at > line.at then next_at = after.at end
		if line then
			local length = line.length
			local drawn = line.drawn
			if next_at and (length < 0 or drawn and line.at + length > next_at) then length = next_at - line.at end
			if line.at < goal.to and (length < 0 or line.at + length > goal.from) and not (drawn and #drawn == 0) then
				local parts = { ("%.0f\0%.0f\0%s\0%d\0"):format(line.at, length, line.event, drawn and #drawn or 0) }
				for _, one in ipairs(drawn or {}) do
					parts[#parts + 1] = ("%.9f\0%.9f\0%.9f\0%.9f\0%d\0%d\0"):format(one.left, one.top, one.width, one.height, one.w, one.h)
					pixels = pixels + one.w * one.h + COLORS * 4
				end
				out[#out + 1] = table.concat(parts)
				table.insert(all_drawn, 1, drawn or {})
			end
		end
	end
	for i = 1, math.floor(#out / 2) do out[i], out[#out + 1 - i] = out[#out + 1 - i] or "", out[i] or "" end
	-- Up to a zero byte, which FFmpeg may count too.
	local text = (head and head:text(0, head:size()):match("^%Z*") or "") .. "\0" .. table.concat(out)
	local bytes = self.memory.Bytes(#text + pixels)
	bytes:write_string(0, text)
	local to = #text
	for _, drawn in ipairs(all_drawn) do
		for _, one in ipairs(drawn) do
			bytes:copy(to, one.pixels, 0, one.w * one.h)
			bytes:copy(to + one.w * one.h, one.colors, 0, COLORS * 4)
			to = to + one.w * one.h + COLORS * 4
		end
	end
	self.write(bytes)
	return to, #text
end

local function lines(sys, track, clock_unit, start, write, times, stored)
	--: is(sys, tracks.System)
	--: is(track, tracks.Track)
	--: is(clock_unit, Optional(Number))
	--: is(write, Function({ memories.Bytes }, {}))
	--: is(start, Number)
	--: is(times, Times)
	--: is(stored, Stored)
	--: returns(Lines)
	local second = track.den / track.num
	local found = {}
	--: is(found, List(Line))
	-- lines: those of the film from the tick `from` on, as far as it was read; size: bytes of them. read_to: how far that is, by the
	-- clock; nil: nothing yet. second: ticks in one; per_clock: ticks in one of the clock's. is_at_start: read from the
	-- first packet on.
	return setmetatable({ f = sys.libraries.ffmpeg, memory = sys.memory, track = track, write = write, times = times, stored = stored,
		start = start * second, lines = found, size = 0, from = -math.huge, read_to = nil, second = second,
		per_clock = clock_unit and clock_unit * second or 1, is_at_start = true, is_over = false, goal = nil, trouble = nil }, Lines)
end

return { new = lines }
