-- apk_programs({ tools, program, place, environment, root, arch, repositories, allows_unsigned, settings }) -> a program_source.ProgramSource: Alpine Linux's packages, with apk-tools 3.
--   program: apk, as linux.commands opens it. root: the directory of the system that it's about, "/" for this one. arch: such as "x86_64", nil for the one that the root has. repositories: besides those that
--   the root names. allows_unsigned: whether packages need no signature. settings: the Folder etc/apk of the root, to read what was asked for
--
-- Nothing is kept of how it was before, so there is no list_earlier. Settings that somebody changed stay when a package is removed. Packages can have scripts, of which apk says nothing beforehand.
local apk = require("commands.made.apk")
local commands = require("commands.process_runner")
local folders = require("folders.folder")
local json = require("web.json")
local places = require("commands.path_capabilities")
local plans = require("change_plans.change_plan")
local results = require("results")
local running = require("repositories.command_queue")
local schema = require("net.json_schema")
local sources = require("programs.package_source")
local whole_run = require("programs.run_to_completion")
local words = require("commands.argument_list")

--: Options = { tools = results.EventLoop, program = commands.Program, place = places.PathCapability, environment = List(String), root = String, arch = Optional(String), repositories = List(String), allows_unsigned = Boolean, settings = folders.Folder }
--: Package = { name = String, version = String, about = Optional(String), installed_bytes = Number, file_bytes = Number, needed_by = List(String) }
--: Planned = { changes = List(plans.PlannedChange), printed = String, asked_for = List(String), download_bytes = Number }

local KINDS = { Installing = "adds", Purging = "removes", Upgrading = "changes", Downgrading = "changes", Replacing = "replaces", Reinstalling = "replaces" }
--: is(KINDS, Map(String, plans.ChangeAction))

local NONE = {} --: is(NONE, schema.Fields)
local function fields_of(value)
	--: is(value, Optional(json.Json))
	--: returns(schema.Fields)
	return schema.fields_from_json(value) or NONE
end

