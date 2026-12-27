-- What a film's container says about it: length, dimensions, frame rate, codecs. Read from Matroska and WebM (RFC 9559) and from MP4 and QuickTime
-- (ISO/IEC 14496-12) without a decoder, from a few parts of the file.
-- Of files with sound alone, the length and the codec: MP3, FLAC, Ogg with Vorbis or Opus, and WAV, from at most 256 KiB at the beginning, 64 KiB behind a tag
-- and 64 KiB at the end; of an MP3 whose bit rate changes and that doesn't say its length, 256 KiB more, from 32 places.
--
--   Facts: container: "WebM", "Matroska", "MP4", "QuickTime", "MP3", "FLAC", "Ogg" or "WAV". The rest is nil where the file doesn't say it. width_px, height_px: as shown, so turned and with the pixels' shape.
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

-- Sound alone ----------------------------------------------------------------------------------------------------------------

-- Bytes. SOUND_HEAD: what is read where the sound begins, behind a tag. SOUND_TAIL: where an Ogg file's last page is looked for. MOST_CHUNKS: of a WAV file.
local SOUND_HEAD, SOUND_TAIL, MOST_CHUNKS = 2 ^ 16, 2 ^ 16, 64
-- Of an MP3 that doesn't say its length. PLACE: bytes read at one place, a few frames (one has at most 1441 bytes). PROBES: places where it's looked whether
-- the bit rate changes. MOST_PLACES: places that are measured if it does.
local PLACE, PROBES, MOST_PLACES = 2 ^ 13, 3, 32

-- Little-endian, of `count` bytes from `at` (1-based). nil if they aren't there.
local function little(s, at, count)
	--: is(s, String); is(at, Number); is(count, Number)
	if at < 1 or at + count - 1 > #s then return nil end
	local n = 0
	for i = at + count - 1, at, -1 do n = n * 256 + (s:byte(i) or 0) end
	return n
end
--: is_function(little, { String, Number, Number }, { Optional(Number) })

-- How many bytes an ID3v2 tag at the beginning of `s` has (id3.org, ID3v2.4 "ID3v2 header"); 0 without one.
local function id3_bytes(s)
	--: is(s, String)
	if s:sub(1, 3) ~= "ID3" or #s < 10 then return 0 end
	local size = 0
	for i = 7, 10 do
		local one = s:byte(i) or 128
		if one >= 128 then return 0 end
		size = size * 128 + one
	end
	local has_footer = floor((s:byte(6) or 0) / 16) % 2 == 1
	return 10 + size + (has_footer and 10 or 0)
end
--: is_function(id3_bytes, { String }, { Number })

-- FLAC (RFC 9639): the STREAMINFO block comes first and has the sample rate and the number of samples.
local function flac(s)
	--: is(s, String)
	local kind, rate_high, rate_low, mixed, rest = s:byte(5), whole(s, 19, 2), s:byte(21), s:byte(22), whole(s, 23, 4)
	if s:sub(1, 4) ~= "fLaC" or not kind or kind % 128 ~= 0 or not rate_high or not rate_low or not mixed or not rest then return nil end
	local out = { container = "FLAC", audio_codec = "FLAC" } --: is(out, Facts)
	local rate, samples = rate_high * 16 + floor(rate_low / 16), mixed % 16 * 2 ^ 32 + rest
	-- 0 samples: the encoder didn't know how many.
	if rate > 0 and samples > 0 then out.length_seconds = samples / rate end
	return out
end
--: is_function(flac, { String }, { Optional(Facts) })

