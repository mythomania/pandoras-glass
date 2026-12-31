-- The players: the same tests for each implementation of composition_player.CompositionPlayer, with the films of data/tests/film/ (lua/pdog_tests/film_test.lua says what is in them) and a pretended speaker, whose time only the
-- tests move. Nothing is heard.
local folders = require("folders.folder")
local neighbors = require("pdog_tests.neighbors")
local own_player = require("media.lua_composition_player")
local support = ...
local memory, eq = support.memory, support.eq

-- `playing`: the last sound that began. move(to): lets it play until so many seconds were heard since it began. samples: what was heard since then.
local function speakers(world)
	local speaker = { count = 0 }
	function speaker:play(sound, options)
		local from = options.start_sample or 0
		local one = { sound = sound, volume = options.volume, from = from, place = from, sent = from, samples = {}, is_stopped = false }
		function one:get_position_samples() return self.place end
		function one:stop() self.is_stopped = true end
		function one:set_volume(volume) self.volume = volume end
		self.playing, self.count = one, self.count + 1
		return one
	end
	function speaker.move(seconds)
		local one = speaker.playing
		local to = math.min(one.sound.sample_count or math.huge, one.from + math.floor(seconds * one.sound.samples_per_second + 0.5))
		while one.sent < to do
			local count, samples = math.min(math.floor(one.sound.samples_per_second / 20), to - one.sent), nil
			world.run(function()
				samples = one.sound.read_samples(one.sent, count)
				return samples
			end)
			for i = 0, count - 1 do one.samples[one.sent - one.from + i] = samples:get(i * one.sound.channels) end
			one.sent = one.sent + count
		end
		one.place = to
	end
	return speaker
end

local function own_play(world, film, speaker, painter)
	return assert(own_player({ event_loop = world.tools, memory = memory, renderer = painter or require("media.lua_renderer")(world.tools, memory, nil), mixer = require("media.lua_mixer")(world.tools, memory), sound_output = speaker, scale = 1 }, film))
end
local function open(world, speaker, name, folder)
	local opener = world.library_opener(world.directory().path, require("video.video_player")({ memory = memory, sound_output = speaker, schedule = world.tools.schedule, now_ms = support.now_ms }))
	local file = world.value(function(told) return folders.get_entry_by_name(world.folder(folder or support.root .. "/data/tests/film"), name, told) end).file
	return world.value(function(told) return opener.video_opener.open_video(file, told) end).value
end

local IMPLS, CHECKS = {}, {}
-- What gives a player of the film of that name, and what closes both.
local function impl(play)
	return function(world)
		local speaker = speakers(world)
		return { speaker = speaker, open = function(name, folder)
			local opened = open(world, speaker, name, folder)
			local player = require("media.composition_player_observer").CompositionPlayer(play(world, opened, speaker), world.watcher)
			return player, function()
				player.close()
				player.close()
				opened.close()
			end
		end }
	end
end
IMPLS.of_the_library = impl(function(_, opened) return opened.create_player() end)
IMPLS.of_our_own = impl(function(world, opened, speaker) return own_play(world, opened.video, speaker) end)

-- Which picture it is: number n has the brightness 16 + 4n of 16 to 235.
local function which(seen)
	local image = seen.image
	return image and math.floor(image.rgba_values:get((math.floor(image.bounds.height_px / 2) * image.bounds.width_px + math.floor(image.bounds.width_px / 2)) * 4) / 257 * 219 / 255 / 4 + 0.5)
end
local function near(got, wanted, most, what) assert(math.abs(got - wanted) <= most, ("%s: %s and not %s"):format(what or "it is", got, wanted)) end
-- In the middle of picture n of small.mkv.
local function middle(n) return (n + 0.5) * 1001 / 24000 end

