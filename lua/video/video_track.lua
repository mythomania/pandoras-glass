-- One track of the film that a locked process has as its file, frame by
-- frame. video.sandboxed_video_decoder says what the process is for.
--
--   new(sys) -> what follows; sys: as a module of sandboxed_process.process gets it. For
--     before the process is locked
--   open(is_quick) -> the opened film (an AVFormatContext), and FFmpeg has looked for
--     its tracks, unless is_quick (optional): then it only knows what the head of the file says. Raises an error with
--     FFmpeg's words, as all of this does
--   track(film, number, clock) -> a Track, before its first frame. The film is the
--     track's from then on. clock (optional): another track whose packets are read too, and by whose times enter() goes
--   Track:
--     step() -> the next frame, or nil when there's none yet: it reads one packet
--       at most, so that whoever calls can look at the clock in between.
--       is_over: nothing comes any more
--     enter(tick) -> whether it goes on at a key frame at that time or before,
--       if the file is right; key_at: that frame's time, once it's known
--     restart(): goes on at the first frame
--     trouble(what, reason, tick): notes a problem; reason: FFmpeg's number, or nil
--     tick_of(frame) -> its time, or nil; length_of(frame): how long it's seen, or 0
--     num, den: a tick has num / den seconds. A time is a whole number of ticks
--     problems, problem, problem_at: how many there were, FFmpeg's words for the
--       last one, and where it was, or nil
local ffmpeg = require("c.ffmpeg")
local child = require("sandboxed_process.child")
local memories = require("bind.memory")
local message = require("sandboxed_process.message")

--: Libraries = { ffmpeg = ffmpeg.Library }
--: System = { input_file = Optional(child.InputFile), shared_memory = child.SharedMemoryWriter, now_ms = Function({}, { Number }), memory = memories.Memory, libraries = Libraries }

-- Earlier than any time in a film. 2^53 are the whole numbers that a Number has.
local ALWAYS = -2 ^ 53 + 1
-- More would need more memory than it's worth: each thread has a picture of its own.
local THREADS = 4
-- A picture of 8192x8192 has as many (268 MB as red, green and blue).
local MOST_PIXELS = 2 ^ 26
-- One frame that can't be decoded is normal in a broken film. A decoder that has nothing left to read and still says so
-- would do it forever.
local LAST_TRIES = 100

local M = { MOST_PIXELS = MOST_PIXELS }

