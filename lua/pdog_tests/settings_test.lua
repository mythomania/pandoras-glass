-- The kernel's settings, with files that stand in for /proc/sys: lua/pdog_tests/setting_checks.lua. Those of git are in lua/pdog_tests/by_hand/settings_test.lua.
local neighbors = require("pdog_tests.neighbors")
local results = require("results")
local settings = require("settings.setting")
local support = ...

local function number(n) return { discriminator = "number", number = n } end
local function text(t) return { discriminator = "text", text = t } end

local IMPLS = {}

function IMPLS.sysctl(world)
	local own = world.directory()
	assert(support.run(60, "mkdir", "-p", own.path .. "/sys/net/core", own.path .. "/sys/net/ipv4/conf/eth0.5", own.path .. "/etc", own.path .. "/run"))
	own.write("sys/net/core/somaxconn", "4096\n")
	own.write("sys/net/ipv4/tcp_rmem", "4096\t131072\t6291456\n")
	own.write("sys/net/ipv4/conf/eth0.5/rp_filter", "1\n")
	own.write("run/50-usual.conf", "# somebody's\nnet.core.somaxconn = 4096\n-net.ipv4.conf.*.rp_filter = 2\nnet/ipv4/tcp_rmem = 4096 131072 6291456\n")
	own.write("elsewhere", "net.core.somaxconn = 1\nnet.ipv4.tcp_rmem = 1 2 3\n")
	-- The first is found by following it; the second hides a file that says the same.
	assert(support.run(60, "ln", "-s", "../elsewhere", own.path .. "/run/40-linked.conf"))
	assert(support.run(60, "ln", "-s", "/dev/null", own.path .. "/etc/95-hidden.conf"))
	own.write("run/95-hidden.conf", "net.core.somaxconn = 1\n")
	local knobs = require("settings.sysfs_values")(support.libc, support.memory)
	local function linked(below) return function(name) return support.files.read_file(own.path .. "/" .. below .. "/" .. name) end end
	return { settings = require("settings.sysctl")({ tools = world.tools, kernel = knobs(own.path .. "/sys/net"), tee = assert(world.commands.open(world.need("tee", "TEE"))), kernel_place = world.commands.create_path_capability(own.path .. "/sys/net", "write"), prefix = "net/", own_file = "90-here.conf",
		places = { { name = "of this computer", folder = world.folder(own.path .. "/etc"), can_change = true, read_linked = linked("etc") }, { name = "until it's off", folder = world.folder(own.path .. "/run"), can_change = false, read_linked = linked("run") } } }),
		name = "net.core.somaxconn", before = number(4096), one = number(1000), other = number(2000), keeps_after_reset = true, more = 1, directory = own, overrule = function()
			own.write("etc/99-more.conf", "net.core.somaxconn = 2000\n")
		end }
end
function IMPLS.sysctl_watched(world)
	local own = IMPLS.sysctl(world)
	own.settings = require("settings.setting_observer").Settings(own.settings, world.watcher)
	return own
end

local function find(world, own, name) return world.value(function(told) return settings.get_setting(own.settings, name or own.name, told) end) end

local tests = neighbors.each(support, IMPLS, require("pdog_tests.setting_checks"))

tests.what_the_kernel_goes_by_and_what_is_stored = neighbors.each(support, { it = IMPLS.sysctl }, { it = function(world, own, eq)
	-- Tabs and spaces are the same, and a "." in a name is written as "/".
	eq(world.value(find(world, own, "net.ipv4.tcp_rmem").find_state).waits_for, nil)
	local filter = find(world, own, "net.ipv4.conf.eth0/5.rp_filter")
	local state = world.value(filter.find_state)
	eq(state.in_effect.number .. " " .. state.places[1].value.number .. " " .. state.waits_for, "1 2 after the next start of the computer")
	world.value(function(told) return filter.change(number(0), told) end)
	eq(own.directory.read("sys/net/ipv4/conf/eth0.5/rp_filter"), "0\n")
	eq(own.directory.read("etc/90-here.conf"), "net.ipv4.conf.eth0/5.rp_filter = 0\n")
	state = world.value(filter.find_state)
	eq(state.comes_from.name, "of this computer: 90-here.conf")
	eq(state.waits_for, nil)
	-- Only for the next start.
	local changed = world.value(function(told) return state.comes_from.change(number(2), told) end)
	eq(changed.takes_effect, "after the next start of the computer")
	eq(own.directory.read("sys/net/ipv4/conf/eth0.5/rp_filter"), "0\n")
	eq(world.ask(function(told) return filter.change(text("1\nkernel.x = 2"), told) end).discriminator, "failed")
end }).it_it

return tests
