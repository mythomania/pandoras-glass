-- Two Bluetooth radios that btvirt makes up, both of the same BlueZ: one is this computer, the other one is the device.
-- TODO: codes that are typed in, on either side. With the older kind of Bluetooth btvirt always lets both compare, and with only Low Energy BlueZ doesn't find the made-up device.
local neighbors = require("neighbors")
local results = require("results")
local surroundings = require("surroundings")
local support = ...

local IMPLS, CHECKS = {}, {}
function IMPLS.bluez(world)
	local system = surroundings.system_bus(world, support)
	return { nearby = require("nearby.bluez")(world.tools, system.bus, "hci0"), connect = system.connect }
end
function IMPLS.bluez_watched(world)
	local own = IMPLS.bluez(world)
	own.nearby = require("nearby.nearby_device_watched").NearbyDevices(own.nearby, world.watcher)
	return own
end

local OTHER = "The other one"
-- The device: what its person sees and does. can: what it has: "KeyboardDisplay", "KeyboardOnly", "DisplayOnly"
local function device(world, own, can)
	local bus, seen = own.connect(), { code = nil }
	local service = bus.service("org.bluez")
	bus.answer(function(call)
		local member, body = call.message.member, call.body
		if member == "RequestConfirmation" or member == "DisplayPasskey" then
			body:o()
			seen.code = ("%06d"):format(body:u())
		end
		call.answer("", function() end)
	end)
	local agents, is_ready = require("dbus.made.org_bluez_AgentManager1"), false
	local manager, options = service.object("/org/bluez"), { within = 25000 }
	agents.call.RegisterAgent(manager, "/device", can, options, function(answer, problem)
		assert(answer, problem and problem.text)
		agents.call.RequestDefaultAgent(manager, "/device", options, function(also, why)
			assert(also, why and why.text)
			is_ready = true
		end)
	end)
	world.run(function() return is_ready end)
	local adapter, made = service.object("/org/bluez/hci1"), require("dbus.made.org_bluez_Adapter1")
	local left = 5
	local function is_done(answer, problem)
		assert(answer, problem and problem.text)
		left = left - 1
	end
	made.write.Powered(adapter, true, options, function(answer, problem)
		is_done(answer, problem)
		-- It would stop being found in the middle of the tests.
		made.write.DiscoverableTimeout(adapter, 0, options, is_done)
		made.write.Alias(adapter, OTHER, options, is_done)
		made.write.Pairable(adapter, true, options, is_done)
		made.write.Discoverable(adapter, true, options, is_done)
	end)
	world.run(function() return left == 0 end)
	return seen
end
local function on(world, own)
	-- New ones for each test: after a pairing that was refused, BlueZ doesn't find the other radio for a minute or so.
	assert(support.run(30, "sh", "-e", "-c", "systemctl stop bluetooth; systemctl restart made-up-radios; rm -rf /var/lib/bluetooth/*; systemctl start bluetooth"))
	surroundings.wait(world, function()
		if world.ask(own.nearby.list).is ~= "done" then return false end
		local ok, all = support.run(10, "busctl", "--list", "tree", "org.bluez")
		return ok and tostring(all):find("/hci1", 1, true)
	end)
	world.value(function(told) return own.nearby.radio.change(true, told) end)
end
local function find(world, own)
	for _, one in ipairs(world.value(own.nearby.list)) do if one.name == OTHER then return one end end
	return nil
end
-- Finds it and begins to pair, while looking around as a person would.
local function pair(world, own)
	local heard, interrupted
	local running = own.nearby.look_around({ started = function() end, interrupted = function(why) interrupted = why end, heard = function(one) if one.name == OTHER then heard = one end end })
	world.run(function() return heard end, function() return tostring(interrupted) end)
	running.stop()
	assert(not heard.belongs_here)
	assert(not heard.forget and not heard.connect)
	return world.value(heard.pair)
end
local function forget(world, own)
	local one = find(world, own)
	if one and one.forget then world.value(one.forget) end
	surroundings.wait(world, function()
		local now = find(world, own)
		return not now or not now.belongs_here
	end)
end

function CHECKS.the_same_code(world, own, eq)
	on(world, own)
	local seen = device(world, own, "KeyboardDisplay")
	local step = pair(world, own)
	eq(step.is, "compare")
	world.run(function() return seen.code end)
	eq(step.code, seen.code)
	eq(world.value(function(told) return step.go_on(true, told) end).is, "paired")
	local one = surroundings.wait(world, function()
		local now = find(world, own)
		return now and now.belongs_here and now
	end)
	eq(one.pair, nil)
	if one.disconnect then world.value(one.disconnect) end
	one = surroundings.wait(world, function()
		local now = find(world, own)
		return not now.is_connected and now
	end)
	assert(one.connect)
	forget(world, own)
