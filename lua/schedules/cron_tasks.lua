-- cron_tasks({ tools, folder, name, user_name, has_users, zone, zone_named, shell, place, log }) -> the schedules.task.Tasks that are in one crontab, as cronie understands it. cron itself notices when it changes.
--
--   folder, name: where the crontab is. user_name: whose it is, or if each line has a user (has_users, as in /etc/crontab and /etc/cron.d): who runs this
--   zone: where the computer is (schedules.local_times). zone_named(name): for CRON_TZ, or nil
--   shell: of linux.commands, for run_now, and place: where the user is at home. It's run by whoever runs this, and not by cron, so list_runs doesn't have it
--   log: a logs.log.Log that has what cron says, or nil. known_since is the oldest that cron said of this user there. A line that begins with "-" isn't logged, and has no list_runs. Lines that run the
--     same share their runs
--
-- cron says when something began, and cronie also when it ended, but never how: such a run is "unknown". The mail that cron sends has what was printed and not how it ended, and none comes if nothing was
-- printed, so silence proves nothing either. For whoever wants to know, REPORT comes before the command (`noting_ends`):
--     0 3 * * * trap 'logger -t cron-ended "$$ $?"' EXIT; the command
-- which writes the exit code into the same log, and is left out of the name. It needs `logger` in cron's PATH and a shell that knows such a trap. Without `log`, for a line
-- that isn't logged, and if the file can't be written, there is no noting_ends. A shell that is killed says nothing: that run stays "unknown".
--
-- A Task is a line, and called what it runs; about: the comment just above. What is held has HELD before it, for cron a comment. Changing a line fails if somebody else changed the file just then.
local commands = require("commands.process_runner")
local cron_times = require("schedules.cron_times")
local files = require("files.file")
local folders = require("folders.folder")
local local_times = require("schedules.local_times")
local logs = require("logs.log")
local places = require("commands.path_capabilities")
local plans = require("change_plans.change_plan")
local property = require("search.property")
local results = require("results")
local tasks = require("schedules.task")
local words = require("commands.argument_list")

--: Options = { tools = results.EventLoop, folder = folders.Folder, name = String, user_name = String, has_users = Boolean, zone = local_times.Zone, zone_named = Optional(Function({ String }, { Optional(local_times.Zone) })), shell = commands.Program, place = places.PathCapability, log = Optional(logs.Log) }
-- index: which of the lines that are alike
--: Line = { text = String, index = Number }

local HELD = "#held# "
local REPORT, REPORTER = "trap 'logger -t cron-ended \"$$ $?\"' EXIT; ", "cron-ended"
-- Whose `trap` for EXIT is that of POSIX.
local SHELLS = { sh = true, bash = true, dash = true, ash = true, ksh = true, mksh = true, zsh = true } --: is(SHELLS, Set(String))

-- How cronie writes a command into its log, byte by byte.
local function logged(command)
	--: is(command, String)
	--: returns(String)
	return (command:gsub("[%z\1-\31\127-\255]", function(one)
		local code = one:byte() or 0
		if code < 32 then return "^" .. string.char(code + 64) end
		return code == 127 and "^?" or ("\\%03o"):format(code)
	end))
end

