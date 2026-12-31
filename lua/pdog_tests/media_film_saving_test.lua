-- Saving films and sounds, and cutting files without encoding them again: the same tests for each implementation of saving.VideoSaver and saving.VideoCutter. What they make is opened by FFmpeg, as the library.
local mixing = require("media.audio_mixing")
local neighbors = require("pdog_tests.neighbors")
local pieces = require("media.file_destinations")
local results = require("results")
local wav = require("media.wav")
local support = ...
local memory, eq = support.memory, support.eq

local function mixer(world) return require("media.lua_mixer")(world.tools, memory) end
local SAVERS, SAVES, CUTTERS, CUTS = {}, {}, {}, {}
function SAVERS.of_our_own(world) return wav.create_saver({ event_loop = world.tools, memory = memory, mixer = mixer(world) }) end
function CUTTERS.of_our_own(world) return wav.create_cutter(world.tools) end
local saving_observer = require("media.saving_observer")
SAVERS, CUTTERS = neighbors.watched(SAVERS, saving_observer.VideoSaver), neighbors.watched(CUTTERS, saving_observer.VideoCutter)

local function open(world, file)
	return world.value(function(told) return world.library_opener(world.directory().path).video_opener.open_video(file, told) end).value.video
end
local function samples(world, sound, rate, channels, first, count)
	return world.value(function(told) return mixing.mix_sound({ event_loop = world.tools, memory = memory, mixer = mixer(world) }, { sound = sound, samples_per_second = rate, channels = channels, first_sample = first, sample_count = count }, told) end).interleaved_samples
end
local function near(got, wanted, most, what) assert(got and math.abs(got - wanted) <= most, ("%s: %s and not %s"):format(what or "it is", tostring(got), wanted)) end
local function format_of(saver, name) for _, one in ipairs(saver.formats) do if one.name == name then return one end end end
local function sound_film(seconds, sound, about) return { duration_seconds = seconds, image = nil, frames_per_second = nil, sound_tracks = { { sound = sound } }, subtitle_tracks = {}, chapters = {}, metadata_tags = about or {}, cover_image = nil } end
-- With what is wanted besides, in a folder of its own.
local function wanted_file(world, wanted, folder, name)
	local all = { destination = pieces.create_folder_destination({ folder = folder, name = name or "made" }) }
	for key, value in pairs(wanted) do all[key] = value end
	return all
end
local function save(world, saver, film, how)
	how.video = film
	return world.value(function(told) return saver.save_video(wanted_file(world, how, world.folder(world.directory().path)), told) end)
end

-- Each second another tone, in two channels that differ.
local function changing(seconds)
	local parts = {}
	for i = 1, seconds do parts[i] = { input = { discriminator = "channels mapped", input = { discriminator = "tone", frequency_hz = 200 + 100 * i }, channel_gains = { { 0.5 }, { -0.25 } } }, duration_seconds = 1 } end
	return { discriminator = "sequence", parts = parts }
end

