-- Sound devices: the same tests for each impl of lua/sounds/sound_devices.lua, each with a real PipeWire or PulseAudio of its own, whose devices are made up and heard by nobody. They read none of
-- this computer's settings, which can add devices.
local neighbors = require("neighbors")
local running = require("repositories.running")
local surroundings = require("surroundings")
local support = ...

local lines_checks = support.made(support.root .. "/tests/sound_line_checks.lua")
local servers = support.made(support.root .. "/tests/sound_servers.lua")

local function runner(world, environment, program, setting)
	return running.new({ tools = world.tools, program = assert(world.commands.open(world.need(program, setting))), place = world.commands.place(world.directory().path, "write"), environment = environment, is_busy = function() return false end })
end

local function find(all, name)
	for _, one in ipairs(all) do if one.name == name then return one end end
end

local IMPLS, CHECKS = {}, {}
-- Until WirePlumber has chosen what is usual.
local function ready(world, own)
	surroundings.wait(world, function()
		local got = world.ask(own.devices.list_outputs)
		if got.is ~= "done" then return false end
		local usual
		for _, one in ipairs(got.value) do usual = usual or one.is_usual end
		return usual and #got.value == 2
	end)
	return own
end
function IMPLS.pulse_audio(world)
	local own = servers.pipewire(world, support)
	own.devices = require("sounds.pulse_audio")(runner(world, own.environment, "pactl", "PACTL"), own.ending)
	return ready(world, own)
end
function IMPLS.pipewire(world)
	local own = servers.pipewire(world, support)
	own.devices = require("sounds.pipewire")({ wpctl = runner(world, own.environment, "wpctl", "WPCTL"), cli = runner(world, own.environment, "pw-cli", "PW_CLI"), dump = runner(world, own.environment, "pw-dump", "PW_DUMP"), metadata = runner(world, own.environment, "pw-metadata", "PW_METADATA") })
	return ready(world, own)
end
function IMPLS.real_pulse_audio(world)
	local own = servers.pulse_audio(world, support)
	own.devices = require("sounds.pulse_audio")(runner(world, own.environment, "pactl", "PACTL"), own.ending)
	return ready(world, own)
end
for _, name in ipairs({ "pulse_audio", "pipewire", "real_pulse_audio" }) do
	IMPLS[name .. "_watched"] = function(world)
		local own = IMPLS[name](world)
		own.devices = require("sounds.sound_devices_watched").SoundDevices(own.devices, world.watcher)
		return own
	end
end

