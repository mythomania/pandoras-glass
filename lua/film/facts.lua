-- What a film's container says about it: length, dimensions, frame rate, codecs. Read from Matroska and WebM (RFC 9559) and from MP4 and QuickTime
-- (ISO/IEC 14496-12) without a decoder, from a few parts of the file.
--
--   Facts: container: "WebM", "Matroska", "MP4" or "QuickTime". The rest is nil where the file doesn't say it. width_px, height_px: as shown, so turned and with the pixels' shape.
--     frames_per_second: of the video track; video_codec, audio_codec: of the first track of each, as people call them ("H.264")
--   Need: need(at, count, give): give(the bytes from `at`, fewer at the end of the file, "" if they can't be read). It may give at once
--   facts.read(size, need, told): told(Facts), or told(nil) for another format or a damaged file. size: of the file, in bytes
--   facts.of_text(bytes) -> the same of a whole file
--   facts.of_file(file, told) -> a Running: told(done(Facts or nil)) of a files.File. A troubled read is told as it is
--   facts.bits_per_second(facts, size) -> of the whole file; nil without a length
--   facts.properties(facts, size) -> what it's found by (finding.property): length_seconds, width_px, height_px, frames_per_second, bit_rate_bits_per_second, video_codec, audio_codec
--   facts.found_by(others) -> a files.finding ReadProperties: these of files that are named as films or sound, and what `others` reads of the rest
--   facts.clock(seconds) -> "1:02:03" or "2:03"
--   facts.lines(facts, size) -> for people: { label, text } of each that is known
--
-- A WebM that a browser or a screen recorder wrote while it recorded has no Duration in its head: its length is then where the last block of the last cluster
-- ends, which is looked for from the end of the file.
local file_finding = require("files.finding")
local files = require("files.file")
local kinds = require("files.kinds")
local property = require("finding.property")
local results = require("results")

local M = {}

--: Facts = { container = String, length_seconds = Optional(Number), width_px = Optional(Number), height_px = Optional(Number), frames_per_second = Optional(Number), video_codec = Optional(String), audio_codec = Optional(String) }
--: Need = Function({ Number, Number, Function({ String }, {}) }, {})
--: Line = { label = String, text = String }

-- Bytes. HEAD: where the tracks of a Matroska file are. TAIL, then LONG_TAIL: where its last cluster begins. MOST_MOOV: of an MP4's description.
local HEAD, TAIL, LONG_TAIL, MOST_MOOV = 2 ^ 18, 2 ^ 20, 2 ^ 23, 2 ^ 24
-- How many boxes an MP4 has at its top, at most.
local MOST_BOXES = 64

local floor, max = math.floor, math.max

-- Big-endian, of `count` bytes from `at` (1-based). nil if they aren't there.
local function whole(s, at, count)
	--: is(s, String); is(at, Number); is(count, Number)
	if at < 1 or at + count - 1 > #s then return nil end
	local n = 0
	for i = at, at + count - 1 do n = n * 256 + (s:byte(i) or 0) end
	return n
end
--: is_function(whole, { String, Number, Number }, { Optional(Number) })

-- IEEE 754, big-endian, of 4 or 8 bytes.
local function float(s, at, count)
	--: is(s, String); is(at, Number); is(count, Number)
	local bits = whole(s, at, count)
	if not bits or count ~= 4 and count ~= 8 then return nil end
	local exponent_bits, fraction_bits = count == 4 and 8 or 11, count == 4 and 23 or 52
	local sign = bits >= 2 ^ (count * 8 - 1) and -1 or 1
	local rest = bits % 2 ^ (count * 8 - 1)
	local exponent, fraction = floor(rest / 2 ^ fraction_bits), rest % 2 ^ fraction_bits
	local bias = 2 ^ (exponent_bits - 1) - 1
	if exponent == 2 ^ exponent_bits - 1 then return nil end
	if exponent == 0 then return sign * fraction * 2 ^ (1 - bias - fraction_bits) end
	return sign * (1 + fraction / 2 ^ fraction_bits) * 2 ^ (exponent - bias)
end
--: is_function(float, { String, Number, Number }, { Optional(Number) })

-- Matroska -----------------------------------------------------------------------------------------------------------------

local SEGMENT, SEEK_HEAD, INFO, TRACKS, CLUSTER, CUES, TAGS, CHAPTERS, ATTACHMENTS = 0x18538067, 0x114D9B74, 0x1549A966, 0x1654AE6B, 0x1F43B675, 0x1C53BB6B, 0x1254C367, 0x1043A770, 0x1941A469
local TOP = { [SEEK_HEAD] = true, [INFO] = true, [TRACKS] = true, [CLUSTER] = true, [CUES] = true, [TAGS] = true, [CHAPTERS] = true, [ATTACHMENTS] = true } --: is(TOP, Set(Number))
local CLUSTER_ID = "\31\67\182\117"

local MATROSKA_CODECS = { V_VP8 = "VP8", V_VP9 = "VP9", V_AV1 = "AV1", ["V_MPEG4/ISO/AVC"] = "H.264", ["V_MPEGH/ISO/HEVC"] = "H.265", ["V_MPEG4/ISO/ASP"] = "MPEG-4", V_MPEG2 = "MPEG-2", V_THEORA = "Theora", V_FFV1 = "FFV1", V_MJPEG = "Motion JPEG",
	V_UNCOMPRESSED = "Uncompressed", A_OPUS = "Opus", A_VORBIS = "Vorbis", A_AAC = "AAC", A_FLAC = "FLAC", ["A_MPEG/L3"] = "MP3", ["A_MPEG/L2"] = "MP2", A_AC3 = "AC-3", A_EAC3 = "E-AC-3", A_DTS = "DTS", A_TRUEHD = "TrueHD", A_ALAC = "ALAC",
	["A_PCM/INT/LIT"] = "PCM", ["A_PCM/INT/BIG"] = "PCM", ["A_PCM/FLOAT/IEEE"] = "PCM" } --: is(MATROSKA_CODECS, Map(String, String))

-- An element's id, how many bytes its content has (nil: until the end of what it's in), and where that begins. nil where there is none.
local function element(s, at)
	--: is(s, String); is(at, Number)
	local first = s:byte(at)
	if not first or first < 16 then return nil, nil, nil end
	local id_bytes = first >= 128 and 1 or first >= 64 and 2 or first >= 32 and 3 or 4
	local id, second = whole(s, at, id_bytes), s:byte(at + id_bytes)
	if not id or not second or second == 0 then return nil, nil, nil end
	local size_bytes, mark = 1, 128
	while second < mark do size_bytes, mark = size_bytes + 1, mark / 2 end
	local all = whole(s, at + id_bytes, size_bytes)
	if not all then return nil, nil, nil end
	local size = all - mark * 256 ^ (size_bytes - 1) --: is(size, Optional(Number))
	if size == 2 ^ (7 * size_bytes) - 1 then size = nil end
	return id, size, at + id_bytes + size_bytes
