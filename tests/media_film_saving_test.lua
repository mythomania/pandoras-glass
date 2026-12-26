-- Saving films and sounds, and cutting files without encoding them again: the same tests for each impl of media.saving's FilmSaver and FilmCutter. What they make is opened by FFmpeg.
-- FFMPEG and FFPROBE say where the programs are.
local images = require("media.images")
local mixing = require("media.mixing")
local neighbors = require("neighbors")
local painting = require("media.painting")
local pieces = require("media.pieces")
local results = require("results")
local wav = require("media.wav")
local workshops = require("media.workshop")
local support = ...
local memory, eq = support.memory, support.eq

local function mixer(world) return require("media.own_mixer")(world.tools, memory) end
local function painter(world) return require("media.own_painter")(world.tools, memory, support.hb) end
local function finder(world) return require("media.own_finder")(world.tools, memory).pictures end
local function shop(world, name, variable)
	local path, own = world.need(name, variable), world.directory()
	return workshops.new({ tools = world.tools, program = assert(world.shut_in_commands().open(path)), place = world.shut_in_commands().place(own.path, "write"), folder = world.folder(own.path), environment = {} }), own
end
local SAVERS, SAVES, CUTTERS, CUTS = {}, {}, {}, {}
function SAVERS.of_our_own(world) return wav.saver({ tools = world.tools, memory = memory, mixer = mixer(world) }) end
function SAVERS.of_ffmpeg(world)
	local own, place = shop(world, "ffmpeg", "FFMPEG")
	return require("media.ffmpeg_saver")({ workshop = own, memory = memory, painter = painter(world), mixer = mixer(world), finder = finder(world) }), place
end

function CUTTERS.of_our_own(world) return wav.cutter(world.tools) end
function CUTTERS.of_ffmpeg(world)
	local own, place = shop(world, "ffmpeg", "FFMPEG")
	return require("media.ffmpeg_cutter")({ workshop = own, looking = workshops.new({ tools = world.tools, program = assert(world.shut_in_commands().open(world.need("ffprobe", "FFPROBE"))), place = world.shut_in_commands().place(place.path, "write"), folder = world.folder(place.path), environment = {} }) })
end

local saving_watched = require("media.saving_watched")
SAVERS, CUTTERS = neighbors.watched(SAVERS, saving_watched.FilmSaver), neighbors.watched(CUTTERS, saving_watched.FilmCutter)

local function open(world, file)
	local own = world.directory()
	local opener = require("media.ffmpeg_opener")({ tools = world.tools, memory = memory, ffmpeg = assert(world.shut_in_commands().open(world.need("ffmpeg", "FFMPEG"))), ffprobe = assert(world.shut_in_commands().open(world.need("ffprobe", "FFPROBE"))),
		place = world.shut_in_commands().place(own.path, "write"), folder = world.folder(own.path), environment = {} })
	return world.value(function(told) return opener.open(file, told) end).value.film
end
local function samples(world, sound, rate, channels, first, count)
	return world.value(function(told) return mixing.mix({ tools = world.tools, memory = memory, mixer = mixer(world) }, { sound = sound, samples_per_second = rate, channels = channels, first = first, count = count }, told) end).values
end
local function paint(world, picture, at) return world.value(function(told) return painting.paint({ tools = world.tools, memory = memory, painter = painter(world) }, { picture = picture, scale = 1, at_seconds = at }, told) end) end
local function near(got, wanted, most, what) assert(got and math.abs(got - wanted) <= most, ("%s: %s and not %s"):format(what or "it is", tostring(got), wanted)) end
local function format_of(saver, name) for _, one in ipairs(saver.formats) do if one.name == name then return one end end end
local function sound_film(seconds, sound, about) return { seconds = seconds, picture = nil, pictures_per_second = nil, sounds = { { sound = sound } }, subtitles = {}, chapters = {}, about = about or {}, cover = nil } end
-- With what is wanted besides, in a folder of its own.
local function wanted_file(world, wanted, folder, name)
	local all = { to = pieces.in_folder({ folder = folder, name = name or "made" }) }
	for key, value in pairs(wanted) do all[key] = value end
	return all
