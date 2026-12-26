-- apk_programs({ tools, program, place, environment, root, arch, repositories, allows_unsigned, settings }) -> a program_source.ProgramSource: Alpine Linux's packages, with apk-tools 3.
--   program: apk, as linux.commands opens it. root: the directory of the system that it's about, "/" for this one. arch: such as "x86_64", nil for the one that the root has. repositories: besides those that
--   the root names. allows_unsigned: whether packages need no signature. settings: the Folder etc/apk of the root, to read what was asked for
--
-- Nothing is kept of how it was before, so there is no list_earlier. Settings that somebody changed stay when a package is removed. Packages can have scripts, of which apk says nothing beforehand.
local apk = require("commands.made.apk")
local commands = require("commands.running")
local folders = require("folders.folder")
local json = require("web.json")
local places = require("commands.places")
local plans = require("plans.plan")
local results = require("results")
local running = require("repositories.running")
local schema = require("net.schema")
local sources = require("programs.program_source")
local whole_run = require("programs.whole_run")
local words = require("commands.words")

--: Options = { tools = results.Tools, program = commands.Program, place = places.Place, environment = List(String), root = String, arch = Optional(String), repositories = List(String), allows_unsigned = Boolean, settings = folders.Folder }
--: Package = { name = String, version = String, about = Optional(String), installed_bytes = Number, file_bytes = Number, needed_by = List(String) }
--: Planned = { changes = List(plans.Change), printed = String, asked_for = List(String), download_bytes = Number }

local KINDS = { Installing = "adds", Purging = "removes", Upgrading = "changes", Downgrading = "changes", Replacing = "replaces", Reinstalling = "replaces" }
--: is(KINDS, Map(String, plans.ChangeKind))

local NONE = {} --: is(NONE, schema.Fields)
local function fields_of(value)
	--: is(value, Optional(json.Json))
	return schema.fields(value) or NONE
end
--: is_function(fields_of, { Optional(json.Json) }, { schema.Fields })