end
--: is_function(element, { String, Number }, { Optional(Number), Optional(Number), Optional(Number) })

-- The elements in s[from, to]: each(id, at, size) with the content at s[at, at + size - 1]. One that isn't whole ends it.
local function each_in(s, from, to, each)
	--: is(s, String); is(from, Number); is(to, Number); is(each, Function({ Number, Number, Number }, {}))
	local at = from
	while at <= to do
		local id, size, begins = element(s, at)
		if not id or not size or not begins or begins + size - 1 > to then return end
		each(id, begins, size)
		at = begins + size
	end
end
--: is_function(each_in, { String, Number, Number, Function({ Number, Number, Number }, {}) }, {})

--: Track = { number = Number, is_video = Boolean, is_audio = Boolean, codec = String, frame_ns = Optional(Number), width = Optional(Number), height = Optional(Number), shown_width = Optional(Number), shown_height = Optional(Number) }
--: Head = { scale_ns = Number, length = Optional(Number), tracks = List(Track), first = Optional(Number), has_info = Boolean, has_tracks = Boolean, seeks = Map(Number, Number), data_at = Number, is_webm = Boolean }

local function read_tracks(s, from, to, head)
	--: is(s, String); is(from, Number); is(to, Number); is(head, Head)
	head.has_tracks = true
	each_in(s, from, to, function(id, at, size)
		if id ~= 0xAE then return end
		local track = { number = 0, is_video = false, is_audio = false, codec = "" } --: is(track, Track)
		each_in(s, at, at + size - 1, function(inner, begins, count)
			if inner == 0xD7 then track.number = whole(s, begins, count) or 0
			elseif inner == 0x83 then
				local kind = whole(s, begins, count)
				track.is_video, track.is_audio = kind == 1, kind == 2
			elseif inner == 0x86 then track.codec = s:sub(begins, begins + count - 1):gsub("%z+$", "")
			elseif inner == 0x23E383 then track.frame_ns = whole(s, begins, count)
			elseif inner == 0xE0 then
				each_in(s, begins, begins + count - 1, function(one, there, bytes)
					local n = whole(s, there, bytes)
					if one == 0xB0 then track.width = n elseif one == 0xBA then track.height = n elseif one == 0x54B0 then track.shown_width = n elseif one == 0x54BA then track.shown_height = n end
				end)
			end
		end)
		head.tracks[#head.tracks + 1] = track
	end)
end
--: is_function(read_tracks, { String, Number, Number, Head }, {})

local function read_info(s, from, to, head)
	--: is(s, String); is(from, Number); is(to, Number); is(head, Head)
	head.has_info = true
	each_in(s, from, to, function(id, at, size)
		if id == 0x2AD7B1 then head.scale_ns = whole(s, at, size) or head.scale_ns elseif id == 0x4489 then head.length = float(s, at, size) end
	end)
end
--: is_function(read_info, { String, Number, Number, Head }, {})

-- What is before the first cluster. nil if it isn't Matroska.
local function matroska_head(s)
	--: is(s, String)
	local id, size, at = element(s, 1)
	if id ~= 0x1A45DFA3 or not size or not at then return nil end
	local head = { scale_ns = 1e6, tracks = {}, has_info = false, has_tracks = false, seeks = {}, data_at = 0, is_webm = false } --: is(head, Head)
	each_in(s, at, at + size - 1, function(inner, begins, count)
		if inner == 0x4282 then head.is_webm = s:sub(begins, begins + count - 1):gsub("%z+$", "") == "webm" end
	end)
	local segment, _, inside = element(s, at + size)
	if segment ~= SEGMENT or not inside then return nil end
	head.data_at = inside - 1
	at = inside
	while at <= #s do
		local one, count, begins = element(s, at)
		if not one or not begins then break end
		if one == CLUSTER then
			-- Its timestamp comes first.
			local first, bytes, there = element(s, begins)
			if first == 0xE7 and bytes and there then head.first = whole(s, there, bytes) end
			break
		end
		if not count or begins + count - 1 > #s then break end
		if one == INFO then read_info(s, begins, begins + count - 1, head)
		elseif one == TRACKS then read_tracks(s, begins, begins + count - 1, head)
		elseif one == SEEK_HEAD then
			each_in(s, begins, begins + count - 1, function(seek, from, length)
				if seek ~= 0x4DBB then return end
				local what, where = nil, nil --: is(what, Optional(Number)); is(where, Optional(Number))
				each_in(s, from, from + length - 1, function(part, there, bytes)
					if part == 0x53AB then what = whole(s, there, bytes) elseif part == 0x53AC then where = whole(s, there, bytes) end
				end)
				if what and where then head.seeks[what] = head.data_at + where end
			end)
		end
		at = begins + count
	end
	return head
end
--: is_function(matroska_head, { String }, { Optional(Head) })

-- Where the last block of the cluster at s[at] ends, in the film's ticks; nil if this isn't a cluster that reaches the end of `s`, or the next
-- part of the file. frames: how long a block of each track is seen, in ticks.
local function cluster_end(s, at, frames)
	--: is(s, String); is(at, Number); is(frames, Map(Number, Number))
	local id, size, begins = element(s, at)
	if id ~= CLUSTER or not begins then return nil end
	local to, from, last = size and begins + size - 1 or #s, nil, nil --: is(from, Optional(Number)); is(last, Optional(Number))
	local function block(there, length_ticks)
		--: is(there, Number); is(length_ticks, Optional(Number))
		local first = s:byte(there)
		local relative = whole(s, there + 1, 2)
		if not first or first < 128 or not relative or not from then return end
		if relative >= 32768 then relative = relative - 65536 end
		last = max(last or 0, from + relative + (length_ticks or frames[first - 128] or 0))
	end
	--: is_function(block, { Number, Optional(Number) }, {})
	local now = begins
	while now <= to and now <= #s do
		local one, count, inside = element(s, now)
		if not one or not inside then return nil end
		if TOP[one] then break end
		-- A recording that was cut ends inside its last block.
		if not count then return nil end
		if one == 0xE7 then from = whole(s, inside, count)
		elseif one == 0xA3 then block(inside, nil)
		elseif one == 0xA0 and inside + count - 1 <= #s then
			local there, length = nil, nil --: is(there, Optional(Number)); is(length, Optional(Number))
			each_in(s, inside, inside + count - 1, function(part, where, bytes)
				if part == 0xA1 then there = where elseif part == 0x9B then length = whole(s, where, bytes) end
			end)
			if there then block(there, length) end
		elseif one ~= 0xA0 and one ~= 0xAB and one ~= 0xA7 and one ~= 0x5854 and one ~= 0xEC and one ~= 0xBF then return nil end
		now = inside + count
	end
	return last
end
--: is_function(cluster_end, { String, Number, Map(Number, Number) }, { Optional(Number) })

local function last_tick(tail, frames)
	--: is(tail, String); is(frames, Map(Number, Number))
	local found, at = {}, 1 --: is(found, List(Number))
	while true do
		local next_ = tail:find(CLUSTER_ID, at, true)
		if not next_ then break end
		found[#found + 1] = next_
		at = next_ + 1
	end
	-- The bytes of the id can be in what is encoded, so the first that reads as a cluster to its end counts.
	for i = #found, 1, -1 do
		local last = cluster_end(tail, found[i] or 1, frames)
		if last then return last end
	end
	return nil
end
--: is_function(last_tick, { String, Map(Number, Number) }, { Optional(Number) })

local function matroska(size, need, first, told)
	--: is(size, Number); is(need, Need); is(first, String); is(told, Function({ Optional(Facts) }, {}))
	local head = matroska_head(first)
	if not head then return told(nil) end
	local known = head
	local function finish(length_ticks)
		--: is(length_ticks, Optional(Number))
		local out = { container = known.is_webm and "WebM" or "Matroska" } --: is(out, Facts)
		if length_ticks and length_ticks > 0 then out.length_seconds = length_ticks * known.scale_ns / 1e9 end
		for _, track in ipairs(known.tracks) do
			local codec = MATROSKA_CODECS[track.codec] or track.codec:gsub("^[VA]_", "")
			if track.is_video and not out.video_codec then
				out.video_codec = codec
				local wide, high = track.width, track.height
				if wide and high and wide > 0 and high > 0 then
					local shown_wide, shown_high = track.shown_width or wide, track.shown_height or high
					-- What is shown has the height of what is stored, and the shape that the file gives it.
					out.width_px, out.height_px = floor(high * shown_wide / max(1, shown_high) + 0.5), high
				end
				local frame = track.frame_ns
				if frame and frame > 0 then out.frames_per_second = 1e9 / frame end
			elseif track.is_audio and not out.audio_codec then out.audio_codec = codec end
		end
		told(out)
	end
	--: is_function(finish, { Optional(Number) }, {})
	local function from_end()
		if known.length then return finish(known.length) end
		local frames = {} --: is(frames, Map(Number, Number))
		for _, track in ipairs(known.tracks) do
			local frame = track.frame_ns
			if frame then frames[track.number] = frame / known.scale_ns end
		end
		local function try(bytes, again)
			--: is(bytes, Number); is(again, Optional(Function({}, {})))
			local from = max(0, size - bytes)
			need(from, size - from, function(tail)
				local last = last_tick(tail, frames)
				if last then return finish(last - (known.first or 0)) end
				if again and from > 0 then return again() end
				finish(nil)
			end)
		end
		--: is_function(try, { Number, Optional(Function({}, {})) }, {})
		try(TAIL, function() try(LONG_TAIL, nil) end)
	end
	--: is_function(from_end, {}, {})
	-- Files that were written in one go can have these behind the clusters.
	local function seek(id, read, next_)
		--: is(id, Number); is(read, Function({ String, Number, Number, Head }, {})); is(next_, Function({}, {}))
		local at = known.seeks[id]
		if not at or at >= size then return next_() end
		need(at, math.min(HEAD, size - at), function(part)
			local found, count, begins = element(part, 1)
			if found == id and count and begins and begins + count - 1 <= #part then read(part, begins, begins + count - 1, known) end
			next_()
		end)
	end
	--: is_function(seek, { Number, Function({ String, Number, Number, Head }, {}), Function({}, {}) }, {})
	local function tracks() if known.has_tracks then from_end() else seek(TRACKS, read_tracks, from_end) end end
	--: is_function(tracks, {}, {})
	if known.has_info then tracks() else seek(INFO, read_info, tracks) end
end
--: is_function(matroska, { Number, Need, String, Function({ Optional(Facts) }, {}) }, {})

-- MP4 ----------------------------------------------------------------------------------------------------------------------

local MP4_CODECS = { avc1 = "H.264", avc3 = "H.264", hvc1 = "H.265", hev1 = "H.265", av01 = "AV1", vp09 = "VP9", vp08 = "VP8", mp4v = "MPEG-4", jpeg = "Motion JPEG", mjpa = "Motion JPEG", apch = "ProRes", apcn = "ProRes", apcs = "ProRes",
	apco = "ProRes", ap4h = "ProRes", ap4x = "ProRes", mp4a = "AAC", Opus = "Opus", ["ac-3"] = "AC-3", ["ec-3"] = "E-AC-3", alac = "ALAC", fLaC = "FLAC", [".mp3"] = "MP3", sowt = "PCM", twos = "PCM", lpcm = "PCM", ipcm = "PCM", fpcm = "PCM" } --: is(MP4_CODECS, Map(String, String))
local IS_AT_TOP = { ftyp = true, moov = true, mdat = true, free = true, skip = true, wide = true, pnot = true, styp = true } --: is(IS_AT_TOP, Set(String))

-- The boxes in s[from, to]: each(type, at, to) with the content at s[at, to].
local function boxes(s, from, to, each)
	--: is(s, String); is(from, Number); is(to, Number); is(each, Function({ String, Number, Number }, {}))
	local at = from
	while at + 7 <= to do
		local size, head = whole(s, at, 4) or 0, 8
		if size == 1 then size, head = whole(s, at + 8, 8) or 0, 16 elseif size == 0 then size = to - at + 1 end
		if size < head or at + size - 1 > to then return end
		each(s:sub(at + 4, at + 7), at + head, at + size - 1)
		at = at + size
	end
end
--: is_function(boxes, { String, Number, Number, Function({ String, Number, Number }, {}) }, {})

-- The time scale and the duration of an mvhd or mdhd, whose content begins at `at`.
local function timed(s, at)
	--: is(s, String); is(at, Number)
	if s:byte(at) == 1 then return whole(s, at + 20, 4), whole(s, at + 24, 8) end
	local length = whole(s, at + 16, 4)
	-- All bits set: unknown.
	if length == 2 ^ 32 - 1 then length = nil end
	return whole(s, at + 12, 4), length
end
--: is_function(timed, { String, Number }, { Optional(Number), Optional(Number) })

local function mp4_of(moov, is_quicktime)
	--: is(moov, String); is(is_quicktime, Boolean)
	local out = { container = is_quicktime and "QuickTime" or "MP4" } --: is(out, Facts)
	-- film_scale: ticks in a second, for the length of the fragments.
	local longest, film_scale, fragments = nil, nil, nil --: is(longest, Optional(Number)); is(film_scale, Optional(Number)); is(fragments, Optional(Number))
	boxes(moov, 1, #moov, function(kind, at, to)
		if kind == "mvhd" then
			local scale, length = timed(moov, at)
			film_scale = scale
			if scale and scale > 0 and length and length > 0 then out.length_seconds = length / scale end
		elseif kind == "mvex" then
			boxes(moov, at, to, function(inner, begins)
				if inner ~= "mehd" then return end
				local length = moov:byte(begins) == 1 and whole(moov, begins + 4, 8) or whole(moov, begins + 4, 4)
				if length and length > 0 then fragments = length end
			end)
		elseif kind == "trak" then
			local wide, high, is_turned, handler, codec, seconds, samples = nil, nil, false, "", nil, nil, 0
			--: is(wide, Optional(Number)); is(high, Optional(Number)); is(codec, Optional(String)); is(seconds, Optional(Number))
			boxes(moov, at, to, function(inner, begins, ends)
				if inner == "tkhd" then
					local more = moov:byte(begins) == 1 and 12 or 0
					-- The matrix: turned by a quarter if its first number is 0.
					is_turned = whole(moov, begins + 40 + more, 4) == 0
					wide, high = (whole(moov, begins + 76 + more, 4) or 0) / 65536, (whole(moov, begins + 80 + more, 4) or 0) / 65536
				elseif inner == "mdia" then
					boxes(moov, begins, ends, function(part, there, last)
						if part == "mdhd" then
							local scale, length = timed(moov, there)
							if scale and scale > 0 and length and length > 0 then seconds = length / scale end
						elseif part == "hdlr" then handler = moov:sub(there + 8, there + 11)
						elseif part == "minf" then
							boxes(moov, there, last, function(deeper, from, till)
								if deeper ~= "stbl" then return end
								boxes(moov, from, till, function(table_, here, end_)
									if table_ == "stsd" and here + 15 <= end_ then
										local name = moov:sub(here + 12, here + 15)
										codec = MP4_CODECS[name] or name:gsub("%s+$", "")
									elseif table_ == "stts" then
										for i = 0, (whole(moov, here + 4, 4) or 0) - 1 do
											local count = whole(moov, here + 8 + i * 8, 4)
											if not count then break end
											samples = samples + count
										end
									end
								end)
							end)
						end
					end)
				end
			end)
			if seconds then longest = max(longest or 0, seconds) end
			if handler == "vide" and not out.video_codec then
				out.video_codec = codec
				local w, h = wide, high
				if w and h and w > 0 and h > 0 then
					if is_turned then w, h = h, w end
					out.width_px, out.height_px = floor(w + 0.5), floor(h + 0.5)
				end
				if seconds and samples > 1 then out.frames_per_second = samples / seconds end
			elseif handler == "soun" and not out.audio_codec then out.audio_codec = codec end
		end
	end)
	out.length_seconds = out.length_seconds or fragments and film_scale and film_scale > 0 and fragments / film_scale or longest
	return out
end
--: is_function(mp4_of, { String, Boolean }, { Facts })

local function mp4(size, need, first, told)
	--: is(size, Number); is(need, Need); is(first, String); is(told, Function({ Optional(Facts) }, {}))
	local is_quicktime = first:sub(5, 8) ~= "ftyp" or first:sub(9, 12) == "qt  "
	local count = 0
	local function go(at)
		--: is(at, Number)
		count = count + 1
		if at + 8 > size or count > MOST_BOXES then return told(nil) end
		need(at, 16, function(start)
			local length, head = whole(start, 1, 4) or 0, 8
			if length == 1 then length, head = whole(start, 9, 8) or 0, 16 elseif length == 0 then length = size - at end
			if length < head then return told(nil) end
			if start:sub(5, 8) ~= "moov" then return go(at + length) end
			if length - head > MOST_MOOV then return told(nil) end
			need(at + head, length - head, function(moov)
				if #moov < length - head then return told(nil) end
				told(mp4_of(moov, is_quicktime))
			end)
		end)
	end
	--: is_function(go, { Number }, {})
	go(0)
end
--: is_function(mp4, { Number, Need, String, Function({ Optional(Facts) }, {}) }, {})

-- Any --------------------------------------------------------------------------------------------------------------------

function M.read(size, need, told)
	--: is(size, Number); is(need, Need); is(told, Function({ Optional(Facts) }, {}))
	if size < 16 then return told(nil) end
	need(0, math.min(size, HEAD), function(first)
		if first:sub(1, 4) == "\26\69\223\163" then return matroska(size, need, first, told) end
		if IS_AT_TOP[first:sub(5, 8)] then return mp4(size, need, first, told) end
		told(nil)
	end)
end
--: is_function(M.read, { Number, Need, Function({ Optional(Facts) }, {}) }, {})

function M.of_text(bytes)
	--: is(bytes, String)
	local out = nil --: is(out, Optional(Facts))
	M.read(#bytes, function(at, count, give) give(bytes:sub(at + 1, at + count)) end, function(found) out = found end)
	return out
end
--: is_function(M.of_text, { String }, { Optional(Facts) })

function M.of_file(file, told)
	--: is(file, files.File); is(told, results.Told(Optional(Facts)))
	local steps, size, is_over = results.steps(), file.size_bytes, false
	if not size then
		told(results.done(nil))
		return steps.running
	end
	M.read(size, function(at, count, give)
		if is_over then return end
		steps.now(file.read_part({ from_byte = at, count_bytes = count }, function(part)
			if part.is == "done" then return give(part.value) end
			is_over = true
			if part.is == "failed" then return told(results.done(nil)) end
			told(part)
		end))
	end, function(found) if not is_over then told(results.done(found)) end end)
	return steps.running
end
--: is_function(M.of_file, { files.File, results.Told(Optional(Facts)) }, { results.Running })

function M.bits_per_second(facts, size)
	--: is(facts, Facts); is(size, Optional(Number))
	local seconds = facts.length_seconds
	return size and seconds and seconds > 0 and size * 8 / seconds or nil
end
--: is_function(M.bits_per_second, { Facts, Optional(Number) }, { Optional(Number) })

function M.properties(facts, size)
	--: is(facts, Facts); is(size, Optional(Number))
	local out = {} --: is(out, List(property.Property))
	local function number(name, value)
		--: is(name, String); is(value, Optional(Number))
		if value then out[#out + 1] = { is = "number", name = name, number = value } end
	end
	--: is_function(number, { String, Optional(Number) }, {})
	local function text(name, value)
		--: is(name, String); is(value, Optional(String))
		if value then out[#out + 1] = { is = "text", name = name, text = value } end
	end
	--: is_function(text, { String, Optional(String) }, {})
	number("length_seconds", facts.length_seconds)
	number("width_px", facts.width_px)
	number("height_px", facts.height_px)
	number("frames_per_second", facts.frames_per_second)
	number("bit_rate_bits_per_second", M.bits_per_second(facts, size))
	text("video_codec", facts.video_codec)
	text("audio_codec", facts.audio_codec)
	return out
end
--: is_function(M.properties, { Facts, Optional(Number) }, { List(property.Property) })

function M.found_by(others)
	--: is(others, file_finding.ReadProperties)
	local function read(file, name, told)
		--: is(file, files.File); is(name, Optional(String)); is(told, results.Told(Optional(List(property.Property))))
		local kind = name and kinds.of(name) or ""
		if kind ~= "video" and kind ~= "audio" then return others.read(file, name, told) end
		return M.of_file(file, function(read_)
			-- Without them, the file can still be found by its name.
			if read_.is == "failed" then return told(results.done(nil)) end
			if read_.is ~= "done" then return told(read_) end
			local found = read_.value
			told(results.done(found and M.properties(found, file.size_bytes) or nil))
		end)
	end
	--: is(read, file_finding.ReadPropertiesOf)
	-- Has to change when `read` returns something else for the same film.
	local own = { version = others.version .. ", film 1", read = read } --: is(own, file_finding.ReadProperties)
	return own
end
--: is_function(M.found_by, { file_finding.ReadProperties }, { file_finding.ReadProperties })

function M.clock(seconds)
	--: is(seconds, Number)
	local all = floor(max(0, seconds) + 0.5)
	local hours, minutes = floor(all / 3600), floor(all / 60) % 60
	if hours > 0 then return ("%d:%02d:%02d"):format(hours, minutes, all % 60) end
	return ("%d:%02d"):format(minutes, all % 60)
end
--: is_function(M.clock, { Number }, { String })

-- "29.97", "30", "23.976".
local function rate(per_second)
	--: is(per_second, Number)
	local text = ("%.3f"):format(per_second):gsub("0+$", ""):gsub("%.$", "")
	return text
end
--: is_function(rate, { Number }, { String })

function M.bit_rate(bits_per_second)
	--: is(bits_per_second, Number)
	if bits_per_second >= 1e6 then return ("%.1f Mbit/s"):format(bits_per_second / 1e6) end
	return ("%d kbit/s"):format(floor(bits_per_second / 1e3 + 0.5))
end
--: is_function(M.bit_rate, { Number }, { String })

function M.frame_rate(per_second) return rate(per_second) .. " fps" end
--: is_function(M.frame_rate, { Number }, { String })

function M.lines(facts, size)
	--: is(facts, Facts); is(size, Optional(Number))
	local out = {} --: is(out, List(Line))
	local function add(label, text)
		--: is(label, String); is(text, Optional(String))
		if text then out[#out + 1] = { label = label, text = text } end
	end
	--: is_function(add, { String, Optional(String) }, {})
	local seconds, wide, high, frames, bits = facts.length_seconds, facts.width_px, facts.height_px, facts.frames_per_second, M.bits_per_second(facts, size)
	add("Length", seconds and M.clock(seconds) or nil)
	add("Dimensions", wide and high and wide .. " × " .. high or nil)
	add("Frame rate", frames and M.frame_rate(frames) or nil)
	add("Video codec", facts.video_codec)
	add("Audio codec", facts.audio_codec)
	add("Bit rate", bits and M.bit_rate(bits) or nil)
	add("Container", facts.container)
	return out
end
--: is_function(M.lines, { Facts, Optional(Number) }, { List(Line) })

return M
