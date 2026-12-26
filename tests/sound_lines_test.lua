-- Lines of a sound server (lua/sounds/sound_line.lua), against a real PipeWire of their own, whose loudspeakers are made up and heard by nobody. What is played there is recorded from them again.
-- Those of ALSA and JACK are in tests/vm/sounds_test.lua, as they need a card, or a /dev/shm that isn't the person's.
local neighbors = require("neighbors")
local surroundings = require("surroundings")
local support = ...
local checks = support.made(support.root .. "/tests/sound_line_checks.lua")

local ROOT = assert(support.files.realpath(support.root))
local SPEAKERS = [[
context.objects = [
	{ factory = adapter args = { factory.name = support.null-audio-sink node.name = speakers node.description = "Made up speakers" media.class = Audio/Sink audio.position = [ FL FR ] object.linger = true } }
]]
local NO_HARDWARE = [[

wireplumber.profiles = { main = { hardware.audio = disabled hardware.bluetooth = disabled hardware.video-capture = disabled support.reserve-device = disabled support.portal-permissionstore = disabled support.logind = disabled } }
]]

local IMPLS = {}
function IMPLS.pipewire(world)
	local own, pipewire, wireplumber = world.directory(), world.need("pipewire", "PIPEWIRE"), world.need("wireplumber", "WIREPLUMBER")
	local library, plugins = support.program("ALSA_LIBRARY"), pipewire:gsub("/bin/[^/]*$", "/lib/alsa-lib")
	if not library then support.skip("there is no libasound (ALSA_LIBRARY)") end
	if not support.files.stat(plugins) then support.skip("PipeWire has no plugin for ALSA") end
	local function given(name) return assert(support.files.read_file((pipewire:gsub("/bin/[^/]*$", "/share/pipewire/")) .. name)) end
	own.write("client.conf", given("client.conf"))
	own.write("wireplumber.conf", assert(support.files.read_file((wireplumber:gsub("/bin/[^/]*$", "/share/wireplumber/wireplumber.conf")))) .. NO_HARDWARE)
	own.write("pipewire.conf", (given("pipewire.conf"):gsub("\ncontext%.objects = %[\n", function() return "\n" .. SPEAKERS end)))
	local environment = { "XDG_RUNTIME_DIR=" .. own.path, "PIPEWIRE_CONFIG_DIR=" .. own.path, "WIREPLUMBER_CONFIG_DIR=" .. own.path, "XDG_STATE_HOME=" .. own.path, "DBUS_SESSION_BUS_ADDRESS=unix:path=/nonexistent",
		"DBUS_SYSTEM_BUS_ADDRESS=unix:path=/nonexistent" }
	local server, manager
	local function start()
		server = surroundings.start(world, pipewire, {}, environment, function() return support.files.stat(own.path .. "/pipewire-0") end)
		manager = surroundings.start(world, wireplumber, {}, environment, nil)
		surroundings.wait(world, function() return select(2, support.run(10, "env", environment[1], environment[2], world.need("pw-dump", "PW_DUMP"))):find("playback_FL", 1, true) end)
	end
	start()
	local lines = require("sounds.pipewire_lines")
	local function made(is_recording)
		local reached = lines.server({ directory = own.path, name = "Tests", plugins = plugins, settings = own.path, home = nil, may_be_open = false })
		reached.environment.DBUS_SESSION_BUS_ADDRESS, reached.environment.DBUS_SYSTEM_BUS_ADDRESS = "unix:path=/nonexistent", "unix:path=/nonexistent"
		if is_recording then reached.environment.PIPEWIRE_ALSA = '{ "node.name": "Tests", "stream.capture.sink": true }' end
		local begin = require("apart.libraries").libraries({ c = support.libc, memory = support.memory, architecture = support.architecture, root = ROOT, socket = world.sockets, now_ms = support.now_ms, log = function(text) error(text, 0) end })
		local alsa = require("sounds.alsa_library").open({ start = begin, path = assert(support.files.realpath(library)), files = support.files, tools = world.tools, home = nil, server = reached })
		world.also_close(alsa.close)
		return lines.lines({ alsa = alsa, name = "Tests", node = "speakers", is_recording = is_recording, tools = world.tools, memory = support.memory })
	end
	return { playing = made(false), recording = made(true), delay_ms = 100, is_told_when_slow = false, end_it = function()
		manager.stop()
		server.stop()
	end, bring_it_back = start, is_when_away = "not now" }
end
function IMPLS.pipewire_watched(world)
	local own, watched = IMPLS.pipewire(world), require("sounds.sound_line_watched")
	own.playing, own.recording = watched.SoundLines(own.playing, world.watcher), watched.SoundLines(own.recording, world.watcher)
	return own
end
local CHECKS = {}
for name, check in pairs(checks.CHECKS) do CHECKS[name] = function(world, own, eq) return check(world, own, eq, support) end end
return neighbors.each(support, IMPLS, CHECKS)