-- WAV (RIFF): the bytes of "data" by the bytes per second of "fmt ". RF64, for files over 4 GB, isn't read.
local function wav(size, need, told)
	--: is(size, Number); is(need, Need); is(told, Function({ Optional(Facts) }, {}))
	local per_second, format, count = nil, nil, 0 --: is(per_second, Optional(Number)); is(format, Optional(Number))
	local function go(at)
		--: is(at, Number)
		count = count + 1
		if at + 8 > size or count > MOST_CHUNKS then return told(nil) end
		need(at, 24, function(start)
			local id, bytes = start:sub(1, 4), little(start, 5, 4)
			if not bytes then return told(nil) end
			if id == "fmt " then format, per_second = little(start, 9, 2), little(start, 17, 4)
			elseif id == "data" then
				-- 1: whole numbers, 3: floating point, 0xFFFE: said further on, which is nearly always one of those two.
				local out = { container = "WAV", audio_codec = (format == 1 or format == 3 or format == 0xFFFE) and "PCM" or nil } --: is(out, Facts)
				-- A recorder that was stopped leaves 0 or all bits set: then the sound is the rest of the file.
				if bytes == 0 or at + 8 + bytes > size then bytes = size - at - 8 end
				if per_second and per_second > 0 then out.length_seconds = bytes / per_second end
				return told(out)
			end
			go(at + 8 + bytes + bytes % 2)
		end)
	end
	--: is_function(go, { Number }, {})
	go(12)
end
--: is_function(wav, { Number, Need, Function({ Optional(Facts) }, {}) }, {})

-- Ogg (RFC 3533) with Vorbis or Opus (RFC 7845): the first page says which and at what rate, and the last page of that stream how many samples there are up to
-- its end. Of several streams one after the other, as an internet radio's recording has them, the first one's pages aren't at the end, and no length is told.
local function ogg(size, need, first, told)
	--: is(size, Number); is(need, Need); is(first, String); is(told, Function({ Optional(Facts) }, {}))
	local segments, serial = first:byte(27), first:sub(15, 18)
	if not segments then return told(nil) end
	local packet = first:sub(28 + segments, 28 + segments + 31)
	local out, rate, skipped = { container = "Ogg" }, nil, 0 --: is(out, Facts); is(rate, Optional(Number)); is(skipped, Number)
	if packet:sub(1, 7) == "\1vorbis" then out.audio_codec, rate = "Vorbis", little(packet, 13, 4)
	-- Its samples are counted at 48 kHz whatever was recorded, and the first ones aren't played.
	elseif packet:sub(1, 8) == "OpusHead" then out.audio_codec, rate, skipped = "Opus", 48000, little(packet, 11, 2) or 0
	else return told(nil) end
	local known = rate
	if not known or known <= 0 then return told(out) end
	local from = max(0, size - SOUND_TAIL)
	need(from, size - from, function(tail)
		local at, last = 1, nil --: is(last, Optional(Number))
		while true do
			local there = tail:find("OggS", at, true)
			if not there then break end
			local samples = little(tail, there + 6, 8)
			-- All bits set: no packet ends on this page.
			if samples and tail:sub(there + 14, there + 17) == serial and tail:sub(there + 6, there + 13) ~= ("\255"):rep(8) then last = samples end
			at = there + 4
		end
		if last and last > skipped then out.length_seconds = (last - skipped) / known end
		told(out)
	end)
end
--: is_function(ogg, { Number, Need, String, Function({ Optional(Facts) }, {}) }, {})

-- MP3 (ISO/IEC 11172-3 and 13818-3). Kilobits per second by the index in a frame's header: MPEG-1 layers 1, 2, 3, then MPEG-2 and 2.5 layer 1, and layers 2 and 3.
local BIT_RATES = { { 32, 64, 96, 128, 160, 192, 224, 256, 288, 320, 352, 384, 416, 448 }, { 32, 48, 56, 64, 80, 96, 112, 128, 160, 192, 224, 256, 320, 384 }, { 32, 40, 48, 56, 64, 80, 96, 112, 128, 160, 192, 224, 256, 320 },
	{ 32, 48, 56, 64, 80, 96, 112, 128, 144, 160, 176, 192, 224, 256 }, { 8, 16, 24, 32, 40, 48, 56, 64, 80, 96, 112, 128, 144, 160 } } --: is(BIT_RATES, List(List(Number)))
local SAMPLE_RATES = { 44100, 48000, 32000 } --: is(SAMPLE_RATES, List(Number))
-- bytes: of the whole frame. samples: in it. kilobits: its bit rate, per second. tag_at: where a Xing header would be, from the frame's first byte (0-based).
--: Frame = {
--:   bytes = Number,
--:   samples = Number,
--:   rate = Number,
--:   layer = Number,
--:   kilobits = Number,
--:   tag_at = Number,
--: }

