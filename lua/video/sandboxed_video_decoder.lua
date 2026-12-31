-- What a locked process does with the film that it gets: sandboxed_process.process starts
-- it, and video.video_reader asks. Nothing here can be relied on by the side that asks,
-- since a broken film may have taken this over.
--
-- A question is a word and numbers. Its answer's first number says whether it is
-- done; if not, "more" goes on with it. So no question takes long, unless FFmpeg
-- does, and the program can ask for something else instead. The last two numbers are how many problems there were and
-- the tick of the last one, or -1, and the text is about that one.
--
--   "about" is_small -> size, lacks. Written: what is in the film, each text followed by a zero byte (video.video_reader reads it).
--     is_small: 1 if this process has the small FFmpeg, and the full one may do better. lacks: 0: nothing. 1: some tracks
--     can't be decoded here. 2: this is no use here, as it has pictures or no sound that can be decoded, and nothing is written
--   "pictures" track, "sound" track: what this process is for from now on
--   "at", "after", "key" tick, width, height, takes_planes -> tick, length, what it is: 0: opaque, 1: alpha, 2: none, 3: planes, format, size; see video.frame_decoder. Written: the picture
--   "samples" from, count -> ends_at; see video.sound_decoder. Written: the samples
--   "peaks" expected -> count, per, how far it is (0, 1: complete, or 2: the whole track coarsely), rate, how many stretches were decoded; see video.peak_finder. After "sound". It answers with what it has every quarter of a second, and the same question goes on. Written: the pairs
--   "lines" track: this process is for its subtitles; "between" from, to -> size, how much of it is text; see video.subtitle_decoder. Written: the lines
--   "index" track -> count. Written: when each picture is seen, in ticks, as doubles, in their order
local ffmpeg = require("c.ffmpeg")
local lines = require("video.subtitle_decoder")
local memories = require("bind.memory")
local message = require("sandboxed_process.message")
local peaks = require("video.peak_finder")
local pictures = require("video.frame_decoder")
local samples = require("video.sound_decoder")
local tracks = require("video.track_decoder")

-- How long it works before it answers that it isn't done (ms).
local SLICE = 20
-- FFmpeg gets no more memory than this at once: a picture of the largest size, with 16 bits for each color.
local MOST_AT_ONCE = 2 ^ 29
-- What a word of the film's own texts may have at most.
local MOST_TEXT = 65536

--: Answer = Function({ List(Number), String }, { List(Number), String })
--: Go = Function({ Function({}, { Boolean }) }, { Optional(List(Number)) })

