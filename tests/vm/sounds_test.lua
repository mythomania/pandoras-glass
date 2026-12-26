-- ALSA without a sound server: lines and devices (lua/sounds/alsa_lines.lua, alsa_devices.lua) on cards that the kernel makes up. What is played on one end of snd-aloop is recorded at the other;
-- snd-dummy has a mixer, and plays to nobody. JACK's server has both ends of the first (lua/sounds/jack_lines.lua). ALSA's own programs are who else uses them.
local neighbors = require("neighbors")
local surroundings = require("surroundings")
local support = ...
local checks = support.made(support.root .. "/tests/sound_line_checks.lua")

local ROOT = assert(support.files.realpath(support.root))

local function run(...)
	local ok, said = support.run(30, "env", "PATH=/run/current-system/sw/bin", ...)
	assert(ok, said)
	return said
end
-- An Alsa in a process of its own.
local function alsa(world, server)
	local start = require("apart.libraries").libraries({ c = support.libc, memory = support.memory, architecture = support.architecture, root = ROOT, socket = world.sockets, now_ms = support.now_ms, log = function(text) error(text, 0) end })
	local own = require("sounds.alsa_library").open({ start = start, path = assert(support.files.realpath(support.program("ALSA_LIBRARY", "libasound.so.2"))), files = support.files, tools = world.tools, home = world.home, server = server })
	world.also_close(own.close)
	return own
end
-- As a card that is pulled out, and plugged in again.
local function away(world, name)
	local driver = "/sys/bus/platform/drivers/" .. name
	local is_away = false
	local function set(what) run("sh", "-c", 'echo "$1" > "$2"', "sh", name .. ".0", driver .. "/" .. what) end
	world.also_close(function() if is_away then set("bind") end end)
	return function()
		is_away = true
		-- It waits until nobody has the card open any more.
		surroundings.start(world, "/run/current-system/sw/bin/sh", { "-c", 'echo "$1" > "$2"', "sh", name .. ".0", driver .. "/unbind" }, {}, function() return not support.files.stat("/proc/asound/" .. (name == "snd_dummy" and "Dummy" or "Loopback")) end)
	end, function()
		set("bind")
		is_away = false
	end
end

local LINES = {}
function LINES.alsa(world)
	local own, lines = alsa(world), require("sounds.alsa_lines")
	local function at(device, is_recording) return lines({ alsa = own, card = "Loopback", device = device, is_recording = is_recording, tools = world.tools, memory = support.memory }) end
	local end_it, bring_it_back = away(world, "snd_aloop")
	return { playing = at(0, false), recording = at(1, true), delay_ms = 40, end_it = end_it, bring_it_back = bring_it_back, is_when_away = "failed", is_told_when_slow = true, chooses_delay = true, break_it = own.close }
end
local function watched(make)
	return function(world)
		local own, wrappers = make(world), require("sounds.sound_line_watched")
		own.playing, own.recording, own.is_watched = wrappers.SoundLines(own.playing, world.watcher), wrappers.SoundLines(own.recording, world.watcher), true
		return own
	end
end
LINES.alsa_watched = watched(LINES.alsa)
local JACKS = {}
function JACKS.jack(world)
	local jackd, plugins, lines = world.need("jackd", "JACKD"), assert(support.program("ALSA_PLUGINS")), require("sounds.jack_lines")
	local user_id = require("linux.processes")(support.libc).uid()
	-- The kernel of this computer can't limit sockets yet.
	local reached, server = lines.server("made_up", user_id, plugins, true), nil
	local function start()
		server = surroundings.start(world, jackd, { "-n", "made_up", "-r", "-d", "alsa", "-P", "hw:Loopback,0", "-C", "hw:Loopback,1", "-r", "48000", "-p", "512", "-n", "3" }, { "JACK_NO_AUDIO_RESERVATION=1" },
			nil)
	end
	local function made(way, is_recording)
		return lines.lines({ alsa = alsa(world, reached), name = "Tests", ports = { "system:" .. way .. "_1", "system:" .. way .. "_2" }, is_recording = is_recording, tools = world.tools, memory = support.memory })
	end
	local playing = made("playback", false)
	-- One that has ended can leave its socket, so only a line that opens says that the new one is there.
	local function ready()
		local last
		start()
		world.run(function()
			local got = world.ask(function(told) return playing.open({ channels = 2, delay_ms = 100 }, told) end)
			if got.is == "done" then got.value.close() end
			last = got.why
			return got.is == "done"
		end, function() return tostring(last) .. "\n" .. server.said() end)
	end
	ready()
	return { playing = playing, recording = made("capture", true), delay_ms = 80, is_told_when_slow = false, bring_it_back = ready, is_when_away = "not now", end_it = function() server.stop() end }
