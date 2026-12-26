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

local function in_a_world(f)
	return function()
		local world = neighbors.new(support)
		local ok, why = xpcall(function() f(world, support.eq) end, support.traceback)
		world.close()
		if not ok then error(why, 0) end
	end
end
local tasks = require("schedules.task")
local function join(list, field)
	local all = {}
	for i, one in ipairs(list) do all[i] = tostring(field and one[field] or one) end
	return table.concat(all, " ")
end

-- runs: { began, became }, the newest first
local function task_with(world, runs, since, due)
	local history = { runs = {}, known_since_unix_seconds = since }
	for i, one in ipairs(runs) do history.runs[i] = { began_at_unix_seconds = one[1], became = one[2] } end
	local results = require("results")
	return { list_runs = function(told) return results.later(world.tools, told, results.done(history)) end, list_due = function(span, told)
		local all = {}
		for _, at in ipairs(due or {}) do if at >= span.from_unix_seconds and at <= span.to_unix_seconds and #all < tasks.MOST_DUE then all[#all + 1] = at end end
		return results.later(world.tools, told, results.done(all))
	end }
end

tests.failures_and_what_nobody_knows = in_a_world(function(world, eq)
	local function verdict(...)
		local runs = { ... }
		local told = world.value(function(hear) return tasks.find_failures(world.tools, task_with(world, runs), hear) end)
		if told.is == "went well" then return told.is .. " " .. told.last.began_at_unix_seconds end
		return told.is .. (told.failures and ": " .. join(told.failures, "began_at_unix_seconds") or "") .. "; " .. join(told.unknown or told.runs, "began_at_unix_seconds")
	end
	eq(verdict({ 9, "went well" }, { 8, "failed" }), "went well 9")
	eq(verdict({ 9, "running" }, { 8, "went well" }), "went well 8")
	eq(verdict({ 9, "running" }, { 8, "running" }, { 7, "went well" }), "unknown; 8")
	eq(verdict({ 9, "unknown" }, { 8, "went well" }), "unknown; 9")
	eq(verdict({ 9, "failed" }, { 8, "unknown" }, { 7, "cut short" }, { 6, "went well" }, { 5, "failed" }), "failed: 9 7; 8")
	eq(verdict({ 9, "running" }), "unknown; 9")
	eq(verdict(), "unknown; ")
	eq(world.ask(function(told) return tasks.find_failures(world.tools, {}, told) end).is, "failed")
end)

tests.missed_times_and_what_nobody_knows = in_a_world(function(world, eq)
	local function verdict(runs, since, due, to)
		local told = world.value(function(hear) return tasks.find_missed(task_with(world, runs, since, due), { from_unix_seconds = 0, to_unix_seconds = to }, 5, hear) end)
		return told.is .. " " .. (told.count_due or join(told.due) .. (told.unknown and "; " .. join(told.unknown) or ""))
	end
	local due = { 100, 200, 300 }
	eq(verdict({ { 301, "failed" }, { 205, "unknown" }, { 100, "went well" } }, 50, due, 400), "none missed 3")
	eq(verdict({ { 301, "went well" }, { 206, "went well" } }, 150, due, 400), "missed 200; 100")
	eq(verdict({ { 301, "went well" }, { 201, "went well" } }, 150, due, 400), "unknown 100")
	eq(verdict({}, nil, due, 400), "unknown 100 200 300")
	eq(verdict({}, 50, due, 304), "missed 100 200; ")
	eq(verdict({}, 50, {}, 400), "none missed 0")
	-- More than list_due tells at once: the last one is noticed, too.
	local often, runs = {}, {}
	for i = 1, 2500 do
		often[i] = i * 10
		if i < 2500 then table.insert(runs, 1, { i * 10, "went well" }) end
	end
	eq(verdict(runs, 0, often, 30000), "missed 25000; ")
end)

