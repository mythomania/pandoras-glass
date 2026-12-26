-- The same checks for each impl of lua/sounds/sound_line.lua. What is played has to come back: an impl's world has a playing and a recording end of one cable, whatever that is made of.
--
--   own: { playing, recording: the SoundLines of both ends; delay_ms: how much the cable adds at most; end_it(): takes it away; bring_it_back(); is_when_away: what opening one is meanwhile;  is_told_when_slow: whether losses in recording are counted }
local surroundings = require("surroundings")

local M = { CHECKS = {} }
local CHECKS = M.CHECKS

-- Each sample says which one it is, so that one that is lost, doubled or moved is seen. Silence is none of them.
local function put(floats, at, index)
	floats:set(at * 2, (index % 4096 + 1) / 8192)
	floats:set(at * 2 + 1, math.floor(index / 4096) % 4096 / 8192)
end
local function index_in(floats, at)
	local low, high = floats:get(at * 2) * 8192, floats:get(at * 2 + 1) * 8192
	if low < 0.5 then return nil end
	return math.floor(low + 0.5) - 1 + math.floor(high + 0.5) * 4096
end

-- An Alsa in a process of its own. server: as in sounds.alsa_library, or nil for the cards
function M.alsa(world, support, server)
	local library = support.program("ALSA_LIBRARY")
	if not library then support.skip("there is no libasound (ALSA_LIBRARY)") end
	local start = require("apart.libraries").libraries({ c = support.libc, memory = support.memory, architecture = support.architecture, root = assert(support.files.realpath(support.root)), socket = world.sockets, now_ms = support.now_ms,
		log = function(text) error(text, 0) end })
	local own = require("sounds.alsa_library").open({ start = start, path = assert(support.files.realpath(library)), files = support.files, tools = world.tools, home = nil, server = server })
	world.also_close(own.close)
	return own
end

