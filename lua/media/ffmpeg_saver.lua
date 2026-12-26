-- Saves films and sounds with FFmpeg.
--
--   ffmpeg_saver({ workshop, memory, painter, mixer, finder }) -> a FilmSaver (media.saving). workshop: media.workshop's, with the program `ffmpeg`. painter, mixer: what makes the pictures and samples.
--     finder: a PictureFinder, which says how alike the pictures are that were saved
--   Sounds are mixed first, then pictures are painted, one at a time, while FFmpeg takes them. To keep to a size, all is encoded twice, and again if that wasn't enough; until then the
--   pictures are in a file that loses nothing, which needs its room. For a likeness it's found out with a few seconds of it how good they have to be, and then all is encoded once, mostly
local ffmpeg = require("commands.made.ffmpeg")
local films = require("media.films")
local finding = require("media.finding")
local files = require("files.file")
local images = require("media.images")
local memories = require("bind.memory")
local mixing = require("media.mixing")
local painting = require("media.painting")
local pictures = require("media.pictures")
local pieces = require("media.pieces")
local results = require("results")
local saving = require("media.saving")
local sounds = require("media.sounds")
local srt = require("media.srt")
local words = require("commands.words")
local workshops = require("media.workshop")

local ceil, floor, max, min = math.ceil, math.floor, math.max, math.min

--: Options = { workshop = workshops.Workshop, memory = memories.Memory, painter = painting.Painter, mixer = mixing.Mixer, finder = finding.PictureFinder }
--: Arguments = List(ffmpeg.OfFfmpeg)
-- One of two times that something is encoded. name: that of what the first tells the second
--: Pass = { number = Number, name = String }
-- A picture that is compared: number: of all from 0 on. name: of the file with what was painted. from, to: the pictures around it that are encoded to find out how good they have to be, and
-- at: which one of all these it is
--: Compared = { number = Number, name = String, from = Number, to = Number, at = Number }
-- pictures, sound, texts: FFmpeg's names of the encoders. rates: the samples per second that the sound's knows, or nil for any. muxer: FFmpeg's name of the format
--: Kind = { format = saving.FilmFormat, muxer = String, pictures = Optional(String), pixels = String, sound = String, rates = Optional(List(Number)), most_channels = Number, least_sound = Number, most_sound = Number, texts = Optional(String), more = List(String) }

local command = ffmpeg.itself
-- How much sound is mixed at once (seconds).
local PIECE = 5
-- How often it's tried to keep to a size, and what is aimed at of what is left (a share).
local TRIES, AIM = 5, 0.97
-- What each sound gets where only the size of all is given (bits per second), and at most this share of it.
local GOOD_SOUND, SOUND_SHARE = 128000, 0.25
-- Below this there's no picture any more (bits per second).
local LEAST_PICTURES = 2000
-- How many pictures are compared for a likeness, and how much is encoded around each to find out (seconds).
local COMPARED, AROUND = 8, 1
-- How much better it's encoded each time that the whole isn't as alike as these pieces were: half as many bits more, about.
local BETTER = 3
-- How many times as long as the film lasts one pass of encoding it can take.
local SLOWEST = 200
-- How many pictures there are at most between two that stand for themselves, where one can go to and cut (seconds).
local APART = 5
local OF_OPUS = { 8000, 12000, 16000, 24000, 48000 } --: is(OF_OPUS, List(Number))
local OF_MP3 = { 8000, 11025, 12000, 16000, 22050, 24000, 32000, 44100, 48000 } --: is(OF_MP3, List(Number))
local OF_AAC = { 7350, 8000, 11025, 12000, 16000, 22050, 24000, 32000, 44100, 48000, 64000, 88200, 96000 } --: is(OF_AAC, List(Number))

