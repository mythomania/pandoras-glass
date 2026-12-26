-- The services and tasks of systemd, in a computer of its own: tests/service_checks.lua and tests/task_checks.lua. NixOS lets nobody say what is started with the computer but its
-- configuration, so here the folder for that is another one.
local neighbors = require("neighbors")
local surroundings = require("surroundings")
local support = ...
local SERVICES = {}
local unix_time = require("linux.processes")(support.libc).unix_time

local function units(world)
	local system = surroundings.system_bus(world, support)
	world.also_close(function() assert(support.run(60, "sh", "-c", "[ ! -L /run/units-before ] || { rm -r /etc/systemd/system; mv /run/units-before /etc/systemd/system; systemctl daemon-reload; }")) end)
	assert(support.run(60, "sh", "-c", [[if [ -L /etc/systemd/system ]; then
	from=$(realpath /etc/systemd/system); mv /etc/systemd/system /run/units-before; mkdir /etc/systemd/system; cp -r "$from"/. /etc/systemd/system/; chmod -R u+w /etc/systemd/system; fi
	printf '[Service]\nExecStart=/bin/sh -c "while read line; do :; done < /dev/zero"\n[Install]\nWantedBy=multi-user.target\n' > /etc/systemd/system/good.service
	systemctl daemon-reload; systemctl reset-failed; systemctl disable good]]))
	return system.bus.service("org.freedesktop.systemd1")
end
function SERVICES.systemd(world) return { services = require("schedules.systemd_services")(world.tools, units(world)), good = "good", bad = "breaks", broken = "fails" } end
function SERVICES.systemd_watched(world)
	local own = SERVICES.systemd(world)
	own.services = require("schedules.service_watched").Services(own.services, world.watcher)
	return own
end

local BIN = "/run/current-system/sw/bin/"
local TASKS = {}

local function journal(world)
	return require("logs.journal").new({ tools = world.tools, program = assert(world.commands.open(BIN .. "journalctl")), place = world.commands.place(world.home, "write"), environment = {}, directory = nil })
end
local function shell(...) return assert(support.run(100, "sh", "-c", ...)) end
-- Sets the clock while f runs: f(set), set(text): as date has it, in UTC
local function with_the_clock(f)
	local at, since = unix_time(), support.now_ms()
	local ok, why = xpcall(function() f(function(text) shell("date -u -s \"$1\" > /dev/null", "sh", text) end) end, support.traceback)
	shell("date -s \"@$1\" > /dev/null", "sh", ("%d"):format(at + (support.now_ms() - since) / 1000))
	if not ok then error(why, 0) end
end
local function timers(world)
	local service = units(world)
	shell([[rm -f /run/ran-*
	for name in good bad caught; do
		[ $name = bad ] && what="exit 3" || what="echo > /run/ran-$name"
		[ $name = caught ] && persistent=yes || persistent=no
		printf "[Service]\nType=oneshot\nExecStart=/bin/sh -c \"%s\"\n" "$what" > /etc/systemd/system/made-$name.service
		printf "[Timer]\nOnCalendar=03:00\nAccuracySec=1s\nPersistent=%s\n[Install]\nWantedBy=timers.target\n" $persistent > /etc/systemd/system/made-$name.timer
	done
	systemctl daemon-reload; systemctl enable --now made-good.timer made-bad.timer made-caught.timer]])
	world.also_close(function() shell("systemctl disable --now made-good.timer made-bad.timer made-caught.timer; rm -f /var/lib/systemd/timers/stamp-made-*") end)
	return require("schedules.systemd_tasks")({ tools = world.tools, service = service, analyze = assert(world.commands.open(BIN .. "systemd-analyze")), place = world.commands.place(world.home, "write"), journal = journal(world) })
end
function TASKS.systemd(world)
	return { tasks = timers(world), nightly = "made-good", did_run = function() return support.files.read_file("/run/ran-good") ~= nil end }
end
function TASKS.systemd_watched(world)
	local own = TASKS.systemd(world)
	own.tasks = require("schedules.task_watched").Tasks(own.tasks, world.watcher)
	return own
end

local tests = neighbors.each(support, SERVICES, require("service_checks"))
for name, test in pairs(neighbors.each(support, TASKS, require("task_checks"))) do tests[name] = test end

local function in_a_world(f)
	return function()
		local world = neighbors.new(support)
		local ok, why = xpcall(function() with_the_clock(function(set) f(world, set) end) end, support.traceback)
		world.close()
		if not ok then error(why, 0) end
	end
end
local function called(world, of, name)
	for _, one in ipairs(world.value(of.list)) do if one.name == name then return one end end
	error("there is no " .. name)
end
local function runs_of(world, of, name) return world.value(called(world, of, name).list_runs) end