function CHECKS.volume(world, own, eq)
	local speakers = find(world.value(own.devices.list_outputs), "Made up speakers")
	eq(world.value(speakers.levels.find_level).volume, 1)
	world.value(function(told) return speakers.levels.change_volume(0.4, told) end)
	world.value(function(told) return speakers.levels.change_is_muted(true, told) end)
	local level = surroundings.wait(world, function()
		local now = world.value(speakers.levels.find_level)
		return now.is_muted and now
	end)
	assert(math.abs(level.volume - 0.4) < 0.001, level.volume)
	eq(world.value(find(world.value(own.devices.list_outputs), "Made up headphones").levels.find_level).volume, 1)
	-- Which side is louder stays.
	own.control("set-sink-volume", "headphones", "65536", "32768")
	local headphones = find(world.value(own.devices.list_outputs), "Made up headphones")
	world.value(function(told) return headphones.levels.change_volume(0.5, told) end)
	assert(own.control("get-sink-volume", "headphones"):find("32768.*16384"), own.control("get-sink-volume", "headphones"))
	eq(world.ask(function(told) return speakers.levels.change_volume(-1, told) end).is, "failed")
	local microphone = world.value(own.devices.list_inputs)[1]
	eq(microphone.name, "Made up microphone")
	eq(#world.value(own.devices.list_inputs), 1)
	world.value(function(told) return microphone.levels.change_is_muted(true, told) end)
	surroundings.wait(world, function() return world.value(microphone.levels.find_level).is_muted end)
end
function CHECKS.the_usual_one(world, own, eq)
	local before = world.value(own.devices.list_outputs)
	local other = before[1].is_usual and before[2] or before[1]
	eq(other.is_usual, false)
	world.value(other.make_usual)
	surroundings.wait(world, function() return find(world.value(own.devices.list_outputs), other.name).is_usual end)
end
function CHECKS.what_plays(world, own, eq)
	eq(#world.value(own.devices.list_playing), 0)
	local program = own.play()
	local playing = surroundings.wait(world, function() return world.value(own.devices.list_playing)[1] end)
	eq(playing.program_name, "Tests")
	eq(playing.about, "Something")
	world.value(function(told) return playing.levels.change_volume(0.5, told) end)
	surroundings.wait(world, function() return math.abs(world.value(playing.levels.find_level).volume - 0.5) < 0.001 end)
	for _, device in ipairs(world.value(own.devices.list_outputs)) do world.value(function(told) return playing.move_to(device, told) end) end
	eq(world.ask(function(told) return playing.move_to(world.value(own.devices.list_inputs)[1], told) end).is, "failed")
	program.stop()
	surroundings.wait(world, function() return #world.value(own.devices.list_playing) == 0 end)
	eq(world.ask(playing.levels.find_level).is, "failed")
end
function CHECKS.who_records(world, own, eq)
	local function now()
		local got = world.value(own.devices.list_recording)
		eq(#got.losses, 1)
		return got.value
	end
	eq(#now(), 0)
	local said = 0
	local running_ = own.devices.follow({ started = function() said = 1 end, interrupted = function() end, heard = function() said = said + 1 end })
	world.run(function() return said > 0 end)
	local before, listener = said, own.record("microphone")
	local one = surroundings.wait(world, function() return now()[1] end)
	world.run(function() return said > before end)
	running_.stop()
	eq(one.program_name, "Listener")
	eq(one.about, "A talk")
	eq(one.from_name, "Made up microphone")
	eq(one.is_of_output, false)
	-- Another one only hears what is played.
	local other = own.record("speakers.monitor")
	surroundings.wait(world, function() return #now() == 2 end)
	local of_output = 0
	for _, own_ in ipairs(now()) do
		if own_.is_of_output then of_output = of_output + 1 end
		eq(own_.from_name:find(own_.is_of_output and "speakers" or "microphone", 1, true) ~= nil, true)
	end
	eq(of_output, 1)
	world.value(one.stop)
	surroundings.wait(world, function() return #now() == 1 end)
	eq(now()[1].is_of_output, true)
	-- Its program was told, and gave up.
	surroundings.wait(world, function() return not listener.is_running() end)
	eq(world.ask(one.stop).is, "failed")
	other.stop()
	surroundings.wait(world, function() return #now() == 0 end)
end
-- One of our own lines is among them, too, and its owner is told when somebody ends it.
function CHECKS.our_own_recording(world, own, eq)
	if not own.is_pipewire then support.skip("there are no lines that go through PulseAudio itself") end
	local reached = require("sounds.pipewire_lines").server({ directory = own.directory, name = "Ours", plugins = (world.need("pipewire", "PIPEWIRE"):gsub("/bin/[^/]*$", "/lib/alsa-lib")), settings = own.directory, home = nil, may_be_open = false })
	reached.environment.DBUS_SESSION_BUS_ADDRESS, reached.environment.DBUS_SYSTEM_BUS_ADDRESS = "unix:path=/nonexistent", "unix:path=/nonexistent"
	local lines = require("sounds.pipewire_lines").lines({ alsa = lines_checks.alsa(world, support, reached), name = "Ours", node = "microphone", is_recording = true, tools = world.tools, memory = support.memory })
	local recorded = lines_checks.record(lines_checks.open(world, lines, 100))
	local one = surroundings.wait(world, function() return world.value(own.devices.list_recording).value[1] end)
	eq(one.program_name, "Ours")
	eq(one.from_name, "Made up microphone")
	eq(recorded.why, nil)
	world.value(one.stop)
	world.run(function() return recorded.why end)
	eq(#world.value(own.devices.list_recording).value, 0)
	-- It can begin again.
	local again = lines_checks.record(lines_checks.open(world, lines, 100))
	world.run(function() return again.count > 0 end)
end
-- PipeWire is a JACK server as well, and what its programs take has no kind there.
function CHECKS.what_a_program_of_jack_records(world, own, eq)
	if not own.is_pipewire then support.skip("no program of JACK can reach PulseAudio") end
	local library = support.program("PIPEWIRE_JACK")
	if not library then support.skip("PipeWire's library for JACK's programs isn't here (PIPEWIRE_JACK)") end
	local environment = { "LD_LIBRARY_PATH=" .. library }
	for _, one in ipairs(own.environment) do environment[#environment + 1] = one end
	surroundings.start(world, world.need("jack_rec", "JACK_REC"), { "-f", own.directory .. "/recorded", "-d", "60", "-b", "16", "Made up microphone:capture_MONO" }, environment, nil)
	local one = surroundings.wait(world, function() return world.value(own.devices.list_recording).value[1] end)
	eq(one.program_name, "jackrec")
	eq(one.from_name, "Made up microphone")
	world.value(one.stop)
	surroundings.wait(world, function() return #world.value(own.devices.list_recording).value == 0 end)
end
function CHECKS.following(world, own, eq)
	local said, count = {}, 0
	local running_ = own.devices.follow({ started = function() said[#said + 1] = "started" end, interrupted = function() said[#said + 1] = "interrupted" end, heard = function() count = count + 1 end })
	world.run(function() return said[1] end)
	eq(said[1], "started")
	world.value(function(told) return world.value(own.devices.list_outputs)[1].levels.change_volume(0.3, told) end)
	world.run(function() return count > 0 end)
	own.end_it()
	world.run(function() return said[2] end)
	eq(said[2], "interrupted")
	eq(world.ask(own.devices.list_outputs).is, "not now")
	running_.stop()
end

return neighbors.each(support, IMPLS, CHECKS)