local function texts_of(value)
	--: is(value, Optional(json.Json))
	--: returns(List(String))
	local all = {} --: is(all, List(String))
	for _, one in ipairs(schema.items_from_json(value) or {}) do all[#all + 1] = schema.text_from_json(one) end
	return all
end

return function(options)
	--: is(options, Options)
	local tools, arch = options.tools, options.arch
	-- src/apk.c
	local runner = running.new({ event_loop = tools, program = options.program, working_directory = options.place, environment = options.environment, is_busy_message = function(said) return said:find("Unable to lock database", 1, true) ~= nil end })
	local general = { apk.itself.raw("--no-interactive"), apk.itself.root(options.root) } --: is(general, List(apk.OfApk))
	if arch then general[#general + 1] = apk.itself.arch(arch) end
	if options.allows_unsigned then general[#general + 1] = apk.itself.allow_untrusted() end
	for _, one in ipairs(options.repositories) do general[#general + 1] = apk.itself.repository(one) end

	-- What is for all commands stands before them.
	local function call_of(own, is_simulated)
		--: is(own, words.Call)
		--: is(is_simulated, Boolean)
		--: returns(words.Call)
		local first = apk.itself.call(general)
		local all = {} --: is(all, List(String))
		for i, one in ipairs(first.arguments) do all[i] = one end
		if is_simulated then all[#all + 1] = "--simulate" end
		for _, one in ipairs(own.arguments) do all[#all + 1] = one end
		return { program = first.program, arguments = all, path_capabilities = own.path_capabilities }
	end

	local function read_packages(steps, chosen, fail, next_)
		--: is(steps, results.OperationSequence)
		--: is(chosen, List(apk.OfApkQuery))
		--: is(fail, Function({ results.ErrorResult }, {}))
		--: is(next_, Function({ List(Package) }, {}))
		--: returns()
		local query = apk.query
		local call = { query.format("json"), query.fields("name,version,description,installed-size,file-size,reverse-depends") } --: is(call, List(apk.OfApkQuery))
		for _, one in ipairs(chosen) do call[#call + 1] = one end
		whole_run.expect(runner, steps, call_of(query.call(call), false), { has_side_effects = false, network = true }, fail, function(whole)
			-- apk only warns that it couldn't read a repository, and goes on as if there were nothing in it.
			local missing = whole.stderr_text:match("WARNING: ([%a ]*opening [^\n]*)")
			if missing then return fail({ discriminator = "not now", error_message = missing, retry_after_ms = nil }) end
			local value, why = json.parse(whole.output)
			local list = schema.items_from_json(value)
			if not list then return fail(results.failed(why or "apk told something else than a list")) end
			local all = {} --: is(all, List(Package))
			for _, one in ipairs(list) do
				local fields = fields_of(one)
				local name, version = schema.text_from_json(fields.name), schema.text_from_json(fields.version)
				if name and version then
					all[#all + 1] = { name = name, version = version, about = schema.text_from_json(fields.description), installed_bytes = schema.number_from_json(fields["installed-size"]) or 0, file_bytes = schema.number_from_json(fields["file-size"]) or 0,
						needed_by = texts_of(fields["reverse-depends"]) }
				end
			end
			next_(all)
		end)
	end

	-- The names in apk-world(5), without versions and repositories.
	local function read_asked_for(steps, fail, next_)
		--: is(steps, results.OperationSequence)
		--: is(fail, Function({ results.ErrorResult }, {}))
		--: is(next_, Function({ List(String) }, {}))
		--: returns()
		steps.set_current_operation(results.list_all_ignoring_data_losses(options.settings.list, function(result)
			--: is(result, results.Result(List(folders.Entry)))
			if result.discriminator ~= "done" then return fail(result) end
			for _, one in ipairs(result.value) do
				if one.discriminator == "file" and one.name == "world" then
					local file = one.file
					return steps.set_current_operation(file.read(function(read)
						--: is(read, results.Result(String))
						if read.discriminator ~= "done" then return fail(read) end
						local all = {} --: is(all, List(String))
						-- "!name" is what may not be installed.
						for own in read.value:gmatch("%S+") do all[#all + 1] = own:match("^[^!<>=~@][^<>=~@]*") end
						next_(all)
					end))
				end
			end
			next_({})
		end))
	end

	-- asks: a name that is asked for from now on, or no longer
	local function look(steps, own, asks, fail, next_)
		--: is(steps, results.OperationSequence)
		--: is(own, words.Call)
		--: is(asks, Optional(String))
		--: is(fail, Function({ results.ErrorResult }, {}))
		--: is(next_, Function({ Planned }, {}))
		--: returns()
		read_asked_for(steps, fail, function(asked_for)
			whole_run.expect(runner, steps, call_of(own, true), { has_side_effects = false, network = true }, fail, function(whole)
				-- apk only warns that it couldn't read a repository, and goes on as if there were nothing in it.
				local missing = whole.stderr_text:match("WARNING: ([%a ]*opening [^\n]*)")
				if missing and own.arguments[1] ~= "del" then return fail({ discriminator = "not now", error_message = missing, retry_after_ms = nil }) end
				local changes, lines, wanted = {}, {}, {}
				--: is(changes, List(plans.PlannedChange)); is(lines, List(String)); is(wanted, List(apk.OfApkQuery))
				local is_said, is_asked_for = false, false
				for _, one in ipairs(asked_for) do is_asked_for = is_asked_for or one == asks end
				for line in whole.output:gmatch("[^\n]+") do
					local verb, name, versions = line:match("^%(%s*%d+/%d+%) (%a+) (%S+) %((.*)%)$")
					local kind = KINDS[verb or ""]
					if name and versions and kind then
						lines[#lines + 1] = line
						local from, to = versions:match("^(.-) %-> (.*)$")
						if kind == "adds" then to = versions elseif kind == "removes" then from = versions end
						changes[#changes + 1] = { discriminator = kind, label = name, previous_value = from, new_value = to, requires_restart = false }
						if kind ~= "removes" then wanted[#wanted + 1] = apk.query.text(name) end
						is_said = is_said or name == asks
					end
				end
				if asks and not is_said then
					local is_added = own.arguments[1] == "add"
					if is_added ~= is_asked_for then changes[#changes + 1] = { discriminator = "changes", label = asks, previous_value = is_added and "there for others" or "asked for", new_value = is_added and "asked for" or "there for others", requires_restart = false } end
				end
				local printed = table.concat(lines, "\n")
				if #wanted == 0 then return next_({ changes = changes, printed = printed, asked_for = asked_for, download_bytes = 0 }) end
				wanted[#wanted + 1] = apk.query.available()
				read_packages(steps, wanted, fail, function(found)
					local bytes = 0
					for _, one in ipairs(found) do bytes = bytes + one.file_bytes end
					next_({ changes = changes, printed = printed, asked_for = asked_for, download_bytes = bytes })
				end)
			end)
		end)
	end

	local function planner(own, asks)
		--: is(own, words.Call)
		--: is(asks, Optional(String))
		--: returns(Function({ results.ResultCallback(plans.ChangePlan) }, { results.Operation }))
		return function(told)
			--: is(told, results.ResultCallback(plans.ChangePlan))
			return running.queued(runner, function(steps, told_)
				look(steps, own, asks, told_, function(planned)
					local plan = { changes = planned.changes, irreversible_losses = {}, unknown_effects = {}, download_size_bytes = planned.download_bytes, apply_changes = plans.create_single_use_apply(tools, function(told_end)
						--: is(told_end, results.ResultCallback(results.NoValue))
						return running.queued(runner, function(own_steps, tell)
							look(own_steps, own, asks, tell, function(now)
								if now.printed ~= planned.printed or table.concat(now.asked_for, " ") ~= table.concat(planned.asked_for, " ") then return tell(results.failed("something else would be changed now than when this was planned")) end
								if #planned.changes == 0 then return tell(results.success_without_value) end
								whole_run.expect(runner, own_steps, call_of(own, false), { has_side_effects = true, network = true }, tell, function() tell(results.success_without_value) end)
							end)
						end, told_end)
					end) } --: is(plan, plans.ChangePlan)
					told_(results.success(plan))
				end)
			end, told)
		end
	end

	-- What would go with it: all that nothing else that stays needs.
	local function size_with(name, all, is_asked_for)
		--: is(name, String)
		--: is(all, List(Package))
		--: is(is_asked_for, Set(String))
		--: returns(Number)
		local goes, bytes, is_more = { [name] = true }, 0, true
		--: is(goes, Set(String))
		while is_more do
			is_more = false
			for _, one in ipairs(all) do
				if not goes[one.name] and not is_asked_for[one.name] and #one.needed_by > 0 then
					local is_free = true
					for _, other in ipairs(one.needed_by) do is_free = is_free and goes[other] == true end
					if is_free then goes[one.name], is_more = true, true end
				end
			end
		end
		for _, one in ipairs(all) do if goes[one.name] then bytes = bytes + one.installed_bytes end end
		return bytes
	end

	local upgrade_all = apk.upgrade.call({}) --: is(upgrade_all, words.Call)
	return { list_installed = function(told)
		--: is(told, results.ResultCallback(List(sources.Installed)))
		return running.queued(runner, function(steps, told_)
			read_asked_for(steps, told_, function(asked_for)
				read_packages(steps, { apk.query.installed(), apk.query.text("*") }, told_, function(found)
					local all, is_asked_for = {}, {}
					--: is(all, List(sources.Installed)); is(is_asked_for, Set(String))
					for _, one in ipairs(asked_for) do is_asked_for[one] = true end
					for _, one in ipairs(found) do
						local name = one.name
						if is_asked_for[name] then all[#all + 1] = { name = name, version = one.version, size_bytes = size_with(name, found, is_asked_for),
							plan_removal = planner(apk.del.call({ apk.del.text(name) }), name), plan_update = planner(apk.upgrade.call({ apk.upgrade.text(name) }), nil) } end
					end
					told_(results.success(all))
				end)
			end)
		end, told)
	end, search = function(text, told)
		--: is(text, String)
		--: is(told, results.ResultCallback(results.ListPage(sources.Available)))
		return running.queued(runner, function(steps, told_)
			read_packages(steps, { apk.query.installed(), apk.query.text("*") }, told_, function(installed) read_packages(steps, { apk.query.available(), apk.query.text("*") }, told_, function(found)
				local all, is_installed = {}, {}
				--: is(all, List(sources.Available)); is(is_installed, Set(String))
				for _, one in ipairs(installed) do is_installed[one.name] = true end
				for _, one in ipairs(found) do
					local name = one.name
					local where, is_found = (name .. " " .. (one.about or "")):lower(), true
					for word in text:lower():gmatch("%S+") do is_found = is_found and where:find(word, 1, true) ~= nil end
					if is_found then all[#all + 1] = { name = name, version = one.version, about = one.about, is_installed = is_installed[name] == true, plan_installation = planner(apk.add.call({ apk.add.text(name) }), name) } end
				end
				told_(results.success_with_list_page(all, nil))
			end) end)
		end, told)
	end, plan_updates = planner(upgrade_all, nil), list_earlier = nil }
end