-- All of these with the newest first. commands: the same with REPORT and without, as it can have come or gone meanwhile
local function history_of(said, starts, reported, user, commands_logged)
	--: is(said, List(logs.Entry))
	--: is(starts, List(logs.Entry))
	--: is(reported, List(logs.Entry))
	--: is(user, String)
	--: is(commands_logged, List(String))
	--: returns(tasks.History)
	local all, ends, says_ends = {}, {}, false
	--: is(all, List(tasks.Run)); is(ends, List(Number))
	local began, ended, any_end = {}, {}, "(" .. user .. ") CMDEND ("
	--: is(began, Set(String)); is(ended, Set(String))
	for _, command in ipairs(commands_logged) do began["(" .. user .. ") CMD (" .. command .. ")"], ended["(" .. user .. ") CMDEND (" .. command .. ")"] = true, true end
	for _, entry in ipairs(said) do says_ends = says_ends or entry.text:sub(1, #any_end) == any_end end
	local last_start, report, oldest = starts[1], 1, said[#said]
	local codes = {} --: is(codes, Map(Number, { code = Number, at = Number }))
	for _, entry in ipairs(said) do
		if ended[entry.text] then ends[#ends + 1] = entry.at_unix_seconds
		elseif began[entry.text] then
			-- An end belongs to the last beginning before it, and a report to the last one with its number.
			local at, number = table.remove(ends), entry.process_number
			local one = reported[report]
			while one and one.at_unix_seconds >= entry.at_unix_seconds do
				local process, code = one.text:match("^(%d+) (%d+)$")
				local key, value = tonumber(process or ""), tonumber(code or "")
				if key and value then codes[key] = { code = value, at = one.at_unix_seconds } end
				report = report + 1
				one = reported[report]
			end
			local run = { began_at_unix_seconds = entry.at_unix_seconds, ended_at_unix_seconds = at, became = "unknown", why = "cron doesn't say how it ended" } --: is(run, tasks.Run)
			local known = number and codes[number]
			if number and known then
				codes[number] = nil
				run.ended_at_unix_seconds = at or known.at
				run.became, run.why = known.code == 0 and "went well" or "failed", known.code ~= 0 and ("it ended with %d"):format(known.code) or nil
			elseif not at then
				if not says_ends then run.why = "this cron doesn't say when something ends"
				elseif last_start and last_start.at_unix_seconds >= entry.at_unix_seconds then run.why = "cron was started again before it said that it ended"
				else run.became, run.why = "running", nil end
			end
			all[#all + 1] = run
		end
	end
	return { runs = all, known_since_unix_seconds = oldest and oldest.at_unix_seconds }
end

return function(options)
	--: is(options, Options)
	local tools, log, user_name = options.tools, options.log, options.user_name

	local function read(steps, fail, next_)
		--: is(steps, results.OperationSequence)
		--: is(fail, Function({ results.ErrorResult }, {}))
		--: is(next_, Function({ files.File, String }, {}))
		--: returns()
		steps.set_current_operation(folders.get_entry_by_name(options.folder, options.name, function(found)
			if found.discriminator ~= "done" then return fail(found) end
			local placed = found.value
			if placed.discriminator ~= "file" then return fail(results.failed(options.name .. " is no file")) end
			local file = placed.file
			steps.set_current_operation(file.read(function(content) if content.discriminator == "done" then next_(file, content.value) else fail(content) end end))
		end))
	end

	-- command: with what comes after "%". environment: "NAME=value", what the crontab says before this line
	local function task_of(line, about, times, times_text, user, command, environment, can_write)
		--: is(line, Line)
		--: is(about, Optional(String))
		--: is(times, cron_times.Times)
		--: is(times_text, String)
		--: is(user, String)
		--: is(command, String)
		--: is(environment, Map(String, String))
		--: is(can_write, Boolean)
		--: returns(tasks.Task)
		local is_held = line.text:sub(1, #HELD) == HELD
		local plain = is_held and line.text:sub(#HELD + 1) or line.text
		-- The first "%" that has no "\" before ends the command, and the others are ends of lines in what it reads.
		local marked = command:gsub("\\%%", "\1"):gsub("%%", "\n"):gsub("\1", "%%")
		local runs_what, input = marked:match("^([^\n]*)\n(.*)$")
		local first = runs_what or marked
		local reports = first:sub(1, #REPORT) == REPORT
		local name_of_it = reports and first:sub(#REPORT + 1) or first
		local is_logged = not plain:find("^[ \t]*%-")

		-- only_from: what the line has to be, nil: held or not
		local function changing(to, only_from)
			--: is(to, String)
			--: is(only_from, Optional(String))
			--: returns(Function({ results.ResultCallback(results.NoValue) }, { results.Operation }))
			return function(told)
				--: is(told, results.ResultCallback(results.NoValue))
				local steps = results.create_operation_sequence()
				read(steps, told, function(file, content)
					local lines, index, is_changed, is_so = {}, 0, false, false
					--: is(lines, List(String))
					for one in (content:gsub("\n$", "") .. "\n"):gmatch("([^\n]*)\n") do
						if one == plain or one == HELD .. plain then
							index = index + 1
							if index == line.index and (not only_from or one == only_from) then
								is_so, is_changed = one == to, one ~= to
								one = to
							end
						end
						lines[#lines + 1] = one
					end
					if is_so then return told(results.success_without_value) end
					if not is_changed then return told(results.failed("the crontab doesn't have this any more")) end
					local replace = file.replace
					if not replace then return told(results.failed("the crontab can't be written")) end
					steps.set_current_operation(replace(table.concat(lines, "\n") .. "\n", function(replaced)
						if replaced.discriminator == "done" then told(results.success_without_value) else told(replaced) end
					end))
				end)
				return steps.operation
			end
		end

		local wanted_shell = (environment.SHELL or "/bin/sh"):match("[^/]*$") or ""
		local noting = can_write and log ~= nil and is_logged and (SHELLS[wanted_shell] or reports) and { is_noted = reports, plan_change = function(whether, told)
			--: is(whether, Boolean)
			--: is(told, results.ResultCallback(plans.ChangePlan))
			local plan = { changes = {}, irreversible_losses = {}, unknown_effects = {}, download_size_bytes = nil, apply_changes = plans.create_single_use_apply(tools, function(hear) return results.deliver_later(tools, hear, results.success_without_value) end), discard = nil } --: is(plan, plans.ChangePlan)
			if whether ~= reports then
				local to = (is_held and HELD or "") .. plain:sub(1, #plain - #command) .. (whether and REPORT .. command or command:sub(#REPORT + 1))
				plan.changes[1] = { discriminator = "changes", label = "a line in the crontab " .. options.name, previous_value = line.text, new_value = to, requires_restart = false }
				if whether then
					plan.unknown_effects[1] = "whether cron finds the program `logger`: without it nothing is noted"
					if name_of_it:find("%f[%w_]exec%f[^%w_]") or name_of_it:find("%f[%w_]trap%f[^%w_]") then
						plan.unknown_effects[2] = "whether the end is noted: the command has `exec` or `trap` in it, which can keep the shell from doing it"
					end
				end
				plan.apply_changes = plans.create_single_use_apply(tools, changing(to, line.text))
			end
			return results.deliver_later(tools, told, results.success(plan))
		end } or nil
		--: is(noting, Optional(tasks.NotingEnds))
		local task = { name = name_of_it, about = about, times = times_text, makes_up_for_missed = false, list_due = function(span, told)
			--: is(span, tasks.Span)
			--: is(told, results.ResultCallback(List(Number)))
			local zone, name = options.zone, environment.CRON_TZ
			if name then
				local named = options.zone_named and options.zone_named(name)
				if not named then return results.deliver_later(tools, told, results.failed("unknown time zone: " .. name)) end
				zone = named
			end
			local due, why = cron_times.list_due_times(times, zone, span.from_unix_seconds, span.to_unix_seconds, tasks.MOST_DUE)
			if not due then return results.deliver_later(tools, told, results.failed(why or "the time is unknown")) end
			return results.deliver_later(tools, told, results.success(due))
		end, list_runs = log and is_logged and function(told)
			--: is(told, results.ResultCallback(tasks.History))
			local steps, own_log = results.create_operation_sequence(), log
			local function find(condition, next_)
				--: is(condition, property.Condition)
				--: is(next_, Function({ List(logs.Entry) }, {}))
				--: returns()
				steps.set_current_operation(results.list_all_ignoring_data_losses(function(hear) return own_log.find_entries({ condition }, hear) end, function(found)
					--: is(found, results.Result(List(logs.Entry)))
					if found.discriminator == "done" then next_(found.value) else told(found) end
				end))
			end
			find({ discriminator = "text has", name = "text", text = "(" .. user .. ") CMD" }, function(said)
				find({ discriminator = "text has", name = "text", text = "(CRON) STARTUP" }, function(starts)
					-- After the others, so that no report is missing of what they say has ended.
					find({ discriminator = "text is", name = "program_name", text = REPORTER }, function(reported)
						told(results.success(history_of(said, starts, reported, user, { logged(name_of_it), logged(REPORT .. name_of_it) })))
					end)
				end)
			end)
			return steps.operation
		end or nil, run_now = function(told)
			--: is(told, results.ResultCallback(results.NoValue))
			local shell, wanted = options.shell, wanted_shell
			if user ~= user_name then return results.deliver_later(tools, told, results.failed("only cron can run it as " .. user)) end
			if wanted ~= shell.name then return results.deliver_later(tools, told, results.failed("it needs the shell " .. wanted)) end
			local list = {} --: is(list, List(String))
			for name, value in pairs(environment) do list[#list + 1] = name .. "=" .. value end
			local own, why, refusal = shell:run(words.create_call(shell.name, {}, { words.create_raw_argument("-c"), words.create_raw_argument(name_of_it) }), { process_working_directory = options.place, environment = list, accepts_input = input ~= nil, allows_network = nil, records_file_changes = nil }, { on_output = nil, on_stderr = nil, on_exit = function() end })
			if own and input then
				own:write(input .. "\n")
				own:finish_input()
			end
			local reason = why or "it can't be started"
			if own then return results.deliver_later(tools, told, results.success_without_value) end
			if refusal == "not_now" then return results.deliver_later(tools, told, { discriminator = "not now", error_message = reason, retry_after_ms = nil }) end
			return results.deliver_later(tools, told, results.failed(reason))
		end, holding = can_write and { is_held = is_held, hold = changing(HELD .. plain, nil), let_go = changing(plain, nil) } or nil, noting_ends = noting }
		--: is(task, tasks.Task)
		return task
	end

	return { list = function(told)
		--: is(told, results.ResultCallback(List(tasks.Task)))
		local steps = results.create_operation_sequence()
		read(steps, told, function(file, content)
			local all, environment, seen, comment = {}, {}, {}, nil
			--: is(all, List(tasks.Task)); is(environment, Map(String, String)); is(seen, Map(String, Number)); is(comment, Optional(String))
			for text in (content .. "\n"):gmatch("([^\n]*)\n") do
				local plain = text:sub(1, #HELD) == HELD and text:sub(#HELD + 1) or text
				local name, value = plain:match("^%s*([%a_][%w_]*)%s*=%s*(.-)%s*$")
				local times, rest = cron_times.read(plain)
				local above = comment
				comment = nil
				if plain:find("^%s*#") then comment = plain:match("^%s*#+%s*(.-)%s*$")
				elseif name and value then environment[name] = value:match('^"(.*)"$') or value:match("^'(.*)'$") or value
				elseif times and rest then
					local user, command = user_name, rest
					if options.has_users then user, command = rest:match("^(%S+)%s+(.*)$") end
					if user and command and command ~= "" then
						local now = {} --: is(now, Map(String, String))
						for key, one in pairs(environment) do now[key] = one end
						local index = (seen[plain] or 0) + 1
						seen[plain] = index
						all[#all + 1] = task_of({ text = text, index = index }, above ~= "" and above or nil, times, (plain:sub(1, #plain - #rest):gsub("^[%s%-]+", ""):gsub("%s+$", "")), user, command, now, file.replace ~= nil)
					end
				end
			end
			told(results.success(all))
		end)
		return steps.operation
	end }
end
