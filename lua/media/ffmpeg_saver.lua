-- Saves films and sounds with FFmpeg.
--
--   ffmpeg_saver({ workshop, memory, painter, mixer }) -> a FilmSaver (media.saving). workshop: media.workshop's, with the program `ffmpeg`. painter, mixer: what makes the pictures and samples
--   Sounds are mixed first, then pictures are painted, one at a time, while FFmpeg takes them. To keep to a size, all is encoded twice, and again if that wasn't enough; until then the
--   pictures are in a file that loses nothing, which needs its room
local ffmpeg = require("commands.made.ffmpeg")
local films = require("media.films")
local folders = require("folders.folder")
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

--: Options = { workshop = workshops.Workshop, memory = memories.Memory, painter = painting.Painter, mixer = mixing.Mixer }
--: Arguments = List(ffmpeg.OfFfmpeg)
-- One of two times that something is encoded. name: that of what the first tells the second
--: Pass = { number = Number, name = String }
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
-- How many pictures there are at most between two that stand for themselves, where one can go to and cut (seconds).
local APART = 5
local OF_OPUS = { 8000, 12000, 16000, 24000, 48000 } --: is(OF_OPUS, List(Number))
local OF_MP3 = { 8000, 11025, 12000, 16000, 22050, 24000, 32000, 44100, 48000 } --: is(OF_MP3, List(Number))
local OF_AAC = { 7350, 8000, 11025, 12000, 16000, 22050, 24000, 32000, 44100, 48000, 64000, 88200, 96000 } --: is(OF_AAC, List(Number))