function M.new(sys)
	--: is(sys, System)
	local f, film_file = sys.libraries.ffmpeg, assert(sys.input_file, "there is no film")

	local function words(what, reason)
		--: is(what, String)
		--: is(reason, Optional(Number))
		--: returns(String)
		if not reason then return what end
		local room = sys.memory.Bytes(200)
		f.av_strerror(reason, room)
		return what .. ": " .. (room:text(0, 200):match("^%Z*") or "")
	end
	local function check(ok, what, reason)
		--: is(what, String)
		--: is(reason, Optional(Number))
		--: returns()
		if not ok then error(words(what, reason), 0) end
	end

	local function open(is_quick)
		--: is(is_quick, Optional(Boolean))
		--: returns(ffmpeg.AVFormatContext)
		film_file.rewind()
		local ok, film, reason = f.avformat_open_input("fd:")
		if not ok or not film then error(words("this file can't be read", reason), 0) end
		if is_quick then return film end
		local found
		found, reason = f.avformat_find_stream_info(film)
		check(found, "its content can't be recognized", reason)
		return film
	end

	-- Some bytes of the file itself, or fewer if it ends.
	local function read(at, count)
		--: is(at, Number)
		--: is(count, Number)
		--: returns(String)
		local parts, bytes = {}, sys.memory.Bytes(math.min(count, 2 ^ 16))
		--: is(parts, List(String))
		while count > 0 and at >= 0 and at < 2 ^ 53 do
			local got = film_file.read(at, bytes:subarray(0, math.min(count, bytes:size())))
			if not got then error("the file can't be read", 0) end
			if got == 0 then break end
			parts[#parts + 1] = bytes:text(0, got)
			at, count = at + got, count - got
		end
		return table.concat(parts)
	end

	-- What read() reads of an object of FFmpeg, or `otherwise` if it's larger than any number of a message: a broken file can say so, and
	-- reading more than 2^53 is an error.
	local function sane(read, otherwise)
		--: is(read, Function({}, { Number }))
		--: is(otherwise, Number)
		--: returns(Number)
		local worked, value = pcall(read)
		if not worked then value = nil end
		return value and math.abs(value) <= message.MAX_INTEGER and value or otherwise
	end

	local Track = {}
	Track.__index = Track

	function Track:trouble(what, reason, at)
		--: is(what, String)
		--: is(reason, Optional(Number))
		--: is(at, Optional(Number))
		--: returns()
		self.problems = self.problems + 1
		self.problem, self.problem_at = words(what, reason), at
	end

	-- AVFrame or AVPacket: pts, or dts if there's none.
	local function time_of(pts, dts)
		--: is(pts, Number)
		--: is(dts, Number)
		--: returns(Optional(Number))
		if pts ~= f.AV_NOPTS_VALUE then return pts end
		return dts ~= f.AV_NOPTS_VALUE and dts or nil
	end

	-- AVI only says when a packet is read (dts), and FFmpeg takes that for the time of some frames. It gives a frame that of the packet
	-- after which it came out, which is later by as many as the decoder keeps back. FFmpeg also has best_effort_timestamp, but that depends on what was decoded before, and so on
	-- where one came from.
	function Track:tick_of(frame)
		--: is(frame, ffmpeg.AVFrame)
		--: returns(Optional(Number))
		local none = f.AV_NOPTS_VALUE
		local pts, dts = sane(function() return f.AVFrame_pts(frame) end, none), sane(function() return f.AVFrame_pkt_dts(frame) end, none)
		local early = self.early
		if #early == 0 or dts == f.AV_NOPTS_VALUE then return time_of(pts, dts) end
		if not self.delay then
			-- Those that were read before it came out. Counted, since the times of the first ones can have gaps.
			local count = 0
			for _, one in ipairs(early) do
				if one <= dts then count = count + 1 end
			end
			self.delay = math.max(0, count - 1) * self.early_step
		end
		return dts - self.delay
	end

	-- pts, dts and how long a packet is seen, at least 1.
	local function packet_times(packet)
		--: is(packet, ffmpeg.AVPacket)
		--: returns(Number, Number, Number)
		local none = f.AV_NOPTS_VALUE
		return sane(function() return f.AVPacket_pts(packet) end, none), sane(function() return f.AVPacket_dts(packet) end, none),
			math.max(1, sane(function() return f.AVPacket_duration(packet) end, 1))
	end

	-- How long a frame is seen by what the file says of it, or 0.
	function Track:length_of(frame)
		--: is(frame, ffmpeg.AVFrame)
		--: returns(Number)
		return math.max(0, sane(function() return f.AVFrame_duration(frame) end, 0))
	end

	-- Reads a packet, and gives it to the decoder if it's of this track.
	local function feed(self)
		--: is(self, Track)
		--: returns()
		local packet = self.packet
		local is_there, reason = f.av_read_frame(self.film, packet)
		if not is_there then
			if reason ~= f.AVERROR_EOF then self:trouble("the rest of the file can't be read", reason, self.fed_at) end
			self.is_draining = true
			f.avcodec_send_packet(self.context, nil)
			return
		end
		if f.AVPacket_stream_index(packet) == self.number then
			local pts, dts, duration = packet_times(packet)
			local at = time_of(pts, dts)
			if not self.has_begun then
				self.has_begun = true
				self.is_early = pts == f.AV_NOPTS_VALUE
				self.early_step = duration
			end
			if self.is_early and not self.delay then self.early[#self.early + 1] = at end
			-- MPEG's program streams only say the time of some packets, the ones with a place in the file, and Ogg only that of the last
			-- one of a page. The others are counted from there, and after a jump wrongly at first: from the rest of a packet that began
			-- before, and from the place that was looked for.
			if self.wants_time then
				local place = f.AVPacket_pos(packet)
				self.rest_at = self.rest_at or place
				if place >= 0 and place ~= self.rest_at then self.wants_time = false end
			end
			if self.wants_key and not self.wants_time and f.AVPacket_flags(packet) % (2 * f.AV_PKT_FLAG_KEY) >= f.AV_PKT_FLAG_KEY then
				self.wants_key, self.key_at = false, at
				self.has_no_time = at == nil
			end
			if not self.wants_key then
				local ok
				ok, reason = f.avcodec_send_packet(self.context, packet)
				-- After a jump into the middle of something, that's nothing wrong with the film.
				if not ok and not self.is_first then self:trouble("something can't be decoded", reason, at) end
				self.fed_at, self.is_first = at, false
			end
		end
		f.av_packet_unref(packet)
	end

	function Track:step()
		--: returns(Optional(ffmpeg.AVFrame))
		if self.is_over then return nil end
		local frame = self.spare
		if not frame then
			frame = f.av_frame_alloc()
			if not frame then error("there isn't enough memory", 0) end
			self.spare = frame
		end
		local ok, reason = f.avcodec_receive_frame(self.context, frame)
		if ok then
			self.spare = nil
			return frame
		elseif reason == f.AVERROR_EOF then
			self.is_over = true
			return nil
		elseif reason ~= -f.EAGAIN then
			self:trouble("something can't be decoded", reason, self.fed_at)
		end
		if self.is_draining then
			self.last_tries = self.last_tries + 1
			if self.last_tries > LAST_TRIES or reason == -f.EAGAIN then self.is_over = true end
			return nil
		end
		feed(self)
		return nil
	end

	local function begin(self)
		--: is(self, Track)
		--: returns()
		f.avcodec_flush_buffers(self.context)
		self.is_over, self.is_draining, self.last_tries = false, false, 0
		self.key_at, self.has_no_time, self.fed_at = nil, false, nil
	end

	function Track:enter(tick)
		--: is(tick, Number)
		--: returns(Boolean)
		if not (f.avformat_seek_file(self.film, self.clock or self.number, ALWAYS, tick, tick, 0)) then return false end
		begin(self)
		self.is_first = true
		self.wants_key, self.wants_time, self.rest_at = true, self.counts_times, nil
		return true
	end

	-- The other tracks are left out while reading, as far as the format can.
	local function choose(film, number, clock)
		--: is(film, ffmpeg.AVFormatContext)
		--: is(number, Number)
		--: is(clock, Optional(Number))
		--: returns()
		for i = 0, f.AVFormatContext_nb_streams(film) - 1 do
			local stream = f.AVFormatContext_streams(film, i)
			if stream then f.AVStream_set_discard(stream, (i == number or i == clock) and f.AVDISCARD_DEFAULT or f.AVDISCARD_ALL) end
		end
	end

	-- Opened anew, as not every format finds its start again by looking for a time.
	function Track:restart()
		f.avformat_close_input(self.film)
		local film = open()
		if self.number >= f.AVFormatContext_nb_streams(film) then error("the film has changed", 0) end
		self.film = film
		choose(film, self.number, self.clock)
		begin(self)
		self.wants_key, self.wants_time = false, false
	end

	local function track(film, number, clock)
		--: is(film, ffmpeg.AVFormatContext)
		--: is(number, Number)
		--: is(clock, Optional(Number))
		--: returns(Track)
		local stream = f.AVFormatContext_streams(film, number)
		local about = stream and f.AVStream_codecpar(stream)
		if not stream or not about then error("there is no such track", 0) end
		local id = f.AVCodecParameters_codec_id(about)
		local codec = f.avcodec_find_decoder(id)
		if not codec then error("the format " .. f.avcodec_get_name(id) .. " isn't supported", 0) end
		local context = f.avcodec_alloc_context3(codec)
		if not context then error("there isn't enough memory", 0) end
		local ok, reason = f.avcodec_parameters_to_context(context, about)
		check(ok, "it can't be decoded", reason)
		local num, den = f.AVStream_time_base_num(stream), f.AVStream_time_base_den(stream)
		if num <= 0 or den <= 0 then error("its time unit is invalid", 0) end
		f.AVCodecContext_set_thread_count(context, THREADS)
		f.AVCodecContext_set_max_pixels(context, MOST_PIXELS)
		f.AVCodecContext_pkt_timebase_set_num(context, num)
		f.AVCodecContext_pkt_timebase_set_den(context, den)
		local is_open
		is_open, reason = f.avcodec_open2(context, codec)
		check(is_open, "it can't be decoded", reason)
		choose(film, number, clock)
		local packet = f.av_packet_alloc()
		if not packet then error("there isn't enough memory", 0) end
		local early, format = {}, f.AVFormatContext_iformat_name(film)
		--: is(early, List(Number))
		-- wants_key: what comes before the next key frame can't be decoded. is_draining: the decoder has got all.
		-- fed_at: the time of the last packet. has_no_time: the file doesn't say when the key frame is seen. is_early: the file
		-- only says when a packet is read, not when it's seen: early has the first of these times, usually early_step apart, and delay
		-- is how much later a frame comes out. wants_time: the times aren't right yet, which only
		-- happens in formats with counts_times. rest_at: the place of the first packet after a jump. is_first: nothing was given
		-- to the decoder since.
		return setmetatable({ film = film, number = number, clock = clock, context = context, packet = packet, spare = nil, num = num, den = den,
			is_over = false, is_draining = false, last_tries = 0, wants_key = false, key_at = nil, has_no_time = false, fed_at = nil,
			has_begun = false, is_early = false, early = early, early_step = 1, delay = nil, wants_time = false, rest_at = nil, is_first = false,
			counts_times = format == "mpeg" or format == "ogg",
			problems = 0, problem = "", problem_at = nil }, Track)
	end

	return { open = open, read = read, check = check, track = track, time_of = time_of, packet_times = packet_times, sane = sane, words = words }
end

return M
