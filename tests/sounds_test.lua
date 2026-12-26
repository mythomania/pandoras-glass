-- Sound devices: the same tests for each impl of lua/sounds/sound_devices.lua, all with one real PipeWire of their own, whose devices are made up and heard by nobody. It reads none of this
-- computer's settings, which can add devices.
local neighbors = require("neighbors")
local running = require("repositories.running")
local surroundings = require("surroundings")
local support = ...

local DEVICES = [[
context.objects = [
	{ factory = adapter args = { factory.name = support.null-audio-sink node.name = speakers node.description = "Made up speakers" media.class = Audio/Sink audio.position = [ FL FR ] object.linger = true } }
	{ factory = adapter args = { factory.name = support.null-audio-sink node.name = headphones node.description = "Made up headphones" media.class = Audio/Sink audio.position = [ FL FR ] object.linger = true } }
	{ factory = adapter args = { factory.name = support.null-audio-sink node.name = microphone node.description = "Made up microphone" media.class = Audio/Source/Virtual audio.position = [ MONO ] object.linger = true } }
]]
local NO_HARDWARE = [[
wireplumber.profiles = { main = { hardware.audio = disabled hardware.bluetooth = disabled hardware.video-capture = disabled support.reserve-device = disabled support.portal-permissionstore = disabled support.logind = disabled } }
]]

-- -> { environment, play(): a program plays, end_it() }
local function server(world)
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
	return { environment = environment, control = function(...)
		local ok, said = support.run(10, "env", environment[1], world.need("pactl", "PACTL"), ...)
		assert(ok, said)
		return said
	end, end_it = first.stop, play = function()
		return surroundings.start(world, world.need("pacat", "PACAT"), { "--playback", "--client-name=Tests", "--stream-name=Something" }, environment, nil)
	end }
end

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
	local own = server(world)
	own.devices = require("sounds.pulse_audio")(runner(world, own.environment, "pactl", "PACTL"))
	return ready(world, own)
end
function IMPLS.pipewire(world)
	local own = server(world)
	own.devices = require("sounds.pipewire")({ wpctl = runner(world, own.environment, "wpctl", "WPCTL"), cli = runner(world, own.environment, "pw-cli", "PW_CLI"), dump = runner(world, own.environment, "pw-dump", "PW_DUMP"), metadata = runner(world, own.environment, "pw-metadata", "PW_METADATA") })
	return ready(world, own)
end
for _, name in ipairs({ "pulse_audio", "pipewire" }) do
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