local KINDS = {
	{ muxer = "matroska", pictures = "ffv1", pixels = "gbrap16le", sound = "pcm_f32le", rates = nil, most_channels = 8, least_sound = 0, most_sound = 0, texts = "srt", more = {},
		format = { name = "FFV1 in Matroska", ending = "mkv", has_picture = true, has_opacity = true, most_sounds = 32, has_subtitles = true, has_chapters = true, has_cover = false, can_be_exact = true, can_be_smaller = false } },
	{ muxer = "mp4", pictures = "libx264", pixels = "yuv420p", sound = "aac", rates = OF_AAC, most_channels = 8, least_sound = 16000, most_sound = 512000, texts = "mov_text", more = { "-movflags", "+faststart" },
		format = { name = "H.264 in MP4", ending = "mp4", has_picture = true, has_opacity = false, most_sounds = 32, has_subtitles = true, has_chapters = true, has_cover = true, can_be_exact = false, can_be_smaller = true } },
	{ muxer = "webm", pictures = "libvpx-vp9", pixels = "yuv420p", sound = "libopus", rates = OF_OPUS, most_channels = 8, least_sound = 8000, most_sound = 512000, texts = "webvtt", more = {},
		format = { name = "VP9 in WebM", ending = "webm", has_picture = true, has_opacity = false, most_sounds = 32, has_subtitles = true, has_chapters = true, has_cover = false, can_be_exact = false, can_be_smaller = true } },
	{ muxer = "wav", pictures = nil, pixels = "", sound = "pcm_f32le", rates = nil, most_channels = 8, least_sound = 0, most_sound = 0, texts = nil, more = {},
		format = { name = "WAV", ending = "wav", has_picture = false, has_opacity = false, most_sounds = 1, has_subtitles = false, has_chapters = false, has_cover = false, can_be_exact = true, can_be_smaller = false } },
	{ muxer = "mp3", pictures = nil, pixels = "", sound = "libmp3lame", rates = OF_MP3, most_channels = 2, least_sound = 32000, most_sound = 320000, texts = nil, more = {},
		format = { name = "MP3", ending = "mp3", has_picture = false, has_opacity = false, most_sounds = 1, has_subtitles = false, has_chapters = true, has_cover = true, can_be_exact = false, can_be_smaller = true } },
	{ muxer = "ogg", pictures = nil, pixels = "", sound = "libopus", rates = OF_OPUS, most_channels = 8, least_sound = 8000, most_sound = 512000, texts = nil, more = {},
		format = { name = "Opus", ending = "opus", has_picture = false, has_opacity = false, most_sounds = 1, has_subtitles = false, has_chapters = true, has_cover = false, can_be_exact = false, can_be_smaller = true } },
} --: is(KINDS, List(Kind))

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

	local function problem_of(film, how, kind, rate)
		--: is(film, films.Film)
		--: is(how, saving.HowFilm)
		--: is(kind, Optional(Kind))
		--: is(rate, Number)
		local problem = saving.problem_of_film(film, how, formats)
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
		if picture and kind.pictures and not pictures.frame_of(picture) then return "the picture has no edges" end
		return nil
	end
	--: is_function(problem_of, { films.Film, saving.HowFilm, Optional(Kind), Number }, { Optional(String) })

	local function save(film, how, place, told)
		--: is(film, films.Film)
		--: is(how, saving.HowFilm)
		--: is(place, folders.NewPlace)
		--: is(told, results.Told(results.WithLosses(folders.File)))
		local found, rate = nil, how.samples_per_second or 48000
		--: is(found, Optional(Kind))
		for _, one in ipairs(KINDS) do if one.format.name == how.format.name then found = one end end
		local problem = problem_of(film, how, found, rate)
		if problem or not found then return results.later(tools, told, results.failed(problem or "")) end
		local kind = found
		local format, quality, losses, progress = kind.format, how.quality, saving.losses_of_film(film, how), results.steps_with_progress()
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
		local total_pictures = max(1, ceil(film.seconds * picture_rate - 1e-6))

		progress.now(workshops.work(workshop, {}, function(bench)
			--: is(bench, workshops.Bench(folders.File))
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
						bench.steps.now(folders.copy_file(file, place, function(copied)
							if copied.is ~= "done" then return bench.tell(copied) end
							bench.tell(results.done(copied.value.value))
						end))
					end)
				end)
			end
			--: is_function(finish, { String }, {})

			-- Puts everything into one file. source: arguments for the pictures' input, or nil. bits: nil: as they are
			local function arguments(source, picture_bits, sound_bits, pass, name)
				--: is(source, Optional(Arguments))
				--: is(picture_bits, Optional(Number))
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
					if picture_bits then
						map("-b:v:0", ("%d"):format(picture_bits), "-g", ("%d"):format(max(1, floor(APART * picture_rate + 0.5))))
						if kind.pictures == "libvpx-vp9" then map("-row-mt", "1", "-cpu-used", "2") end
					else map("-pix_fmt:v:0", kind.pixels) end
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
			--: is_function(arguments, { Optional(Arguments), Optional(Number), Optional(Number), Optional(Pass), String }, { words.Call })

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
							if file.size_bytes <= most then return finish(name) end
							-- What was too much is left out of the pictures, or of the sound if there are none, and a little more each time.
							local over = (file.size_bytes - most) * 8 / film.seconds + most * 8 / film.seconds * 0.01 * tries
							if tries >= TRIES or not source and sound_bits <= kind.least_sound then return bench.tell(results.failed("it can't be made as small as this")) end
							if source then picture_bits = floor(picture_bits - over) else sound_bits = sound_within(sound_bits - over) end
							try()
						end)
					end
					--: is_function(look, {}, {})
					if not source then return bench.run(arguments(nil, nil, sound_bits, nil, name), nil, look) end
					local log = bench.name("log")
					bench.run(arguments(source, picture_bits, sound_bits, { number = 1, name = log }, name), nil, function()
						bench.run(arguments(source, picture_bits, sound_bits, { number = 2, name = log }, name), nil, look)
					end)
				end
				--: is_function(try, {}, {})
				try()
			end
			--: is_function(encode_smaller, { Optional(String) }, {})

			local function paint_all(shown)
				--: is(shown, pictures.Picture)
				local own = painting.source({ tools = tools, memory = memory, painter = options.painter }, shown, 1, film.seconds)
				if not own then return bench.tell(results.failed("the picture has no edges")) end
				local number, is_clear, width, height = 0, false, own.width_px, own.height_px
				if width < 1 or height < 1 then return bench.tell(results.failed("the picture is empty")) end
				local source = { command.f("rawvideo"), command.pix_fmt("rgba64le", nil), command.s(("%dx%d"):format(width, height), nil), command.raw("-framerate"), command.raw(("%.9g"):format(picture_rate)), command.i("pipe:0") } --: is(source, Arguments)
				local call, name = nil, ""
				--: is(call, Optional(words.Call))
				if quality.is == "exact" then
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
					for _, one in ipairs({ command.vf(("format=gbrp16le,pad=%d:%d,scale=out_color_matrix=bt709:out_range=tv:flags=bicubic+accurate_rnd+full_chroma_int,format=%s,setparams=range=tv:color_primaries=bt709:color_trc=iec61966-2-1:colorspace=bt709"):format(wide, high, kind.pixels)),
						command.c("ffv1", "v"), command.f("matroska"), command.raw(name) }) do list[#list + 1] = one end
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
						number = number + 1
						progress.tell_progress({ done = number, total = total_pictures, unit = "pictures" })
						give(images.text(image))
					end))
				end, function()
					if is_clear then losses[#losses + 1] = { what = "what could be seen through its pictures", why = format.name .. " has no opacity here. There's black behind them now" } end
					if quality.is == "exact" then finish(name) else encode_smaller(name) end
				end)
			end
			--: is_function(paint_all, { pictures.Picture }, {})

			local function encode()
				if picture then return paint_all(picture) end
				if quality.is ~= "exact" then return encode_smaller(nil) end
				local name = bench.name(format.ending)
				bench.run(arguments(nil, nil, nil, nil, name), nil, function() finish(name) end)
			end
			--: is_function(encode, {}, {})

			local function describe()
				bench.steps.now(bench.folder.add_file({ name = about_file, content = described(film) }, function(added)
					if added.is ~= "done" then return bench.tell(added) end
					encode()
				end))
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
					bench.steps.now(bench.folder.add_file({ name = name, content = srt.write(inside) }, function(added)
						if added.is ~= "done" then return bench.tell(added) end
						text_files[#text_files + 1] = name
						add_texts()
					end))
				end))
			end
			--: is_function(add_texts, {}, {})

			local function add_sounds()
				local track = #track_files < count_of_sounds and film.sounds[#track_files + 1] or nil
				if not track then return add_texts() end
				local channels, total, at, name = how.channels or sounds.channels_of(track.sound), floor(film.seconds * rate + 0.5), 0, bench.name("raw")
				local before = #track_files * film.seconds
				bench.steps.now(pieces.write({ folder = bench.folder, name = name }, function(give)
					if at >= total then return give(nil, nil) end
					local count = min(total - at, PIECE * rate)
					bench.steps.now(mixing.mix({ tools = tools, memory = memory, mixer = options.mixer }, { sound = track.sound, samples_per_second = rate, channels = channels, first = at, count = count }, function(result)
						if result.is ~= "done" then return give(nil, result) end
						at = at + count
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
			--: is(result, results.Result(folders.File))
			if result.is ~= "done" then return told(result) end
			told(results.with_losses(result.value, losses))
		end))
		return progress.running
	end
	--: is_function(save, { films.Film, saving.HowFilm, folders.NewPlace, results.Told(results.WithLosses(folders.File)) }, { results.Running })

	return { name = "FFmpeg", formats = formats, save = save }
end
