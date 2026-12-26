-- film.player with the films of tests/film/ (see tests/film_test.lua) and a pretended speaker, whose time only the tests move.
local films = require("film.film")
local outputs = require("sound.output")
local players = require("film.player")
local processes = require("locked.process")
local stretch = require("film.stretch")
local support = ...
local eq, memory, c = support.eq, support.memory, support.libc

local function fail(why) error(why, 0) end
local sockets, _, pair = support.connections(fail)
local idle, other_end = pair()
local start = processes({ c = c, memory = memory, architecture = support.architecture, root = support.root, socket = sockets,
	read_file = function(path) return (support.files.read_file(path)) end, now_ms = support.now_ms, log = fail })
-- Those that were started; how: what starts them.
local started, how = {}, start
local open_film = films({ files = support.files, memory = memory, root = support.root, socket = sockets, now_ms = support.now_ms, start = function(work)
	local process, why = how(work)
	started[#started + 1] = process
	return process, why
end })

local function wait_for(is_done, what)
	local give_up = support.now_ms() + 60000
	while not is_done() do
		assert(other_end.fd and support.now_ms() < give_up, "nothing happens: " .. (what or ""))
		idle:recv(16, 5)
	end
end

-- What plays: `playing`, the last one. Its test says how far it is.
local speaker = {}
function speaker:play(sound, options)
	local one = { sound = sound, volume = options.volume, place = 0, sent = 0, samples = {}, is_stopped = false }
	function one:heard() return self.place end
	function one:stop() self.is_stopped = true end
	function one:set_volume(volume) self.volume = volume end
	self.playing, self.count = one, (self.count or 0) + 1
	return one
end
-- Lets it play until n samples were heard.
local function hear(n)
	local one = speaker.playing
	while one.sent < n do
		local count, samples = math.min(441, n - one.sent), nil
		wait_for(function()
			samples = one.sound.read(one.sent, count)
			return samples
		end, "samples")
		for i = 0, count - 1 do one.samples[one.sent + i] = samples:get(i * one.sound.channels) end
		one.sent = one.sent + count
	end
	one.place = n
end

local play_film = players({ memory = memory, sound = speaker, wake = sockets.wake, now_ms = support.now_ms })
local function open(name, options, play)
	local film, why
	open_film({ path = support.root .. "/tests/film/" .. name }, function(...) film, why = ... end)
	wait_for(function() return film or why end)
	assert(film, why)
	speaker.playing = nil
	return (play or play_film)(film, options), film
end
local function close(player, film)
	player:close()
	player:close()
	film:close()
end

-- Which picture it is, as in tests/film_test.lua.
local function which(shown)
	return shown and math.floor(shown.px:get(math.floor(shown.h / 2) * shown.w + math.floor(shown.w / 2)) % 256 * 219 / 255 / 4 + 0.5)
end
-- Waits until picture n is the one that's seen.
local function see(player, n)
	wait_for(function() return which((player:now())) == n end, "picture " .. n)
end
-- The picture of small.mkv, whose times are whole milliseconds, that is seen after so many seconds.
local function seen_at(at)
	local n = 0
	while math.floor((n + 1) * 1001 / 24 + 0.5) / 1000 <= at + 1e-9 do n = n + 1 end
	return n
end
local function near(a, b, most) return math.abs(a - b) <= most end

local T = {}

T.the_pictures_follow_the_sound = function()
	local player, film = open("small.mkv")
	see(player, 0)
	eq(speaker.playing, nil)
	player:play()
	eq(player.is_playing, true)
	wait_for(function() return speaker.playing end)
	eq(speaker.playing.volume, 1)
	-- The film's sound has 8000 samples a second, and its sample n is n / 32768.
	for place = 0, 15500, 500 do
		hear(place)
		local _, at = player:now()
		assert(near(at, place / 8000, 1e-9))
		see(player, seen_at(place / 8000))
	end
	for i = 0, 15499 do eq(speaker.playing.samples[i] * 32768, i) end
	-- For a frame of the window that comes later.
	wait_for(function() return which((player:now(43))) == 47 end, "the next picture")
	local one = speaker.playing
	hear(17000)
	wait_for(function() return player.is_over end)
	eq(player.is_playing, false)
	eq(one.is_stopped, true)
	local shown, at = player:now()
	eq(which(shown), 47)
	assert(near(at, 2.002, 0.01), at)
	-- And from the beginning.
	player:play()
	see(player, 0)
	wait_for(function() return speaker.playing ~= one end)
	hear(100)
	eq(speaker.playing.samples[99] * 32768, 99)
	close(player, film)
	eq(player.problem, nil)
end

T.lines_that_are_pictures_follow_too = function()
	-- tests/film_test.lua describes drawn.mkv: number n is 40 + n wide, and in the first subtitles it begins at 2n.
	local player, film = open("drawn.mkv", { text = 1, at = 4.1 })
	local function wide() local line = player:lines()[1] return line and line.pictures[1].w end
	wait_for(function() return wide() == 42 end, "the third picture")
	eq(player:lines(), player:lines())
	player:go(2.2) wait_for(function() return wide() == 41 end, "the second picture")
	player:go(3.7) eq(wide(), nil)
	player:read(2) wait_for(function() return wide() == 41 end, "the second picture of the DVD")
	eq(player.problem, nil)
	close(player, film)
end

T.the_lines_follow_too = function()
	-- texts.mkv has no sound: the clock runs by itself. Line n begins at 5n + 1.
	local player, film = open("texts.mkv", { text = 1, at = 5.9 })
	local function text(ahead)
		local all = {}
		for i, line in ipairs(player:lines(ahead)) do all[i] = line.text end
		return table.concat(all, "|")
	end
	local function read(what)
		wait_for(function() return text() == what end, "lines that are " .. what)
	end
	read("Line 0")
	see(player, which((player:now())) or 0)
	player:play()
	eq(text(200), "Line 0|Line 1")
	read("Line 0|Line 1")
	-- The same table, so that nobody has to draw again.
	eq(player:lines(), player:lines())
	local _, at = player:now()
	assert(at >= 6 and at < 8, at)
	player:pause()
	player:go(100) eq(text(), "")
	player:go(151) read("Line 30")
	player:go(31.5) read("Line 6")
	-- While it's dragged, the last ones are shown where they belong, and others when the hand rests.
	player:go(37, true) eq(text(), "Line 7")
	player:go(171.5, true) eq(text(), "") read("Line 34")
	player:go(36.5) read("Line 7")
	-- The others, none, and those of another film.
	player:read(2) eq(text(), "") player:go(4.5) read("A SIGN!x|after")
	player:read(nil) eq(text(), "")
	local other, why
	open_film({ bytes = "1\n00:00:04,000 --> 00:00:05,000\nof another file\n\n" }, function(...) other, why = ... end)
	wait_for(function() return other or why end)
	player:read(1, assert(other, why)) read("of another file")
	assert(not pcall(player.read, player, 3))
	eq(player.problem, nil)
	close(player, film)
	other:close()
end

T.lines_that_cant_be_read = function()
	local player, film = open("texts.mkv", { text = 1 })
	local asked = 0
	function film:lines(_, _, _, done)
		asked = asked + 1
		sockets.wake(function() done(nil, "nobody reads") end, 0)
		return { cancel = function() end }
	end
	player:go(1)
	wait_for(function() return player.problem end)
	eq(player.problem, "nobody reads")
	-- It's tried a few times, and the film plays all the same.
	wait_for(function() return asked >= 5 end)
	player:play()
	local _, before = player:now()
	wait_for(function() return select(2, player:now()) > before + 0.3 end)
	eq(asked, 5) eq(#player:lines(), 0)
	close(player, film)
end

T.pausing_and_going_on = function()
	local player, film = open("small.mkv", { volume = 0.5, at = 0.5 })
	player:play()
	wait_for(function() return speaker.playing end)
	eq(speaker.playing.volume, 0.5)
	player:set_volume(0.25)
	eq(speaker.playing.volume, 0.25)
	hear(4000)
	eq(speaker.playing.samples[0] * 32768, 4000)
	-- The server had more than what was heard.
	speaker.playing.place = 2000
	player:pause()
	eq(speaker.playing.is_stopped, true)
	local _, at = player:now()
	eq(at, 0.75)
	idle:recv(16, 20)
	_, at = player:now()
	eq(at, 0.75)
	see(player, seen_at(0.75))
	player:play()
	hear(1000)
	eq(speaker.playing.samples[0] * 32768, 6000)
	close(player, film)
end

T.going_elsewhere = function()
	local player, film = open("small.mkv")
	player:play()
	wait_for(function() return speaker.playing end)
	local one = speaker.playing
	-- The last one counts.
	for _, at in ipairs({ 1.9, 0.1, 1.2, 0.3, 1.5 }) do player:go(at) end
	eq(one.is_stopped, true)
	wait_for(function() return speaker.playing ~= one end)
	hear(100)
	eq(speaker.playing.samples[0] * 32768, 12000)
	see(player, seen_at(1.5 + 100 / 8000))
	local count = speaker.count
	-- As somebody drags: a key frame soon, and when the hand rests, the picture itself. Silence until it's let go.
	player:go(1, true)
	player:go(1.1, true)
	local _, at = player:now()
	eq(at, 1.1)
	see(player, 26)
	eq(speaker.count, count)
	player:go(0.25)
	see(player, 6)
	wait_for(function() return speaker.count > count end)
	hear(10)
	eq(speaker.playing.samples[0] * 32768, 2000)
	-- Beyond both ends.
	player:pause()
	player:go(-3)
	see(player, 0)
	player:go(100)
	see(player, 47)
	close(player, film)
end

T.one_picture_after_the_other = function()
	local player, film = open("small.mkv")
	see(player, 0)
	player:step(1)
	see(player, 1)
	for _ = 1, 20 do player:step(1) end
	see(player, 21)
	player:step(-1)
	player:step(-1)
	see(player, 19)
	player:step(-9)
	see(player, 10)
	player:step(5)
	player:step(-3)
	see(player, 12)
	local shown, at = player:now()
	eq(at, shown.at)
	player:step(-100)
	see(player, 0)
	player:step(100)
	see(player, 47)
	-- From where it's playing, and on from there.
	player:go(1)
	player:play()
	wait_for(function() return speaker.playing end)
	hear(80)
	-- That is in picture 24.
	player:step(1)
	eq(player.is_playing, false)
	see(player, 25)
	close(player, film)
	assert(not attempt(function() player:go(0) return true end))
end

T.other_speeds = function()
	local player, film = open("small.mkv", { speed = 2 })
	player:play()
	wait_for(function() return speaker.playing end)
	hear(4000)
	local _, at = player:now()
	assert(near(at, 1, 1e-9))
	-- It had no time for those in between, and yet it stops at the right one.
	player:pause()
	see(player, 23)
	-- The sound goes up all the time, so it says where it is: at most 15 ms away, and as much again within a piece.
	for i = 0, 3999, 50 do assert(near(speaker.playing.samples[i] * 32768, 2 * i, 0.045 * 8000), "sample " .. i) end
	local one = speaker.playing
	player:set_speed(0.5)
	_, at = player:now()
	assert(near(at, 1, 1e-9))
	player:play()
	wait_for(function() return speaker.playing ~= one end)
	hear(1000)
	_, at = player:now()
	assert(near(at, 1.0625, 1e-9))
	assert(not attempt(function() player:set_speed(0) return true end))
	close(player, film)

	-- The pitch stays: as many waves, and no jumps.
	for _, speed in ipairs({ 0.5, 3 }) do
		local rate, hertz = 48000, 220
		local step = 2 * math.pi * hertz / rate
		local read = stretch(memory, rate, 2, speed, function(from, count)
			local out = memory.Floats(count * 2)
			for i = 0, count - 1 do
				out:set(2 * i, math.sin((from + i) * step))
				out:set(2 * i + 1, -math.sin((from + i) * step))
			end
			return out
		end)
		local waves, last = 0, 0
		for piece = 0, 99 do
			local some = read(piece * 480, 480)
			for i = 0, 479 do
				local v = some:get(2 * i)
				eq(some:get(2 * i + 1), -v)
				assert(near(v, last, 1.1 * step), "a jump")
				if last < 0 and v >= 0 then waves = waves + 1 end
				last = v
			end
		end
		assert(near(waves, hertz, 2), waves .. " waves")
	end
end

T.films_without_a_sound_or_without_pictures = function()
	local player, film = open("uneven.mp4")
	local count = speaker.count
	local before = support.now_ms()
	player:go(1.5)
	player:play()
	local last, seen = nil, {}
	wait_for(function()
		local shown = player:now()
		if shown and shown ~= last and shown.at > 1.4 then
			seen[#seen + 1] = which(shown)
			last = shown
		end
		return player.is_over
	end)
	eq(speaker.count, count)
	assert(support.now_ms() - before >= 480)
	eq(seen[#seen], 47)
	close(player, film)

	player, film = open("cover.flac")
	player:play()
	wait_for(function() return speaker.playing end)
	hear(12100)
	wait_for(function() return player.is_over end)
	local shown, at = player:now()
	eq(shown, nil)
	eq(at, 1.5)
	assert(not attempt(function() player:step(1) return true end))
	close(player, film)

	-- Without one that it has.
	player, film = open("small.mkv")
	player:listen(nil)
	count = speaker.count
	player:play()
	-- The clock runs by itself, so on a busy computer any of them can be left out. It has to go on, and stay with the clock.
	local shown_n, shown_at
	wait_for(function()
		local one, seen_until = player:now()
		shown_n, shown_at = which(one), seen_until
		return shown_n and shown_n >= 3
	end, "picture 3 or a later one")
	assert(shown_n <= seen_at(shown_at), "a picture before its time")
	eq(speaker.count, count)
	player:listen(1)
	wait_for(function() return speaker.count > count end)
	close(player, film)
end

T.a_film_that_does_not_come = function()
	local player, film = open("small.mkv")
	see(player, 0)
	-- As with a disk that doesn't answer.
	for _, process in ipairs(started) do c.kill(process.pid, c.SIGSTOP) end
	player:go(1.5)
	player:play()
	local before = support.now_ms()
	for _ = 1, 1000 do player:now() end
	player:go(1)
	player:pause()
	player:play()
	local shown, at = player:now()
	assert(support.now_ms() - before < 1000, "it waits")
	-- What was there stays.
	eq(which(shown), 0)
	eq(at, 1)
	for _, process in ipairs(started) do c.kill(process.pid, c.SIGCONT) end
	see(player, 23)
	close(player, film)
end

T.what_keeps_dying = function()
	local player, film = open("small.mkv")
	see(player, 0)
	-- Once: it goes on.
	c.kill(started[#started].pid, c.SIGKILL)
	player:go(1)
	see(player, 23)
	-- Always: it's given up soon, and the clock goes on to the end.
	how = function() return nil, "no more of these" end
	local count = #started
	for _, process in ipairs(started) do c.kill(process.pid, c.SIGKILL) end
	player:go(0.2)
	player:play()
	wait_for(function() return speaker.playing end)
	hear(16100)
	wait_for(function() return player.is_over end)
	eq(player.problem, "no more of these")
	eq(#started, count)
	for i = 0, 16000, 100 do eq(speaker.playing.samples[i], 0) end
	-- Going elsewhere tries again.
	how = start
	player:go(0.5)
	eq(player.problem, nil)
	see(player, 11)
	close(player, film)
end

T.its_size = function()
	local player, film = open("small.mkv", { size = { width = 32, height = 24 } })
	see(player, 0)
	eq(player:now().w, 32)
	player:resize({ width = 16, height = 12 })
	wait_for(function() return player:now().w == 16 end)
	player:resize(nil)
	wait_for(function() return player:now().w == 64 end)
	eq(which((player:now())), 0)
	close(player, film)
end

-- examples/film.lua in a pretended window: what's drawn is what the player shows, and the keys do what they say.
T.the_example = function()
	local raster = require("draw.raster")
	local win = { w = 128, h = 48 + 36 + 32, scale = 1, csd = true }
	local surface = raster.new(memory, win.w, win.h)
	local shown, player, logged, step = 0, nil, {}, nil
	function win:ready() return true end
	function win:show(list)
		list:replay(surface, 0, 0, 1, support.glyphs())
		shown = shown + 1
	end
	function win:close() self.is_closed = true end
	function win:begin_move() end
	function win:poll()
		idle:recv(16, 5)
		local ok, events = coroutine.resume(step)
		if not ok then error(events, 0) end
		return events or {}
	end
	-- Which picture is in the window: its middle, between the title and the bar.
	local function seen() return math.floor(surface.px:get((32 + 24) * win.w + 64) % 256 * 219 / 255 / 4 + 0.5) end
	local function until_seen(n)
		local give_up = support.now_ms() + 60000
		while seen() ~= n do
			assert(support.now_ms() < give_up, "picture " .. n .. " isn't seen, but " .. seen())
			coroutine.yield()
		end
	end
	local function press(key, text) coroutine.yield({ { type = "key", key = key, text = text or key } }) end
	local function pointer(kind, x, y, down) coroutine.yield({ { type = kind, x = x, y = y, button = 1, down = down } }) end
	step = coroutine.create(function()
		until_seen(0)
		eq(player.is_playing, true)
		press("space")
		eq(player.is_playing, false)
		press(".")
		until_seen(1)
		press(".") press(".") press(",")
		until_seen(2)
		press("right")
		until_seen(47)
		press("home")
		until_seen(0)
		press("9")
		assert(near(player.volume, 0.95, 1e-9))
		press("m")
		eq(player.volume, 0)
		press("]")
		assert(near(player.speed, 1.1, 1e-9))
		press("backspace")
		eq(player.speed, 1)
		-- The groove is as short as the window: its end is the film's.
		pointer("pointer_button", 12, win.h - 10, true)
		pointer("pointer_move", 100, win.h - 10)
		until_seen(47)
		pointer("pointer_button", 12, win.h - 10, false)
		until_seen(0)
		pointer("pointer_button", 60, 60, true)
		eq(player.is_playing, true)
		press("q")
	end)
	local wanted
	local run, faces = support.example("film"), support.fonts()
	local fonts = faces.list({ assert(faces.face(support.BUNDLED)) })
	run({ now_ms = support.now_ms, glyphs = support.glyphs(), memory = memory, wait = function() idle:recv(16, 5) return true end,
		open_window = function(options)
			wanted = options
			return win
		end, open_film = open_film, play_film = function(film)
			player = play_film(film)
			return player
		end }, fonts, support.root .. "/tests/film/small.mkv", function(text) logged[#logged + 1] = text end)
	eq(#logged, 0, logged[1])
	eq(wanted.title, "A small film")
	eq(win.is_closed, true)
	-- What isn't one.
	run({ wait = function() idle:recv(16, 5) return true end, open_film = open_film }, fonts, "/nowhere", function(text) logged[#logged + 1] = text end)
	assert(logged[1]:find("/nowhere can't be played: cannot open", 1, true), logged[1])
end

-- With the real output, and nobody at its other end.
T.without_a_sound_server = function()
	local out = outputs.output({ connect = function() return nil, "there is none" end, key = function() end, watch = sockets.watch, wake = sockets.wake,
		now_ms = support.now_ms, memory = memory, log = function() end, name = "Test", id = "org.example.Test" })
	local player, film = open("small.mkv", nil, players({ memory = memory, sound = out, wake = sockets.wake, now_ms = support.now_ms }))
	see(player, 0)
	-- Until the sound is there as well, which has to be read first.
	player:play()
	wait_for(function() return select(2, player:now()) > 0.1 end)
	for _ = 1, 3 do
		player:pause()
		local _, stood = player:now()
		local before = support.now_ms()
		player:play()
		wait_for(function() return select(2, player:now()) > stood + 0.05 end)
		local took = support.now_ms() - before
		assert(took < 500, "it goes on after " .. took .. " ms")
	end
	close(player, film)
	out:close()
end

-- tests/sound/servers runs this against a server that has only a pretended speaker.
T.on_a_real_server = function()
	local path = support.program("SOUND_SERVER")
	if not path then support.skip("SOUND_SERVER isn't set. tests/sound/servers does it") end
	local out = outputs.output({ connect = function() return sockets.connect(path, false, true) end,
		key = function() return support.read("/tmp/home/.config/pulse/cookie") end, watch = sockets.watch, wake = sockets.wake,
		now_ms = support.now_ms, memory = memory, log = function() end, name = "Test", id = "org.example.Test" })
	-- A new PulseAudio needs two seconds until it plays anything.
	local first = out:play({ rate = 44100, channels = 1, read = function(_, count) return memory.Floats(count) end })
	wait_for(function() return first:heard() > 4410 end, "the server")
	first:stop()
	local player, film = open("small.mkv", nil, players({ memory = memory, sound = out, wake = sockets.wake, now_ms = support.now_ms }))
	player:play()
	local seen, last, late, begun = 0, nil, 0, nil
	wait_for(function()
		local shown, at = player:now()
		if at > 0 and not begun then begun = support.now_ms() end
		if shown and shown ~= last then
			seen, last = seen + 1, shown
			late = math.max(late, at - shown.at)
		end
		return player.is_over
	end, "the end")
	local took = support.now_ms() - begun
	eq(player.problem, nil)
	eq(which(last), 47)
	-- What a busy machine leaves of it: nearly all, and in time.
	assert(seen > 40 and late < 0.1, seen .. " pictures, up to " .. late .. " s late")
	assert(near(took, 2002, 200), took .. " ms")
	close(player, film)
	out:close()
end

return T
