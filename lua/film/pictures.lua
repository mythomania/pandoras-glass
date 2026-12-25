-- The pictures of a track by their time, in a locked process (film.work).
--
--   pictures(sys, track, write) -> Pictures; track: film.track's; write(bytes):
--     puts them where the program reads them
--   Pictures:
--     want(mode, tick, width, height): what is looked for from now on. mode:
--       "at": what is seen at that time: the last picture that begins then or
--         before, or the first of all
--       "after": the first one that begins later
--       "key": a key frame at that time or before, which is found sooner
--     go_on(is_late) -> its answer, or nil if is_late() was true before it was
--       found, and then go_on goes on. The answer: { tick, length, has_alpha }, with
--       the picture written, or { is_none = true } after the last one. length: in
--       ticks, or -1 if nobody knows
--
-- A file can only be entered at a key frame. From there everything is decoded up
-- to the picture that is wanted, so it is the same one as when the film is
-- played up to it. What comes out of the decoder after a jump counts from the
-- key frame on: those that are seen before it but come after it can need
-- pictures from before the jump.
--
-- Of an interlaced picture, the half that is seen first is shown, and the lines between are calculated, also from the
-- picture before and the one after (docs/media.md, "Interlaced films"). So the one before has to be decoded, too, but not
-- for "key".
local ffmpeg = require("c.ffmpeg")
local memories = require("bind.memory")
local tracks = require("film.track")

-- Whoever goes back a picture will go back another, so what was decoded on the way is kept, up to so many bytes.
local KEPT = 128 * 1024 * 1024
-- Up to so many seconds ahead, decoding all in between is likely faster than jumping.
local NEAR = 2
-- How often a key frame before the wanted place is looked for, each time twice as far back, before the film is read from its start.
local TRIES = 8
-- As many as decode (film.track): they take turns.
local THREADS = 4

--: Write = Function({ memories.Bytes }, {})
--: Kept = { frame = ffmpeg.AVFrame, at = Number }
--: Goal = { mode = String, tick = Number, width = Number, height = Number, tries = Number }
--: Found = { tick = Number, length = Number, has_alpha = Boolean, is_none = Boolean }

local Pictures = {}
Pictures.__index = Pictures

local function forget(self, count)
	--: is(self, Pictures)
	--: is(count, Number)
	for _ = 1, count do
		local one = table.remove(self.kept, 1)
		if one then self.f.av_frame_free(one.frame) end
	end
	if count > 0 then self.has_first = false end
end