function CHECKS.pictures_follow_the_sound(world, of)
	local speaker = of.speaker
	local player, close = of.open("small.mkv")
	near(player.duration_seconds, 2.002, 0.05)
	-- What would come too late is left out, if this machine is busy: then what is seen where it stands counts.
	local begun
	local function sees(n)
		local until_ms = support.now_ms() + 2000
		world.run(function() return which(player.get_snapshot()) == n or support.now_ms() > until_ms end)
		if which(player.get_snapshot()) == n then return end
		begun = player.get_snapshot().position_seconds
		player.pause()
		world.run(function() return which(player.get_snapshot()) == n end)
		player.play()
		world.run(function() return not speaker.playing.is_stopped end)
	end
	sees(0)
	eq(player.get_snapshot().is_playing, false)
	eq(speaker.playing, nil)
	player.play()
	world.run(function() return speaker.playing end)
	begun = 0
	for n = 0, 44, 4 do
		speaker.move(middle(n) - begun)
		near(player.get_snapshot().position_seconds, middle(n), 1e-3)
		sees(n)
	end
	-- Sample n is n / 32768.
	speaker.move(middle(44) - begun)
	local first = math.floor(begun * 8000 + 0.5)
	for i = 0, #speaker.playing.samples do near(speaker.playing.samples[i] * 32768, first + i, begun == 0 and 0 or 1) end
	-- It stands where it is.
	player.pause()
	eq(speaker.playing.is_stopped, true)
	local at = player.get_snapshot().position_seconds
	near(at, middle(44), 1e-3)
	player.play()
	world.run(function() return not speaker.playing.is_stopped end)
	speaker.move(0.01)
	near(speaker.playing.samples[0] * 32768, at * 8000, 1)
	speaker.move(3)
	world.run(function() return player.get_snapshot().has_ended end)
	eq(player.get_snapshot().is_playing, false)
	near(player.get_snapshot().position_seconds, 2.002, 0.05)
	player.play()
	sees(0)
	eq(player.get_snapshot().has_ended, false)
	eq(player.get_snapshot().error_message, nil)
	close()
end
function CHECKS.goes_elsewhere(world, of)
	local speaker = of.speaker
	local player, close = of.open("small.mkv")
	for _, n in ipairs({ 30, 7, 40, 0 }) do
		player.seek_to(middle(n))
		world.run(function() return which(player.get_snapshot()) == n end)
		near(player.get_snapshot().position_seconds, middle(n), 1e-6)
	end
	player.seek_to(-5)
	eq(player.get_snapshot().position_seconds, 0)
	player.play()
	world.run(function() return speaker.playing end)
	speaker.move(0.5)
	player.seek_to(1.5)
	world.run(function() return not speaker.playing.is_stopped end)
	speaker.move(0.1)
	near(speaker.playing.samples[100] * 32768, 12100, 1e-3)
	near(player.get_snapshot().position_seconds, 1.6, 1e-3)
	close()
end
function CHECKS.single_pictures(world, of)
	local player, close = of.open("small.mkv")
	local function is_at(n)
		world.run(function() return which(player.get_snapshot()) == n end, function() return ("it's at %s and not %d"):format(tostring(which(player.get_snapshot())), n) end)
		near(player.get_snapshot().position_seconds, n * 1001 / 24000, 0.002)
		eq(player.get_snapshot().is_playing, false)
	end
	player.seek_to(middle(20))
	world.run(function() return which(player.get_snapshot()) == 20 end)
	for _, one in ipairs({ { 1, 21 }, { 3, 24 }, { -1, 23 }, { -9, 14 }, { -100, 0 }, { 1, 1 } }) do
		player.step_frames(one[1])
		is_at(one[2])
	end
	player.play()
	player.step_frames(1)
	eq(player.get_snapshot().is_playing, false)
	close()
end
function CHECKS.dragging(world, of)
	local speaker = of.speaker
	local player, close = of.open("small.mkv")
	player.play()
	world.run(function() return speaker.playing end)
	for _, n in ipairs({ 10, 20, 30, 38, 25 }) do player.scrub_to(middle(n)) end
	eq(speaker.playing.is_stopped, true)
	near(player.get_snapshot().position_seconds, middle(25), 1e-6)
	-- Once the hand rests, it's the right one.
	world.run(function() return which(player.get_snapshot()) == 25 end)
	eq(player.get_snapshot().is_playing, true)
	player.seek_to(1)
	world.run(function() return not speaker.playing.is_stopped end)
	speaker.move(0.1)
	near(player.get_snapshot().position_seconds, 1.1, 1e-3)
	player.pause()
	player.scrub_to(0.5)
	player.seek_to(0.5)
	eq(player.get_snapshot().is_playing, false)
	eq(speaker.playing.is_stopped, true)
	close()
end
function CHECKS.speed_and_volume(world, of)
	local speaker = of.speaker
	local player, close = of.open("small.mkv")
	player.set_volume(0.25)
	player.play()
	world.run(function() return speaker.playing end)
	eq(speaker.playing.volume, 0.25)
	player.set_volume(7)
	eq(speaker.playing.volume, 1)
	speaker.move(0.5)
	player.set_speed(2)
	world.run(function() return not speaker.playing.is_stopped end)
	near(player.get_snapshot().position_seconds, 0.5, 0.01)
	-- Half a second more of what's heard is a second of the film.
	speaker.move(0.5)
	near(player.get_snapshot().position_seconds, 1.5, 0.02)
	-- Pictures that would come too late are left out, but not where it stands.
	player.pause()
	world.run(function() return which(player.get_snapshot()) == 35 end)
	player.play()
	player.set_speed(1)
	world.run(function() return not speaker.playing.is_stopped end)
	near(player.get_snapshot().position_seconds, 1.5, 0.02)
	close()
