-- Services and tasks that need no computer of their own: tests/service_checks.lua with runit, tests/task_checks.lua with cron. Those of systemd are in tests/vm/schedules_test.lua.
local neighbors = require("neighbors")
local surroundings = require("surroundings")
local support = ...
local SERVICES = {}

function SERVICES.runit(world)
	local own, sv = world.directory(), world.need("sv", "SV_PROGRAM")
	local shell = world.need("bash", "BASH_PROGRAM")
	local function make(name, text) assert(support.run(60, "sh", "-c", 'mkdir "$1" && printf "#!%s\n%s\n" "$3" "$2" > "$1/run" && chmod +x "$1/run" && touch "$1/down"', "sh", own.path .. "/" .. name, text, shell)) end
	make("good", "exec " .. world.need("sleep", "SLEEP_PROGRAM") .. " 100000")
	make("bad", "exit 1")
	local program = surroundings.start(world, shell, { "-c", 'export PATH="$1"; exec runsvdir "$2"', "sh", sv:match("^(.*)/"), own.path }, {})
	world.run(function() return support.files.status(own.path .. "/good/supervise/ok") and support.files.status(own.path .. "/bad/supervise/ok") end, program.said)
	world.also_close(function() for _, name in ipairs({ "good", "bad" }) do support.run(60, "sh", "-c", 'SVDIR="$1" "$2" -w 10 force-shutdown "$3"', "sh", own.path, sv, name) end end)
	return { services = require("schedules.runit_services")({ tools = world.tools, program = assert(world.commands.open(sv)), place = world.commands.place(own.path, "write"), folder = world.folder(own.path) }), good = "good", bad = "bad" }
end
function SERVICES.runit_watched(world)
	local own = SERVICES.runit(world)
	own.services = require("schedules.service_watched").Services(own.services, world.watcher)
	return own
end

local TASKS = {}
local UTC = "TZif2" .. ("\0"):rep(15 + 16) .. "\0\0\0\1\0\0\0\1" .. ("\0"):rep(7) .. "TZif2" .. ("\0"):rep(15 + 16) .. "\0\0\0\1\0\0\0\1" .. ("\0"):rep(7) .. "\nUTC0\n"

local function crontab(world, text, log)
	local own = world.directory()
	own.write("tab", text)
	return require("schedules.cron_tasks")({ tools = world.tools, folder = world.folder(own.path), name = "tab", user_name = "me", has_users = false, zone = assert(require("schedules.local_times")(UTC)), shell = assert(world.commands.open(world.need("sh", "SH_PROGRAM"))), place = world.commands.place(own.path, "write"), log = log }), own
end
function TASKS.cron(world)
	local own = {}
	local ran = world.directory()
	own.tasks = crontab(world, "MAILTO=nobody\nTO=" .. ran.path .. "\n# each night\n0 3 * * * read a; echo \"$a\" > $TO/ran%one%two\n0 4 * * * other\n")
	own.nightly, own.did_run = "read a; echo \"$a\" > $TO/ran", function() return support.files.read_file(ran.path .. "/ran") == "one\n" end
	return own
end
function TASKS.cron_watched(world)
	local own = TASKS.cron(world)
	own.tasks = require("schedules.task_watched").Tasks(own.tasks, world.watcher)
	return own
end

local tests = neighbors.each(support, SERVICES, require("service_checks"))
for name, test in pairs(neighbors.each(support, TASKS, require("task_checks"))) do tests[name] = test end

function tests.lines_of_a_crontab()
	local world = neighbors.new(support)
	local ok, why = xpcall(function()
		local tasks, own = crontab(world, "SHELL=/bin/sh\n#held# 5 1 * * * a 100\\% sure\n\n# above\n@daily b\n-1~5 2 * * * c\n@reboot d\nCRON_TZ=Nowhere\n1 1 * * * a\n1 1 * * * a\nnonsense\n", nil)
		local list = world.value(tasks.list)
		local shown = {}
		for i, one in ipairs(list) do shown[i] = one.name .. "|" .. one.times .. "|" .. (one.about or "") .. "|" .. tostring(one.holding.is_held) end
		support.eq(table.concat(shown, "; "), "a 100% sure|5 1 * * *||true; b|@daily|above|false; c|1~5 2 * * *||false; d|@reboot||false; a|1 1 * * *||false; a|1 1 * * *||false")
		for i = 3, 5 do support.eq(world.ask(function(told) return list[i].list_due({ from_unix_seconds = 0, to_unix_seconds = 1e9 }, told) end).is, "failed") end
		support.eq(list[1].list_runs, nil)
		-- Of two that are the same, only the one that was asked for.
		world.value(list[6].holding.hold)
		world.value(list[1].holding.let_go)
		support.eq(support.files.read_file(own.path .. "/tab"), "SHELL=/bin/sh\n5 1 * * * a 100\\% sure\n\n# above\n@daily b\n-1~5 2 * * * c\n@reboot d\nCRON_TZ=Nowhere\n1 1 * * * a\n#held# 1 1 * * * a\nnonsense\n")
		own.write("tab", "1 1 * * * other\n")
		support.eq(world.ask(list[2].holding.hold).is, "failed")
	end, support.traceback)
	world.close()
	if not ok then error(why, 0) end
end

return tests