function SAVES.sound_exactly(world, saver)
	local film = sound_film(7, changing(7), { title = "100%: H\195\164, a;b=c", composer = "Nobody" })
	local both = save(world, saver, film, { format = format_of(saver, "WAV"), quality = { discriminator = "lossless" } })
	eq(#both.data_losses, 1)
	eq(both.data_losses[1].lost_item_description, "composer")
	local opened = open(world, both.value)
	eq(opened.metadata_tags.title, film.metadata_tags.title)
	eq(opened.duration_seconds, 7)
	local got, wanted = samples(world, opened.sound_tracks[1].sound, 48000, 2, 0, 7 * 48000), samples(world, film.sound_tracks[1].sound, 48000, 2, 0, 7 * 48000)
	for i = 0, 7 * 96000 - 1, 37 do if got:get(i) ~= wanted:get(i) then error(("%s: sample %d is %g and not %g"):format(saver.name, i, got:get(i), wanted:get(i))) end end
	-- The rate and channels that are wanted, and what can't be.
	both = save(world, saver, film, { format = format_of(saver, "WAV"), quality = { discriminator = "lossless" }, samples_per_second = 8000, channels = 1 })
	eq(both.value.size_bytes > 7 * 32000 and both.value.size_bytes < 7 * 32000 + 200, true)
	local function trouble(changed)
		local how = { video = film, format = format_of(saver, "WAV"), quality = { discriminator = "lossless" } }
		for name, value in pairs(changed) do how[name] = value end
		local own = world.directory()
		local result = world.ask(function(told) return saver.save_video(wanted_file(world, how, world.folder(own.path)), told) end)
		eq(#world.value(function(told) return results.list_all_ignoring_data_losses(world.folder(own.path).list, told) end), 0)
		return result.discriminator
	end
	eq(trouble({ quality = { discriminator = "bitrate", image_bits_per_second = 1, sound_bits_per_second = 1 } }), "failed")
	eq(trouble({ quality = { discriminator = "max size", max_bytes = 1000 } }), "failed")
	eq(trouble({ format = { name = "Vinyl", file_extension = "lp", supports_lossless = true, has_images = false, max_sound_tracks = 2 } }), "failed")
end
function SAVES.is_stopped(world, saver)
	local own = world.directory()
	local last
	eq(world.ask(function(told)
		local running = saver.save_video(wanted_file(world, { video = sound_film(3000, changing(3000)), format = format_of(saver, "WAV"), quality = { discriminator = "lossless" } }, world.folder(own.path)), told)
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
	local file = save(world, SAVERS.of_our_own(world), film, { format = { name = "WAV", file_extension = "wav", max_sound_tracks = 1, supports_lossless = true }, quality = { discriminator = "lossless" } }).value
	local first = world.value(function(told) return cutter.cut(wanted_file(world, { file = file, start_seconds = 0, end_seconds = 2.3 }, world.folder(world.directory().path)), told) end)
	eq(#first.data_losses, 0)
	local cut = first.value
	eq(cut.start_seconds, 0)
	assert(cut.end_seconds >= 2.3 and cut.end_seconds < 2.4, cut.end_seconds)
	local second = world.value(function(told) return cutter.cut(wanted_file(world, { file = file, start_seconds = cut.end_seconds, end_seconds = 5.7 }, world.folder(world.directory().path)), told) end).value
	near(second.start_seconds, cut.end_seconds, 1e-6)
	local count = math.floor((second.end_seconds - second.start_seconds) * 48000 + 0.5)
	local opened = open(world, second.file)
	near(opened.duration_seconds, count / 48000, 1e-6, cutter.name)
	local function same(got, wanted, size) for i = 0, size * 2 - 1, 7 do if got:get(i) ~= wanted:get(i) then error(("%s: sample %d is %g and not %g"):format(cutter.name, i, got:get(i), wanted:get(i))) end end end
	same(samples(world, opened.sound_tracks[1].sound, 48000, 2, 0, count), samples(world, film.sound_tracks[1].sound, 48000, 2, math.floor(second.start_seconds * 48000 + 0.5), count), count)
	-- Joined again, it's as it was.
	local both = world.value(function(told) return cutter.join(wanted_file(world, { files = { cut.file, second.file } }, world.folder(world.directory().path)), told) end)
	count = math.floor(second.end_seconds * 48000 + 0.5)
	same(samples(world, open(world, both.value).sound_tracks[1].sound, 48000, 2, 0, count), samples(world, film.sound_tracks[1].sound, 48000, 2, 0, count), count)
	-- What can't be.
	local other = save(world, SAVERS.of_our_own(world), film, { format = { name = "WAV", file_extension = "wav", max_sound_tracks = 1, supports_lossless = true }, quality = { discriminator = "lossless" }, samples_per_second = 8000 }).value
	eq(world.ask(function(told) return cutter.join(wanted_file(world, { files = { file, other } }, world.folder(world.directory().path)), told) end).discriminator, "failed")
	eq(world.ask(function(told) return cutter.join(wanted_file(world, { files = {} }, world.folder(world.directory().path)), told) end).discriminator, "failed")
	eq(world.ask(function(told) return cutter.cut(wanted_file(world, { file = file, start_seconds = 3, end_seconds = 3 }, world.folder(world.directory().path)), told) end).discriminator, "failed")
	eq(world.ask(function(told) return cutter.cut(wanted_file(world, { file = file, start_seconds = 20, end_seconds = 30 }, world.folder(world.directory().path)), told) end).discriminator, "failed")
end

local tests = {}
for _, one in ipairs({ { SAVERS, SAVES }, { CUTTERS, CUTS } }) do for name, test in pairs(neighbors.each(support, one[1], one[2])) do tests[name] = test end end
return tests