-- What cronie, and Debian's cron, which doesn't say when something ends, write by syslog.
tests.what_a_log_of_cron_says = in_a_world(function(world, eq)
	local now = math.floor(world.tools.unix_time() / 60) * 60 - 3600
	local zone = assert(require("schedules.local_times")(UTC))
	local report = "trap 'logger -t cron-ended \"$$ $?\"' EXIT; "
	local function look(text, lines)
		local own = world.directory()
		for i, one in ipairs(lines) do
			local date = zone.date(now + one[1])
			lines[i] = ("%04d-%02d-%02dT%02d:%02d:%02dZ made-up %s\n"):format(date.year, date.month, date.day, date.hour, date.minute, date.second, one[2])
		end
		own.write("cron.log", table.concat(lines))
		local log = require("logs.syslog_files")({ tools = world.tools, folder = world.folder(own.path), name = "cron.log", zone = zone })
		local all = world.value(crontab(world, text, log).list)
		return all[1], all[1].list_runs and world.value(all[1].list_runs), all
	end
	local function shown(history)
		local all = {}
		for i, run in ipairs(history.runs) do all[i] = (run.began_at_unix_seconds - now) .. "-" .. (run.ended_at_unix_seconds and run.ended_at_unix_seconds - now or "") .. " " .. run.became .. (run.why and ": " .. run.why or "") end
		return table.concat(all, "; ") .. "; since " .. (history.known_since_unix_seconds and history.known_since_unix_seconds - now or "")
	end

	local task, history = look("* * * * * " .. report .. "back \195\164 up%x\n", { { 0, "CROND[1]: (me) CMD (other)" }, { 60, "CROND[7]: (me) CMD (" .. report .. "back \\303\\244 up)" }, { 63, "cron-ended[8]: 7 3" }, { 63, "CROND[6]: (me) CMDEND (" .. report .. "back \\303\\244 up)" },
		{ 120, "CROND[17]: (me) CMD (" .. report .. "back \\303\\244 up)" }, { 125, "cron-ended[18]: 17 0" }, { 180, "CROND[7]: (me) CMD (" .. report .. "back \\303\\244 up)" }, { 181, "CROND[6]: (me) CMDEND (" .. report .. "back \\303\\244 up)" } })
	eq(task.name, "back \195\164 up")
	eq(shown(history), "180-181 unknown: cron doesn't say how it ended; 120-125 went well; 60-63 failed: it ended with 3; since 0")

	task, history = look("* * * * * a\n", { { 0, "CROND[1]: (me) CMD (a)" }, { 1, "CROND[2]: (me) CMDEND (a)" }, { 60, "CROND[3]: (me) CMD (a)" }, { 90, "crond[9]: (CRON) STARTUP (1.7.2)" }, { 120, "CROND[4]: (me) CMD (a)" } })
	eq(shown(history), "120- running; 60- unknown: cron was started again before it said that it ended; 0-1 unknown: cron doesn't say how it ended; since 0")
	local verdict = world.value(function(told) return tasks.find_failures(world.tools, task, told) end)
	eq(verdict.is .. " " .. #verdict.runs, "unknown 2")

	task, history = look("* * * * * a\n", { { 0, "CRON[1]: (me) CMD (a)" }, { 60, "CRON[3]: (you) CMDEND (a)" } })
	eq(shown(history), "0- unknown: this cron doesn't say when something ends; since 0")

	task, history = look("* * * * * a\n", { { 0, "CRON[1]: (you) CMD (a)" } })
	eq(shown(history), "; since ")
	verdict = world.value(function(told) return tasks.find_missed(task, { from_unix_seconds = now, to_unix_seconds = now + 600 }, 30, told) end)
	eq(verdict.is .. " " .. #verdict.due, "unknown 10")

	-- Noting it from now on keeps the runs before, and they are found with those after it.
	task, history = look("0 3 * * * a\n", { { 0, "CRON[1]: (me) CMD (a)" }, { 60, "CRON[3]: (me) CMD (" .. report .. "a)" }, { 61, "cron-ended[4]: 3 0" } })
	eq(shown(history), "60-61 went well; 0- unknown: this cron doesn't say when something ends; since 0")

	-- cron doesn't log it, so that it isn't there says nothing.
	task = look("-* * * * * a\n", { { 0, "CRON[1]: (me) CMD (other)" } })
	eq(task.list_runs, nil)
	eq(world.ask(function(told) return tasks.find_failures(world.tools, task, told) end).is, "failed")
end)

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

-- A made-up crontab, and a log that has nothing in it. Each line is changed only by carrying out what was shown.
tests.noting_how_runs_end = in_a_world(function(world, eq)
	local own, empty = world.directory(), world.directory()
	empty.write("cron.log", "")
	local log = require("logs.syslog_files")({ tools = world.tools, folder = world.folder(empty.path), name = "cron.log", zone = assert(require("schedules.local_times")(UTC)) })
	local report = "trap 'logger -t cron-ended \"$$ $?\"' EXIT; "
	local function options(name, with_log, has_users)
		return { tools = world.tools, folder = world.folder(own.path), name = name, user_name = "me", has_users = has_users, zone = assert(require("schedules.local_times")(UTC)), shell = assert(world.commands.open(world.need("sh", "SH_PROGRAM"))), place = world.commands.place(own.path, "write"), log = with_log and log or nil }
	end
	local function read(name) return support.files.read_file(own.path .. "/" .. name) end
	local function plan(task, whether) return world.value(function(told) return task.noting_ends.plan_change(whether, told) end) end
	local before = "# above\n0 3 * * *   a 1\\%%b\n#held# 0 4 * * * exec b\n-0 5 * * * c\n"
	own.write("tab", before)
	local tasks_of = require("schedules.cron_tasks")(options("tab", true, false))
	local list = world.value(tasks_of.list)
	eq(tostring(list[1].noting_ends.is_noted) .. " " .. tostring(list[3].noting_ends), "false nil")

	local shown = plan(list[1], true)
	eq(#shown.changes .. " " .. #shown.losses .. " " .. #shown.unknowns .. " " .. shown.changes[1].is, "1 0 1 changes")
	eq(shown.changes[1].from, "0 3 * * *   a 1\\%%b")
	eq(shown.changes[1].to, "0 3 * * *   " .. report .. "a 1\\%%b")
	eq(read("tab"), before)
	world.value(shown.carry_out)
	eq(read("tab"), "# above\n0 3 * * *   " .. report .. "a 1\\%%b\n#held# 0 4 * * * exec b\n-0 5 * * * c\n")
	eq(world.ask(shown.carry_out).is, "failed")
	local noted = world.value(tasks_of.list)[1]
	eq(noted.name .. " " .. tostring(noted.noting_ends.is_noted), list[1].name .. " true")
	eq(#plan(noted, true).changes, 0)

	-- What is held stays held, and what can go wrong is said.
	shown = plan(list[2], true)
	eq(#shown.unknowns, 2)
	world.value(shown.carry_out)
	eq(read("tab"):match("#held#[^\n]*"), "#held# 0 4 * * * " .. report .. "exec b")
	-- Held or let go since it was shown: it isn't the line that was shown any more.
	local late = plan(noted, false)
	world.value(noted.holding.hold)
	eq(world.ask(late.carry_out).is, "failed")
	world.value(noted.holding.let_go)
	for i = 1, 2 do world.value(plan(world.value(tasks_of.list)[i], false).carry_out) end
	eq(read("tab"), before)

	own.write("system", "0 3 * * * root a\n")
	local of_all = require("schedules.cron_tasks")(options("system", true, true))
	world.value(plan(world.value(of_all.list)[1], true).carry_out)
	eq(read("system"), "0 3 * * * root " .. report .. "a\n")
	-- Nowhere to read it, and a shell that has no such trap.
	eq(world.value(require("schedules.cron_tasks")(options("tab", false, false)).list)[1].noting_ends, nil)
	own.write("other", "SHELL=/bin/fish\n0 3 * * * a\n")
	eq(world.value(require("schedules.cron_tasks")(options("other", true, false)).list)[1].noting_ends, nil)
	-- The same where nobody may write.
	local folder = world.folder(own.path)
	local only_read = options("tab", true, false)
	only_read.folder = { list = function(told)
		return folder.list(function(result)
			if result.is == "done" then for _, one in ipairs(result.value.items) do if one.is == "file" then one.file.replace = nil end end end
			told(result)
		end)
	end }
	local first = world.value(require("schedules.cron_tasks")(only_read).list)[1]
	eq(first.noting_ends, nil)
	eq(first.holding, nil)
end)

-- The shell writes what the log is searched for: with a `logger` that only prints it.
tests.what_the_line_notes = in_a_world(function(world, eq)
	local own = world.directory()
	own.write("tab", "0 3 * * * exit 3\n")
	local log = require("logs.syslog_files")({ tools = world.tools, folder = world.folder(own.path), name = "none", zone = assert(require("schedules.local_times")(UTC)) })
	local task = world.value(crontab(world, "0 3 * * * exit 3\n", log).list)[1]
	local shown = world.value(function(told) return task.noting_ends.plan_change(true, told) end)
	local command = shown.changes[1].to:match("^0 3 %* %* %* (.*)$")
	local _, said = support.run(60, world.need("sh", "SH_PROGRAM"), "-c", 'logger() { echo "$@"; }; ' .. command)
	assert(said:find("^%-t cron%-ended %d+ 3$"), said)
end)

return tests
