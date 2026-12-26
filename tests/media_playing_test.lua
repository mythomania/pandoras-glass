-- The players: the same tests for each impl of media.playing's Player, with the films of tests/film/ (tests/film_test.lua says what is in them) and a pretended speaker, whose time only the
-- tests move. Nothing is heard.
local copies = require("media.copies")
local folders = require("folders.folder")
local library_opener = require("media.library_opener")
local neighbors = require("neighbors")
local outputs = require("sound.output")
local own_player = require("media.own_player")
local processes = require("locked.process")
local support = ...
local memory, eq = support.memory, support.eq

-- `playing`: the last sound that began. move(to): lets it play until so many seconds were heard since it began. samples: what was heard since then.
local function speakers(world)
	local speaker = { count = 0 }
	function speaker:play(sound, options)
		local from = options.from or 0
		local one = { sound = sound, volume = options.volume, from = from, place = from, sent = from, samples = {}, is_stopped = false }
		function one:heard() return self.place end
		function one:stop() self.is_stopped = true end
		function one:set_volume(volume) self.volume = volume end
		self.playing, self.count = one, self.count + 1
		return one
	end
	function speaker.move(seconds)
		local one = speaker.playing
		local to = math.min(one.sound.count or math.huge, one.from + math.floor(seconds * one.sound.rate + 0.5))
		while one.sent < to do
			local count, samples = math.min(math.floor(one.sound.rate / 20), to - one.sent), nil
			world.run(function()
				samples = one.sound.read(one.sent, count)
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
	return assert(own_player({ tools = world.tools, memory = memory, painter = painter or require("media.own_painter")(world.tools, memory, nil), mixer = require("media.own_mixer")(world.tools, memory), sound = speaker, scale = 1 }, film))
end
local function open(world, speaker, name, folder)
	local own = world.directory()
	local start = processes({ c = support.libc, memory = memory, architecture = support.architecture, root = support.root, socket = world.sockets, read_file = function(path) return (support.files.read_file(path)) end, now_ms = support.now_ms, log = function(why) error(why, 0) end })
	local options = { files = support.files, memory = memory, root = support.root, socket = world.sockets, now_ms = support.now_ms, start = start }
	local opener = library_opener({ tools = world.tools, memory = memory, copies = copies.new({ tools = world.tools, place = world.shut_in_commands().place(own.path, "write"), folder = world.folder(own.path) }),
		open_picture = require("picture.picture")(options).open, open_film = require("film.film")(options), play_film = require("film.player")({ memory = memory, sound = speaker, wake = world.tools.wake, now_ms = support.now_ms }) })
	local file = world.value(function(told) return folders.find(world.folder(folder or support.root .. "/tests/film"), name, told) end).file
	return world.value(function(told) return opener.films.open(file, told) end).value
end

local IMPLS, CHECKS = {}, {}
-- A film of 64x32 that is blue, with a red corner at the top left, and says that it's to be turned by 90 degrees counterclockwise: then the corner is at the bottom left.
local function with_a_corner(world)
	local ffmpeg = require("commands.made.ffmpeg")
	local command, own, path = ffmpeg.itself, world.directory(), world.need("ffmpeg", "FFMPEG")
	local function run(...)
		local list, ending, said = { command.hide_banner(), command.loglevel("error") }, nil, {}
		for _, one in ipairs({ ... }) do list[#list + 1] = command.raw(one) end
		assert(assert(world.shut_in_commands().open(path)):run(command.call(list), { directory = world.shut_in_commands().place(own.path, "write") }, { said = function(bytes) said[#said + 1] = bytes end, ended = function(how) ending = how end }))
		world.run(function() return ending end)
		assert(ending.code == 0, table.concat(said))
	end
	run("-f", "lavfi", "-i", "color=0x0000ff:s=64x32:r=10:d=1,format=gbrp,drawbox=0:0:16:16:0xff0000:fill", "-c:v", "libx264", "-pix_fmt", "yuv420p", "plain.mp4")
	run("-display_rotation", "90", "-i", "plain.mp4", "-c", "copy", "corner.mp4")
	return own.path .. "/corner.mp4"
end
-- What gives a player of the film of that name, and what closes both.
local function impl(play)
	return function(world)
		local speaker = speakers(world)
		return { speaker = speaker, open = function(name, folder)
			local opened = open(world, speaker, name, folder)
			local player = require("media.playing_watched").Player(play(world, opened, speaker), world.watcher)
			return player, function()
				player.close()
				player.close()
				opened.close()
			end
		end }
	end
end
IMPLS.of_the_library = impl(function(_, opened) return opened.start_player() end)
IMPLS.of_our_own = impl(function(world, opened, speaker) return own_play(world, opened.film, speaker) end)

-- Which picture it is: number n has the brightness 16 + 4n of 16 to 235.
local function which(seen)
	local image = seen.image
	return image and math.floor(image.values:get((math.floor(image.frame.height_px / 2) * image.frame.width_px + math.floor(image.frame.width_px / 2)) * 4) / 257 * 219 / 255 / 4 + 0.5)
end
local function near(got, wanted, most, what) assert(math.abs(got - wanted) <= most, ("%s: %s and not %s"):format(what or "it is", got, wanted)) end
-- In the middle of picture n of small.mkv.
local function middle(n) return (n + 0.5) * 1001 / 24000 end

function CHECKS.pictures_follow_the_sound(world, of)
	local speaker = of.speaker
	local player, close = of.open("small.mkv")
	near(player.seconds, 2.002, 0.05)
	-- What would come too late is left out, if this machine is busy: then what is seen where it stands counts.
	local begun
	local function sees(n)
		local until_ms = support.now_ms() + 2000
		world.run(function() return which(player.look()) == n or support.now_ms() > until_ms end)
		if which(player.look()) == n then return end
		begun = player.look().at_seconds
		player.pause()
		world.run(function() return which(player.look()) == n end)
		player.play()
		world.run(function() return not speaker.playing.is_stopped end)
	end
	sees(0)
	eq(player.look().is_playing, false)
	eq(speaker.playing, nil)
	player.play()
	world.run(function() return speaker.playing end)
	begun = 0
	for n = 0, 44, 4 do
		speaker.move(middle(n) - begun)
		near(player.look().at_seconds, middle(n), 1e-3)
		sees(n)
	end
	-- Sample n is n / 32768.
	speaker.move(middle(44) - begun)
	local first = math.floor(begun * 8000 + 0.5)
	for i = 0, #speaker.playing.samples do near(speaker.playing.samples[i] * 32768, first + i, begun == 0 and 0 or 1) end
	-- It stands where it is.
	player.pause()
	eq(speaker.playing.is_stopped, true)
	local at = player.look().at_seconds
	near(at, middle(44), 1e-3)
	player.play()
	world.run(function() return not speaker.playing.is_stopped end)
	speaker.move(0.01)
	near(speaker.playing.samples[0] * 32768, at * 8000, 1)
	speaker.move(3)
	world.run(function() return player.look().is_over end)
	eq(player.look().is_playing, false)
	near(player.look().at_seconds, 2.002, 0.05)
	player.play()
	sees(0)
	eq(player.look().is_over, false)
	eq(player.look().problem, nil)
	close()
end
function CHECKS.turned_the_right_way(world, of)
	local folder, name = with_a_corner(world):match("^(.*)/([^/]+)$")
	local player, close = of.open(name, folder)
	local image
	world.run(function() image = player.look().image return image end)
	eq(image.frame.width_px, 32)
	local function red(x, y) return image.values:get((y * 32 + x) * 4) / 65535 end
	near(red(4, 60), 1, 0.03)
	for _, place in ipairs({ { 4, 4 }, { 28, 4 }, { 28, 60 } }) do near(red(place[1], place[2]), 0, 0.03) end
	close()
end
function CHECKS.goes_elsewhere(world, of)
	local speaker = of.speaker
	local player, close = of.open("small.mkv")
	for _, n in ipairs({ 30, 7, 40, 0 }) do
		player.go_to(middle(n))
		world.run(function() return which(player.look()) == n end)
		near(player.look().at_seconds, middle(n), 1e-6)
	end
	player.go_to(-5)
	eq(player.look().at_seconds, 0)
	player.play()
	world.run(function() return speaker.playing end)
	speaker.move(0.5)
	player.go_to(1.5)
	world.run(function() return not speaker.playing.is_stopped end)
	speaker.move(0.1)
	near(speaker.playing.samples[100] * 32768, 12100, 1e-3)
	near(player.look().at_seconds, 1.6, 1e-3)
	close()
end
function CHECKS.single_pictures(world, of)
	local player, close = of.open("small.mkv")
	local function is_at(n)
		world.run(function() return which(player.look()) == n end, function() return ("it's at %s and not %d"):format(tostring(which(player.look())), n) end)
		near(player.look().at_seconds, n * 1001 / 24000, 0.002)
		eq(player.look().is_playing, false)
	end
	player.go_to(middle(20))
	world.run(function() return which(player.look()) == 20 end)
	for _, one in ipairs({ { 1, 21 }, { 3, 24 }, { -1, 23 }, { -9, 14 }, { -100, 0 }, { 1, 1 } }) do
		player.step(one[1])
		is_at(one[2])
	end
	player.play()
	player.step(1)
	eq(player.look().is_playing, false)
	close()
end
function CHECKS.dragging(world, of)
	local speaker = of.speaker
	local player, close = of.open("small.mkv")
	player.play()
	world.run(function() return speaker.playing end)
	for _, n in ipairs({ 10, 20, 30, 38, 25 }) do player.drag_to(middle(n)) end
	eq(speaker.playing.is_stopped, true)
	near(player.look().at_seconds, middle(25), 1e-6)
	-- Once the hand rests, it's the right one.
	world.run(function() return which(player.look()) == 25 end)
	eq(player.look().is_playing, true)
	player.go_to(1)
	world.run(function() return not speaker.playing.is_stopped end)
	speaker.move(0.1)
	near(player.look().at_seconds, 1.1, 1e-3)
	player.pause()
	player.drag_to(0.5)
	player.go_to(0.5)
	eq(player.look().is_playing, false)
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
	near(player.look().at_seconds, 0.5, 0.01)
	-- Half a second more of what's heard is a second of the film.
	speaker.move(0.5)
	near(player.look().at_seconds, 1.5, 0.02)
	-- Pictures that would come too late are left out, but not where it stands.
	player.pause()
	world.run(function() return which(player.look()) == 35 end)
	player.play()
	player.set_speed(1)
	world.run(function() return not speaker.playing.is_stopped end)
	near(player.look().at_seconds, 1.5, 0.02)
	close()
end
function CHECKS.choosing(world, of)
	local player, close = of.open("texts.mkv")
	assert(#player.subtitles >= 1)
	eq(#player.look().lines, 0)
	local function reads(text) world.run(function() local line = player.look().lines[1] return line and line.text or nil == text end) eq(player.look().lines[1] and player.look().lines[1].text, text) end
	player.go_to(17)
	eq(#player.look().lines, 0)
	player.choose_subtitles(1)
	-- Line 3 is seen from 16 to 18.
	world.run(function() return #player.look().lines == 1 end)
	assert(player.look().lines[1].text:find("3", 1, true), player.look().lines[1].text)
	near(player.look().lines[1].at_seconds, 16, 1e-3)
	player.go_to(19)
	eq(#player.look().lines, 0)
	player.go_to(152)
	world.run(function() return #player.look().lines >= 1 end)
	near(player.look().lines[1].at_seconds, 151, 1e-3)
	player.choose_subtitles(nil)
	eq(#player.look().lines, 0)
	close()
	player, close = of.open("small.mkv")
	-- Without sound, time goes on by itself.
	player.choose_sound(nil)
	player.play()
	world.run(function() return player.look().at_seconds > 0.2 end)
	eq(of.speaker.playing, nil)
	player.choose_sound(1)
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
	local films = require("media.films")
	local film = films.joined({ films.part(opened.film, 1, 1.5), films.part(opened.film, 0, 0.5) }, 0)
	film.picture = { is = "recolored", picture = film.picture, brightness = 0.5, contrast = 1, saturation = 1, mixing = "sRGB" }
	local player = own_play(world, film, speaker)
	near(player.seconds, 1, 1e-9)
	player.play()
	world.run(function() return speaker.playing end)
	speaker.move(0.25)
	-- 1.25 s of the original, half as bright: numbers of sRGB.
	local n = math.floor(1.25 * 24000 / 1001)
	local wanted = (4 * n) / 219 * 0.5
	player.pause()
	local value
	local ok = pcall(world.run, function() local image = player.look().image value = image and image.values:get(0) / 65535 return value and math.abs(value - wanted) < 0.004 end)
	assert(ok, ("%s and not %g"):format(tostring(value), wanted))
	near(speaker.playing.samples[math.floor(0.2 * speaker.playing.sound.rate)] * 32768, 9600, 2)
	player.go_to(0)
	player.play()
	speaker.move(0.8)
	near(speaker.playing.samples[math.floor(0.7 * speaker.playing.sound.rate)] * 32768, 1600, 2)
	player.close()
	opened.close()
end
-- What can't be painted or mixed doesn't stop the time.
function MADE.what_cannot_be_read(world)
	local speaker = speakers(world)
	local function broken(told_first) return function(...) local told = select(select("#", ...), ...) return require("results").later(world.tools, told, require("results").failed("it's broken")) end end
	local film = { seconds = 1, picture = { is = "given", source = { width_px = 4, height_px = 4, seconds = 1, read = broken() } }, pictures_per_second = 10, sounds = { { sound = { is = "given", source = { channels = 1, samples_per_second = 8000, seconds = 1, read = broken() } } } }, subtitles = {}, chapters = {}, about = {} }
	local player = own_play(world, film, speaker)
	player.play()
	world.run(function() return speaker.playing end)
	speaker.move(0.5)
	eq(speaker.playing.samples[100], 0)
	assert(player.look().problem:find("broken", 1, true))
	eq(player.look().image, nil)
	speaker.move(1)
	world.run(function() return player.look().is_over end)
	player.close()
end
for name, test in pairs(neighbors.each(support, { by_our_own = function() end }, MADE)) do tests[name] = test end
return tests