return function(sys)
	--: is(sys, tracks.System)
	local f, memory, now_ms = sys.libraries.ffmpeg, sys.memory, sys.now_ms

	-- The texts of a dictionary, in the order of the file.
	local function entries(ok, text)
		--: is(ok, Boolean)
		--: is(text, Optional(String))
		--: returns(List(String))
		local list = {}
		--: is(list, List(String))
		if not ok or not text then return list end
		-- FFmpeg writes a backslash before each of its separators and before itself: they are \1 and \2 here, which nobody writes.
		local parts, part, at = {}, "", 1
		--: is(parts, List(String))
		while at <= #text do
			local plain, sign = text:match("^([^\1\2\\]*)(.?)", at)
			local after = at + #(plain or "") + 1
			local add = plain or ""
			if sign == "\\" then
				add = add .. text:sub(after, after)
				after = after + 1
			end
			part, at = part .. add, after
			if sign == "\1" or sign == "\2" then
				parts[#parts + 1], part = part, ""
			end
		end
		parts[#parts + 1] = part
		for i = 1, #parts - 1, 2 do
			list[#list + 1] = (parts[i] or ""):lower():sub(1, MOST_TEXT)
			list[#list + 1] = (parts[i + 1] or ""):sub(1, MOST_TEXT)
		end
		return list
	end
	local function entry(list, key)
		--: is(list, List(String))
		--: returns(String)
		for i = 1, #list - 1, 2 do
			if list[i] == key then return list[i + 1] or "" end
		end
		return ""
	end

	-- By how many degrees the pictures have to be turned clockwise, to the next quarter (libavutil/display.h and av_display_rotation_get).
	local function turned(about)
		for i = 0, f.AVCodecParameters_nb_coded_side_data(about) - 1 do
			local data = f.AVCodecParameters_coded_side_data_type(about, i) == f.AV_PKT_DATA_DISPLAYMATRIX and f.AVCodecParameters_coded_side_data_data(about, i)
			if data and data:size() >= 36 then
				local words = memory.uint32s_from_string(data:text(0, 8))
				local function signed(v) return v >= 2 ^ 31 and v - 2 ^ 32 or v end
				local quarter = math.floor(math.atan2(signed(words:get(1)), signed(words:get(0))) / (math.pi / 2) + 0.5)
				return quarter % 4 * 90
			end
		end
		return 0
	end

	local function is_cover(stream)
		return f.AVStream_disposition(stream) % (2 * f.AV_DISPOSITION_ATTACHED_PIC) >= f.AV_DISPOSITION_ATTACHED_PIC
	end

	local function what_is_in(film, sane)
		--: is(film, ffmpeg.AVFormatContext)
		--: is(sane, Function({ Function({}, { Number }), Number }, { Number }))
		--: returns(String)
		local out = {}
		--: is(out, List(String))
		local function tell(...)
			for _, value in ipairs({ ... }) do
				out[#out + 1] = type(value) == "string" and value or type(value) == "number" and ("%.0f"):format(value) or ""
			end
		end
		local none = f.AV_NOPTS_VALUE
		tell("film", sane(function() return f.AVFormatContext_start_time(film) end, none), sane(function() return f.AVFormatContext_duration(film) end, none),
			f.AVFormatContext_iformat_name(film) or "")
		local best = f.av_find_best_stream(film, f.AVMEDIA_TYPE_VIDEO, -1, -1, 0) or -1
		local count = f.AVFormatContext_nb_streams(film)
		local chosen = best >= 0 and f.AVFormatContext_streams(film, best)
		if chosen and is_cover(chosen) then best = -1 end
		for i = 0, count - 1 do
			local stream = f.AVFormatContext_streams(film, i)
			local about = stream and f.AVStream_codecpar(stream)
			if stream and about then
				local kind, codec = f.AVCodecParameters_codec_type(about), f.avcodec_get_name(f.AVCodecParameters_codec_id(about))
				local num, den = f.AVStream_time_base_num(stream), f.AVStream_time_base_den(stream)
				local texts = entries(f.av_dict_get_string_AVStream(stream, 1, 2))
				local language, title = entry(texts, "language"), entry(texts, "title")
				local duration = sane(function() return f.AVStream_duration(stream) end, none)
				if kind == f.AVMEDIA_TYPE_VIDEO then
					local sar_num, sar_den = f.AVStream_sample_aspect_ratio_num(stream), f.AVStream_sample_aspect_ratio_den(stream)
					if sar_num <= 0 then
						sar_num, sar_den = f.AVCodecParameters_sample_aspect_ratio_num(about), f.AVCodecParameters_sample_aspect_ratio_den(about)
					end
					if is_cover(stream) then
						tell("cover", i, num, den, f.AVCodecParameters_width(about), f.AVCodecParameters_height(about))
					elseif i == best then
						tell("pictures", i, num, den, f.AVCodecParameters_width(about), f.AVCodecParameters_height(about), sar_num, sar_den,
							f.AVStream_avg_frame_rate_num(stream), f.AVStream_avg_frame_rate_den(stream), duration, turned(about), codec)
					end
				elseif kind == f.AVMEDIA_TYPE_AUDIO then
					tell("sound", i, num, den, f.AVCodecParameters_sample_rate(about),
						samples.CHANNELS[f.AVCodecParameters_ch_layout_nb_channels(about)] or 8, duration, language, title, codec)
				elseif kind == f.AVMEDIA_TYPE_SUBTITLE then
					local id = f.AVCodecParameters_codec_id(about)
					local kind_of_text = f.avcodec_descriptor_get(id)
					local props = kind_of_text and f.AVCodecDescriptor_props(kind_of_text) or 0
					local is_text = props % (2 * f.AV_CODEC_PROP_TEXT_SUB) >= f.AV_CODEC_PROP_TEXT_SUB and f.avcodec_find_decoder(id) ~= nil
					tell("text", i, num, den, is_text and 1 or 0, language, title, codec)
				end
			end
		end
		for i = 0, f.AVFormatContext_nb_chapters(film) - 1 do
			local chapter = f.AVFormatContext_chapters(film, i)
			if chapter then
				tell("chapter", sane(function() return f.AVChapter_start(chapter) end, none), f.AVChapter_time_base_num(chapter), f.AVChapter_time_base_den(chapter),
					entry(entries(f.av_dict_get_string_AVChapter(chapter, 1, 2)), "title"))
			end
		end
		local about = entries(f.av_dict_get_string_AVFormatContext(film, 1, 2))
		-- Some formats have it with the sound and not with the file (Ogg).
		for i = 0, count - 1 do
			local stream = f.AVFormatContext_streams(film, i)
			local texts = stream and entries(f.av_dict_get_string_AVStream(stream, 1, 2)) or {}
			if #about == 0 and entry(texts, "title") .. entry(texts, "artist") ~= "" then about = texts end
		end
		for i = 1, #about - 1, 2 do tell("about", about[i], about[i + 1]) end
		return table.concat(out, "\0") .. "\0"
	end

	return function()
		local open_track = tracks.new(sys)
		f.av_log_set_level(f.AV_LOG_QUIET)
		f.av_max_alloc(MOST_AT_ONCE)

		local film, track, go = nil, nil, nil
		--: is(film, Optional(ffmpeg.AVFormatContext))
		--: is(track, Optional(tracks.Track))
		--: is(go, Optional(Go))
		local function opened()
			local it = film or open_track.open()
			film = it
			return it
		end
		local function write(bytes)
			--: is(bytes, memories.Bytes)
			--: returns()
			if not sys.shared_memory.write(0, bytes) then error("the shared memory can't be written", 0) end
		end
		local function begin(number, clock)
			--: is(number, Optional(Number))
			--: is(clock, Optional(Number))
			--: returns(tracks.Track)
			-- It belongs to the track from now on, which may open it anew.
			local it = track or open_track.track(opened(), number or -1, clock)
			track = it
			return it
		end

		-- When each picture is seen, sorted: they are read in the order in which they are decoded, which is nearly the same. The
		-- times are those that video.track_decoder finds while it decodes.
		local function index(it)
			--: is(it, tracks.Track)
			--: returns(Go)
			local ticks, packet, says_when_seen, waits = {}, it.packet, nil, false
			--: is(ticks, List(Number))
			local function add(tick)
				--: is(tick, Number)
				--: returns()
				local at = #ticks
				while at > 0 and (ticks[at] or 0) > tick do
					ticks[at + 1] = ticks[at] or 0
					at = at - 1
				end
				ticks[at + 1] = tick
			end
			local function take()
				local pts, dts, step = open_track.packet_times(packet)
				local tick = open_track.time_of(pts, dts)
				if says_when_seen == nil then says_when_seen = pts ~= f.AV_NOPTS_VALUE end
				if not says_when_seen and dts ~= f.AV_NOPTS_VALUE then return add(dts) end
				if not tick then return add((ticks[#ticks] or -step) + step) end
				-- One that is read before it's seen is seen when the next such one is read: until then, there are only those in between.
				local is_early = says_when_seen and pts ~= dts
				if is_early and waits and dts ~= f.AV_NOPTS_VALUE then
					waits = false
					add(dts)
				end
				if is_early and pts == f.AV_NOPTS_VALUE then waits = true else add(tick) end
			end
			return function(is_late)
				repeat
					local is_there = f.av_read_frame(it.film, packet)
					if not is_there then
						if waits then add((ticks[#ticks] or 0) + math.max(1, (ticks[#ticks] or 0) - (ticks[#ticks - 1] or 0))) end
						local all, count = memory.Doubles(math.max(1, #ticks)), 0
						for i, tick in ipairs(ticks) do
							if tick ~= ticks[i - 1] then
								all:set(count, tick)
								count = count + 1
							end
						end
						write(all:bytes())
						return { count }
					end
					-- An edit of the film can leave it out.
					if f.AVPacket_stream_index(packet) == it.number and f.AVPacket_flags(packet) % (2 * f.AV_PKT_FLAG_DISCARD) < f.AV_PKT_FLAG_DISCARD then
						take()
					end
					f.av_packet_unref(packet)
				until is_late()
				return nil
			end
		end

		local looker, listener, reader = nil, nil, nil
		--: is(reader, Optional(lines.Lines))
		--: is(looker, Optional(pictures.Pictures))
		--: is(listener, Optional(samples.Samples))
		local function look_for(mode)
			--: is(mode, String)
			return function(numbers)
				--: is(numbers, List(Number))
				local it = assert(looker, "no pictures were chosen")
				it:want(mode, numbers[1] or 0, numbers[2] or 0, numbers[3] or 0, numbers[4] == 1)
				go = function(is_late)
					local found = it:go_on(is_late)
					return found and { found.tick, found.length, ({ opaque = 0, alpha = 1, none = 2, planes = 3 })[found.discriminator], found.format, found.size }
				end
				return nil
			end
		end
		-- What this process can't do with the film, as "about" says it.
		local function lacks(it)
			--: is(it, ffmpeg.AVFormatContext)
			--: returns(Number)
			local can_all, can_hear = true, false
			for i = 0, f.AVFormatContext_nb_streams(it) - 1 do
				local stream = f.AVFormatContext_streams(it, i)
				local params = stream and f.AVStream_codecpar(stream)
				if stream and params then
					local kind, can = f.AVCodecParameters_codec_type(params), f.avcodec_find_decoder(f.AVCodecParameters_codec_id(params)) ~= nil
					if kind == f.AVMEDIA_TYPE_VIDEO and not is_cover(stream) then return 2 end
					if kind == f.AVMEDIA_TYPE_AUDIO and can then can_hear = true end
					if not can and (kind == f.AVMEDIA_TYPE_VIDEO or kind == f.AVMEDIA_TYPE_AUDIO or kind == f.AVMEDIA_TYPE_SUBTITLE) then can_all = false end
				end
			end
			return not can_hear and 2 or can_all and 0 or 1
		end
		local function has_pictures()
			local it = open_track.open(true)
			local has = false
			for i = 0, f.AVFormatContext_nb_streams(it) - 1 do
				local stream = f.AVFormatContext_streams(it, i)
				local params = stream and f.AVStream_codecpar(stream)
				if stream and params and f.AVCodecParameters_codec_type(params) == f.AVMEDIA_TYPE_VIDEO and not is_cover(stream) then has = true end
			end
			f.avformat_close_input(it)
			return has
		end
		local function about(numbers)
			--: is(numbers, List(Number))
			local lacking = 0
			if numbers[1] == 1 then
				-- Most films say so at their beginning. Looking for the rest takes long without their decoders.
				if has_pictures() then return { 0, 2 } end
				lacking = lacks(opened())
				if lacking == 2 then return { 0, 2 } end
			end
			local text = what_is_in(opened(), open_track.sane)
			local bytes = memory.Bytes(#text)
			bytes:write_string(0, text)
			write(bytes)
			return { #text, lacking }
		end
		local function choose_pictures(numbers)
			--: is(numbers, List(Number))
			looker = pictures.new(sys, begin(numbers[1]), write, open_track.words)
			return {}
		end
		local function start_of(it)
			--: is(it, ffmpeg.AVFormatContext)
			return open_track.sane(function() return f.AVFormatContext_start_time(it) end, 0)
		end
		local function choose_sound(numbers)
			--: is(numbers, List(Number))
			local it = opened()
			listener = samples.new(sys, begin(numbers[1]), start_of(it), write, open_track.words)
			return {}
		end
		-- The first track of that kind, but no cover.
		local function first_of(kind)
			--: is(kind, Number)
			--: returns(Optional(Number), Optional(Number))
			local it = opened()
			for i = 0, f.AVFormatContext_nb_streams(it) - 1 do
				local stream = f.AVFormatContext_streams(it, i)
				local about_it = stream and f.AVStream_codecpar(stream)
				if stream and about_it and f.AVCodecParameters_codec_type(about_it) == kind and not is_cover(stream)
					and f.AVStream_time_base_num(stream) > 0 and f.AVStream_time_base_den(stream) > 0 then
					return i, f.AVStream_time_base_num(stream) / f.AVStream_time_base_den(stream)
				end
			end
			return nil, nil
		end
		local function choose_lines(numbers)
			--: is(numbers, List(Number))
			local clock, unit = first_of(f.AVMEDIA_TYPE_AUDIO)
			if not clock then clock, unit = first_of(f.AVMEDIA_TYPE_VIDEO) end
			local start = start_of(opened())
			local times = { packet_times = open_track.packet_times, time_of = open_track.time_of }
			--: is(times, lines.Times)
			local number = first_of(f.AVMEDIA_TYPE_VIDEO)
			local stream = number and f.AVFormatContext_streams(opened(), number)
			local shown = stream and f.AVStream_codecpar(stream)
			local stored = { width = shown and f.AVCodecParameters_width(shown) or 0, height = shown and f.AVCodecParameters_height(shown) or 0 }
			--: is(stored, lines.Stored)
			reader = lines.new(sys, begin(numbers[1], clock), unit, start / f.AV_TIME_BASE, write, times, stored)
			return {}
		end
		local function look_between(numbers)
			--: is(numbers, List(Number))
			local it = assert(reader, "no subtitles were chosen")
			it:want(numbers[1] or 0, numbers[2] or 0)
			go = function(is_late)
				local size, texts = it:go_on(is_late)
				return size and { size, texts or 0 }
			end
			return nil
		end
		local function make_index(numbers)
			--: is(numbers, List(Number))
			go = index(begin(numbers[1]))
			return nil
		end
		local function look_for_samples(numbers)
			--: is(numbers, List(Number))
			local it = assert(listener, "no sound was chosen")
			it:want(numbers[1] or 0, numbers[2] or 0)
			go = function(is_late)
				local ends_at = it:go_on(is_late)
				return ends_at and { ends_at }
			end
			return nil
		end
		local measurer = nil --: is(measurer, Optional(peaks.Peaks))
		local function look_for_peaks(numbers)
			--: is(numbers, List(Number))
			local it = measurer or peaks.new(sys, begin(nil), start_of(opened()), numbers[1] or 0, write, open_track.words)
			measurer = it
			go = function(is_late)
				local count, per, how_far, decoded = it.go_on(is_late)
				return count and { count, per or 1, how_far or 0, it.rate, decoded or 0 }
			end
			return nil
		end
		local words = { about = about, peaks = look_for_peaks, pictures = choose_pictures, sound = choose_sound, lines = choose_lines, between = look_between, index = make_index, samples = look_for_samples, at = look_for("at"), after = look_for("after"),
			key = look_for("key"), more = function() return nil end }
		--: is(words, Map(String, Function({ List(Number) }, { Optional(List(Number)) })))

		return function(numbers, text)
			local before = track and track.problems or 0
			local word = assert(words[text], "nobody asks that")
			local found = word(numbers)
			local until_ = now_ms() + SLICE
			if not found then found = assert(go, "nothing was asked")(function() return now_ms() >= until_ end) end
			local answer = { found and 1 or 0 }
			for i = 1, 5 do answer[i + 1] = found and found[i] or 0 end
			local problems = track and track.problems or 0
			local at = track and track.problem_at or -1
			-- What no message can say.
			if math.abs(at) > message.MAX_INTEGER then at = -1 end
			answer[7], answer[8] = problems, at
			return answer, track and problems > before and track.problem or ""
		end
	end
end
