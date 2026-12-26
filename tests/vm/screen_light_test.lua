-- A panel that the kernel dims, by its driver for a chip that is made up by i2c-stub, and changed by asking logind.
local neighbors = require("neighbors")
local surroundings = require("surroundings")
local support = ...

local function run(...)
	local ok, said = support.run(20, "env", "PATH=/run/current-system/sw/bin", ...)
	assert(ok, said)
	return said
end

local IMPLS = {}
function IMPLS.panel(world)
	local function find_name() return (support.files.list("/sys/class/backlight") or {})[1] end
	if not find_name() then
		run("sh", "-c", "modprobe i2c-dev; modprobe i2c-stub chip_addr=0x30 && modprobe arcxcnn_bl && for a in /sys/bus/i2c/devices/i2c-*; do if grep -q stub $a/name; then echo arc2c0608 0x30 > $a/new_device; fi; done")
	end
	local path_of_it = "/sys/class/backlight/" .. surroundings.wait(world, find_name).name
	local options = { c = support.libc, memory = support.memory, socket = world.sockets, facts = support.read(support.root .. "/data/kernel/facts.tsv"), read = function() return nil end }
	local own = require("linux.panels").lights(world.tools, require("linux.machine")(options), support.files, require("linux.netlink")(options).events)
	local panels = require("screens.panel_lights")
	-- Only who sits before a computer may do it, so somebody has to: a session at seat0.
	local bus = surroundings.system_bus(world, support).bus
	local manager = require("dbus.made.org_freedesktop_login1_Manager")
	local function find()
		local found, trouble
		manager.call.ListSessions(bus.service("org.freedesktop.login1").object("/org/freedesktop/login1"), { within = 10000 }, function(all, problem) found, trouble = all, problem end)
		world.run(function() return found or trouble end)
		for _, one in ipairs(assert(found, trouble and trouble.text).sessions) do if one.item4 == "seat0" then return one.item5 end end
	end
	local path = find()
	if not path then
		run("systemd-run", "--unit=somebody", "-p", "PAMName=login", "-p", "TTYPath=/dev/tty7", "-p", "StandardInput=tty", "-p", "Environment=XDG_SEAT=seat0 XDG_VTNR=7", "/run/current-system/sw/bin/sleep", "infinity")
		path = surroundings.wait(world, find)
		run("chvt", "7")
	end
	return { lights = panels.lights(world.tools, own.look, own.listen, panels.by_logind(bus.service("org.freedesktop.login1").object(path))), count = 1, find = function(all) return all[1] end, set = function(level)
		local most = tonumber((support.files.read_file(path_of_it .. "/max_brightness")))
		run("sh", "-c", 'echo "$1" > "$2/brightness"', "sh", tostring(math.floor(most * level / 100 + 0.5)), path_of_it)
	end }
end
function IMPLS.panel_watched(world)
	local own = IMPLS.panel(world)
	own.lights = require("screens.screen_light_watched").ScreenLights(own.lights, world.watcher)
	return own
end

return neighbors.each(support, IMPLS, require("screen_light_checks"))