end
local function save(world, saver, film, how)
	how.film = film
	return world.value(function(told) return saver.save(wanted_file(world, how, world.folder(world.directory().path)), told) end)
end
-- Each second another tone, in two channels that differ.
local function changing(seconds)
	local parts = {}
	for i = 1, seconds do parts[i] = { sound = { is = "rearranged", sound = { is = "tone", hz = 200 + 100 * i }, channels = { { 0.5 }, { -0.25 } } }, seconds = 1 } end
	return { is = "sequence", parts = parts }
end

function SAVES.sound_exactly(world, saver)
	local film = sound_film(7, changing(7), { title = "100%: H\195\164, a;b=c", composer = "Nobody" })
	local both = save(world, saver, film, { format = format_of(saver, "WAV"), quality = { is = "exact" } })
	eq(#both.losses, 1)
	eq(both.losses[1].what, "composer")
	local opened = open(world, both.value)
	eq(opened.about.title, film.about.title)
	eq(opened.seconds, 7)
	local got, wanted = samples(world, opened.sounds[1].sound, 48000, 2, 0, 7 * 48000), samples(world, film.sounds[1].sound, 48000, 2, 0, 7 * 48000)
	for i = 0, 7 * 96000 - 1, 37 do if got:get(i) ~= wanted:get(i) then error(("%s: sample %d is %g and not %g"):format(saver.name, i, got:get(i), wanted:get(i))) end end
	-- The rate and channels that are wanted, and what can't be.
	both = save(world, saver, film, { format = format_of(saver, "WAV"), quality = { is = "exact" }, samples_per_second = 8000, channels = 1 })
	eq(both.value.size_bytes > 7 * 32000 and both.value.size_bytes < 7 * 32000 + 200, true)
	local function trouble(changed)
		local how = { film = film, format = format_of(saver, "WAV"), quality = { is = "exact" } }
		for name, value in pairs(changed) do how[name] = value end
		local own = world.directory()
		local result = world.ask(function(told) return saver.save(wanted_file(world, how, world.folder(own.path)), told) end)
		eq(#world.value(function(told) return results.list_all(world.folder(own.path).list, told) end), 0)
		return result.is
	end
	eq(trouble({ quality = { is = "bits per second", pictures = 1, each_sound = 1 } }), "failed")
	eq(trouble({ quality = { is = "at most", bytes = 1000 } }), "failed")
	eq(trouble({ format = { name = "Vinyl", ending = "lp", can_be_exact = true, has_picture = false, most_sounds = 2 } }), "failed")
end
function SAVES.is_stopped(world, saver)
	local own = world.directory()
	local last
	eq(world.ask(function(told)
		local running = saver.save(wanted_file(world, { film = sound_film(3000, changing(3000)), format = format_of(saver, "WAV"), quality = { is = "exact" } }, world.folder(own.path)), told)
		running.follow_progress(function(progress) last = progress end)
		world.tools.wake(running.stop, world.tools.now_ms() + 300)
		return running
	end).is, "stopped")
	eq(last.unit, "seconds")
	eq(last.total, 3000)
	eq(#world.value(function(told) return results.list_all(world.folder(own.path).list, told) end), 0)
end

local function gray(value) return { is = "color", color = { red = value, green = value, blue = value, opacity = 1 } } end
local function framed(picture, width, height, left) return { is = "framed", picture = picture, left_px = left or 0, top_px = 0, width_px = width, height_px = height } end
-- A bar that moves by 8 px each second over a gradient, in 16 bits.
local function moving(width, height)
	return framed({ is = "laid", below = framed({ is = "gradient", shape = "linear", from_x_px = 0, from_y_px = 0, to_x_px = width, to_y_px = 0, stops = { { at = 0, color = { red = 0.1, green = 0.2, blue = 0.6, opacity = 1 } }, { at = 1, color = { red = 0.7, green = 0.3, blue = 0.1, opacity = 1 } } } }, width, height),
		above = { is = "moved", picture = framed(gray(1), 8, height), right_px = { is = "moving", points = { { at_seconds = 0, value = 0, to_next = "straight" }, { at_seconds = 10, value = 80, to_next = "straight" } } }, down_px = 0 } }, width, height)
end
local function whole_film()
	return { seconds = 4, picture = moving(64, 36), pictures_per_second = 10, sounds = { { sound = changing(4), language = "deu", title = "Ton" }, { sound = { is = "tone", hz = 150 }, language = "eng" } },
		subtitles = { { texts = { is = "lines", lines = { { at_seconds = 0.5, seconds = 1, text = "Gr\195\188n\n& two" }, { at_seconds = 2, text = "Last" } } }, language = "deu" } },
		chapters = { { at_seconds = 0, title = "One" }, { at_seconds = 2.5, title = "Two; = \\ #" } }, about = { title = "Film = 1", comment = "two\nlines" }, cover = framed(gray(0.5), 16, 16) }
end
local function losses_of(both)
	local all = {}
	for i, loss in ipairs(both.losses) do all[i] = loss.what end
	table.sort(all)
	return table.concat(all, ", ")
end
-- Only FFmpeg has these formats.
local ONLY = {}
function ONLY.a_film_exactly(world)
	local saver, place = SAVERS.of_ffmpeg(world)
	local film = whole_film()
	film.picture = { is = "faded", picture = film.picture, opacity = 0.5 }
	local both = save(world, saver, film, { format = format_of(saver, "FFV1 in Matroska"), quality = { is = "exact" } })
	eq(losses_of(both), "the cover")
	local opened = open(world, both.value)
	near(opened.seconds, 4, 0.03)
	eq(opened.pictures_per_second, 10)
	for _, n in ipairs({ 0, 17, 39 }) do
		-- What is seen in the middle of its time.
		eq(images.difference(paint(world, opened.picture, n / 10 + 0.01), paint(world, film.picture, n / 10 + 0.05)).largest, 0, "picture " .. n)
	end
	eq(#opened.sounds, 2)
	eq(opened.sounds[1].language, "deu")
	eq(opened.sounds[1].title, "Ton")
	local got, wanted = samples(world, opened.sounds[1].sound, 48000, 2, 48000, 48000), samples(world, film.sounds[1].sound, 48000, 2, 48000, 48000)
	for i = 0, 95999, 41 do eq(got:get(i), wanted:get(i)) end
	eq(opened.about.title, "Film = 1")
	eq(opened.about.comment, "two\nlines")
	eq(#opened.chapters, 2)
	eq(opened.chapters[2].title, "Two; = \\ #")
	near(opened.chapters[2].at_seconds, 2.5, 0.001)
	local lines = world.value(function(told) return opened.subtitles[1].texts.read({ from_seconds = 0, to_seconds = 4 }, told) end)
	eq(lines[1].text, "Gr\195\188n\n& two")
	near(lines[2].at_seconds, 2, 0.001)
	eq(#world.value(function(told) return results.list_all(world.folder(place.path).list, told) end), 0)
end
function ONLY.a_film_smaller(world)
	local saver = SAVERS.of_ffmpeg(world)
	for _, name in ipairs({ "H.264 in MP4", "VP9 in WebM" }) do
		local film, format = whole_film(), format_of(saver, name)
		local both = save(world, saver, film, { format = format, quality = { is = "at most", bytes = 100000 } })
		eq(losses_of(both), name == "VP9 in WebM" and "the cover" or "the titles of its sounds and subtitles", name)
		assert(both.value.size_bytes <= 100000 and both.value.size_bytes > 40000, both.value.size_bytes)
		local opened = open(world, both.value)
		near(opened.seconds, 4, 0.05)
		local image, wanted = paint(world, opened.picture, 1.71), paint(world, film.picture, 1.75)
		assert(images.difference(image, wanted).mean < 0.02, images.difference(image, wanted).mean)
		eq(#opened.sounds, 2)
		eq(opened.sounds[1].language, "deu")
		eq(opened.sounds[1].title, name == "VP9 in WebM" and "Ton" or nil)
		eq(#opened.chapters, 2)
		eq(opened.about.title, "Film = 1")
		eq(opened.subtitles[1].language, "deu")
		eq(world.value(function(told) return opened.subtitles[1].texts.read({ from_seconds = 0, to_seconds = 4 }, told) end)[1].text, "Gr\195\188n\n& two")
		if format.has_cover then near(paint(world, opened.cover, 0).values:get(0) / 65535, 0.5, 0.003) end
		-- The tone of the second second, by how often it crosses 0: 400 Hz. In one channel, as the mean of both is as small as what the encoder adds.
		local got, crossings = samples(world, opened.sounds[1].sound, 48000, 2, 52800, 38400), 0
		for i = 1, 38399 do if got:get(i * 2 - 2) < 0 and got:get(i * 2) >= 0 then crossings = crossings + 1 end end
		near(crossings, 320, 1, name)
	end
	-- An odd size, something clear, and a rate that isn't known.
	local film = { seconds = 1, picture = { is = "faded", picture = framed(gray(1), 33, 21), opacity = 0.5 }, pictures_per_second = 30000 / 1001, sounds = {}, subtitles = {}, chapters = {}, about = {} }
	local both = save(world, saver, film, { format = format_of(saver, "H.264 in MP4"), quality = { is = "bits per second", pictures = 200000, each_sound = 1 } })
	eq(losses_of(both), "its size: it has 34 x 22 pixels now, the last of them black, what could be seen through its pictures")
	local opened = open(world, both.value)
	near(opened.pictures_per_second, 30000 / 1001, 1e-4)
	near(paint(world, opened.picture, 0.5).values:get(0) / 65535, images.stored(0.5), 0.01)
	film.pictures_per_second = nil
	local own = world.directory()
	eq(world.ask(function(told) return saver.save(wanted_file(world, { film = film, format = format_of(saver, "H.264 in MP4"), quality = { is = "at most", bytes = 10000 } }, world.folder(own.path)), told) end).is, "failed")
end
function ONLY.a_film_as_alike_as_wanted(world)
	local saver = SAVERS.of_ffmpeg(world)
	local film = whole_film()
	-- They would be most of it.
	film.sounds = {}
	for _, name in ipairs({ "H.264 in MP4", "VP9 in WebM" }) do
		local format, sizes = format_of(saver, name), {}
		for i, wanted in ipairs({ 0.8, 0.97 }) do
			local both = save(world, saver, film, { format = format, quality = { is = "alike", similarity = wanted } })
			sizes[i] = both.value.size_bytes
			local opened = open(world, both.value)
			-- Those that were compared are, and others about so.
			for _, n in ipairs({ 2, 7, 12, 37, 4, 20 }) do
				local painted, saved = paint(world, film.picture, n / 10 + 0.05), paint(world, opened.picture, n / 10 + 0.05)
				local similarity = world.value(function(told) return finder(world).measure_similarity({ one = painted, other = saved }, told) end)
				assert(similarity >= wanted - (n % 5 == 2 and 0.002 or 0.03), ("%s: picture %d: %g and not %g"):format(name, n, similarity, wanted))
			end
		end
		assert(sizes[1] < sizes[2] * 0.9, table.concat(sizes, " and "))
		local why = world.ask(function(told) return saver.save(wanted_file(world, { film = film, format = format, quality = { is = "alike", similarity = 1 } }, world.folder(world.directory().path)), told) end)
		eq(why.is, "failed")
	end
	local exact = save(world, saver, film, { format = format_of(saver, "FFV1 in Matroska"), quality = { is = "alike", similarity = 0.9 } })
	eq(images.difference(paint(world, open(world, exact.value).picture, 1.71), paint(world, film.picture, 1.75)).largest, 0)
	eq(world.ask(function(told) return saver.save(wanted_file(world, { film = sound_film(1, changing(1)), format = format_of(saver, "Opus"), quality = { is = "alike", similarity = 0.9 } }, world.folder(world.directory().path)), told) end).is, "failed")
end
function ONLY.pictures_that_move(world)
	local saver = SAVERS.of_ffmpeg(world)
	local own = world.directory()
	local opener = require("media.magick_opener")(workshops.new({ tools = world.tools, program = assert(world.shut_in_commands().open(world.need("magick", "MAGICK"))), place = world.shut_in_commands().place(own.path, "write"), folder = world.folder(own.path), environment = {} }), memory)
	local function check(both, film, wanted)
		local opened = world.value(function(told) return opener.open(both.value, told) end).value
		near(opened.picture.source.seconds, 4, 0.01)
		for _, n in ipairs({ 2, 17, 37 }) do
			local one, other = paint(world, film.picture, n / 10 + 0.05), paint(world, opened.picture, n / 10 + 0.05)
			if wanted == 1 then assert(images.difference(one, other).largest <= 1 / 255 / 2 + 1e-6, "picture " .. n .. ": " .. images.difference(one, other).largest)
			else
				local similarity = world.value(function(told) return finder(world).measure_similarity({ one = one, other = other }, told) end)
				-- It was found out with FFmpeg, and ImageMagick makes other colors for the pixels that share theirs.
				assert(similarity >= wanted - 0.04, ("picture %d: %g and not %g"):format(n, similarity, wanted))
			end
		end
	end
	local film = whole_film()
	film.sounds, film.subtitles, film.chapters, film.about, film.cover = {}, {}, {}, {}, nil
	for _, name in ipairs({ "WebP that moves", "GIF that moves" }) do
		local format = format_of(saver, name)
		local both = save(world, saver, film, { format = format, quality = { is = "alike", similarity = 0.9 } })
		eq(losses_of(both), "", name)
		check(both, film, 0.9)
		local most = math.floor(both.value.size_bytes * 0.8)
		assert(save(world, saver, film, { format = format, quality = { is = "at most", bytes = most } }).value.size_bytes <= most, name)
		eq(world.ask(function(told) return saver.save(wanted_file(world, { film = film, format = format, quality = { is = "at most", bytes = 100 } }, world.folder(world.directory().path)), told) end).is, "failed")
	end
	eq(world.ask(function(told) return saver.save(wanted_file(world, { film = film, format = format_of(saver, "GIF that moves"), quality = { is = "exact" } }, world.folder(world.directory().path)), told) end).is, "failed")
	film.picture = { is = "faded", picture = film.picture, opacity = 0.5 }
	local both = save(world, saver, film, { format = format_of(saver, "WebP that moves"), quality = { is = "exact" } })
	eq(losses_of(both), "steps of its colors that are finer than 8 bits")
	check(both, film, 1)
	film.pictures_per_second = 24
	eq(losses_of(save(world, saver, film, { format = format_of(saver, "GIF that moves"), quality = { is = "alike", similarity = 0.5 } })), "what could be seen through its pictures, when exactly each picture is seen")
end
function ONLY.flac(world)
	local saver = SAVERS.of_ffmpeg(world)
	local film = sound_film(3, changing(3), { title = "Three" })
	local both = save(world, saver, film, { format = format_of(saver, "FLAC"), quality = { is = "exact" } })
	eq(losses_of(both), "what is finer than 24 bits, or louder than 1")
	local opened = open(world, both.value)
	eq(opened.about.title, "Three")
	local got, wanted = samples(world, opened.sounds[1].sound, 48000, 2, 0, 144000), samples(world, film.sounds[1].sound, 48000, 2, 0, 144000)
	for i = 0, 287999, 41 do near(got:get(i), wanted:get(i), 2 ^ -23, "sample " .. i) end
	-- What was that coarse before stays as it is.
	film.sounds = opened.sounds
	both = save(world, saver, film, { format = format_of(saver, "FLAC"), quality = { is = "exact" } })
	eq(losses_of(both), "")
	local again = samples(world, open(world, both.value).sounds[1].sound, 48000, 2, 0, 144000)
	for i = 0, 287999, 41 do eq(again:get(i), got:get(i)) end
end
function ONLY.sound_smaller(world)
	local saver = SAVERS.of_ffmpeg(world)
	for _, name in ipairs({ "MP3", "Opus" }) do
		local film, format = sound_film(6, changing(6), { title = "T", composer = "Nobody" }), format_of(saver, name)
		film.cover, film.chapters = framed(gray(0.5), 16, 16), { { at_seconds = 0, title = "A" }, { at_seconds = 3, title = "B" } }
		local both = save(world, saver, film, { format = format, quality = { is = "at most", bytes = 60000 } })
		eq(losses_of(both), name == "Opus" and "the cover" or "", name)
		assert(both.value.size_bytes <= 60000 and both.value.size_bytes > 20000, name .. ": " .. both.value.size_bytes)
		local opened = open(world, both.value)
		eq(opened.picture, nil)
		near(opened.seconds, 6, 0.06)
		eq(#opened.chapters, 2)
		eq(opened.about.composer, "Nobody")
		eq(opened.cover ~= nil, name == "MP3")
		local own = world.directory()
		eq(world.ask(function(told) return saver.save(wanted_file(world, { film = film, format = format, quality = { is = "at most", bytes = 3000 } }, world.folder(own.path)), told) end).is, "failed")
		eq(world.ask(function(told) return saver.save(wanted_file(world, { film = film, format = format, quality = { is = "at most", bytes = 60000 }, samples_per_second = 50000 }, world.folder(own.path)), told) end).is, "failed")
	end
end

function CUTS.sound(world, cutter)
	local film = sound_film(7, changing(7), { title = "T" })
	local file = save(world, SAVERS.of_our_own(world), film, { format = { name = "WAV", ending = "wav", most_sounds = 1, can_be_exact = true }, quality = { is = "exact" } }).value
	local first = world.value(function(told) return cutter.cut(wanted_file(world, { file = file, from_seconds = 0, to_seconds = 2.3 }, world.folder(world.directory().path)), told) end)
	eq(#first.losses, 0)
	local cut = first.value
	eq(cut.from_seconds, 0)
	assert(cut.to_seconds >= 2.3 and cut.to_seconds < 2.4, cut.to_seconds)
	local second = world.value(function(told) return cutter.cut(wanted_file(world, { file = file, from_seconds = cut.to_seconds, to_seconds = 5.7 }, world.folder(world.directory().path)), told) end).value
	near(second.from_seconds, cut.to_seconds, 1e-6)
	local count = math.floor((second.to_seconds - second.from_seconds) * 48000 + 0.5)
	local opened = open(world, second.file)
	near(opened.seconds, count / 48000, 1e-6, cutter.name)
	local function same(got, wanted, size) for i = 0, size * 2 - 1, 7 do if got:get(i) ~= wanted:get(i) then error(("%s: sample %d is %g and not %g"):format(cutter.name, i, got:get(i), wanted:get(i))) end end end
	same(samples(world, opened.sounds[1].sound, 48000, 2, 0, count), samples(world, film.sounds[1].sound, 48000, 2, math.floor(second.from_seconds * 48000 + 0.5), count), count)
	-- Joined again, it's as it was.
	local both = world.value(function(told) return cutter.join(wanted_file(world, { files = { cut.file, second.file } }, world.folder(world.directory().path)), told) end)
	count = math.floor(second.to_seconds * 48000 + 0.5)
	same(samples(world, open(world, both.value).sounds[1].sound, 48000, 2, 0, count), samples(world, film.sounds[1].sound, 48000, 2, 0, count), count)
	-- What can't be.
	local other = save(world, SAVERS.of_our_own(world), film, { format = { name = "WAV", ending = "wav", most_sounds = 1, can_be_exact = true }, quality = { is = "exact" }, samples_per_second = 8000 }).value
	eq(world.ask(function(told) return cutter.join(wanted_file(world, { files = { file, other } }, world.folder(world.directory().path)), told) end).is, "failed")
	eq(world.ask(function(told) return cutter.join(wanted_file(world, { files = {} }, world.folder(world.directory().path)), told) end).is, "failed")
	eq(world.ask(function(told) return cutter.cut(wanted_file(world, { file = file, from_seconds = 3, to_seconds = 3 }, world.folder(world.directory().path)), told) end).is, "failed")
	eq(world.ask(function(told) return cutter.cut(wanted_file(world, { file = file, from_seconds = 20, to_seconds = 30 }, world.folder(world.directory().path)), told) end).is, "failed")
end
function ONLY.cutting_films(world)
	local cutter, film = CUTTERS.of_ffmpeg(world), { seconds = 13, picture = moving(128, 36), pictures_per_second = 10, sounds = { { sound = changing(13) } }, subtitles = {}, chapters = { { at_seconds = 0, title = "A" }, { at_seconds = 7, title = "B" } }, about = { title = "T" } }
	local saver = SAVERS.of_ffmpeg(world)
	for _, name in ipairs({ "H.264 in MP4", "VP9 in WebM" }) do
		local format = format_of(saver, name)
		local file = save(world, saver, film, { format = format, quality = { is = "bits per second", pictures = 300000, each_sound = 64000 } }).value
		local whole = open(world, file)
		local both = world.value(function(told) return cutter.cut(wanted_file(world, { file = file, from_seconds = 6, to_seconds = 8 }, world.folder(world.directory().path)), told) end)
		local cut = both.value
		-- Every 5 s there's one to begin with.
		near(cut.from_seconds, 5, 0.03, name)
		near(cut.to_seconds, 10, 0.03, name)
		eq(#both.losses, 1)
		local opened = open(world, cut.file)
		near(opened.seconds, 5, 0.06, name)
		eq(opened.about.title, "T")
		for _, at in ipairs({ 0, 1.3, 4.9 }) do near(images.difference(paint(world, opened.picture, at + 0.05), paint(world, whole.picture, cut.from_seconds + at + 0.05)).largest, 0, 0, name .. ", " .. at) end
		-- The sound still belongs to its picture: the tone changes with each whole second.
		local got, crossings = samples(world, opened.sounds[1].sound, 48000, 2, 52800, 38400), 0
		for i = 1, 38399 do if got:get(i * 2 - 2) < 0 and got:get(i * 2) >= 0 then crossings = crossings + 1 end end
		near(crossings, 0.8 * 900, 1, name)
		local rest = world.value(function(told) return cutter.cut(wanted_file(world, { file = file, from_seconds = 10.5, to_seconds = 99 }, world.folder(world.directory().path)), told) end).value
		near(rest.from_seconds, 10, 0.03, name)
		local joined = open(world, world.value(function(told) return cutter.join(wanted_file(world, { files = { rest.file, cut.file } }, world.folder(world.directory().path)), told) end).value)
		near(joined.seconds, 8, 0.1, name)
		assert(images.difference(paint(world, joined.picture, 4.05), paint(world, whole.picture, 6.05)).largest < 0.35, name)
	end
end

local tests = {}
for _, one in ipairs({ { SAVERS, SAVES }, { CUTTERS, CUTS }, { { with_ffmpeg = function() end }, ONLY } }) do for name, test in pairs(neighbors.each(support, one[1], one[2])) do tests[name] = test end end
return tests
