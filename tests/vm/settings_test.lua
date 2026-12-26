-- The kernel's settings, with the real kernel and the real /etc/sysctl.d of a computer that is made up.
local neighbors = require("neighbors")
local settings = require("settings.setting")
local support = ...
local IMPLS, CHECKS = {}, {}

function IMPLS.sysctl(world)
	local knobs = require("settings.knobs")(support.libc, support.memory)
	local function linked(directory) return function(name) return support.files.read_file(directory .. "/" .. name) end end
	world.also_close(function() support.run(60, "rm", "-f", "/etc/sysctl.d/90-here.conf") end)
	assert(support.run(60, "mkdir", "-p", "/run/sysctl.d"))
	return require("settings.sysctl")({ tools = world.tools, kernel = knobs("/proc/sys/net"), tee = assert(world.commands.open("/run/current-system/sw/bin/tee")), kernel_place = world.commands.place("/proc/sys/net", "write"), prefix = "net/", own_file = "90-here.conf",
		places = { { name = "of this computer", folder = world.folder("/etc/sysctl.d"), can_change = true, read_linked = linked("/etc/sysctl.d") }, { name = "until it's off", folder = world.folder("/run/sysctl.d"), can_change = false, read_linked = linked("/run/sysctl.d") } } })
end
function IMPLS.sysctl_watched(world) return require("settings.setting_watched").Settings(IMPLS.sysctl(world), world.watcher) end

local function sysctl(name)
	local _, text = support.run(60, "sysctl", "-n", name)
	return text
end

function CHECKS.now_and_at_the_next_start(world, own, eq)
	local setting = world.value(function(told) return settings.find(own, "net.core.somaxconn", told) end)
	local before = tonumber(sysctl("net.core.somaxconn"))
	local function change(value) return function(told) return setting.change(value, told) end end
	eq(world.value(setting.find_state).in_effect.number, before)
	eq(world.value(change({ is = "number", number = 1234 })).takes_effect, "now")
	eq(sysctl("net.core.somaxconn"), "1234")
	-- The kernel refuses it, and the file stays as it was.
	eq(world.ask(change({ is = "text", text = "nonsense" })).is, "failed")
	eq(support.files.read_file("/etc/sysctl.d/90-here.conf"), "net.core.somaxconn = 1234\n")
	-- Somebody else changes it only for now.
	assert(support.run(60, "sysctl", "-w", "net.core.somaxconn=4321"))
	local state = world.value(setting.find_state)
	eq(state.in_effect.number .. " " .. state.places[1].value.number .. " " .. state.waits_for, "4321 1234 after the next start of the computer")
	-- What systemd does at the start.
	assert(support.run(60, "systemctl", "restart", "systemd-sysctl"))
	state = world.value(setting.find_state)
	eq(state.in_effect.number, 1234)
	eq(state.waits_for, nil)
	world.value(setting.reset)
	assert(support.run(60, "sysctl", "-w", "net.core.somaxconn=" .. before))
end

function CHECKS.several_numbers_and_what_only_tells(world, own, eq)
	local memory = world.value(function(told) return settings.find(own, "net.ipv4.tcp_rmem", told) end)
	local before = world.value(memory.find_state).in_effect
	world.value(function(told) return memory.change({ is = "text", text = "4096 100000 200000" }, told) end)
	eq((sysctl("net.ipv4.tcp_rmem"):gsub("%s+", " ")), "4096 100000 200000")
	eq(world.value(memory.find_state).waits_for, nil)
	world.value(function(told) return memory.change(before, told) end)
	world.value(memory.reset)
	local state = world.value(world.value(function(told) return settings.find(own, "net.ipv4.tcp_available_congestion_control", told) end).find_state)
	assert(state.in_effect.text:find("cubic", 1, true))
	eq(world.ask(function(told) return settings.find(own, "net.ipv4.tcp_available_congestion_control", function(found) found.value.change({ is = "text", text = "x" }, told) end) end).is, "failed")
end

return neighbors.each(support, IMPLS, CHECKS)
