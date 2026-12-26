-- Sound servers of a test's own, whose devices are made up and heard by nobody. They read none of this computer's settings, which can add devices.
--
--   pipewire(world, support), pulse_audio(world, support) -> { environment: for its programs; address: where it speaks PulseAudio's protocol, both do; directory; is_pipewire; ending: end_recording of
--     sounds.pulse_audio_ending; control(...): pactl; play(), record(from): a program plays or records; end_it() }. Both have speakers, headphones and a microphone
local surroundings = require("surroundings")

local DEVICES = [[
context.objects = [
	{ factory = adapter args = { factory.name = support.null-audio-sink node.name = speakers node.description = "Made up speakers" media.class = Audio/Sink audio.position = [ FL FR ] object.linger = true } }
	{ factory = adapter args = { factory.name = support.null-audio-sink node.name = headphones node.description = "Made up headphones" media.class = Audio/Sink audio.position = [ FL FR ] object.linger = true } }
	{ factory = adapter args = { factory.name = support.null-audio-sink node.name = microphone node.description = "Made up microphone" media.class = Audio/Source/Virtual audio.position = [ MONO ] object.linger = true } }
]]
local NO_HARDWARE = [[
wireplumber.profiles = { main = { hardware.audio = disabled hardware.bluetooth = disabled hardware.video-capture = disabled support.reserve-device = disabled support.portal-permissionstore = disabled support.logind = disabled } }
]]

local function programs(world, support, directory, environment, address, end_it)
	local ending = require("sounds.pulse_audio_ending")({ connect = function() return world.sockets.connect(address, false, true) end, key = function() return nil end, memory = support.memory, watch = world.sockets.watch,
		tools = world.tools, name = "Tests", id = "tests" })
	local function pacat(...) return surroundings.start(world, world.need("pacat", "PACAT"), { ... }, environment, nil) end
	return { environment = environment, directory = directory, address = address, ending = ending, control = function(...)
		local ok, said = support.run(10, "env", environment[1], world.need("pactl", "PACTL"), ...)
		assert(ok, said)
		return said
	end, end_it = end_it, play = function() return pacat("--playback", "--client-name=Tests", "--stream-name=Something") end,
		record = function(from) return pacat("--record", "--client-name=Listener", "--stream-name=A talk", "--device=" .. from) end }
end
local function server(world, support)
	local own = world.directory()
	local pipewire, wireplumber = world.need("pipewire", "PIPEWIRE"), world.need("wireplumber", "WIREPLUMBER")
	local function given(program, name) return assert(support.files.read_file(program:gsub("/bin/[^/]*$", "/share/") .. name)) end
	for _, name in ipairs({ "client.conf", "pipewire-pulse.conf" }) do own.write(name, given(pipewire, "pipewire/" .. name)) end
	local configured, count = given(pipewire, "pipewire/pipewire.conf"):gsub("\ncontext%.objects = %[\n", function() return "\n" .. DEVICES end)
	assert(count == 1)
	own.write("pipewire.conf", configured)
	own.write("wireplumber.conf", given(wireplumber, "wireplumber/wireplumber.conf") .. "\n" .. NO_HARDWARE)
	local environment = { "XDG_RUNTIME_DIR=" .. own.path, "PIPEWIRE_CONFIG_DIR=" .. own.path, "WIREPLUMBER_CONFIG_DIR=" .. own.path, "XDG_STATE_HOME=" .. own.path, "DBUS_SESSION_BUS_ADDRESS=unix:path=/nonexistent", "DBUS_SYSTEM_BUS_ADDRESS=unix:path=/nonexistent" }
	local function there(name) return function() return support.files.stat(own.path .. "/" .. name) end end
	local first = surroundings.start(world, pipewire, {}, environment, there("pipewire-0"))
	surroundings.start(world, wireplumber, {}, environment, nil)
	surroundings.start(world, world.need("pipewire-pulse", "PIPEWIRE_PULSE"), {}, environment, there("pulse/native"))
	local made = programs(world, support, own.path, environment, own.path .. "/pulse/native", first.stop)
	made.is_pipewire = true
	return made
end
-- The same for PulseAudio itself, without any of its modules for hardware.
local function pulse_server(world, support)
	local own = world.directory()
	local address = own.path .. "/native"
	local environment = { "PULSE_SERVER=unix:" .. address, "XDG_RUNTIME_DIR=" .. own.path, "PULSE_RUNTIME_PATH=" .. own.path, "PULSE_STATE_PATH=" .. own.path, "PULSE_CONFIG_PATH=" .. own.path, "HOME=" .. own.path,
		"DBUS_SESSION_BUS_ADDRESS=unix:path=/nonexistent", "DBUS_SYSTEM_BUS_ADDRESS=unix:path=/nonexistent" }
	local function sink(name, about) return ("--load=module-null-sink sink_name=%s sink_properties=\"device.description='%s'\""):format(name, about) end
	local server = surroundings.start(world, world.need("pulseaudio", "PULSEAUDIO"), { "-n", "--daemonize=no", "--exit-idle-time=-1", "--use-pid-file=no", "--disable-shm=yes", "--realtime=no", "--high-priority=no",
		sink("speakers", "Made up speakers"), sink("headphones", "Made up headphones"), "--load=module-null-source source_name=microphone description='Made up microphone'",
		"--load=module-native-protocol-unix auth-anonymous=1 socket=" .. address }, environment, function() return support.files.stat(address) end)
	return programs(world, support, own.path, environment, address, server.stop)
end

return { pipewire = server, pulse_audio = pulse_server }