-- One that is held misses the same as one whose computer is off, and the clock can be set forward meanwhile.
tests.nights_when_the_computer_was_off = in_a_world(function(world, set)
	local of = timers(world)
	set("2031-03-04 02:00:00")
	local names = { "made-good", "made-bad", "made-caught" }
	-- That they were due since the last night is noticed at once.
	surroundings.wait(world, function() return support.files.read_file("/run/ran-caught") and support.files.read_file("/run/ran-good") end)
	for _, name in ipairs(names) do world.value(called(world, of, name).holding.hold) end
	shell("rm /run/ran-good /run/ran-caught")
	set("2031-03-04 04:00:00")
	local off_until = unix_time()
	for _, name in ipairs(names) do world.value(called(world, of, name).holding.let_go) end
	surroundings.wait(world, function() return support.files.read_file("/run/ran-caught") end)
	support.eq(support.files.read_file("/run/ran-good"), nil)
	set("2031-03-05 02:59:58")
	local due = off_until + 23 * 3600
	surroundings.wait(world, function() return support.files.read_file("/run/ran-good") end)
	local missed = { from_unix_seconds = off_until - 2 * 3600, to_unix_seconds = due + 1000 }
	local function find_missed(name) return table.concat(world.value(function(told) return require("schedules.task").find_missed(called(world, of, name), missed, 60, told) end), " ") end
	surroundings.wait(world, function()
		local last = runs_of(world, of, "made-good")[1]
		return last and last.became == "went well" and math.abs(last.began_at_unix_seconds - due) < 20
	end)
	support.eq(find_missed("made-good"), ("%d"):format(off_until - 3600))
	support.eq(called(world, of, "made-good").makes_up_for_missed, false)
	support.eq(called(world, of, "made-caught").makes_up_for_missed, true)
	local caught = runs_of(world, of, "made-caught")
	support.eq(math.abs(caught[#caught].began_at_unix_seconds - off_until) < 20 or math.abs(caught[2].began_at_unix_seconds - off_until) < 20, true)
	surroundings.wait(world, function() return runs_of(world, of, "made-bad")[1].became == "failed" end)
	local bad = world.value(function(told) return require("schedules.task").find_failures(world.tools, called(world, of, "made-bad"), told) end)
	support.eq(#bad >= 1, true)
	support.eq(bad[1].why, "systemd says: exit-code")
	support.eq(#world.value(function(told) return require("schedules.task").find_failures(world.tools, called(world, of, "made-good"), told) end), 0)
end)

tests.what_the_real_cron_does = in_a_world(function(world, set)
	shell("mkdir -p /var/spool/cron /etc/cron.d; chmod 700 /var/spool/cron; rm -f /run/cron-*")
	-- An even day, and a Tuesday: of "*/2" and Tuesday, both have to fit.
	set("2031-03-04 05:06:57")
	support.files.replace_file("/var/spool/cron/root", "* * * * * echo 1 >> /run/cron-each%more\n* * */2 * 2 echo 1 >> /run/cron-both\n* * 4 * 5 echo 1 >> /run/cron-one\n30 5 * * * echo 1 >> /run/cron-later\n")
	shell("chmod 600 /var/spool/cron/root")
	local function start() return surroundings.start(world, support.program("CROND", "crond"), { "-n", "-s", "-m", "off" }, { "PATH=/run/current-system/sw/bin" }) end
	local cron = start()
	local of = require("schedules.cron_tasks")({ tools = world.tools, folder = world.folder("/var/spool/cron"), name = "root", user_name = "root", has_users = false, zone = assert(require("schedules.local_times")(support.files.read_file("/etc/localtime") or support.files.read_file("/etc/zoneinfo/UTC"))),
		shell = assert(world.commands.open("/bin/sh")), place = world.commands.place(world.home, "write"), log = journal(world).log })
	surroundings.wait(world, function() return support.files.read_file("/run/cron-each") and support.files.read_file("/run/cron-one") end)
	support.eq(support.files.read_file("/run/cron-both"), nil)
	local first = unix_time()
	surroundings.wait(world, function()
		local last = runs_of(world, of, "echo 1 >> /run/cron-each")[1]
		return last and last.became == "ended" and last.began_at_unix_seconds >= first - 10
	end)
	cron.stop()
	set("2031-03-04 05:39:57")
	cron = start()
	surroundings.wait(world, function() return #(support.files.read_file("/run/cron-each") or "") >= 4 end)
	local minute = first - first % 60
	local span = { from_unix_seconds = minute, to_unix_seconds = minute + 34 * 60 }
	local function find_missed(name) return world.value(function(told) return require("schedules.task").find_missed(called(world, of, name), span, 30, told) end) end
	surroundings.wait(world, function() return #find_missed("echo 1 >> /run/cron-each") == 32 end)
	support.eq(table.concat(find_missed("echo 1 >> /run/cron-later"), " "), ("%d"):format(minute + 23 * 60))
	-- What is held is a comment for cron, too.
	world.value(called(world, of, "echo 1 >> /run/cron-each").holding.hold)
	support.eq(support.files.read_file("/var/spool/cron/root"):match("^[^\n]*"), "#held# * * * * * echo 1 >> /run/cron-each%more")
	cron.stop()
end)

return tests