end

function CHECKS.another_code(world, own, eq)
	on(world, own)
	device(world, own, "KeyboardDisplay")
	local step = pair(world, own)
	eq(step.is, "compare")
	eq(world.ask(function(told) return step.go_on(false, told) end).is, "failed")
	eq((find(world, own) or { belongs_here = false }).belongs_here, false)
end

function CHECKS.the_radio(world, own, eq)
	on(world, own)
	eq(world.value(own.nearby.radio.find_whether_on), true)
	world.value(function(told) return own.nearby.radio.change(false, told) end)
	eq(world.value(own.nearby.radio.find_whether_on), false)
	local why, started
	local running = own.nearby.look_around({ started = function() started = true end, interrupted = function(now) why = now end, heard = function() end })
	world.run(function() return why end)
	eq(started, nil)
	world.value(function(told) return own.nearby.radio.change(true, told) end)
	-- It begins by itself once it can.
	world.run(function() return started end)
	running.stop()
end

local tests = neighbors.each(support, IMPLS, CHECKS)

-- KDE Connect: two daemons, each on a bus and in a network of its own, with one cable between them.
local function two_computers(world)
	support.run(10, "sh", "-c", "for n in made-up-1 made-up-2; do ip netns del $n; done")
	assert(support.run(20, "sh", "-e", "-c", [[for n in 1 2; do ip netns add made-up-$n; ip -n made-up-$n link set lo up; done
ip link add kde1 netns made-up-1 type veth peer name kde2 netns made-up-2
for n in 1 2; do ip -n made-up-$n addr add 10.5.0.$n/24 brd + dev kde$n; ip -n made-up-$n link set kde$n up; done]]))
	local all = {}
	for i = 1, 2 do
		local home, bus = world.directory(), surroundings.bus(world, support)
		surroundings.start(world, world.need("ip", "IP"), { "netns", "exec", "made-up-" .. i, world.need("kdeconnectd", "KDECONNECTD") },
			{ "HOME=" .. home.path, "XDG_RUNTIME_DIR=" .. home.path, "DBUS_SESSION_BUS_ADDRESS=" .. bus.address, "QT_QPA_PLATFORM=offscreen" })
		local service = bus.bus.service("org.kde.kdeconnect")
		all[i] = { service = service, nearby = require("nearby.nearby_device_watched").NearbyDevices(require("nearby.kde_connect")(world.tools, service), world.watcher) }
	end
	local daemon, is_named = require("dbus.made.org_kde_kdeconnect_daemon"), false
	surroundings.wait(world, function() return world.ask(all[2].nearby.list).is == "done" end)
	daemon.call.setAnnouncedName(all[2].service.object("/modules/kdeconnect"), OTHER, { within = 25000 }, function(answer) is_named = answer ~= nil end)
	world.run(function() return is_named end)
	return all[1], all[2]
end
function tests.kde_connect()
	local world, eq = neighbors.new(support), support.eq
	local own, other = two_computers(world)
	eq(own.nearby.radio, nil)
	local step = pair(world, own)
	eq(step.is, "compare")
	-- The other one: it's asked, sees the same code, and agrees.
	local made, asked = require("dbus.made.org_kde_kdeconnect_device"), nil
	local function look()
		asked = nil
		require("dbus.made.org_kde_kdeconnect_daemon").read.pairingRequests(other.service.object("/modules/kdeconnect"), { within = 25000 }, function(all) asked = all or {} end)
		world.run(function() return asked end)
		return asked[1]
	end
	local id = surroundings.wait(world, look)
	local device, code = other.service.object("/modules/kdeconnect/devices/" .. id), nil
	made.read.verificationKey(device, { within = 25000 }, function(now) code = now end)
	world.run(function() return code end)
	eq(step.code, code)
	made.call.acceptPairing(device, { within = 25000 }, function() end)
	eq(world.value(function(told) return step.go_on(true, told) end).is, "paired")
	local one = find(world, own)
	eq(("%s %s"):format(tostring(one.belongs_here), tostring(one.is_connected)), "true true")
	eq(one.what, "computer")
	eq(one.pair, nil)
	forget(world, own)
	-- Taken back.
	step = pair(world, own)
	eq(world.ask(function(told) return step.go_on(false, told) end).is, "failed")
	eq(find(world, own).belongs_here, false)
	surroundings.wait(world, function() return not look() end)
	world.close()
end

return tests
