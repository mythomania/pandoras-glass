-- What gives sound and what takes it: the same tests for each impl of lua/sounds/connections.lua, against a real server of its own, whose devices are made up.
local neighbors = require("neighbors")
local running = require("repositories.running")
local surroundings = require("surroundings")
local support = ...

local IMPLS, CHECKS = {}, {}

-- JACK keeps things in /dev/shm for all servers of a user, so all that belongs to it runs with another one.
function IMPLS.jack(world)
	local own, box = world.directory(), world.need("bwrap", "BWRAP")
	local bus = surroundings.bus(world, support)
	local programs = {}
	for name, variable in pairs({ jackdbus = "JACKDBUS", jack_midiseq = "JACK_MIDISEQ", jack_metro = "JACK_METRO" }) do programs[name] = world.need(name, variable) end
	for _, name in ipairs({ "shm", "home" }) do assert(support.run(10, "mkdir", own.path .. "/" .. name)) end
	local function start(name, arguments, is_ready)
		local list = { "--unshare-net", "--unshare-ipc", "--die-with-parent", "--clearenv", "--setenv", "DBUS_SESSION_BUS_ADDRESS", bus.address, "--setenv", "HOME", own.path .. "/home", "--setenv", "XDG_RUNTIME_DIR", own.path, "--setenv", "JACK_NO_AUDIO_RESERVATION", "1",
			"--setenv", "JACK_NO_START_SERVER", "1", "--ro-bind", "/", "/", "--dev", "/dev", "--bind", own.path .. "/shm", "/dev/shm", "--bind", own.path, own.path, programs[name] }
		for _, one in ipairs(arguments) do list[#list + 1] = one end
		return surroundings.start(world, box, list, {}, is_ready)
	end
	start("jackdbus", { "auto" }, nil)
	local service = bus.connect().service("org.jackaudio.service")
	local object, is_there = service.object("/org/jackaudio/Controller"), false
	service.there(function(now) is_there = now end)
	surroundings.wait(world, function() return is_there end)
	local function control(interface, member, signature, write)
		local answer, trouble
		object.call({ interface = "org.jackaudio." .. interface, member = member, signature = signature, write = write or function() end }, function(got, problem) answer, trouble = got, problem or false end)
		world.run(function() return trouble ~= nil end)
		assert(answer, trouble and trouble.text)
	end
	local function set(name, signature, value)
		control("Configure", "SetParameterValue", "asv", function(to)
			to:array(4, function() to:s("engine") to:s(name) end)
			to:g(signature)
			to[signature](to, value)
		end)
	end
	set("driver", "s", "dummy")
	set("realtime", "b", false)
	control("JackControl", "StartServer", "")
	return { connections = require("sounds.jack_connections")(world.tools, bus.bus), device = "system", taker = "playback_1", second_taker = "playback_2",
		play = function() return start("jack_metro", { "-b", "120" }, nil) end, player = "metro",
		midi = function() return start("jack_midiseq", { "sequence", "24000", "0", "60", "8000" }, nil) end, stop_server = function() control("JackControl", "StopServer", "") end, start_server = function() control("JackControl", "StartServer", "") end }
end

local SPEAKERS = [[
context.objects = [
	{ factory = adapter args = { factory.name = support.null-audio-sink node.name = speakers node.description = "Made up speakers" media.class = Audio/Sink audio.position = [ FL FR ] object.linger = true } }
]]

-- A device has no ports until WirePlumber has configured it. What plays without a target isn't connected by it.
function IMPLS.pipewire(world)
	local own, pipewire, wireplumber = world.directory(), world.need("pipewire", "PIPEWIRE"), world.need("wireplumber", "WIREPLUMBER")
	local function given(name) return assert(support.files.read_file(pipewire:gsub("/bin/[^/]*$", "/share/pipewire/") .. name)) end
	own.write("client.conf", given("client.conf"))
	own.write("wireplumber.conf", assert(support.files.read_file((wireplumber:gsub("/bin/[^/]*$", "/share/wireplumber/wireplumber.conf")))) .. [=[

wireplumber.profiles = { main = { hardware.audio = disabled hardware.bluetooth = disabled hardware.video-capture = disabled support.reserve-device = disabled support.portal-permissionstore = disabled support.logind = disabled } }
]=])
	own.write("pipewire.conf", (given("pipewire.conf"):gsub("\ncontext%.objects = %[\n", function() return "\n" .. SPEAKERS end)))
	-- Silence, in 16 bits; and MIDI of a single note that is far away.
	own.write("silence.raw", ("\0"):rep(48000 * 4 * 60))
	own.write("note.mid", "MThd\0\0\0\6\0\0\0\1\0\96MTrk\0\0\0\15\0\144\60\64\255\255\127\128\60\64\0\255\47\0")
	local environment = { "XDG_RUNTIME_DIR=" .. own.path, "PIPEWIRE_CONFIG_DIR=" .. own.path, "WIREPLUMBER_CONFIG_DIR=" .. own.path, "XDG_STATE_HOME=" .. own.path, "DBUS_SESSION_BUS_ADDRESS=unix:path=/nonexistent", "DBUS_SYSTEM_BUS_ADDRESS=unix:path=/nonexistent" }
	local server, manager
	local function start_server()
		server = surroundings.start(world, pipewire, {}, environment, function() return support.files.stat(own.path .. "/pipewire-0") end)
		manager = surroundings.start(world, wireplumber, {}, environment, nil)
	end
	start_server()
	local function runner(program, setting)
		return running.new({ tools = world.tools, program = assert(world.commands.open(world.need(program, setting))), place = world.commands.place(own.path, "write"), environment = environment, is_busy = function() return false end })
	end
	local cat = world.need("pw-cat", "PW_CAT")
	return { connections = require("sounds.pipewire_connections")({ dump = runner("pw-dump", "PW_DUMP"), link = runner("pw-link", "PW_LINK") }), device = "Made up speakers", taker = "playback_FL", second_taker = "playback_FR", player = "player",
		play = function() return surroundings.start(world, cat, { "--playback", "--raw", "--format=s16", "--rate=48000", "--channels=2", "--target=0", "-P", "{ node.name = player node.description = player }", own.path .. "/silence.raw" }, environment, nil) end,
		midi = function() return surroundings.start(world, cat, { "--playback", "--midi", "--target=0", "-P", "{ node.name = sequence node.description = sequence }", own.path .. "/note.mid" }, environment, nil) end,
		stop_server = function()
			manager.stop()
			server.stop()
		end, start_server = start_server }
end
function IMPLS.pipewire_watched(world)
	local own = IMPLS.pipewire(world)
	own.connections = require("sounds.connections_watched").Connections(own.connections, world.watcher)
	return own
end

function IMPLS.jack_watched(world)
	local own = IMPLS.jack(world)
	own.connections = require("sounds.connections_watched").Connections(own.connections, world.watcher)
	return own
end

local function port(world, own, owner, direction, kind, name)
	return surroundings.wait(world, function()
		for _, one in ipairs(world.value(own.connections.list_ports)) do
			if one.owner_name:find(owner, 1, true) and one.direction == direction and one.kind == kind and (not name or one.name == name) then return one end
		end
	end)
end
local function names(world, one)
	local all = {}
	for i, other in ipairs(world.value(one.list_connected)) do all[i] = other.name end
	table.sort(all)
	return table.concat(all, " ")
end

function CHECKS.connecting(world, own, eq)
	own.play()
	local giver, first, second = port(world, own, own.player, "gives", "sound"), port(world, own, own.device, "takes", "sound", own.taker), port(world, own, own.device, "takes", "sound", own.second_taker)
	local heard, gaps, interrupted = 0, {}, {}
	local running = own.connections.follow({ started = function(gap) gaps[#gaps + 1] = gap.can_have_missed_some end, heard = function() heard = heard + 1 end, interrupted = function(why) interrupted[#interrupted + 1] = why end })
	world.run(function() return gaps[1] ~= nil end)
	world.value(function(told) return giver.connect(first, told) end)
	eq(names(world, giver), first.name)
	eq(names(world, first), giver.name)
	world.run(function() return heard > 0 end)
	-- From the other end, and what is so already.
	world.value(function(told) return second.connect(giver, told) end)
	world.value(function(told) return second.connect(giver, told) end)
	eq(names(world, giver), first.name .. " " .. second.name)
	world.value(function(told) return giver.disconnect(first, told) end)
	world.value(function(told) return giver.disconnect(first, told) end)
	eq(names(world, giver), second.name)
	eq(#interrupted, 0)
	running.stop()
end

function CHECKS.what_can_not_be_connected(world, own, eq)
	own.play()
	own.midi()
	local giver, taker, midi = port(world, own, own.player, "gives", "sound"), port(world, own, own.device, "takes", "sound", own.taker), port(world, own, "sequence", "gives", "midi")
	eq(world.ask(function(told) return midi.connect(taker, told) end).is, "failed")
	eq(world.ask(function(told) return giver.connect(midi, told) end).is, "failed")
	eq(world.ask(function(told) return taker.connect(port(world, own, own.device, "takes", "sound", own.second_taker), told) end).is, "failed")
	eq(names(world, giver) .. names(world, midi), "")
end

function CHECKS.one_that_is_gone(world, own, eq)
	local program = own.play()
	local giver, taker = port(world, own, own.player, "gives", "sound"), port(world, own, own.device, "takes", "sound", own.taker)
	program.stop()
	surroundings.wait(world, function()
		for _, one in ipairs(world.value(own.connections.list_ports)) do if one.owner_name:find(own.player, 1, true) then return false end end
		return true
	end)
	eq(world.ask(function(told) return giver.connect(taker, told) end).is, "failed")
	eq(world.ask(giver.list_connected).is, "failed")
end

function CHECKS.a_server_that_goes_and_comes_back(world, own, eq)
	local said = {}
	own.connections.follow({ started = function(gap) said[#said + 1] = gap.can_have_missed_some and "again" or "started" end, heard = function() end, interrupted = function() said[#said + 1] = "interrupted" end })
	world.run(function() return said[1] end)
	own.stop_server()
	world.run(function() return said[2] end)
	eq(world.ask(own.connections.list_ports).is, "not now")
	own.start_server()
	world.run(function() return said[3] end)
	eq(table.concat(said, " "), "started interrupted again")
	port(world, own, own.device, "takes", "sound", own.taker)
end

return neighbors.each(support, IMPLS, CHECKS)