local KINDS = {
	{ muxer = "matroska", pictures = "ffv1", pixels = "gbrap16le", sound = "pcm_f32le", rates = nil, most_channels = 8, least_sound = 0, most_sound = 0, texts = "srt", more = {},
		format = { name = "FFV1 in Matroska", ending = "mkv", has_picture = true, has_opacity = true, most_sounds = 32, has_subtitles = true, has_chapters = true, has_cover = false, can_be_exact = true, can_be_smaller = false, picture_bits = 16, sample_bits = 32 } },
	{ muxer = "mp4", pictures = "libx264", pixels = "yuv420p", sound = "aac", rates = OF_AAC, most_channels = 8, least_sound = 16000, most_sound = 512000, texts = "mov_text", more = { "-movflags", "+faststart" },
		format = { name = "H.264 in MP4", ending = "mp4", has_picture = true, has_opacity = false, most_sounds = 32, has_subtitles = true, has_chapters = true, has_cover = true, can_be_exact = false, can_be_smaller = true, picture_bits = 8, sample_bits = 0 } },
	{ muxer = "webm", pictures = "libvpx-vp9", pixels = "yuv420p", sound = "libopus", rates = OF_OPUS, most_channels = 8, least_sound = 8000, most_sound = 512000, texts = "webvtt", more = {},
		format = { name = "VP9 in WebM", ending = "webm", has_picture = true, has_opacity = false, most_sounds = 32, has_subtitles = true, has_chapters = true, has_cover = false, can_be_exact = false, can_be_smaller = true, picture_bits = 8, sample_bits = 0 } },
	{ muxer = "wav", pictures = nil, pixels = "", sound = "pcm_f32le", rates = nil, most_channels = 8, least_sound = 0, most_sound = 0, texts = nil, more = {},
		format = { name = "WAV", ending = "wav", has_picture = false, has_opacity = false, most_sounds = 1, has_subtitles = false, has_chapters = false, has_cover = false, can_be_exact = true, can_be_smaller = false, picture_bits = 0, sample_bits = 32 } },
	{ muxer = "mp3", pictures = nil, pixels = "", sound = "libmp3lame", rates = OF_MP3, most_channels = 2, least_sound = 32000, most_sound = 320000, texts = nil, more = {},
		format = { name = "MP3", ending = "mp3", has_picture = false, has_opacity = false, most_sounds = 1, has_subtitles = false, has_chapters = true, has_cover = true, can_be_exact = false, can_be_smaller = true, picture_bits = 0, sample_bits = 0 } },
	{ muxer = "ogg", pictures = nil, pixels = "", sound = "libopus", rates = OF_OPUS, most_channels = 8, least_sound = 8000, most_sound = 512000, texts = nil, more = {},
		format = { name = "Opus", ending = "opus", has_picture = false, has_opacity = false, most_sounds = 1, has_subtitles = false, has_chapters = true, has_cover = false, can_be_exact = false, can_be_smaller = true, picture_bits = 0, sample_bits = 0 } },
	-- Its samples are whole numbers of 24 bits.
	{ muxer = "flac", pictures = nil, pixels = "", sound = "flac", rates = nil, most_channels = 8, least_sound = 0, most_sound = 0, texts = nil, more = { "-sample_fmt", "s32", "-bits_per_raw_sample", "24" },
		format = { name = "FLAC", ending = "flac", has_picture = false, has_opacity = false, most_sounds = 1, has_subtitles = false, has_chapters = false, has_cover = true, can_be_exact = true, can_be_smaller = false, picture_bits = 0, sample_bits = 24 } },
	{ muxer = "webp", pictures = "libwebp_anim", pixels = "bgra", sound = "", rates = nil, most_channels = 0, least_sound = 0, most_sound = 0, texts = nil, more = { "-loop", "0" },
		format = { name = "WebP that moves", ending = "webp", has_picture = true, has_opacity = true, most_sounds = 0, has_subtitles = false, has_chapters = false, has_cover = false, can_be_exact = true, can_be_smaller = true, picture_bits = 8, sample_bits = 0 } },
	-- It can have pixels that nothing is seen of, but none that something shows through.
	{ muxer = "gif", pictures = "gif", pixels = "bgra", sound = "", rates = nil, most_channels = 0, least_sound = 0, most_sound = 0, texts = nil, more = { "-loop", "0" },
		format = { name = "GIF that moves", ending = "gif", has_picture = true, has_opacity = false, most_sounds = 0, has_subtitles = false, has_chapters = false, has_cover = false, can_be_exact = false, can_be_smaller = true, picture_bits = 8, sample_bits = 0 } },
} --: is(KINDS, List(Kind))
-- For each encoder: the first number of `level` that is worse than all it has. 0 is the best. For x264 and VP9 it's what they call crf; for WebP, 100 less its quality; for GIF, 3 colors fewer each time
local WORST = { libx264 = 52, ["libvpx-vp9"] = 64, libwebp_anim = 101, gif = 85 } --: is(WORST, Map(String, Number))
-- What has red, green and blue, and is as good as one number says, whatever its size.
local PLAIN = { libwebp_anim = true, gif = true } --: is(PLAIN, Set(String))