end
function CHECKS.choosing(world, of)
	local player, close = of.open("texts.mkv")
	assert(#player.subtitle_tracks >= 1)
	eq(#player.get_snapshot().subtitle_lines, 0)
	local function reads(text) world.run(function() local line = player.get_snapshot().subtitle_lines[1] return line and line.text or nil == text end) eq(player.get_snapshot().subtitle_lines[1] and player.get_snapshot().subtitle_lines[1].text, text) end
	player.seek_to(17)
	eq(#player.get_snapshot().subtitle_lines, 0)
	player.select_subtitle_track(1)
	-- Line 3 is seen from 16 to 18.
	world.run(function() return #player.get_snapshot().subtitle_lines == 1 end)
	assert(player.get_snapshot().subtitle_lines[1].text:find("3", 1, true), player.get_snapshot().subtitle_lines[1].text)
	near(player.get_snapshot().subtitle_lines[1].start_seconds, 16, 1e-3)
	player.seek_to(19)
	eq(#player.get_snapshot().subtitle_lines, 0)
	player.seek_to(152)
	world.run(function() return #player.get_snapshot().subtitle_lines >= 1 end)
	near(player.get_snapshot().subtitle_lines[1].start_seconds, 151, 1e-3)
	player.select_subtitle_track(nil)
	eq(#player.get_snapshot().subtitle_lines, 0)
	close()
	player, close = of.open("small.mkv")
	-- Without sound, time goes on by itself.
	player.select_sound_track(nil)
	player.play()
	world.run(function() return player.get_snapshot().position_seconds > 0.2 end)
	eq(of.speaker.playing, nil)
	player.select_sound_track(1)
	world.run(function() return of.speaker.playing end)
	of.speaker.move(0.01)
	assert(of.speaker.playing.samples[0] * 32768 >= 1600)
	close()
end

local tests = neighbors.each(support, IMPLS, CHECKS)

-- Only our own plays what was just made.
local MADE = {}
function MADE.what_was_cut_together(world)
	local speaker = speakers(world)
	local opened = open(world, speaker, "small.mkv")
	local films = require("media.videos")
	local film = films.concatenate_videos({ films.trim_video(opened.video, 1, 1.5), films.trim_video(opened.video, 0, 0.5) }, 0)
	film.image = { discriminator = "color adjusted", input = film.image, brightness = 0.5, contrast = 1, saturation = 1, mixing_space = "sRGB" }
	local player = own_play(world, film, speaker)
	near(player.duration_seconds, 1, 1e-9)
	player.play()
	world.run(function() return speaker.playing end)
	speaker.move(0.25)
	-- 1.25 s of the original, half as bright: numbers of sRGB.
	local n = math.floor(1.25 * 24000 / 1001)
	local wanted = (4 * n) / 219 * 0.5
	player.pause()
	local value
	local ok = pcall(world.run, function() local image = player.get_snapshot().image value = image and image.rgba_values:get(0) / 65535 return value and math.abs(value - wanted) < 0.004 end)
	assert(ok, ("%s and not %g"):format(tostring(value), wanted))
	near(speaker.playing.samples[math.floor(0.2 * speaker.playing.sound.samples_per_second)] * 32768, 9600, 2)
	player.seek_to(0)
	player.play()
	speaker.move(0.8)
	near(speaker.playing.samples[math.floor(0.7 * speaker.playing.sound.samples_per_second)] * 32768, 1600, 2)
	player.close()
	opened.close()
end

-- What can't be painted or mixed doesn't stop the time.
function MADE.what_cannot_be_read(world)
	local speaker = speakers(world)
	local function broken(told_first) return function(...) local told = select(select("#", ...), ...) return require("results").deliver_later(world.tools, told, require("results").failed("it's broken")) end end
	local film = { duration_seconds = 1, image = { discriminator = "source", source = { width_px = 4, height_px = 4, duration_seconds = 1, read_image = broken() } }, frames_per_second = 10, sound_tracks = { { sound = { discriminator = "source", source = { channels = 1, samples_per_second = 8000, duration_seconds = 1, read_samples = broken() } } } }, subtitle_tracks = {}, chapters = {}, metadata_tags = {} }
	local player = own_play(world, film, speaker)
	player.play()
	world.run(function() return speaker.playing end)
	speaker.move(0.5)
	eq(speaker.playing.samples[100], 0)
	assert(player.get_snapshot().error_message:find("broken", 1, true))
	eq(player.get_snapshot().image, nil)
	speaker.move(1)
	world.run(function() return player.get_snapshot().has_ended end)
	player.close()
end
for name, test in pairs(neighbors.each(support, { by_our_own = function() end }, MADE)) do tests[name] = test end
return tests