-- The frame whose header is at s[at]; nil if that isn't one.
local function frame(s, at)
	--: is(s, String); is(at, Number)
	local a, b, c, d = s:byte(at), s:byte(at + 1), s:byte(at + 2), s:byte(at + 3)
	if not a or not b or not c or not d or a ~= 255 or b < 224 then return nil end
	-- 3: MPEG-1, 2: MPEG-2, 0: MPEG-2.5.
	local version, layer = floor(b / 8) % 4, 4 - floor(b / 2) % 4
	local bit_index, rate_index, padding = floor(c / 16), floor(c / 4) % 4, floor(c / 2) % 2
	if version == 1 or layer == 4 or bit_index == 0 or bit_index == 15 or rate_index == 3 then return nil end
	local is_first = version == 3
	local kilobits = (BIT_RATES[is_first and layer or layer == 1 and 4 or 5] or {})[bit_index]
	local rate = (SAMPLE_RATES[rate_index + 1] or 0) / (is_first and 1 or version == 2 and 2 or 4)
	if not kilobits or rate <= 0 then return nil end
	local samples = layer == 1 and 384 or (layer == 2 or is_first) and 1152 or 576
	local bytes = layer == 1 and (floor(12000 * kilobits / rate) + padding) * 4 or floor(samples / 8 * 1000 * kilobits / rate) + padding
	local is_mono = floor(d / 64) == 3
	local out = { bytes = bytes, samples = samples, rate = rate, layer = layer, kilobits = kilobits, tag_at = 4 + (is_first and (is_mono and 17 or 32) or is_mono and 9 or 17) } --: is(out, Frame)
	return out
end
--: is_function(frame, { String, Number }, { Optional(Frame) })

-- The frames that follow each other in `s`, from the first place where three do and the first is like `like` (a header is 4 bytes, which encoded sound can
-- look like): their bytes, their seconds, and their bit rate in kbit/s if all have the same, else 0. 0, 0, 0 if there are none.
local function run(s, like)
	--: is(s, String); is(like, Frame)
	local at = s:find("\255", 1, true)
	while at and at + 3 <= #s do
		local one = frame(s, at)
		local two = one and one.rate == like.rate and one.layer == like.layer and frame(s, at + one.bytes)
		if one and two and frame(s, at + one.bytes + two.bytes) then break end
		at = s:find("\255", at + 1, true)
	end
	local bytes, seconds, same = 0, 0, nil --: is(same, Optional(Number))
	while at do
		local one = frame(s, at)
		if not one or at + one.bytes - 1 > #s then break end
		if same and same ~= one.kilobits then same = 0 end
		bytes, seconds, at, same = bytes + one.bytes, seconds + one.samples / one.rate, at + one.bytes, same or one.kilobits
	end
	return bytes, seconds, same or 0
end
--: is_function(run, { String, Frame }, { Number, Number, Number })

