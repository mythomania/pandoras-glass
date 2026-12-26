-- How long a sound takes until it is heard (lua/sounds/sound_output.lua, find_wait_ms), for the output of PulseAudio's protocol, against a real PulseAudio and a real PipeWire of their own. What comes out
-- of their made up speakers is recorded by PulseAudio's plugin for ALSA, which says how old each sample is. That of the mixer is in tests/sound_line_checks.lua, for each kind of line.
local neighbors = require("neighbors")
local surroundings = require("surroundings")
local support = ...
local checks = support.made(support.root .. "/tests/sound_line_checks.lua")
local servers = support.made(support.root .. "/tests/sound_servers.lua")

local function made(server, monitor_loses)
	return function(world)
		local plugins = support.program("ALSA_PLUGINS")
		if not plugins then support.skip("there are no plugins for ALSA (ALSA_PLUGINS)") end
		local own = server(world, support)
		local environment = {}
		for _, one in ipairs(own.environment) do
			local name, value = one:match("^([^=]*)=(.*)$")
			environment[name] = value
		end
		environment.HOME = own.directory
		local alsa = checks.alsa(world, support, { socket = own.address, read = {}, write = { own.directory }, plugins = plugins, environment = environment, semaphores = false, may_be_open = false })
		own.recording = require("sounds.alsa_streams")({ alsa = alsa, name = "Tests", is_server = true, is_recording = true, tools = world.tools, memory = support.memory, recordings = nil, find_stream = function()
			return { name = "line", definition = ('pcm.line { type pulse server "unix:%s" device "speakers.monitor" }'):format(own.address), ports = "" }
		end })
		-- What the way back adds, as it is only told in pieces
		own.delay_ms, own.monitor_loses = 20, monitor_loses
		own.output = require("sound.output").output({ connect = function() return world.sockets.connect(own.address, false, true) end, key = function() return nil end, watch = world.sockets.watch, wake = world.tools.wake,
			now_ms = world.tools.now_ms, memory = support.memory, log = function() end, name = "Tests", id = "tests" })
		world.also_close(function() own.output:close() end)
		-- Until WirePlumber has chosen where it goes.
		surroundings.wait(world, function() return (support.run(10, "env", own.environment[1], world.need("pactl", "PACTL"), "set-default-sink", "speakers")) end)
		return own
	end
end

local CHECKS = {}
function CHECKS.a_sound_at_once(world, own, eq)
	-- PulseAudio's made up speakers begin with two seconds of silence, and what is recorded from them takes some sounds to find out how old it is.
	if own.monitor_loses then checks.find_waits(world, own, own.output, support, 5, 500) end
	checks.at_once(world, own, own.output, eq, support)
end

return neighbors.each(support, {
	-- What records PulseAudio's made up speakers misses up to 30 ms of the beginning, whoever plays: 56 to 720 samples with its own pacat, too.
	pulse_audio = made(servers.pulse_audio, 1440), pipewire = made(servers.pipewire, nil) }, CHECKS)
