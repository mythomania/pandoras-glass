-- Lines of a sound server (lua/sounds/sound_line.lua), against a real PipeWire and a real JACK of their own, whose loudspeakers are made up and heard by nobody. What is played there is recorded from
-- them again. JACK keeps things in /dev/shm for all servers of a user, so each of its tests runs in a sandbox with another one. ALSA's lines need a card, so they are in tests/vm/sounds_test.lua.
local neighbors = require("neighbors")
local surroundings = require("surroundings")
local support = ...
local checks = support.made(support.root .. "/tests/sound_line_checks.lua")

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
	local plugins = pipewire:gsub("/bin/[^/]*$", "/lib/alsa-lib")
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
		return lines.lines({ alsa = checks.alsa(world, support, reached), name = "Tests", node = "speakers", is_recording = is_recording, tools = world.tools, memory = support.memory })
	end
	return { freeze = checks.freezer(world, support, function() return server end), playing = made(false), recording = made(true), delay_ms = 100, is_told_when_slow = false, end_it = function()
		manager.stop()
		server.stop()
	end, bring_it_back = start, is_when_away = "not now" }
end
-- Its dummy driver has no device.
local JACKS = {}
function JACKS.jack(world) return checks.jack(world, support, { "-d", "dummy", "-r", "48000", "-p", "512" }, "thru:input", "thru:output", false, true) end
local function also_watched(impls, name)
	-- Before the name, so that no test has a name that begins with that of another: a run in the sandbox is chosen by it.
	impls["watched_" .. name] = function(world)
		local own, watched = impls[name](world), require("sounds.sound_line_watched")
		own.playing, own.recording = watched.SoundLines(own.playing, world.watcher), watched.SoundLines(own.recording, world.watcher)
		return own
	end
end
also_watched(IMPLS, "pipewire")
also_watched(JACKS, "jack")
local CHECKS = {}
for name, check in pairs(checks.CHECKS) do CHECKS[name] = function(world, own, eq) return check(world, own, eq, support) end end
local tests, with_jack = neighbors.each(support, IMPLS, CHECKS), neighbors.each(support, JACKS, CHECKS)
if support.setting("SOUND_LINES_APART", 0) == 1 then return with_jack end
for name in pairs(with_jack) do
	tests[name] = function()
		local world = neighbors.new(support)
		local box, own, root = world.need("bwrap", "BWRAP"), world.directory(), assert(support.files.realpath(support.root))
		world.need("jackd", "JACKD")
		world.need("jack_thru_client", "JACK_THRU")
		local function run(...)
			return support.run(120, box, "--unshare-net", "--unshare-ipc", "--unshare-pid", "--die-with-parent", "--ro-bind", "/", "/", "--dev", "/dev", "--proc", "/proc", "--tmpfs", "/tmp", "--ro-bind", root, root, "--chdir", root,
				"--bind", own.path, own.path, "--setenv", "HOME", own.path, "--setenv", "XDG_RUNTIME_DIR", own.path, "--setenv", "TMPDIR", own.path, "--setenv", "TESTS_PART", "1/1", "--setenv", "SOUND_LINES_APART", "1", ...)
		end
		local is_there, said = run("true")
		if is_there then is_there, said = run(root .. "/bin/luajit", root .. "/tests/run.lua", "sound_lines: " .. name)
		else
			world.close()
			support.skip("JACK needs a /dev/shm of its own, and bwrap can't make one here: " .. said)
		end
		world.close()
		local why = said:match("SKIPPED [^:]*: [^:]*: ([^\n]*)")
		if why then support.skip(why) end
		if not is_there or not said:find("1 passed, 0 failed", 1, true) then error(said, 0) end
	end
end
return tests