end
JACKS.jack_watched = watched(JACKS.jack)
local LINE_CHECKS, SERVER_CHECKS = {}, {}
for name, check in pairs(checks.CHECKS) do 	LINE_CHECKS[name] = function(world, own, eq) return check(world, own, eq, support) end
	SERVER_CHECKS[name] = LINE_CHECKS[name]
end

-- What other programs hear of it, in a format that isn't ours. The cable takes only one format, so the card has to be converted for.
function LINE_CHECKS.other_programs(world, own, eq)
	local directory = world.directory()
	local arecord, aplay = world.need("arecord", "ARECORD"), world.need("aplay", "APLAY")
	local file = directory.path .. "/recorded"
	local listening = surroundings.start(world, arecord, { "-q", "-D", "hw:Loopback,1", "-t", "raw", "-f", "S16_LE", "-r", "48000", "-c", "2", file }, {}, function() return support.files.stat(file) end)
	local line = checks.open(world, own.playing, 100)
	local played = checks.play(world, line, support.memory)
	world.run(function() return played.written > 48000 or played.why end)
	eq(played.why, nil)
	line.close()
	listening.stop()
	local bytes, run_, best, last = support.read(file), 0, 0, nil
	for at = 1, #bytes - 3, 4 do
		local a, b, c, d = bytes:byte(at, at + 3)
		local low, high = a + b * 256, c + d * 256
		local index = low > 0 and low < 32768 and low % 4 == 0 and low / 4 - 1 + high / 4 * 4096 or nil
		run_ = index and last and index == last + 1 and run_ + 1 or 0
		last, best = index, math.max(best, run_)
	end
	assert(best > 20000, best .. " samples in a row")
	-- And the other way. It has to come first, as the cable then takes only its format.
	local samples = {}
	for i = 0, 479999 do
		local low = (i % 4096 + 1) * 4
		local high = math.floor(i / 4096) * 4
		samples[i + 1] = string.char(low % 256, math.floor(low / 256), high % 256, math.floor(high / 256))
	end
	directory.write("played", table.concat(samples))
	surroundings.start(world, aplay, { "-q", "-D", "hw:Loopback,0", "-t", "raw", "-f", "S16_LE", "-r", "48000", "-c", "2", directory.path .. "/played" }, {}, function()
		return (support.files.read_file("/proc/asound/Loopback/pcm0p/sub0/status") or ""):find("RUNNING", 1, true)
	end)
	local recording = checks.open(world, own.recording, 100)
	local heard = checks.record(recording)
	world.run(function() return heard.best > 40000 or heard.why end, function() return heard.best .. " in a row" end)
	recording.close()
end
-- Its process is killed, as when a library breaks.
function LINE_CHECKS.a_process_that_ends(world, own, eq)
	local line = checks.open(world, own.playing, 100)
	local played = checks.play(world, line, support.memory)
	world.run(function() return played.written > 0 end)
	own.break_it()
	world.run(function() return played.why end)
	checks.open(world, own.playing, 100).close()