-- The lines of a JACK server, for programs that may write to /dev/shm. arguments: how jackd reaches its devices. playing, recording: the ports, without their number.
-- has_thru: JACK's own example that passes on what it gets has these ports. jackd's loopback can't be the cable: it copies while the player may be writing already (jack2 1.9.22, common/JackLoopbackDriver.cpp)
function M.jack(world, support, arguments, playing, recording, may_be_open, has_thru)
	local jackd, plugins, lines = world.need("jackd", "JACKD"), support.program("ALSA_PLUGINS"), require("sounds.jack_lines")
	if not plugins then support.skip("there are no plugins for ALSA (ALSA_PLUGINS)") end
	local reached, server = lines.server("made_up", require("linux.processes")(support.libc).uid(), plugins, may_be_open), nil
	local words = { "-n", "made_up", "-r" }
	for _, one in ipairs(arguments) do words[#words + 1] = one end
	local function made(port, is_recording)
		return lines.lines({ alsa = M.alsa(world, support, reached), name = "Tests", ports = { port .. "_1", port .. "_2" }, is_recording = is_recording, tools = world.tools, memory = support.memory })
	end
	local line, thru = made(playing, false), nil
	-- One that has ended can leave its socket, so only a line that opens says that the new one is there.
	local function ready()
		local last
		server = surroundings.start(world, jackd, words, { "JACK_NO_AUDIO_RESERVATION=1" }, nil)
		world.run(function()
			-- It ends if there is no server yet.
			if has_thru and not (thru and thru.is_running()) then thru = surroundings.start(world, world.need("jack_thru_client", "JACK_THRU"), { "thru", "made_up" }, { "JACK_NO_START_SERVER=1", "JACK_DEFAULT_SERVER=made_up" }, nil) end
			local got = world.ask(function(told) return line.open({ channels = 2, delay_ms = 100 }, told) end)
			if got.is == "done" then got.value.close() end
			last = got.why
			return got.is == "done"
		end, function() return tostring(last) .. "\n" .. server.said() end)
	end
	ready()
	return { playing = line, recording = made(recording, true), delay_ms = 80, is_told_when_slow = false, bring_it_back = ready, is_when_away = "not now", end_it = function()
		server.stop()
		if thru then thru.stop() end
	end, freeze = M.freezer(world, support, function() return server end) }
end

-- program: one of surroundings.start -> freeze(), which stops it without ending it and gives back what lets it go on
function M.freezer(world, support, find_program)
	return function()
		local process = assert(find_program().process)
		local function send(signal) assert(support.run(10, "kill", "-" .. signal, tostring(process))) end
		local is_frozen = true
		local function thaw()
			if is_frozen then send("CONT") end
			is_frozen = false
		end
		send("STOP")
		world.also_close(thaw)
		return thaw
	end
end

function M.open(world, lines, delay_ms) return world.value(function(told) return lines.open({ channels = 2, delay_ms = delay_ms }, told) end) end

-- Plays numbered samples from the first on, as many as there is room for.
function M.play(world, line, memory)
	local own = { written = 0, missed = {}, is_paused = false, rooms = 0 }
	own.running = line.follow({ started = function() own.is_started = true end, interrupted = function(why) own.why = why end, heard = function(happening)
		if happening.is == "missed" then own.missed[#own.missed + 1] = happening.lost_samples or -1 end
		if happening.is ~= "room" then return end
		own.rooms, own.room = own.rooms + 1, happening.samples
		if not own.is_paused then own.write(happening.samples) end
	end })
	function own.write(count)
		local floats = memory.Floats(count * 2)
		for i = 0, count - 1 do put(floats, i, own.written + i) end
		local taken = line.write(floats, count)
		own.written = own.written + taken
		return taken
	end
	return own
end
function M.record(line)
	local own = { count = 0, breaks = 0, missed = {}, run = 0, best = 0 }
	own.running = line.follow({ started = function() own.is_started = true end, interrupted = function(why) own.why = why end, heard = function(happening)
		if happening.is == "missed" then own.missed[#own.missed + 1] = happening.lost_samples or -1 end
		if happening.is ~= "samples" then return end
		own.count = own.count + happening.count
		for i = 0, happening.count - 1 do
			local index = index_in(happening.samples, i)
			if index then
				if own.last and index ~= own.last + 1 then own.breaks, own.run = own.breaks + 1, 0 end
				own.last, own.run = index, own.run + 1
				own.best = math.max(own.best, own.run)
			elseif own.last then own.silent = (own.silent or 0) + 1 end
		end
	end })
	return own
end

function M.mixer(world, own, support, logged)
	local output = require("sounds.mixed_output")({ lines = own.playing, tools = world.tools, memory = support.memory, log = function(text) logged[#logged + 1] = text end, channels = 2, delay_ms = 100 })
	world.also_close(function() output:close() end)
	return output
end

-- Plays short sounds one after another and records them. -> for each of them, how many ms it took from play until it began to come out, with what the cable adds, and which sample was the first that came
function M.find_waits(world, own, output, support, count, pause_ms, ready)
	local recording = M.open(world, own.recording, 60)
	local rate, waits, first = recording.samples_per_second, {}, nil
	local running = recording.follow({ started = function() ready = ready or function() end end, interrupted = function(why) error(why) end, heard = function(happening)
		if happening.is ~= "samples" or first then return end
		for i = 0, happening.count - 1 do
			local index = index_in(happening.samples, i)
			if index then
				first = { index = index, at_ms = world.tools.now_ms() - (recording.find_delay_samples() + happening.count - i) * 1000 / rate }
				return
			end
		end
	end })
	local function pause(ms)
		local until_ms = world.tools.now_ms() + ms
		world.run(function() return world.tools.now_ms() >= until_ms end)
	end
	pause(300)
	for i = 1, count do
		first = nil
		local began_ms = world.tools.now_ms()
		local playing = output:play({ rate = rate, channels = 2, count = math.floor(rate / 10), read = function(from, wanted)
			local floats = support.memory.Floats(wanted * 2)
			for k = 0, wanted - 1 do put(floats, k, from + k) end
			return floats
		end })
		world.run(function() return first and playing.is_over end)
		waits[i] = { ms = first.at_ms - first.index * 1000 / rate - began_ms, first = first.index, said_ms = output.find_wait_ms and output:find_wait_ms() }
		pause(pause_ms)
	end
	running.stop()
	recording.close()
	return waits
end

-- Whether a sound that answers a key is heard at once, whether all of it is, and whether the output says how long it takes.
function M.at_once(world, own, output, eq, support)
	output:keep_ready(true)
	local why
	world.run(function()
		why = output.problem
		return output:find_wait_ms()
	end, function() return tostring(why) end)
	-- One soon after the other, and after a while in which nothing is played.
	for _, pause_ms in ipairs({ 200, 2500 }) do
		local waits, times, less = M.find_waits(world, own, output, support, 5, pause_ms), {}, {}
		for i, one in ipairs(waits) do
			assert(one.first <= (own.monitor_loses or 0), one.first .. " samples were lost")
			times[i], less[i] = one.ms, one.ms - one.said_ms
		end
		table.sort(times)
		table.sort(less)
		-- The usual one, as the computer can be busy with other tests.
		local ms = times[3]
		assert(ms <= require("sounds.sound_output").AT_ONCE_MS + own.delay_ms, ms .. " ms")
		-- Whoever chooses goes by what is told, so it may be too much rather than too little.
		assert(less[3] <= 20, ("a sound takes %d ms more than is told"):format(less[3]))
		assert(less[3] >= -60, ("a sound takes %d ms less than is told"):format(-less[3]))
	end
end
function CHECKS.a_sound_at_once(world, own, eq, support)
	local output = M.mixer(world, own, support, {})
	M.at_once(world, own, output, eq, support)
	-- While something else plays, a sound has to wait for what is on its way, and it says so.
	local music = output:play({ rate = 48000, channels = 1, read = function(_, count) return support.memory.Floats(count) end })
	world.run(function() return output:find_wait_ms() > 60 end)
	music:stop()
	world.run(function() return output:find_wait_ms() < 50 end)
end
-- The server or the card goes away under a program that plays sounds, which goes on, and is heard again when it is back.
function CHECKS.what_goes_away_under_the_mixer(world, own, eq, support)
	local problems = {}
	local output = M.mixer(world, own, support, problems)
	local rate = 48000
	local playing = output:play({ rate = rate, channels = 2, count = rate * 600, read = function(from, count)
		local floats = support.memory.Floats(count * 2)
		for i = 0, count - 1 do put(floats, i, from + i) end
		return floats
	end })
	local function is_heard()
		local recording = M.open(world, own.recording, 100)
		local heard = M.record(recording)
		world.run(function() return heard.best > rate / 4 or heard.why end)
		eq(heard.why, nil)
		eq(recording.samples_per_second, rate)
		local back, at = heard.last + recording.find_delay_samples(), playing:heard()
		assert(math.abs(at - back) <= rate * (own.delay_ms + 60) / 1000, ("it is at %d, but %d was recorded"):format(at, back))
		recording.close()
		return at
	end
	local before = is_heard()
	eq(output.problem, nil)
	own.end_it()
	world.run(function() return output.problem end)
	eq(#problems > 0, true)
	-- Time goes on without it.
	local at, began_ms = playing:heard(), world.tools.now_ms()
	assert(at > before)
	world.run(function() return world.tools.now_ms() > began_ms + 1500 end)
	local went = (playing:heard() - at) / rate * 1000
	assert(went > 1300 and went < 2000, went .. " ms")
	own.bring_it_back()
	world.run(function() return not output.problem end, function() return output.problem end)
	assert(is_heard() > at + rate)
	eq(playing.is_over, false)
end

-- A server that no longer answers, but hasn't ended: nothing may wait for it.
function CHECKS.what_no_longer_answers(world, own, eq, support)
	if not own.freeze then support.skip("a card can't be there and not answer in a way that a test can bring about") end
	local recording, playing = M.open(world, own.recording, 100), M.open(world, own.playing, 100)
	local heard, played = M.record(recording), M.play(world, playing, support.memory)
	world.run(function() return heard.count > 0 and played.written > 10000 end)
	local thaw = own.freeze()
	local began_ms = world.tools.now_ms()
	world.run(function() return heard.why and played.why or world.tools.now_ms() > began_ms + 15000 end)
	eq(world.ask(function(told) return own.playing.open({ channels = 2, delay_ms = 100 }, told) end).is, "not now")
	thaw()
	assert(heard.why and played.why, ("recording: %s, playing: %s"):format(heard.why, played.why))
end

function CHECKS.what_is_played_comes_back(world, own, eq, support)
	local recording, playing = M.open(world, own.recording, 100), M.open(world, own.playing, 100)
	eq(recording.samples_per_second, playing.samples_per_second)
	eq(recording.write, nil)
	local heard = M.record(recording)
	world.run(function() return heard.is_started end)
	local played = M.play(world, playing, support.memory)
	local rate = playing.samples_per_second
	world.run(function() return heard.best >= rate or heard.why or played.why end, function() return ("%d in a row, %d breaks, %d rooms"):format(heard.best, heard.breaks, played.rooms) end)
	eq(heard.why or played.why, nil)
	assert(heard.breaks <= #heard.missed + #played.missed, ("%d breaks, but only %d and %d missed deadlines were told"):format(heard.breaks, #heard.missed, #played.missed))
	-- What is heard now, by both of them.
	local out, back = played.written - playing.find_delay_samples(), heard.last + recording.find_delay_samples()
	assert(math.abs(out - back) <= rate * (own.delay_ms + 30) / 1000, ("%d is heard, but %d was recorded"):format(out, back))
	-- Nobody follows: nothing is recorded.
	heard.running.stop()
	local count = heard.count
	local until_ms = world.tools.now_ms() + 300
	world.run(function() return world.tools.now_ms() > until_ms end)
	eq(heard.count, count)
	recording.close()
	playing.close()
end

-- As a program plays, with sounds and not with samples.
function CHECKS.through_the_mixer(world, own, eq, support)
	local recording = M.open(world, own.recording, 100)
	local heard = M.record(recording)
	world.run(function() return heard.is_started end)
	local rate, problems = recording.samples_per_second, {}
	local output = M.mixer(world, own, support, problems)
	local playing = output:play({ rate = rate, channels = 2, count = rate, read = function(from, count)
		local floats = support.memory.Floats(count * 2)
		for i = 0, count - 1 do put(floats, i, from + i) end
		return floats
	end })
	world.run(function() return playing.is_over end)
	local until_ms = world.tools.now_ms() + 300
	world.run(function() return world.tools.now_ms() > until_ms end)
	eq(playing:heard(), rate)
	eq(heard.last, rate - 1)
	assert(#problems + #heard.missed > 0 or heard.best == rate, ("%d in a row, %d breaks"):format(heard.best, heard.breaks))
	output:close()
	recording.close()
end

function CHECKS.the_delay(world, own, eq, support)
	local line = M.open(world, own.playing, 60)
	local rate = line.samples_per_second
	local most, least = 0, math.huge
	local played = M.play(world, line, support.memory)
	local function look(ms)
		most, least = 0, math.huge
		local until_ms = world.tools.now_ms() + ms
		world.run(function()
			local delay = line.find_delay_samples()
			most, least = math.max(most, delay), math.min(least, delay)
			return world.tools.now_ms() > until_ms
		end)
	end
	world.run(function() return played.written > rate / 2 or played.why end)
	eq(played.why, nil)
	eq(line.choose_delay ~= nil, own.chooses_delay == true)
	look(300)
	assert(most <= rate * (60 + own.delay_ms) / 1000 and most > rate * 20 / 1000, most .. " samples are on their way")
	if line.choose_delay then
		world.value(function(told) return line.choose_delay(200, told) end)
		look(300)
		look(300)
		assert(most > rate * 0.12 and most <= rate * (200 + own.delay_ms) / 1000, most .. " samples are on their way")
		eq(world.ask(function(told) return line.choose_delay(3600000, told) end).is, "failed")
		eq(world.ask(function(told) return line.choose_delay(0, told) end).is, "failed")
	end
	-- What wasn't asked for isn't taken.
	played.is_paused = true
	world.run(function() return played.room and line.write(support.memory.Floats(2 * rate * 10), rate * 10) < rate * 10 end)
	line.close()
	eq(line.write(support.memory.Floats(2), 1), 0)
	eq(world.ask(function(told) return own.playing.open({ channels = 3, delay_ms = 100 }, told) end).is, "failed")
	eq(world.ask(function(told) return own.playing.open({ channels = 2, delay_ms = 0 }, told) end).is, "failed")
end

function CHECKS.missed_deadlines_in_playing(world, own, eq, support)
	local line = M.open(world, own.playing, 50)
	local rate = line.samples_per_second
	local played = M.play(world, line, support.memory)
	world.run(function() return played.written > rate / 4 or played.why end)
	local before = #played.missed
	played.is_paused = true
	local until_ms = world.tools.now_ms() + 1000
	world.run(function() return world.tools.now_ms() > until_ms end)
	eq(line.find_delay_samples(), 0)
	played.is_paused = false
	assert(played.write(played.room) > 0)
	world.run(function() return #played.missed > before end)
	local lost = played.missed[before + 1]
	assert(lost == -1 or lost > rate * 0.7 and lost < rate * 2, lost .. " samples were missed")
	-- It goes on by itself.
	local written = played.written
	world.run(function() return played.written > written + rate / 2 or played.why end)
	eq(played.why, nil)
	line.close()
end

function CHECKS.missed_deadlines_in_recording(world, own, eq, support)
	local recording, playing = M.open(world, own.recording, 50), M.open(world, own.playing, 100)
	local heard, played = M.record(recording), M.play(world, playing, support.memory)
	local rate = recording.samples_per_second
	world.run(function() return heard.count > rate / 4 or heard.why end)
	local count, began_ms = heard.count, world.tools.now_ms()
	-- This program stops for a while, as one does that computes something.
	assert(support.run(20, "sleep", "4"))
	world.run(function() return heard.count > count + rate / 2 or heard.why end)
	local later_ms = world.tools.now_ms() + 1500
	world.run(function() return world.tools.now_ms() > later_ms end)
	eq(heard.why or played.why, nil)
	local lost = 0
	for _, one in ipairs(heard.missed) do lost = one >= 0 and lost + one or lost end
	if own.is_told_when_slow then
		-- All samples are either told or told to be lost.
		local wanted, got = (world.tools.now_ms() - began_ms) * rate / 1000, heard.count - count + lost
		assert(lost > 0, "nothing was lost")
		assert(math.abs(wanted - got) < rate * 0.3, ("%d samples and %d lost ones in the time of %d"):format(heard.count - count, lost, wanted))
	end
	recording.close()
	playing.close()
end

function CHECKS.one_that_is_in_use(world, own, eq)
	local line = M.open(world, own.playing, 100)
	local again = world.ask(function(told) return own.playing.open({ channels = 2, delay_ms = 100 }, told) end)
	eq(again.is, line.is_alone and "not now" or "done")
	if again.is == "done" then again.value.close() end
	line.close()
	-- As soon as it's closed, it's there again.
	M.open(world, own.playing, 100).close()
	-- One that nobody wants any more isn't left open.
	eq(world.ask(function(told)
		local running = own.playing.open({ channels = 2, delay_ms = 100 }, told)
		running.stop()
		return running
	end).is, "stopped")
	M.open(world, own.playing, 100).close()
end

function CHECKS.what_goes_away(world, own, eq, support)
	local recording, playing = M.open(world, own.recording, 100), M.open(world, own.playing, 100)
	local heard, played = M.record(recording), M.play(world, playing, support.memory)
	world.run(function() return heard.count > 0 and played.written > 0 end)
	own.end_it()
	world.run(function() return heard.why and played.why end)
	eq(playing.write(support.memory.Floats(2), 1), 0)
	local late = {}
	playing.follow({ started = function() late[#late + 1] = "started" end, heard = function() end, interrupted = function(why) late[#late + 1] = why end })
	world.run(function() return late[1] end)
	eq(late[1], played.why)
	assert(world.ask(function(told) return own.playing.open({ channels = 2, delay_ms = 100 }, told) end).is ~= "done")
	playing.close()
	recording.close()
	eq(world.ask(function(told) return own.playing.open({ channels = 2, delay_ms = 100 }, told) end).is, own.is_when_away)
	own.bring_it_back()
	local line = M.open(world, own.playing, 100)
	local again = M.play(world, line, support.memory)
	world.run(function() return again.written > 24000 or again.why end)
	eq(again.why, nil)
	line.close()
end
return M
