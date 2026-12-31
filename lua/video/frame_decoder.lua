-- The pictures of a track by their time, in a locked process (video.sandboxed_video_decoder).
--
--   pictures(sys, track, write) -> Pictures; track: video.track_decoder's; write(bytes):
--     puts them where the program reads them
--   Pictures:
--     want(mode, tick, width, height, takes_planes): what is looked for from now on. takes_planes: whether the caller
--       converts colors itself: then the picture is written as the decoder returned it, in its own size, if draw.video_frame_planes can describe it.
--       mode:
--       "at": what is seen at that time: the last picture that begins then or
--         before, or the first of all
--       "after": the first one that begins later
--       "key": a key frame at that time or before, which is found sooner
--     go_on(is_late) -> its answer, or nil if is_late() was true before it was
--       found, and then go_on goes on. The answer: { tick, length, is, format, size }, with
--       the picture written. length: in ticks, or -1 if nobody knows. is: "opaque"; "alpha": it can have transparent pixels;
--       "planes": format and size are those of draw.video_frame_planes' pack_format; or "none", after the last one: nothing is written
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
local planes = require("draw.video_frame_planes")
local tracks = require("video.track_decoder")

-- Whoever goes back a picture will go back another, so what was decoded on the way is kept, up to so many bytes.
local KEPT = 128 * 1024 * 1024
-- Up to so many seconds ahead, decoding all in between is likely faster than jumping.
local NEAR = 2
-- How often a key frame before the wanted place is looked for, each time twice as far back, before the film is read from its start.
local TRIES = 8
-- As many as decode (video.track_decoder): they take turns.
local THREADS = 4

--: Kept = { frame = ffmpeg.AVFrame, at = Number }
--: Goal = { mode = String, tick = Number, width = Number, height = Number, takes_planes = Boolean, tries = Number }
--: Found = { tick = Number, length = Number, discriminator = OneOf("opaque", "alpha", "planes", "none"), format = Number, size = Number }

local Pictures = {}
Pictures.__index = Pictures

local function forget(self, count)
	--: is(self, Pictures)
	--: is(count, Number)
	--: returns()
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
	--: returns()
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
	--: returns(Number)
	local found = 0
	for i, one in ipairs(kept) do
		if one.at <= goal.tick then found = i end
	end
	return (goal.mode == "after" or found == 0) and found + 1 or found
end

local function is_interlaced(f, frame)
	--: is(f, ffmpeg.Library)
	--: is(frame, ffmpeg.AVFrame)
	--: returns(Boolean)
	return f.AVFrame_flags(frame) % (2 * f.AV_FRAME_FLAG_INTERLACED) >= f.AV_FRAME_FLAG_INTERLACED
end

