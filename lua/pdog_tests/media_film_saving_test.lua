-- Saving films and sounds, and cutting files without encoding them again: the same tests for each impl of media.saving's FilmSaver and FilmCutter. What they make is opened by FFmpeg, as the library.
local mixing = require("media.audio_mixing")
local neighbors = require("pdog_tests.neighbors")
local pieces = require("media.chunked_files")
local results = require("results")
local wav = require("media.wav")
local support = ...
local memory, eq = support.memory, support.eq

local function mixer(world) return require("media.lua_mixer")(world.tools, memory) end
local SAVERS, SAVES, CUTTERS, CUTS = {}, {}, {}, {}
function SAVERS.of_our_own(world) return wav.saver({ tools = world.tools, memory = memory, mixer = mixer(world) }) end
function CUTTERS.of_our_own(world) return wav.cutter(world.tools) end
local saving_observer = require("media.saving_observer")
SAVERS, CUTTERS = neighbors.watched(SAVERS, saving_observer.FilmSaver), neighbors.watched(CUTTERS, saving_observer.FilmCutter)

local function open(world, file)
	return world.value(function(told) return world.library_opener(world.directory().path).films.open(file, told) end).value.film
end
local function samples(world, sound, rate, channels, first, count)
	return world.value(function(told) return mixing.mix({ tools = world.tools, memory = memory, mixer = mixer(world) }, { sound = sound, samples_per_second = rate, channels = channels, first = first, count = count }, told) end).values
end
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
	for i = 1, seconds do parts[i] = { sound = { discriminator = "rearranged", sound = { discriminator = "tone", hz = 200 + 100 * i }, channels = { { 0.5 }, { -0.25 } } }, seconds = 1 } end
	return { discriminator = "sequence", parts = parts }
end

function SAVES.sound_exactly(world, saver)
	local film = sound_film(7, changing(7), { title = "100%: H\195\164, a;b=c", composer = "Nobody" })
	local both = save(world, saver, film, { format = format_of(saver, "WAV"), quality = { discriminator = "exact" } })
	eq(#both.data_losses, 1)
	eq(both.data_losses[1].lost_item_description, "composer")
	local opened = open(world, both.value)
	eq(opened.about.title, film.about.title)
	eq(opened.seconds, 7)
	local got, wanted = samples(world, opened.sounds[1].sound, 48000, 2, 0, 7 * 48000), samples(world, film.sounds[1].sound, 48000, 2, 0, 7 * 48000)
	for i = 0, 7 * 96000 - 1, 37 do if got:get(i) ~= wanted:get(i) then error(("%s: sample %d is %g and not %g"):format(saver.name, i, got:get(i), wanted:get(i))) end end
	-- The rate and channels that are wanted, and what can't be.
	both = save(world, saver, film, { format = format_of(saver, "WAV"), quality = { discriminator = "exact" }, samples_per_second = 8000, channels = 1 })
	eq(both.value.size_bytes > 7 * 32000 and both.value.size_bytes < 7 * 32000 + 200, true)
	local function trouble(changed)
		local how = { film = film, format = format_of(saver, "WAV"), quality = { discriminator = "exact" } }
		for name, value in pairs(changed) do how[name] = value end
		local own = world.directory()
		local result = world.ask(function(told) return saver.save(wanted_file(world, how, world.folder(own.path)), told) end)
		eq(#world.value(function(told) return results.list_all_ignoring_data_losses(world.folder(own.path).list, told) end), 0)
		return result.discriminator
	end
	eq(trouble({ quality = { discriminator = "bits per second", pictures = 1, each_sound = 1 } }), "failed")
	eq(trouble({ quality = { discriminator = "at most", bytes = 1000 } }), "failed")
	eq(trouble({ format = { name = "Vinyl", ending = "lp", can_be_exact = true, has_picture = false, most_sounds = 2 } }), "failed")
end
function SAVES.is_stopped(world, saver)
	local own = world.directory()
	local last
	eq(world.ask(function(told)
		local running = saver.save(wanted_file(world, { film = sound_film(3000, changing(3000)), format = format_of(saver, "WAV"), quality = { discriminator = "exact" } }, world.folder(own.path)), told)
		running.subscribe_to_progress(function(progress) last = progress end)
		world.tools.schedule(running.cancel, world.tools.now_ms() + 300)
		return running
	end).discriminator, "stopped")
	eq(last.unit, "seconds")
	eq(last.total_count, 3000)
	eq(#world.value(function(told) return results.list_all_ignoring_data_losses(world.folder(own.path).list, told) end), 0)
end

function CUTS.sound(world, cutter)
	local film = sound_film(7, changing(7), { title = "T" })
	local file = save(world, SAVERS.of_our_own(world), film, { format = { name = "WAV", ending = "wav", most_sounds = 1, can_be_exact = true }, quality = { discriminator = "exact" } }).value
	local first = world.value(function(told) return cutter.cut(wanted_file(world, { file = file, from_seconds = 0, to_seconds = 2.3 }, world.folder(world.directory().path)), told) end)
	eq(#first.data_losses, 0)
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
	local other = save(world, SAVERS.of_our_own(world), film, { format = { name = "WAV", ending = "wav", most_sounds = 1, can_be_exact = true }, quality = { discriminator = "exact" }, samples_per_second = 8000 }).value
	eq(world.ask(function(told) return cutter.join(wanted_file(world, { files = { file, other } }, world.folder(world.directory().path)), told) end).discriminator, "failed")
	eq(world.ask(function(told) return cutter.join(wanted_file(world, { files = {} }, world.folder(world.directory().path)), told) end).discriminator, "failed")
	eq(world.ask(function(told) return cutter.cut(wanted_file(world, { file = file, from_seconds = 3, to_seconds = 3 }, world.folder(world.directory().path)), told) end).discriminator, "failed")
	eq(world.ask(function(told) return cutter.cut(wanted_file(world, { file = file, from_seconds = 20, to_seconds = 30 }, world.folder(world.directory().path)), told) end).discriminator, "failed")
end

local tests = {}
for _, one in ipairs({ { SAVERS, SAVES }, { CUTTERS, CUTS } }) do for name, test in pairs(neighbors.each(support, one[1], one[2])) do tests[name] = test end end
return tests