end
function LINE_CHECKS.what_is_told_of_it(world, own, eq)
	if not own.is_watched then support.skip("nobody watches") end
	local line = checks.open(world, own.playing, 50)
	local played = checks.play(world, line, support.memory)
	world.run(function() return played.rooms > 5 end)
	played.is_paused = true
	local until_ms = world.tools.now_ms() + 500
	world.run(function() return world.tools.now_ms() > until_ms end)
	played.write(10)
	world.run(function() return played.missed[1] end)
	played.running.stop()
	line.close()
	local to_text, all = require("sounds.sound_line_watched").to_text, {}
	for i, one in ipairs(world.log) do all[i] = to_text(one.call) end
	local text = table.concat(all, "\n")
	assert(text:find(": open(", 1, true) and text:find("Missed", 1, true) and text:find("stopped", 1, true) and text:find(": close() -> done", 1, true), text)
	assert(not text:lower():find("room", 1, true) and #all < 14, text)
end

local DEVICES = {}
function DEVICES.alsa_devices(world)
	local end_it, bring_it_back = away(world, "snd_dummy")
	local own = alsa(world)
	return { break_it = own.close, devices = require("sounds.alsa_devices")({ alsa = own, files = support.files, tools = world.tools }), end_it = end_it, bring_it_back = bring_it_back }
end
function DEVICES.alsa_devices_watched(world)
	local own = DEVICES.alsa_devices(world)
	own.devices = require("sounds.sound_devices_watched").SoundDevices(own.devices, world.watcher)
	return own
end
local function find(all, name)
	for _, one in ipairs(all) do if one.name == name then return one end end
end
local function amixer(...) return run("amixer", "-c", "Dummy", ...) end

local DEVICE_CHECKS = {}
function DEVICE_CHECKS.what_there_is(world, own, eq)
	local outputs, inputs = world.value(own.devices.list_outputs), world.value(own.devices.list_inputs)
	eq(#outputs, 3)
	eq(#inputs, 3)
	local usual = 0
	for _, one in ipairs(outputs) do
		usual = usual + (one.is_usual and 1 or 0)
		eq(one.make_usual, nil)
		eq(#one.plugs, 0)
	end
	eq(usual, 1)
	assert(find(outputs, "Dummy").levels and find(inputs, "Dummy").levels)
	-- It has no controls that say how loud.
	eq(find(outputs, "Loopback, Loopback PCM (0)").levels, nil)
end
function DEVICE_CHECKS.levels(world, own, eq)
	local levels = find(world.value(own.devices.list_outputs), "Dummy").levels
	amixer("-q", "sset", "Master", "0dB")
	local function volume() return world.value(levels.find_level).volume end
	assert(math.abs(volume() - 1) < 0.001, volume())
	eq(world.value(levels.find_level).is_muted, false)
	world.value(function(told) return levels.change_volume(0.5, told) end)
	assert(math.abs(volume() - 0.5) < 0.01, volume())
	-- 60 dB for ten times as loud
	local said = amixer("sget", "Master")
	assert(math.abs(tonumber(said:match("%[(%-[%d.]+)dB%]")) + 18.06) < 0.31, said)
	-- Which side is louder stays.
	amixer("-q", "sset", "Master", "0dB,-9dB")
	world.value(function(told) return levels.change_volume(0.5, told) end)
	said = amixer("sget", "Master")
	local left, right = said:match("Left:.-%[(%-[%d.]+)dB%].*Right:.-%[(%-[%d.]+)dB%]")
	assert(math.abs(left - right - 9) < 0.61, said)
	world.value(function(told) return levels.change_volume(0, told) end)
	assert(volume() < 0.2, volume())
	eq(world.ask(function(told) return levels.change_volume(-1, told) end).is, "failed")
	-- This card can only turn off what it records.
	eq(levels.change_is_muted, nil)
	local microphone = find(world.value(own.devices.list_inputs), "Dummy").levels
	for _, is_muted in ipairs({ true, false }) do
		world.value(function(told) return microphone.change_is_muted(is_muted, told) end)
		eq(world.value(microphone.find_level).is_muted, is_muted)
	end
end
-- Controls that a program adds are as good as the card's own.
function DEVICE_CHECKS.plugs(world, own, eq)
	local directory = world.directory()
	directory.write("state", [[
state.Dummy {
	control.90 {
		iface MIXER
		name 'Input Source'
		value 'Rear Mic'
		comment {
			access 'read write user'
			type ENUMERATED
			count 1
			item.0 'Front Mic'
			item.1 'Rear Mic'
			item.2 Line
		}
	}
}
]])
	support.run(20, "env", "PATH=/run/current-system/sw/bin", "alsactl", "-f", directory.path .. "/state", "restore", "Dummy")
	local function plugs() return find(world.value(own.devices.list_inputs), "Dummy").plugs end
	local all = plugs()
	eq(#all, 3, amixer("controls"))
	eq(all[1].name .. ", " .. all[2].name .. ", " .. all[3].name, "Front Mic, Rear Mic, Line")
	eq(all[2].is_used, true)
	eq(all[2].is_plugged_in, nil)
	world.value(all[3].choose)
	eq(plugs()[3].is_used, true)
	eq(plugs()[2].is_used, false)
	assert(amixer("sget", "Input Source"):find("Item0: 'Line'", 1, true))
end
function DEVICE_CHECKS.what_plays(world, own, eq)
	eq(#world.value(own.devices.list_playing), 0)
	local program = surroundings.start(world, world.need("aplay", "APLAY"), { "-q", "-D", "hw:Dummy", "-t", "raw", "-f", "S16_LE", "-r", "48000", "-c", "2", "/dev/zero" }, {}, nil)
	local playing = surroundings.wait(world, function() return world.value(own.devices.list_playing)[1] end)
	-- Nixpkgs wraps it.
	assert(playing.program_name:find("aplay", 1, true), playing.program_name)
	eq(playing.levels, nil)
	eq(playing.move_to, nil)
	program.stop()
	surroundings.wait(world, function() return #world.value(own.devices.list_playing) == 0 end)
end
function DEVICE_CHECKS.following(world, own, eq)
	amixer("-q", "sset", "Master", "80%")
	local said, count = {}, 0
	local running = own.devices.follow({ started = function() said[#said + 1] = "started" end, interrupted = function() said[#said + 1] = "interrupted" end, heard = function() count = count + 1 end })
	world.run(function() return said[1] end)
	eq(said[1], "started")
	local function next_one(what, change)
		-- What came before is over.
		local quiet, last = world.tools.now_ms() + 200, count
		world.run(function()
			if count ~= last then quiet, last = world.tools.now_ms() + 200, count end
			return world.tools.now_ms() > quiet
		end)
		change()
		world.run(function() return count > last end, function() return "nothing is told of " .. what end)
	end
	next_one("a volume", function() amixer("-q", "sset", "Master", "50%") end)
	local program
	next_one("a program that begins", function() program = surroundings.start(world, world.need("aplay", "APLAY"), { "-q", "-D", "hw:Dummy", "-t", "raw", "-f", "S16_LE", "-r", "48000", "-c", "2", "/dev/zero" }, {}, nil) end)
	next_one("a program that ends", function() program.stop() end)
	next_one("a card that goes away", own.end_it)
	surroundings.wait(world, function() return not find(world.value(own.devices.list_outputs), "Dummy") end)
	next_one("a card that is there again", own.bring_it_back)
	surroundings.wait(world, function() return find(world.value(own.devices.list_outputs), "Dummy") end)
	next_one("a volume of the new one", function() amixer("-q", "sset", "Master", "60%") end)
	own.break_it()
	world.run(function() return said[3] end)
	eq(said[2] .. ", " .. said[3], "interrupted, started")
	next_one("a volume after that", function() amixer("-q", "sset", "Master", "50%") end)
	running.stop()
end

local tests = neighbors.each(support, LINES, LINE_CHECKS)
for name, test in pairs(neighbors.each(support, JACKS, SERVER_CHECKS)) do tests[name] = test end
for name, test in pairs(neighbors.each(support, DEVICES, DEVICE_CHECKS)) do tests[name] = test end
return tests