-- Decodes or jumps, a small step. Returns whether what is kept has the answer.
local function step(self, goal)
	--: is(self, Pictures)
	--: is(goal, Goal)
	--: returns(Boolean)
	local kept, track = self.kept, self.track
	local first, last = kept[1], kept[#kept]
	-- The one after the answer too, as it says how long the answer is seen.
	local beyond = goal.mode == "after" and kept[#kept - 1] or last
	if not first or not last then
		if track.is_over and self.is_at_start then error("none of its pictures can be decoded", 0) end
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
	--: returns(ffmpeg.AVFrame)
	local f, kept = self.f, self.kept
	local before, one, after = kept[at - 1], kept[at], kept[at + 1]
	if not one then error("there is no such picture", 0) end
	local frame = one.frame
	local out = is_interlaced(f, frame) and f.comb_remove(before and before.frame or frame, frame, after and after.frame or frame, 0)
		or f.av_frame_clone(frame)
	if not out then error("there isn't enough memory", 0) end
	return out
end

-- The samples as the decoder returned them, or nil if draw.video_frame_planes has no description for them. Everything with transparency, HDR or a wide
-- gamut is left to FFmpeg, which maps it to the screen's colors.
local function planes_of(f, frame)
	--: is(f, ffmpeg.Library)
	--: is(frame, ffmpeg.AVFrame)
	--: returns(Optional(planes.VideoFrameFormat))
	local about = f.av_pix_fmt_desc_get(f.AVFrame_format(frame))
	local w, h = f.AVFrame_width(frame), f.AVFrame_height(frame)
	if not about or f.AVPixFmtDescriptor_nb_components(about) ~= 3 or w > planes.MAX_SIDE_LENGTH or h > planes.MAX_SIDE_LENGTH then return nil end
	local flags = f.AVPixFmtDescriptor_flags(about)
	for _, flag in ipairs({ f.AV_PIX_FMT_FLAG_BE, f.AV_PIX_FMT_FLAG_PAL, f.AV_PIX_FMT_FLAG_BITSTREAM, f.AV_PIX_FMT_FLAG_HWACCEL, f.AV_PIX_FMT_FLAG_RGB, f.AV_PIX_FMT_FLAG_ALPHA,
		f.AV_PIX_FMT_FLAG_BAYER, f.AV_PIX_FMT_FLAG_FLOAT, f.AV_PIX_FMT_FLAG_XYZ }) do
		if flags % (2 * flag) >= flag then return nil end
	end
	local transfer, primaries, matrix = f.AVFrame_color_trc(frame), f.AVFrame_color_primaries(frame), nil
	if transfer ~= f.AVCOL_TRC_UNSPECIFIED and transfer ~= f.AVCOL_TRC_BT709 and transfer ~= f.AVCOL_TRC_SMPTE170M and transfer ~= f.AVCOL_TRC_IEC61966_2_1 then return nil end
	if primaries ~= f.AVCOL_PRI_UNSPECIFIED and primaries ~= f.AVCOL_PRI_BT709 and primaries ~= f.AVCOL_PRI_SMPTE170M and primaries ~= f.AVCOL_PRI_BT470BG then return nil end
	-- In the order of planes.MATRICES. FFmpeg takes BT.601 if the file doesn't say anything.
	local space = f.AVFrame_colorspace(frame)
	for index, spaces in ipairs({ { f.AVCOL_SPC_BT709 }, { f.AVCOL_SPC_UNSPECIFIED, f.AVCOL_SPC_SMPTE170M, f.AVCOL_SPC_BT470BG }, { f.AVCOL_SPC_FCC }, { f.AVCOL_SPC_SMPTE240M }, { f.AVCOL_SPC_BT2020_NCL } }) do
		for _, one in ipairs(spaces) do if one == space then matrix = index end end
	end
	local depth, shift = f.AVPixFmtDescriptor_comp_depth(about, 0), f.AVPixFmtDescriptor_comp_shift(about, 0)
	local bytes, place = depth + shift > 8 and 2 or 1, f.AVPixFmtDescriptor_comp_plane
	local step = f.AVPixFmtDescriptor_comp_step(about, 1) / bytes
	local offset = f.AVPixFmtDescriptor_comp_offset(about, 2)
	if not matrix or depth < 8 or depth + shift > 16 or f.AVPixFmtDescriptor_comp_step(about, 0) ~= bytes or place(about, 0) ~= 0 or place(about, 1) ~= 1 then return nil end
	if f.AVPixFmtDescriptor_comp_offset(about, 0) ~= 0 or f.AVPixFmtDescriptor_comp_offset(about, 1) ~= 0 then return nil end
	if not (step == 1 and place(about, 2) == 2 and offset == 0) and not (step == 2 and place(about, 2) == 1 and offset == bytes) then return nil end
	for i = 1, 2 do
		if f.AVPixFmtDescriptor_comp_depth(about, i) ~= depth or f.AVPixFmtDescriptor_comp_shift(about, i) ~= shift then return nil end
	end
	local shift_x, shift_y = f.AVPixFmtDescriptor_log2_chroma_w(about), f.AVPixFmtDescriptor_log2_chroma_h(about)
	if shift_x > 2 or shift_y > 2 then return nil end
	local format, is_full = f.AVFrame_format(frame), f.AVFrame_color_range(frame) == f.AVCOL_RANGE_JPEG
	for _, one in ipairs({ f.AV_PIX_FMT_YUVJ420P, f.AV_PIX_FMT_YUVJ422P, f.AV_PIX_FMT_YUVJ444P, f.AV_PIX_FMT_YUVJ440P, f.AV_PIX_FMT_YUVJ411P }) do is_full = is_full or one == format end
	-- Without a word in the file: as in MPEG-2, H.264 and most others.
	local siting = f.AVFrame_chroma_location(frame)
	local is_center, is_top = siting == f.AVCHROMA_LOC_CENTER or siting == f.AVCHROMA_LOC_TOP, siting == f.AVCHROMA_LOC_TOPLEFT or siting == f.AVCHROMA_LOC_TOP
	return { width = w, height = h, bits_per_sample = depth, unused_low_bits = shift, chroma_sample_stride = step, chroma_shift_x = shift_x, chroma_shift_y = shift_y, chroma_siting_x = is_center and 1 or 0, chroma_siting_y = is_top and 0 or 1, matrix_index = matrix,
		has_full_range = is_full }
end

local function room(self, size)
	--: is(self, Pictures)
	--: is(size, Number)
	--: returns(memories.Bytes)
	local bytes = self.bytes
	if bytes:size() ~= size then
		bytes = self.memory.Bytes(size)
		self.bytes = bytes
	end
	return bytes
end

-- Writes the picture: its planes, or as blue, green, red and alpha.
local function show(self, frame, goal)
	--: is(self, Pictures)
	--: is(frame, ffmpeg.AVFrame)
	--: is(goal, Goal)
	--: returns(OneOf("opaque", "alpha", "planes"), Number, Number)
	local f = self.f
	-- What the file doesn't say, by size, as others do (mpv, video/csputils.c, mp_csp_guess_colorspace): without it,
	-- FFmpeg takes the colors of small films for all.
	if f.AVFrame_colorspace(frame) == f.AVCOL_SPC_UNSPECIFIED and (f.AVFrame_width(frame) >= 1280 or f.AVFrame_height(frame) > 576) then
		f.AVFrame_set_colorspace(frame, f.AVCOL_SPC_BT709)
	end
	-- One that is still interlaced is shown as it is. FFmpeg would convert each half by itself, which it can't at all heights.
	f.AVFrame_set_flags(frame, 0)
	-- FFmpeg 9.1 ends the process at these numbers, which nobody has given a meaning yet.
	local own = goal.takes_planes and planes_of(f, frame)
	if own then
		-- In whole words.
		local bytes = room(self, 4 * math.ceil(planes.calculate_layout(own).size_bytes / 4))
		local ok, reason = f.av_image_copy_to_buffer(bytes, frame, 1)
		if not ok then error(self.words("the picture can't be shown", reason), 0) end
		self.write(bytes)
		return "planes", planes.pack_format(own)
	end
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
	local bytes = room(self, goal.width * goal.height * 4)
	ok, reason = f.av_image_copy_to_buffer(bytes, target, 1)
	if not ok then error(self.words("the picture can't be shown", reason), 0) end
	self.write(bytes)
	local about = f.av_pix_fmt_desc_get(f.AVFrame_format(frame))
	local flags = about and f.AVPixFmtDescriptor_flags(about) or 0
	return flags % (2 * f.AV_PIX_FMT_FLAG_ALPHA) >= f.AV_PIX_FMT_FLAG_ALPHA and f.AVFrame_alpha_mode(frame) ~= f.AVALPHA_MODE_PREMULTIPLIED and "alpha" or "opaque", 0, 0
end

function Pictures:want(mode, tick, width, height, takes_planes)
	--: is(takes_planes, Boolean)
	--: returns()
	self.goal = { mode = mode, tick = tick, width = width, height = height, takes_planes = takes_planes, tries = 0 }
end

function Pictures:go_on(is_late)
	--: is(is_late, Function({}, { Boolean }))
	--: returns(Optional(Found))
	local goal, kept = self.goal, self.kept
	if not goal then error("nothing is looked for", 0) end
	while not step(self, goal) do
		if is_late() then return nil end
	end
	local found = answer_in(kept, goal)
	local one = kept[found]
	if not one then return { tick = 0, length = 0, discriminator = "none", format = 0, size = 0 } end
	local frame = taken(self, found)
	local is, format, size = show(self, frame, goal)
	self.f.av_frame_free(frame)
	local after, duration = kept[found + 1], self.track:length_of(one.frame)
	return { tick = one.at, length = after and after.at - one.at or duration > 0 and duration or -1, discriminator = is, format = format, size = size }
end

local function pictures(sys, track, write, words)
	--: is(sys, tracks.System)
	--: is(track, tracks.Track)
	--: is(write, Function({ memories.Bytes }, {}))
	--: is(words, Function({ String, Optional(Number) }, { String }))
	--: returns(Pictures)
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