-- from: where `part` is in the file. Its length is the number of frames in a Xing, Info or VBRI header, which is exact. Without one, as in most files of one
-- bit rate, it's the file's bytes by the bytes per second of the frames in `part`, exact to a frame, if those frames and the ones at PROBES places further on
-- all have one bit rate. Otherwise the file is taken as MOST_PLACES spans of equal size, each as long as the bit rate of the PLACE bytes at its beginning
-- says: 256 KiB are read whatever the file's size, and the length is off by as much as those frames differ from the rest of their span.
local function mp3(size, need, from, part, told)
	--: is(size, Number); is(need, Need); is(from, Number); is(part, String); is(told, Function({ Optional(Facts) }, {}))
	local at, first = 1, nil --: is(first, Optional(Frame))
	while at + 3 <= #part do
		local one = frame(part, at)
		-- What is encoded can look like a header, so the next one has to be where this one ends, unless the file ends there.
		if one and (frame(part, at + one.bytes) or from + at - 1 + one.bytes >= size) then first = one break end
		at = part:find("\255", at + 1, true) or #part
	end
	local begins = first
	if not begins then return told(nil) end
	local out = { container = "MP3", audio_codec = begins.layer == 3 and "MP3" or begins.layer == 2 and "MP2" or "MP1" } --: is(out, Facts)
	local tag_at = at + begins.tag_at
	local tag, frames = part:sub(tag_at, tag_at + 3), nil --: is(frames, Optional(Number))
	if (tag == "Xing" or tag == "Info") and (whole(part, tag_at + 4, 4) or 0) % 2 == 1 then frames = whole(part, tag_at + 8, 4)
	elseif part:sub(at + 36, at + 39) == "VBRI" then frames = whole(part, at + 50, 4) end
	if frames and frames > 0 then
		out.length_seconds = frames * begins.samples / begins.rate
		return told(out)
	end
	local sound_from = from + at - 1
	need(max(0, size - 128), 128, function(tail)
		-- An ID3v1 tag.
		local sound = size - sound_from - (tail:sub(1, 3) == "TAG" and 128 or 0)
		if sound <= 0 then return told(out) end
		local bytes, seconds, same = run(part:sub(at), begins)
		if bytes == 0 then bytes, seconds, same = begins.bytes, begins.samples / begins.rate, begins.kilobits end
		local function sample()
			local places = max(1, math.min(MOST_PLACES, floor(sound / PLACE)))
			local span, sum, counted = sound / places, 0, 0
			local function look(i)
				--: is(i, Number)
				if i > places then
					-- A span without frames, such as a tag in the middle, counts as the average of the others.
					out.length_seconds = counted > 0 and sound * sum / counted or sound * seconds / bytes
					return told(out)
				end
				need(sound_from + floor((i - 1) * span), PLACE, function(piece)
					local piece_bytes, piece_seconds = run(piece, begins)
					if piece_bytes > 0 then sum, counted = sum + piece_seconds / piece_bytes, counted + 1 end
					look(i + 1)
				end)
			end
			--: is_function(look, { Number }, {})
			look(1)
		end
		local function probe(i)
			--: is(i, Number)
			if same == 0 then return sample() end
			if i > PROBES then
				out.length_seconds = sound * seconds / bytes
				return told(out)
			end
			need(sound_from + floor(sound * i / (PROBES + 1)), PLACE, function(piece)
				local piece_bytes, _, there = run(piece, begins)
				if piece_bytes > 0 and there ~= same then same = 0 end
				probe(i + 1)
			end)
		end
		--: is_function(probe, { Number }, {})
		probe(1)
	end)
end
--: is_function(mp3, { Number, Need, Number, String, Function({ Optional(Facts) }, {}) }, {})

-- A file that begins with an ID3v2 tag, which can have a cover of any size: what comes behind it is read.
local function tagged(size, need, first, told)
	--: is(size, Number); is(need, Need); is(first, String); is(told, Function({ Optional(Facts) }, {}))
	local from = id3_bytes(first)
	if from == 0 or from >= size then return told(nil) end
	need(from, math.min(SOUND_HEAD, size - from), function(part)
		if part:sub(1, 4) == "fLaC" then return told(flac(part)) end
		mp3(size, need, from, part, told)
	end)
end
--: is_function(tagged, { Number, Need, String, Function({ Optional(Facts) }, {}) }, {})

-- Any --------------------------------------------------------------------------------------------------------------------

function M.read(size, need, told)
	--: is(size, Number); is(need, Need); is(told, Function({ Optional(Facts) }, {}))
	if size < 16 then return told(nil) end
	need(0, math.min(size, HEAD), function(first)
		if first:sub(1, 4) == "\26\69\223\163" then return matroska(size, need, first, told) end
		if IS_AT_TOP[first:sub(5, 8)] then return mp4(size, need, first, told) end
		if first:sub(1, 4) == "fLaC" then return told(flac(first)) end
		if first:sub(1, 4) == "RIFF" and first:sub(9, 12) == "WAVE" then return wav(size, need, told) end
		if first:sub(1, 4) == "OggS" then return ogg(size, need, first, told) end
		if first:sub(1, 3) == "ID3" then return tagged(size, need, first, told) end
		if first:byte(1) == 255 then return mp3(size, need, 0, first:sub(1, SOUND_HEAD), told) end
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
	local own = { version = others.version .. ", film 3", read = read } --: is(own, file_finding.ReadProperties)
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