-- Chapters in FFmpeg's own text format of what is said of a file.
local function escaped(text) return (text:gsub("[=;#\\\n]", "\\%0")) end
--: is_function(escaped, { String }, { String })
local function described(film)
	--: is(film, films.Film)
	local out = { ";FFMETADATA1" } --: is(out, List(String))
	for i, chapter in ipairs(film.chapters) do
		local following = film.chapters[i + 1]
		-- Its reader takes the end of a line after an escaped \ for an escaped one.
		local title = chapter.title:gsub("\\+$", "")
		out[#out + 1] = ("[CHAPTER]\nTIMEBASE=1/1000\nSTART=%d\nEND=%d\ntitle=%s"):format(floor(chapter.at_seconds * 1000 + 0.5), floor((following and following.at_seconds or film.seconds) * 1000 + 0.5), escaped(title))
	end
	return table.concat(out, "\n") .. "\n"
end
--: is_function(described, { films.Film }, { String })
-- What of it is there at the end, by lower-case names.
local function read_described(text)
	--: is(text, String)
	local out, before = {}, text:match("^(.-)\n%[") or text
	--: is(out, films.About)
	-- An escaped character can't be mistaken for the end of a line.
	local plain = before:gsub("\\(.)", function(one) return ("\1%d\2"):format(one:byte() or 0) end)
	for name, value in plain:gmatch("([^\n=]+)=([^\n]*)") do
		local function whole(of) return (of:gsub("\1(%d+)\2", function(code) return string.char(tonumber(code) or 32) end)) end
		--: is_function(whole, { String }, { String })
		out[whole(name):lower()] = whole(value)
	end
	return out
end
--: is_function(read_described, { String }, { films.About })

return function(options)
	--: is(options, Options)
	local workshop, memory = options.workshop, options.memory
	local tools, formats = workshop.tools, {}
	--: is(formats, List(saving.FilmFormat))
	for i, kind in ipairs(KINDS) do formats[i] = kind.format end

	local function problem_of(how, kind, rate)
		--: is(how, saving.FilmToSave)
		--: is(kind, Optional(Kind))
		--: is(rate, Number)
		local film, problem = how.film, saving.problem_of_film(how, formats)
		if problem or not kind then return problem or "FFmpeg doesn't write this here" end
		if #film.sounds > 0 then
			local rates, is_known = kind.rates, rate % 1 == 0
			if rates then
				is_known = false
				for _, one in ipairs(rates) do if one == rate then is_known = true end end
			end
			if not is_known then return ("%s can't have %g samples per second"):format(kind.format.name, rate) end
			for i = 1, min(#film.sounds, kind.format.most_sounds) do
				local track = film.sounds[i]
				if track and (how.channels or sounds.channels_of(track.sound)) > kind.most_channels then return ("%s can't have more than %d channels"):format(kind.format.name, kind.most_channels) end
			end
		end
		local picture = film.picture
		if kind.pictures == "gif" and (how.pictures_per_second or film.pictures_per_second or 0) > 50 then return "programs show GIFs with more than 50 pictures a second slower than they should" end
		if picture and kind.pictures and not pictures.frame_of(picture) then return "the picture has no edges" end
		return nil
	end
	--: is_function(problem_of, { saving.FilmToSave, Optional(Kind), Number }, { Optional(String) })

	local function save(how, told)
		--: is(how, saving.FilmToSave)
		--: is(told, results.Told(results.WithLosses(files.File)))
		local film, found, rate = how.film, nil, how.samples_per_second or 48000
		--: is(found, Optional(Kind))
		for _, one in ipairs(KINDS) do if one.format.name == how.format.name then found = one end end
		local problem = problem_of(how, found, rate)
		if problem or not found then return results.later(tools, told, results.failed(problem or "")) end
		local kind = found
		local format, quality, losses, progress = kind.format, how.quality, saving.losses_of_film(how), results.steps_with_progress()
		local is_rounded = false
		local is_exact = quality.is == "exact" or quality.is == "alike" and not format.can_be_smaller
		local picture = kind.pictures and film.picture or nil
		local count_of_sounds = min(#film.sounds, format.most_sounds)
		if kind.muxer == "mp4" then
			local is_titled = false
			for _, track in ipairs(film.sounds) do if track.title then is_titled = true end end
			for _, texts in ipairs(film.subtitles) do if texts.title then is_titled = true end end
			if is_titled then losses[#losses + 1] = { what = "the titles of its sounds and subtitles", why = "FFmpeg doesn't write them into MP4" } end
		end
		if format.has_chapters then
			for _, chapter in ipairs(film.chapters) do if chapter.title:sub(-1) == "\\" then losses[#losses + 1] = { what = "the \\ at the end of the chapter " .. chapter.title, why = "FFmpeg can't read that" } end end
		end
		local picture_rate = how.pictures_per_second or film.pictures_per_second or 1
		if kind.pictures == "gif" and 100 % picture_rate ~= 0 then losses[#losses + 1] = { what = "when exactly each picture is seen", why = "GIF counts hundredths of a second" } end
		local total_pictures = max(1, ceil(film.seconds * picture_rate - 1e-6))

		progress.now(workshops.work(workshops.for_longer(workshop, film.seconds * SLOWEST), {}, function(bench)
			--: is(bench, workshops.Bench(files.File))
			local track_files, text_files, cover_file, about_file = {}, {}, nil, bench.name("txt")
			--: is(track_files, List(String))
			--: is(text_files, List(String))
			--: is(cover_file, Optional(String))

			local function finish(name)
				--: is(name, String)
				-- What is really in it says what was lost.
				bench.run(command.call({ command.hide_banner(), command.loglevel("error"), command.i(name), command.raw("-map_metadata"), command.raw(kind.muxer == "ogg" and "0:s:0" or "0"), command.f("ffmetadata"), command.raw("pipe:1") }), nil, function(output)
					local kept = read_described(output)
					for one, value in pairs(film.about) do if kept[one:lower()] ~= value then losses[#losses + 1] = { what = one, why = "it can't be written into " .. format.name .. (kept[one:lower()] and " as it is" or "") } end end
					bench.find(name, function(file)
						bench.steps.now(pieces.copy(file, how.to, bench.tell))
					end)
				end)
			end
			--: is_function(finish, { String }, {})

			-- level: see WORST. bits: per second. filters: what is done to the pictures before, or ""
			local function encoded_with(bits, level, filters)
				--: is(bits, Optional(Number))
				--: is(level, Optional(Number))
				--: is(filters, String)
				local list = {} --: is(list, List(String))
				local function add(...) for _, one in ipairs({ ... }) do list[#list + 1] = one end end
				--: is_function(add, { Rest(String) }, {})
				if kind.pictures == "gif" then
					local colors = ("split[a][b];[a]palettegen=max_colors=%d:reserve_transparent=0[c];[b][c]paletteuse"):format(256 - 3 * (level or 0))
					add("-filter:v:0", filters == "" and colors or filters .. "," .. colors)
					return list
				end
				if filters ~= "" then add("-filter:v:0", filters) end
				if kind.pictures == "libwebp_anim" then
					add("-quality:v:0", ("%d"):format(100 - (level or 0)), "-pix_fmt:v:0", "yuva420p")
					return list
				end
				add("-g", ("%d"):format(max(1, floor(APART * picture_rate + 0.5))))
				if bits then add("-b:v:0", ("%d"):format(bits)) end
				if level then
					add("-crf:v:0", ("%d"):format(level))
					-- Otherwise it's only the best that there can be within its usual number of bits.
					if kind.pictures == "libvpx-vp9" then add("-b:v:0", "0") end
				end
				if kind.pictures == "libvpx-vp9" then add("-row-mt", "1", "-cpu-used", "2") end
				return list
			end
			--: is_function(encoded_with, { Optional(Number), Optional(Number), String }, { List(String) })
			local lossless = { "-pix_fmt:v:0", kind.pixels } --: is(lossless, List(String))
			if kind.pictures == "libwebp_anim" then for _, one in ipairs({ "-lossless:v:0", "1", "-quality:v:0", "100" }) do lossless[#lossless + 1] = one end end

			-- Puts everything into one file. source: arguments for the pictures' input, or nil. encoding: of encoded_with; nil: nothing is lost. sound_bits: nil: as it is
			local function arguments(source, encoding, sound_bits, pass, name)
				--: is(source, Optional(Arguments))
				--: is(encoding, Optional(List(String)))
				--: is(sound_bits, Optional(Number))
				--: is(pass, Optional(Pass))
				--: is(name, String)
				local list, maps, inputs = { command.hide_banner(), command.loglevel("error") }, {}, 0
				--: is(list, Arguments)
				--: is(maps, Arguments)
				local function add(...) for _, one in ipairs({ ... }) do list[#list + 1] = command.raw(one) end end
				--: is_function(add, { Rest(String) }, {})
				local function map(...) for _, one in ipairs({ ... }) do maps[#maps + 1] = command.raw(one) end end
				--: is_function(map, { Rest(String) }, {})
				if source then
					for _, one in ipairs(source) do list[#list + 1] = one end
					inputs = 1
					map("-map", "0:v:0", "-c:v:0", kind.pictures or "")
					for _, one in ipairs(encoding or lossless) do map(one) end
					map("-threads", "4")
					if pass then map("-pass", ("%d"):format(pass.number), "-passlogfile", pass.name) end
				end
				if pass and pass.number == 1 then
					for _, one in ipairs(maps) do list[#list + 1] = one end
					add("-f", "null", "-")
					return command.call(list)
				end
				for i, own in ipairs(track_files) do
					local track = film.sounds[i]
					if track then
						local channels = how.channels or sounds.channels_of(track.sound)
						add("-f", "f32le", "-ar", ("%d"):format(rate), "-ch_layout", ("%dc"):format(channels), "-i", own)
						map("-map", ("%d:a:0"):format(inputs), ("-c:a:%d"):format(i - 1), kind.sound, ("-metadata:s:a:%d"):format(i - 1), "language=" .. (track.language or "und"), ("-metadata:s:a:%d"):format(i - 1), "title=" .. (track.title or ""))
						if sound_bits then map(("-b:a:%d"):format(i - 1), ("%d"):format(sound_bits)) end
						inputs = inputs + 1
					end
				end
				for i, own in ipairs(text_files) do
					local texts = film.subtitles[i]
					if texts then
						add("-f", "srt", "-i", own)
						map("-map", ("%d:s:0"):format(inputs), ("-c:s:%d"):format(i - 1), kind.texts or "", ("-metadata:s:s:%d"):format(i - 1), "language=" .. (texts.language or "und"), ("-metadata:s:s:%d"):format(i - 1), "title=" .. (texts.title or ""))
						inputs = inputs + 1
					end
				end
				if cover_file then
					local at = source and 1 or 0
					add("-i", cover_file)
					map("-map", ("%d:v:0"):format(inputs), ("-c:v:%d"):format(at), "copy", ("-disposition:v:%d"):format(at), "attached_pic")
					inputs = inputs + 1
				end
				add("-f", "ffmetadata", "-i", about_file)
				for one, value in pairs(film.about) do map("-metadata", one .. "=" .. value) end
				map("-map_metadata", ("%d"):format(inputs), "-map_chapters", format.has_chapters and ("%d"):format(inputs) or "-1")
				for _, one in ipairs(maps) do list[#list + 1] = one end
				for _, one in ipairs(kind.more) do add(one) end
				add("-fflags", "+bitexact", "-f", kind.muxer, name)
				return command.call(list)
			end
			--: is_function(arguments, { Optional(Arguments), Optional(List(String)), Optional(Number), Optional(Pass), String }, { words.Call })

			local function sound_within(bits) return floor(max(kind.least_sound, min(kind.most_sound, bits))) end
			--: is_function(sound_within, { Number }, { Number })

			local function encode_smaller(master)
				--: is(master, Optional(String))
				local source = nil --: is(source, Optional(Arguments))
				if master then source = { command.i(master) } end
				local picture_bits, sound_bits, tries = 0, 0, 0
				if quality.is == "bits per second" then picture_bits, sound_bits = floor(quality.pictures), sound_within(quality.each_sound)
				elseif quality.is == "at most" then
					local all = quality.bytes * 8 / film.seconds * AIM
					sound_bits = sound_within(source and min(GOOD_SOUND, all * SOUND_SHARE / max(1, count_of_sounds)) or all / max(1, count_of_sounds))
					picture_bits = floor(all - sound_bits * count_of_sounds)
				else return bench.tell(results.failed(format.name .. " can't be exact")) end
				local function try()
					tries = tries + 1
					if source and picture_bits < LEAST_PICTURES then return bench.tell(results.failed("it can't be made as small as this")) end
					local name = bench.name(format.ending)
					local function look()
						if quality.is ~= "at most" then return finish(name) end
						local most = quality.bytes
						bench.find(name, function(file)
							local size = file.size_bytes or 0
							if size <= most then return finish(name) end
							-- What was too much is left out of the pictures, or of the sound if there are none, and a little more each time.
							local over = (size - most) * 8 / film.seconds + most * 8 / film.seconds * 0.01 * tries
							if tries >= TRIES or not source and sound_bits <= kind.least_sound then return bench.tell(results.failed("it can't be made as small as this")) end
							if source then picture_bits = floor(picture_bits - over) else sound_bits = sound_within(sound_bits - over) end
							try()
						end)
					end
					--: is_function(look, {}, {})
					if not source then return bench.run(arguments(nil, nil, sound_bits, nil, name), nil, look) end
					local log, encoding = bench.name("log"), encoded_with(picture_bits, nil, "")
					bench.run(arguments(source, encoding, sound_bits, { number = 1, name = log }, name), nil, function()
						bench.run(arguments(source, encoding, sound_bits, { number = 2, name = log }, name), nil, look)
					end)
				end
				--: is_function(try, {}, {})
				try()
			end
			--: is_function(encode_smaller, { Optional(String) }, {})

			-- The best of a PLAIN one that has no more bytes than this.
			local function encode_within(master, most)
				--: is(master, String)
				--: is(most, Number)
				local fits = nil --: is(fits, Optional(String))
				-- better: a level that is too large. worse: one that fits, or that there isn't
				local function search(better, worse)
					--: is(better, Number)
					--: is(worse, Number)
					if worse - better <= 1 then
						local found_one = fits
						if not found_one then return bench.tell(results.failed("it can't be made as small as this")) end
						return finish(found_one)
					end
					local level, name = floor((better + worse) / 2), bench.name(format.ending)
					bench.run(arguments({ command.i(master) }, encoded_with(nil, level, ""), nil, nil, name), nil, function()
						bench.find(name, function(file)
							if (file.size_bytes or math.huge) > most then return search(level, worse) end
							fits = name
							search(better, level)
						end)
					end)
				end
				--: is_function(search, { Number, Number }, {})
				search(-1, WORST[kind.pictures or ""] or 0)
			end
			--: is_function(encode_within, { String, Number }, {})

			-- The smallest whose compared pictures are at least so alike to what was painted.
			local function encode_alike(master, wanted, width, height, compared)
				--: is(master, String)
				--: is(wanted, Number)
				--: is(width, Number)
				--: is(height, Number)
				--: is(compared, List(Compared))
				local size, sound_bits = width * height * 8, sound_within(GOOD_SOUND)
				-- next_: whether all are alike enough. in_whole: whether it's the whole film
				local function judge(name, in_whole, next_)
					--: is(name, String)
					--: is(in_whole, Boolean)
					--: is(next_, Function({ Boolean }, {}))
					local chosen, raw = {}, bench.name("raw")
					--: is(chosen, List(String))
					for i, one in ipairs(compared) do chosen[i] = ("eq(n,%d)"):format(in_whole and one.number or one.at) end
					bench.run(command.call({ command.hide_banner(), command.loglevel("error"), command.i(name), command.raw("-map"), command.raw("0:v:0"),
						-- An encoder can make one long picture of several that are the same.
						command.vf(("fps=%.9g:start_time=0:round=near,select='%s',scale=%sflags=bicubic+accurate_rnd+full_chroma_int,format=%s,crop=%d:%d:0:0:exact=1"):format(picture_rate, table.concat(chosen, "+"),
							PLAIN[kind.pictures or ""] and "" or "in_color_matrix=bt709:in_range=tv:", format.has_opacity and "gbrap16le" or "gbrp16le", width, height)),
						command.raw("-fps_mode"), command.raw("passthrough"), command.f("rawvideo"), command.pix_fmt("rgba64le", nil), command.raw(raw) }), nil, function()
						bench.find(raw, function(file)
							local function go_on(i)
								--: is(i, Number)
								local one = compared[i]
								if not one then return next_(true) end
								bench.steps.now(file.read_part({ from_byte = (i - 1) * size, count_bytes = size }, function(part)
									if part.is ~= "done" then return bench.tell(part) end
									bench.find(one.name, function(painted) bench.steps.now(painted.read(function(before)
										if before.is ~= "done" then return bench.tell(before) end
										local frame = { left_px = 0, top_px = 0, width_px = width, height_px = height } --: is(frame, images.Frame)
										local first, second = images.of_text(memory, frame, before.value), images.of_text(memory, frame, part.value)
										if not first or not second then return bench.tell(results.failed("FFmpeg saved another film")) end
										bench.steps.now(options.finder.measure_similarity({ one = first, other = second }, function(similarity)
											if similarity.is ~= "done" then return bench.tell(similarity) end
											if similarity.value < wanted then return next_(false) end
											go_on(i + 1)
										end))
									end)) end)
								end))
							end
							--: is_function(go_on, { Number }, {})
							go_on(1)
						end)
					end)
				end
				--: is_function(judge, { String, Boolean, Function({ Boolean }, {}) }, {})

				local function encode_whole(crf)
					--: is(crf, Number)
					local name = bench.name(format.ending)
					bench.run(arguments({ command.i(master) }, encoded_with(nil, crf, ""), sound_bits, nil, name), nil, function()
						judge(name, true, function(is_enough)
							if is_enough then return finish(name) end
							if crf == 0 then return bench.tell(results.failed(format.name .. " can't be as alike as this")) end
							encode_whole(max(0, crf - BETTER))
						end)
					end)
				end
				--: is_function(encode_whole, { Number }, {})
				local around = {} --: is(around, List(String))
				for i, one in ipairs(compared) do around[i] = ("between(n,%d,%d)"):format(one.from, one.to) end
				-- best: one that is good enough. worst: one that isn't
				local function search(best, worst)
					--: is(best, Number)
					--: is(worst, Number)
					if worst - best <= 1 then return encode_whole(best) end
					local crf, name = floor((best + worst) / 2), bench.name(format.ending)
					local list = { command.hide_banner(), command.loglevel("error"), command.i(master), command.raw("-r"), command.raw(("%.9g"):format(picture_rate)),
						command.c(kind.pictures or "", "v") } --: is(list, Arguments)
					for _, one in ipairs(encoded_with(nil, crf, ("select='%s',setpts=N/(%.9g*TB)"):format(table.concat(around, "+"), picture_rate))) do list[#list + 1] = command.raw(one) end
					for _, one in ipairs({ command.raw("-threads"), command.raw("4"), command.f(kind.muxer), command.raw(name) }) do list[#list + 1] = one end
					bench.run(command.call(list), nil, function()
						judge(name, false, function(is_enough) if is_enough then search(crf, worst) else search(best, crf) end end)
					end)
				end
				--: is_function(search, { Number, Number }, {})
				search(0, WORST[kind.pictures or ""] or 0)
			end
			--: is_function(encode_alike, { String, Number, Number, Number, List(Compared) }, {})

			local function paint_all(shown)
				--: is(shown, pictures.Picture)
				local own = painting.source({ tools = tools, memory = memory, painter = options.painter }, shown, 1, film.seconds)
				if not own then return bench.tell(results.failed("the picture has no edges")) end
				local number, is_clear, width, height = 0, false, own.width_px, own.height_px
				if width < 1 or height < 1 then return bench.tell(results.failed("the picture is empty")) end
				local is_coarse, is_fine = format.picture_bits <= 8 and PLAIN[kind.pictures or ""] ~= nil, false
				local source = { command.f("rawvideo"), command.pix_fmt(is_coarse and "rgba" or "rgba64le", nil), command.s(("%dx%d"):format(width, height), nil), command.raw("-framerate"), command.raw(("%.9g"):format(picture_rate)), command.i("pipe:0") } --: is(source, Arguments)
				local call, name = nil, ""
				--: is(call, Optional(words.Call))
				-- Those that are compared, by their numbers.
				local compared, by_number, half = {}, {}, floor(picture_rate * AROUND / 2)
				--: is(compared, List(Compared))
				--: is(by_number, Map(Number, Compared))
				local is_alike = quality.is == "alike" and not is_exact
				if is_alike then
					local before, count = 0, min(COMPARED, total_pictures)
					for i = 1, count do
						local own, last = floor((i - 0.5) * total_pictures / count), compared[i - 1]
						local from, to = max(last and last.to + 1 or 0, own - half), min(total_pictures - 1, own + half)
						local one = { number = own, name = bench.name("raw"), from = from, to = to, at = before + own - from } --: is(one, Compared)
						before = before + to - from + 1
						compared[i], by_number[own] = one, one
					end
				end
				if is_exact then
					name = bench.name(format.ending)
					call = arguments(source, nil, nil, nil, name)
				else
					name = bench.name("mkv")
					-- Two pixels share their color here, so there have to be two.
					local wide, high = width + width % 2, height + height % 2
					if kind.pictures == "libx264" and (wide > width or high > height) then losses[#losses + 1] = { what = ("its size: it has %d x %d pixels now, the last of them black"):format(wide, high), why = format.name .. " only has even sizes" }
					else wide, high = width, height end
					local list = { command.hide_banner(), command.loglevel("error") } --: is(list, Arguments)
					for _, one in ipairs(source) do list[#list + 1] = one end
					local change = is_coarse and "format=bgra" or ("format=gbrp16le,pad=%d:%d,scale=out_color_matrix=bt709:out_range=tv:flags=bicubic+accurate_rnd+full_chroma_int,format=%s,setparams=range=tv:color_primaries=bt709:color_trc=iec61966-2-1:colorspace=bt709"):format(wide, high, kind.pixels)
					for _, one in ipairs({ command.vf(change), command.c("ffv1", "v"), command.f("matroska"), command.raw(name) }) do list[#list + 1] = one end
					call = command.call(list)
				end
				if not call then return end
				bench.feed(call, function(give)
					if number >= total_pictures then return give(nil) end
					bench.steps.now(own.read(min((number + 0.5) / picture_rate, film.seconds), function(result)
						if result.is ~= "done" then return bench.tell(result) end
						local image = result.value
						if not format.has_opacity then
							local black = images.on_black(memory, image)
							if black ~= image then is_clear, image = true, black end
						end
						if is_coarse and is_exact and not is_fine then
							for i = 0, width * height * 4 - 1 do if image.values:get(i) % 257 ~= 0 then is_fine = true end end
						end
						local content, kept = is_coarse and images.text_of_8_bits(memory, image) or images.text(image), by_number[number]
						number = number + 1
						progress.tell_progress({ done = number, total = total_pictures, unit = "pictures" })
						if kept then return bench.add(kept.name, images.text(image), function() give(content) end) end
						give(content)
					end))
				end, function()
					if is_clear then losses[#losses + 1] = { what = "what could be seen through its pictures", why = format.name .. " has no opacity here. There's black behind them now" } end
					if is_fine then losses[#losses + 1] = { what = "steps of its colors that are finer than 8 bits", why = format.name .. " has no more" } end
					if is_exact then finish(name)
					elseif PLAIN[kind.pictures or ""] and quality.is == "at most" then encode_within(name, quality.bytes)
					elseif PLAIN[kind.pictures or ""] and quality.is == "bits per second" then encode_within(name, quality.pictures * film.seconds / 8)
					elseif quality.is == "alike" then encode_alike(name, quality.similarity, width, height, compared) else encode_smaller(name) end
				end)
			end
			--: is_function(paint_all, { pictures.Picture }, {})

			local function encode()
				if picture then return paint_all(picture) end
				if not is_exact then return encode_smaller(nil) end
				local name = bench.name(format.ending)
				bench.run(arguments(nil, nil, nil, nil, name), nil, function() finish(name) end)
			end
			--: is_function(encode, {}, {})

			local function describe()
				bench.add(about_file, described(film), encode)
			end
			--: is_function(describe, {}, {})

			local function add_cover()
				local cover = film.cover
				if not cover or not format.has_cover then return describe() end
				local own = painting.source({ tools = tools, memory = memory, painter = options.painter }, cover, 1, nil)
				if not own then return bench.tell(results.failed("the cover has no edges")) end
				bench.steps.now(own.read(0, function(result)
					if result.is ~= "done" then return bench.tell(result) end
					local name = bench.name("png")
					bench.run(command.call({ command.hide_banner(), command.loglevel("error"), command.f("rawvideo"), command.pix_fmt("rgba", nil), command.s(("%dx%d"):format(own.width_px, own.height_px), nil), command.i("pipe:0"), command.c("png", "v"), command.f("image2"), command.raw("-update"), command.raw("1"),
						command.raw(name) }), images.text_of_8_bits(memory, result.value), function()
						cover_file = name
						describe()
					end)
				end))
			end
			--: is_function(add_cover, {}, {})

			local function add_texts()
				local texts = film.subtitles[#text_files + 1]
				if not texts or not format.has_subtitles then return add_cover() end
				bench.steps.now(films.lines_between(tools, texts.texts, 0, film.seconds, function(lines)
					if lines.is ~= "done" then return bench.tell(lines) end
					local name, inside = bench.name("srt"), {}
					--: is(inside, List(films.Line))
					-- A line that goes on after the film would make it longer.
					for i, line in ipairs(lines.value) do
						local following = lines.value[i + 1]
						local at = max(0, line.at_seconds)
						local ends = min(film.seconds, line.seconds and line.at_seconds + line.seconds or following and following.at_seconds or film.seconds)
						inside[#inside + 1] = { at_seconds = at, seconds = ends - at, text = line.text }
					end
					bench.add(name, srt.write(inside), function()
						text_files[#text_files + 1] = name
						add_texts()
					end)
				end))
			end
			--: is_function(add_texts, {}, {})

			local function add_sounds()
				local track = #track_files < count_of_sounds and film.sounds[#track_files + 1] or nil
				if not track then return add_texts() end
				local channels, total, at, name = how.channels or sounds.channels_of(track.sound), floor(film.seconds * rate + 0.5), 0, bench.name("raw")
				local before = #track_files * film.seconds
				bench.steps.now(pieces.write(pieces.in_folder({ folder = bench.folder, name = name }), { size_bytes = total * channels * 4 }, function(give)
					if at >= total then return give(nil, nil) end
					local count = min(total - at, PIECE * rate)
					bench.steps.now(mixing.mix({ tools = tools, memory = memory, mixer = options.mixer }, { sound = track.sound, samples_per_second = rate, channels = channels, first = at, count = count }, function(result)
						if result.is ~= "done" then return give(nil, result) end
						at = at + count
						if format.sample_bits == 24 and not is_rounded then
							local values = result.value.values
							for i = 0, count * channels - 1 do
								local value = values:get(i) * 2 ^ 23
								if value % 1 ~= 0 or value < -2 ^ 23 or value >= 2 ^ 23 then is_rounded = true end
							end
							if is_rounded then losses[#losses + 1] = { what = "what is finer than 24 bits, or louder than 1", why = format.name .. " only has that" } end
						end
						if not picture then progress.tell_progress({ done = before + at / rate, total = film.seconds * count_of_sounds, unit = "seconds" }) end
						give(result.value.values:bytes():text(0, count * channels * 4), nil)
					end))
				end, function(written)
					if written.is ~= "done" then return bench.tell(written) end
					track_files[#track_files + 1] = name
					add_sounds()
				end))
			end
			--: is_function(add_sounds, {}, {})
			add_sounds()
		end, function(result)
			--: is(result, results.Result(files.File))
			if result.is ~= "done" then return told(result) end
			told(results.with_losses(result.value, losses))
		end))
		return progress.running
	end
	--: is_function(save, { saving.FilmToSave, results.Told(results.WithLosses(files.File)) }, { results.Running })

	return { name = "FFmpeg", formats = formats, save = save }
end
