-- The settings: the same tests for each impl of lua/settings/setting.lua, with the real git and the real dconf, in folders and on a bus of their own. The kernel's are tested with
-- files that stand in for /proc/sys, and in tests/vm/settings_test.lua with the kernel itself.
local neighbors = require("neighbors")
local results = require("results")
local settings = require("settings.setting")
local surroundings = require("surroundings")
local support = ...

local function number(n) return { is = "number", number = n } end
local function text(t) return { is = "text", text = t } end

-- make(world) -> { settings, name: of a setting that is `before`, and can be `one` and `other`; overrule(): puts `other` where it counts more than the person's own }
local IMPLS, CHECKS = {}, {}
function IMPLS.git(world)
	local own = world.directory()
	own.write("system", "[color]\n\tui = never\n[credential]\n\thelper = first\n\thelper = second\n")
	local git = world.need("git", "GIT")
	local environment = { "GIT_CONFIG_SYSTEM=" .. own.path .. "/system", "GIT_CONFIG_GLOBAL=" .. own.path .. "/global" }
	surroundings.start(world, git, { "init", "--quiet", own.path .. "/repository" }, environment)
	surroundings.wait(world, function() return support.files.stat(own.path .. "/repository/.git/config") end)
	return { settings = require("settings.git")({ tools = world.tools, program = assert(world.commands.open(git)), place = world.commands.place(own.path .. "/repository", "write"), environment = environment, is_repository = true }),
		name = "color.ui", before = text("never"), one = text("always"), other = text("auto"), overrule = function(state)
			assert(state.places[1].name == "for this repository")
			return world.value(function(told) return state.places[1].change(text("auto"), told) end)
		end }
end

local SCHEMA = [[<schemalist><enum id="org.example.look"><value nick="light" value="0"/><value nick="dark" value="1"/></enum>
<flags id="org.example.parts"><value nick="top" value="1"/><value nick="side" value="2"/></flags>
<schema id="org.example.app" path="/org/example/app/"><key name="wrap" type="b"><default>true</default><description>Whether long lines are shown in several.</description></key>
<key name="size" type="i"><range min="6" max="72"/><default>12</default></key><key name="zoom" type="d"><default>1.5</default></key>
<key name="look" enum="org.example.look"><default>'light'</default></key><key name="parts" flags="org.example.parts"><default>['top']</default></key>
<key name="font" type="s"><default>'It\'s "Mono" \\ é'</default></key><key name="files" type="as"><default>[]</default></key><key name="place" type="(ii)"><default>(1, 2)</default></key></schema></schemalist>]]
function IMPLS.dconf(world)
	local own = world.directory()
	local dconf, gsettings, compile, module = world.need("dconf", "DCONF"), world.need("gsettings", "GSETTINGS"), world.need("glib-compile-schemas", "GLIB_COMPILE_SCHEMAS"), world.need("libdconfsettings.so", "DCONF_MODULE")
	local bus = surroundings.bus(world, support, world.need("ca.desrt.dconf.service", "DCONF_SERVICE"):match("^(.*)/"))
	own.write("org.example.app.gschema.xml", SCHEMA)
	assert(support.run(60, compile, own.path))
	local function database(name, content, locks)
		assert(support.run(60, "mkdir", "-p", own.path .. "/" .. name .. ".d/locks"))
		own.write(name .. ".d/all", content)
		own.write(name .. ".d/locks/all", locks)
		assert(support.run(60, dconf, "compile", own.path .. "/" .. name .. ".db", own.path .. "/" .. name .. ".d"))
	end
	database("everybody", "[org/example/app]\nsize=20\nzoom=2.0\n", "/org/example/app/zoom\n")
	own.write("person", "user-db:user\n")
	own.write("everybody", "file-db:" .. own.path .. "/everybody.db\n")
	own.write("both", "user-db:user\nfile-db:" .. own.path .. "/everybody.db\n")
	local environment = { "DBUS_SESSION_BUS_ADDRESS=" .. bus.address, "XDG_DATA_DIRS=" .. own.path, "GSETTINGS_SCHEMA_DIR=" .. own.path, "GSETTINGS_BACKEND=dconf",
		"GIO_EXTRA_MODULES=" .. module:match("^(.*)/"), "DCONF_PROFILE=" .. own.path .. "/both" }
	return { settings = require("settings.gsettings")({ tools = world.tools, gsettings = assert(world.commands.open(gsettings)), dconf = assert(world.commands.open(dconf)), place = world.commands.place(own.path, "write"), environment = environment,
		schema = "org.example.app", databases = { { name = "for this person", environment = { "DCONF_PROFILE=" .. own.path .. "/person" }, is_own = true }, { name = "for everybody", environment = { "DCONF_PROFILE=" .. own.path .. "/everybody" }, is_own = false } },
		writer = bus.bus.service("ca.desrt.dconf") }), name = "size", before = number(20), default = number(12), one = number(30), other = number(40), is_typed = true }
end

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
	local knobs = require("settings.knobs")(support.libc, support.memory)
	local function linked(below) return function(name) return support.files.read_file(own.path .. "/" .. below .. "/" .. name) end end
	return { settings = require("settings.sysctl")({ tools = world.tools, kernel = knobs(own.path .. "/sys/net"), tee = assert(world.commands.open(world.need("tee", "TEE"))), kernel_place = world.commands.place(own.path .. "/sys/net", "write"), prefix = "net/", own_file = "90-here.conf",
		places = { { name = "of this computer", folder = world.folder(own.path .. "/etc"), can_change = true, read_linked = linked("etc") }, { name = "until it's off", folder = world.folder(own.path .. "/run"), can_change = false, read_linked = linked("run") } } }),
		name = "net.core.somaxconn", before = number(4096), one = number(1000), other = number(2000), keeps_after_reset = true, more = 1, directory = own, overrule = function()
			own.write("etc/99-more.conf", "net.core.somaxconn = 2000\n")
		end }
end
for _, name in ipairs({ "git", "dconf", "sysctl" }) do
	IMPLS[name .. "_watched"] = function(world)
		local own = IMPLS[name](world)
		own.settings = require("settings.setting_watched").Settings(own.settings, world.watcher)
		return own
	end
end

local function find(world, own, name) return world.value(function(told) return settings.find(own.settings, name or own.name, told) end) end
local function same(eq, a, b) eq(a and settings.same(a, b), true, "not the same") end

function CHECKS.changing_and_going_back(world, own, eq)
	local setting = find(world, own)
	local state = world.value(setting.find_state)
	same(eq, state.in_effect, own.before)
	eq(state.waits_for, nil)
	same(eq, state.comes_from.value, own.before)
	local changed = world.value(function(told) return setting.change(own.one, told) end)
	eq(changed.takes_effect, "now")
	eq(changed.is_overruled, false)
	state = world.value(setting.find_state)
	same(eq, state.in_effect, own.one)
	same(eq, state.comes_from.value, own.one)
	assert(state.comes_from.forget)
	-- What is below is still there.
	same(eq, state.places[2] and state.places[#state.places - (own.more or 0)].value, own.before)
	if own.default then same(eq, state.default, own.default) else eq(state.default, nil) end
	world.value(setting.reset)
	state = world.value(setting.find_state)
	same(eq, state.in_effect, own.keeps_after_reset and own.one or own.before)
	eq(state.waits_for, own.keeps_after_reset and "after the next start of the computer" or nil)
	world.value(setting.reset)
end

function CHECKS.what_counts_more(world, own, eq)
	local setting = find(world, own)
	if not own.overrule then return end
	own.overrule(world.value(setting.find_state))
	eq(world.value(function(told) return setting.change(own.one, told) end).is_overruled, true)
	local state = world.value(setting.find_state)
	same(eq, state.places[1].value, own.other)
	if own.keeps_after_reset then
		eq(state.waits_for, "after the next start of the computer")
	else
		same(eq, state.in_effect, own.other)
		same(eq, state.comes_from.value, own.other)
		world.value(state.places[1].forget)
		same(eq, world.value(setting.find_state).in_effect, own.one)
	end
end

function CHECKS.what_is_not_there(world, own, eq)
	eq(world.ask(function(told) return settings.find(own.settings, "nothing.like.this", told) end).is, "failed")
	local setting = find(world, own)
	setting.find_state(function() end).stop()
	if own.is_typed then
		for _, bad in ipairs({ number(5), number(6.5), text("20") }) do eq(world.ask(function(told) return setting.change(bad, told) end).is, "failed") end
		same(eq, world.value(setting.find_state).in_effect, own.before)
	end
end

local tests = neighbors.each(support, IMPLS, CHECKS)

local function alone(make, check)
	return neighbors.each(support, { it = make }, { it = check }).it_it
end

tests.what_a_schema_says = alone(IMPLS.dconf, function(world, own, eq)
	local all = {}
	for _, one in ipairs(world.value(function(told) return results.list_all(own.settings.list, told) end)) do all[one.name] = one end
	eq(all.wrap.about, "Whether long lines are shown in several.")
	eq(all.wrap.allowed.is, "yes or no")
	eq(all.size.allowed.least .. " " .. all.size.allowed.most .. " " .. tostring(all.size.allowed.is_whole), "6 72 true")
	eq(all.look.allowed.is .. " " .. table.concat(all.look.allowed.choices, " "), "choice light dark")
	eq(all.parts.allowed.is .. " " .. table.concat(all.parts.allowed.choices, " "), "texts top side")
	eq(all.place.allowed.is, "anything")
	-- Typed, for code that knows what it is.
	local size, wrap, font, files, zoom = settings.as_number(all.size), settings.as_yes_or_no(all.wrap), settings.as_text(all.font), settings.as_texts(all.files), settings.as_number(all.zoom)
	eq(settings.as_text(all.size), nil)
	eq(world.value(size.find_value), 20)
	eq(world.value(font.find_value), "It's \"Mono\" \\ é")
	eq(#world.value(files.find_value), 0)
	for _, one in ipairs({ "a'b\\c\nd\"é", "", "-x", "true" }) do
		world.value(function(told) return font.change(one, told) end)
		eq(world.value(font.find_value), one)
	end
	world.value(function(told) return files.change({ "one, ']", "two" }, told) end)
	eq(table.concat(world.value(files.find_value), "|"), "one, ']|two")
	world.value(function(told) return wrap.change(false, told) end)
	eq(world.value(wrap.find_value), false)
	world.value(function(told) return settings.as_texts(all.parts).change({ "side" }, told) end)
	eq(world.ask(function(told) return settings.as_text(all.look).change("blue", told) end).is, "failed")
	-- As its program writes it, there and back.
	local place = world.value(all.place.find_state).in_effect
	eq(place.is .. " " .. place.written, "other (1, 2)")
	world.value(function(told) return all.place.change({ is = "other", written = "(3, 4)" }, told) end)
	eq(world.value(all.place.find_state).in_effect.written, "(3, 4)")
	-- Locked for everybody.
	eq(world.value(zoom.find_value), 2)
	eq(world.ask(function(told) return zoom.change(1, told) end).is, "failed")
	eq(world.ask(all.zoom.reset).is, "failed")
	local state = world.value(all.zoom.find_state)
	eq(state.places[1].name .. " " .. state.comes_from.name .. " " .. tostring(state.places[2].change), "for everybody for everybody nil")
end)

tests.following = alone(IMPLS.dconf, function(world, own, eq)
	local setting, heard = find(world, own), {}
	local running = setting.follow({ started = function(gap) heard[#heard + 1] = "started " .. tostring(gap.can_have_missed_some) end, heard = function(state) heard[#heard + 1] = state.in_effect.number end, interrupted = function(why) error(why) end })
	world.run(function() return heard[2] end)
	world.value(function(told) return setting.change(number(50), told) end)
	world.run(function() return heard[3] end)
	world.value(setting.reset)
	world.run(function() return heard[4] end)
	eq(heard[1] .. " " .. heard[2] .. " " .. heard[3] .. " " .. heard[4], "started false 20 50 20")
	running.stop()
end)

tests.several_values_in_git = alone(IMPLS.git, function(world, own, eq)
	local helper = find(world, own, "credential.helper")
	eq(table.concat(world.value(helper.find_state).in_effect.texts, " "), "first second")
	world.value(function(told) return helper.change({ is = "texts", texts = { "-a", "b c", "" } }, told) end)
	local state = world.value(helper.find_state)
	eq(table.concat(state.comes_from.value.texts, "|"), "-a|b c|")
	eq(state.comes_from.name, "for this person")
	-- Known to git, though nobody set it.
	state = world.value(find(world, own, "user.name").find_state)
	eq(state.in_effect, nil)
	eq(#state.places, 3)
end)

tests.what_the_kernel_goes_by_and_what_is_stored = alone(IMPLS.sysctl, function(world, own, eq)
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
	eq(world.ask(function(told) return filter.change(text("1\nkernel.x = 2"), told) end).is, "failed")
end)

return tests