-- To the key frame before the wanted place, or an earlier one each time.
local function enter(self, goal)
	--: is(self, Pictures)
	--: is(goal, Goal)
	forget(self, #self.kept)
	local track, second = self.track, self.track.den / self.track.num
	local tick = goal.tick - (goal.tries > 0 and math.ceil(2 ^ (goal.tries - 1) * second) or 0)
	goal.tries = goal.tries + 1
	self.is_at_start = tick < (self.first_at or tick) or goal.tries > TRIES or not track:enter(tick)
	if self.is_at_start then track:restart() end
	self.has_first = self.is_at_start
end

local function take(self, frame, goal)
	--: is(self, Pictures)
	--: is(frame, ffmpeg.AVFrame)
	--: is(goal, Goal)
	local f, kept, track = self.f, self.kept, self.track
	local last = kept[#kept]
	local at = track:tick_of(frame)
	-- A time that isn't after the last one is a mistake of the file.
	if last and (not at or at <= last.at) then
		at = last.at + math.max(1, track:length_of(last.frame))
	end
	if not self.is_at_start and (not at or track.key_at and at < track.key_at) then return f.av_frame_free(frame) end
	at = at or 0
	if self.is_at_start and not self.first_at then self.first_at = at end
	local one = { frame = frame, at = at }
	--: is(one, Kept)
	kept[#kept + 1] = one
	local size = f.av_image_get_buffer_size(frame, 1) or KEPT
	local most = goal.mode == "after" and 3 or math.max(3, math.floor(KEPT / math.max(size, 1)))
	while #kept > most do
		local second = kept[2]
		if not second or second.at > goal.tick then break end
		forget(self, 1)
	end
end

-- Which one of those that are kept is the answer.
local function answer_in(kept, goal)
	--: is(kept, List(Kept))
	--: is(goal, Goal)
	local found = 0
	for i, one in ipairs(kept) do
		if one.at <= goal.tick then found = i end
	end
	return (goal.mode == "after" or found == 0) and found + 1 or found
end

local function is_interlaced(f, frame)
	--: is(f, ffmpeg.Library)
	--: is(frame, ffmpeg.AVFrame)
	return f.AVFrame_flags(frame) % (2 * f.AV_FRAME_FLAG_INTERLACED) >= f.AV_FRAME_FLAG_INTERLACED
end

-- Decodes or jumps, a small step. Returns whether what is kept has the answer.
local function step(self, goal)
	--: is(self, Pictures)
	--: is(goal, Goal)
	local kept, track = self.kept, self.track
	local first, last = kept[1], kept[#kept]
	-- The one after the answer too, as it says how long the answer is seen.
	local beyond = goal.mode == "after" and kept[#kept - 1] or last
	if not first or not last then
		if track.is_over and self.is_at_start then error("there is no picture that can be decoded", 0) end
		local is_too_late = track.key_at and track.key_at > goal.tick or track.has_no_time
		if not self.is_at_start and (is_too_late or track.is_over) then
			-- Then jumping never helps.
			if track.has_no_time then goal.tries = TRIES end
			enter(self, goal)
			return false
		end
	elseif first.at > goal.tick and not self.has_first then
		enter(self, goal)
		return false
	elseif beyond and beyond.at > goal.tick or track.is_over or goal.mode == "key" and goal.tries > 0 then
		local at = answer_in(kept, goal)
		local answer = kept[at]
		if at == 1 and answer and not self.has_first and goal.mode ~= "key" and is_interlaced(self.f, answer.frame) then
			enter(self, goal)
			return false
		end
		return true
	elseif goal.tries == 0 and goal.tick - last.at > NEAR * track.den / track.num then
		enter(self, goal)
		return false
	end
	local frame = track:step()
	if frame then take(self, frame, goal) end
	return false
end

-- What is shown of it: a frame of its own, whose fields can be changed.
local function taken(self, at)
	--: is(self, Pictures)
	--: is(at, Number)
	local f, kept = self.f, self.kept
	local before, one, after = kept[at - 1], kept[at], kept[at + 1]
	if not one then error("there is no such picture", 0) end
	local frame = one.frame
	local out = is_interlaced(f, frame) and f.comb_remove(before and before.frame or frame, frame, after and after.frame or frame, 0)
		or f.av_frame_clone(frame)
	if not out then error("there isn't enough memory", 0) end
	return out
end

-- Writes the picture as blue, green, red and alpha.
local function show(self, frame, goal)
	--: is(self, Pictures)
	--: is(frame, ffmpeg.AVFrame)
	--: is(goal, Goal)
	local f = self.f
	-- What the file doesn't say, by size, as others do (mpv, video/csputils.c, mp_csp_guess_colorspace): without it,
	-- FFmpeg takes the colors of small films for all.
	if f.AVFrame_colorspace(frame) == f.AVCOL_SPC_UNSPECIFIED and (f.AVFrame_width(frame) >= 1280 or f.AVFrame_height(frame) > 576) then
		f.AVFrame_set_colorspace(frame, f.AVCOL_SPC_BT709)
	end
	-- One that is still interlaced is shown as it is. FFmpeg would convert each half by itself, which it can't at all heights.
	f.AVFrame_set_flags(frame, 0)
	-- FFmpeg 9.1 ends the process at these numbers, which nobody has given a meaning yet.
	local primaries = f.AVFrame_color_primaries(frame)
	if primaries > f.AVCOL_PRI_SMPTE432 and primaries < f.AVCOL_PRI_JEDEC_P22 then f.AVFrame_set_color_primaries(frame, f.AVCOL_PRI_UNSPECIFIED) end
	local target = self.target
	local function convert()
		f.av_frame_unref(target)
		f.AVFrame_set_width(target, goal.width)
		f.AVFrame_set_height(target, goal.height)
		f.AVFrame_set_format(target, f.AV_PIX_FMT_BGRA)
		return f.sws_scale_frame(self.scaler, target, frame)
	end
	local ok, reason = convert()
	if not ok then
		-- Colors that it doesn't know are taken for those of a file that doesn't say any.
		f.AVFrame_set_colorspace(frame, f.AVCOL_SPC_UNSPECIFIED)
		f.AVFrame_set_color_primaries(frame, f.AVCOL_PRI_UNSPECIFIED)
		f.AVFrame_set_color_trc(frame, f.AVCOL_TRC_UNSPECIFIED)
		ok, reason = convert()
	end
	if not ok then error(self.words("the picture can't be shown", reason), 0) end
	local size = goal.width * goal.height * 4
	local bytes = self.bytes
	if bytes:size() ~= size then
		bytes = self.memory.Bytes(size)
		self.bytes = bytes
	end
	ok, reason = f.av_image_copy_to_buffer(bytes, target, 1)
	if not ok then error(self.words("the picture can't be shown", reason), 0) end
	self.write(bytes)
	local about = f.av_pix_fmt_desc_get(f.AVFrame_format(frame))
	local flags = about and f.AVPixFmtDescriptor_flags(about) or 0
	return flags % (2 * f.AV_PIX_FMT_FLAG_ALPHA) >= f.AV_PIX_FMT_FLAG_ALPHA and f.AVFrame_alpha_mode(frame) ~= f.AVALPHA_MODE_PREMULTIPLIED
end

function Pictures:want(mode, tick, width, height)
	self.goal = { mode = mode, tick = tick, width = width, height = height, tries = 0 }
end

function Pictures:go_on(is_late)
	--: is(is_late, Function({}, { Boolean }))
	local goal, kept = self.goal, self.kept
	if not goal then error("nothing is looked for", 0) end
	while not step(self, goal) do
		if is_late() then return nil end
	end
	local found = answer_in(kept, goal)
	local one = kept[found]
	if not one then return { tick = 0, length = 0, has_alpha = false, is_none = true } end
	local frame = taken(self, found)
	local has_alpha = show(self, frame, goal)
	self.f.av_frame_free(frame)
	local after, duration = kept[found + 1], self.track:length_of(one.frame)
	return { tick = one.at, length = after and after.at - one.at or duration > 0 and duration or -1, has_alpha = has_alpha, is_none = false }
end
--: is_function(Pictures.go_on, { Pictures, Function({}, { Boolean }) }, { Optional(Found) })

local function pictures(sys, track, write, words)
	--: is(sys, tracks.System)
	--: is(track, tracks.Track)
	--: is(write, Write)
	--: is(words, Function({ String, Optional(Number) }, { String }))
	local f = sys.libraries.ffmpeg
	local target, scaler = f.av_frame_alloc(), f.sws_alloc_context()
	if not target or not scaler then error("there isn't enough memory", 0) end
	f.SwsContext_set_threads(scaler, THREADS)
	local kept = {}
	--: is(kept, List(Kept))
	-- kept: pictures in the order of their times, without a gap; has_first: the first of them is the first of the film.
	-- is_at_start: since the last jump, everything from the start of the film on has been decoded. first_at: the first time.
	return setmetatable({ f = f, memory = sys.memory, track = track, write = write, words = words, target = target, scaler = scaler,
		bytes = sys.memory.Bytes(4), kept = kept, has_first = true, is_at_start = true, first_at = nil, goal = nil }, Pictures)
end

return { new = pictures }