local function texts_of(value)
	--: is(value, Optional(json.Json))
	local all = {} --: is(all, List(String))
	for _, one in ipairs(schema.items(value) or {}) do all[#all + 1] = schema.text(one) end
	return all
end
--: is_function(texts_of, { Optional(json.Json) }, { List(String) })

return function(options)
	--: is(options, Options)
	local tools, arch = options.tools, options.arch
	-- src/apk.c
	local runner = running.new({ tools = tools, program = options.program, place = options.place, environment = options.environment, is_busy = function(said) return said:find("Unable to lock database", 1, true) ~= nil end })
	local general = { apk.itself.raw("--no-interactive"), apk.itself.root(options.root) } --: is(general, List(apk.OfApk))
	if arch then general[#general + 1] = apk.itself.arch(arch) end
	if options.allows_unsigned then general[#general + 1] = apk.itself.allow_untrusted() end
	for _, one in ipairs(options.repositories) do general[#general + 1] = apk.itself.repository(one) end

	-- What is for all commands stands before them.
	local function call_of(own, is_simulated)
		--: is(own, words.Call)
		--: is(is_simulated, Boolean)
		local first = apk.itself.call(general)
		local all = {} --: is(all, List(String))
		for i, one in ipairs(first.words) do all[i] = one end
		if is_simulated then all[#all + 1] = "--simulate" end
		for _, one in ipairs(own.words) do all[#all + 1] = one end
		return { program = first.program, words = all, places = own.places }
	end
	--: is_function(call_of, { words.Call, Boolean }, { words.Call })

	local function read_packages(steps, chosen, fail, next_)
		--: is(steps, results.Steps)
		--: is(chosen, List(apk.OfApkQuery))
		--: is(fail, Function({ results.Trouble }, {}))
		--: is(next_, Function({ List(Package) }, {}))
		local query = apk.query
		local call = { query.format("json"), query.fields("name,version,description,installed-size,file-size,reverse-depends") } --: is(call, List(apk.OfApkQuery))
		for _, one in ipairs(chosen) do call[#call + 1] = one end
		whole_run.expect(runner, steps, call_of(query.call(call), false), { is_change = false, network = true }, fail, function(whole)
			-- apk only warns that it couldn't read a repository, and goes on as if there were nothing in it.
			local missing = whole.said:match("WARNING: ([%a ]*opening [^\n]*)")
			if missing then return fail({ is = "not now", why = missing, again_in_ms = nil }) end
			local value, why = json.read(whole.output)
			local list = schema.items(value)
			if not list then return fail(results.failed(why or "apk told something else than a list")) end
			local all = {} --: is(all, List(Package))
			for _, one in ipairs(list) do
				local fields = fields_of(one)
				local name, version = schema.text(fields.name), schema.text(fields.version)
				if name and version then
					all[#all + 1] = { name = name, version = version, about = schema.text(fields.description), installed_bytes = schema.number(fields["installed-size"]) or 0, file_bytes = schema.number(fields["file-size"]) or 0,
						needed_by = texts_of(fields["reverse-depends"]) }
				end
			end
			next_(all)
		end)
	end
	--: is_function(read_packages, { results.Steps, List(apk.OfApkQuery), Function({ results.Trouble }, {}), Function({ List(Package) }, {}) }, {})

	-- The names in apk-world(5), without versions and repositories.
	local function read_asked_for(steps, fail, next_)
		--: is(steps, results.Steps)
		--: is(fail, Function({ results.Trouble }, {}))
		--: is(next_, Function({ List(String) }, {}))
		steps.now(results.list_all(options.settings.list, function(result)
			--: is(result, results.Result(List(folders.Entry)))
			if result.is ~= "done" then return fail(result) end
			for _, one in ipairs(result.value) do
				if one.is == "file" and one.name == "world" then
					local file = one.file
					return steps.now(file.read(function(read)
						--: is(read, results.Result(String))
						if read.is ~= "done" then return fail(read) end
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
	--: is_function(read_asked_for, { results.Steps, Function({ results.Trouble }, {}), Function({ List(String) }, {}) }, {})

	-- asks: a name that is asked for from now on, or no longer
	local function look(steps, own, asks, fail, next_)
		--: is(steps, results.Steps)
		--: is(own, words.Call)
		--: is(asks, Optional(String))
		--: is(fail, Function({ results.Trouble }, {}))
		--: is(next_, Function({ Planned }, {}))
		read_asked_for(steps, fail, function(asked_for)
			whole_run.expect(runner, steps, call_of(own, true), { is_change = false, network = true }, fail, function(whole)
				-- apk only warns that it couldn't read a repository, and goes on as if there were nothing in it.
				local missing = whole.said:match("WARNING: ([%a ]*opening [^\n]*)")
				if missing and own.words[1] ~= "del" then return fail({ is = "not now", why = missing, again_in_ms = nil }) end
				local changes, lines, wanted = {}, {}, {}
				--: is(changes, List(plans.Change)); is(lines, List(String)); is(wanted, List(apk.OfApkQuery))
				local is_said, is_asked_for = false, false
				for _, one in ipairs(asked_for) do is_asked_for = is_asked_for or one == asks end
				for line in whole.output:gmatch("[^\n]+") do
					local verb, name, versions = line:match("^%(%s*%d+/%d+%) (%a+) (%S+) %((.*)%)$")
					local kind = KINDS[verb or ""]
					if name and versions and kind then
						lines[#lines + 1] = line
						local from, to = versions:match("^(.-) %-> (.*)$")
						if kind == "adds" then to = versions elseif kind == "removes" then from = versions end
						changes[#changes + 1] = { is = kind, what = name, from = from, to = to, waits_for_restart = false }
						if kind ~= "removes" then wanted[#wanted + 1] = apk.query.text(name) end
						is_said = is_said or name == asks
					end
				end
				if asks and not is_said then
					local is_added = own.words[1] == "add"
					if is_added ~= is_asked_for then changes[#changes + 1] = { is = "changes", what = asks, from = is_added and "there for others" or "asked for", to = is_added and "asked for" or "there for others", waits_for_restart = false } end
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
	--: is_function(look, { results.Steps, words.Call, Optional(String), Function({ results.Trouble }, {}), Function({ Planned }, {}) }, {})

	local function planner(own, asks)
		--: is(own, words.Call)
		--: is(asks, Optional(String))
		return function(told)
			--: is(told, results.Told(plans.Plan))
			return running.queued(runner, function(steps, told_)
				look(steps, own, asks, told_, function(planned)
					local plan = { changes = planned.changes, losses = {}, unknowns = {}, download_bytes = planned.download_bytes, carry_out = plans.once(tools, function(told_end)
						--: is(told_end, results.Told(results.Nothing))
						return running.queued(runner, function(own_steps, tell)
							look(own_steps, own, asks, tell, function(now)
								if now.printed ~= planned.printed or table.concat(now.asked_for, " ") ~= table.concat(planned.asked_for, " ") then return tell(results.failed("something else would be changed now than when this was planned")) end
								if #planned.changes == 0 then return tell(results.nothing) end
								whole_run.expect(runner, own_steps, call_of(own, false), { is_change = true, network = true }, tell, function() tell(results.nothing) end)
							end)
						end, told_end)
					end) } --: is(plan, plans.Plan)
					told_(results.done(plan))
				end)
			end, told)
		end
	end
	--: is_function(planner, { words.Call, Optional(String) }, { Function({ results.Told(plans.Plan) }, { results.Running }) })

	-- What would go with it: all that nothing else that stays needs.
	local function size_with(name, all, is_asked_for)
		--: is(name, String)
		--: is(all, List(Package))
		--: is(is_asked_for, Set(String))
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
		--: is(told, results.Told(List(sources.Installed)))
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
					told_(results.done(all))
				end)
			end)
		end, told)
	end, search = function(text, told)
		--: is(text, String)
		--: is(told, results.Told(results.Part(sources.Available)))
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
				told_(results.part(all, nil))
			end) end)
		end, told)
	end, plan_updates = planner(upgrade_all, nil), list_earlier = nil }
end
