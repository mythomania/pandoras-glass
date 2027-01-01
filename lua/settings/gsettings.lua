-- gsettings_settings(options) -> the setting.Settings of one program that keeps them with GSettings, in dconf's databases.
--
--   Options: { tools, gsettings, dconf, place, environment, schema, databases, writer }
--     gsettings, dconf: these programs, as linux.commands opens them. place: where to run them. environment: what they need to find schemas and databases, and the bus on which
--     dconf's service is. schema: what the program calls its settings, such as "org.gnome.desktop.interface": one that has its own place in the databases
--     databases: where values can be, the one that counts most first: name: for people. environment: a DCONF_PROFILE that has only this one. is_own: the person's, exactly one
--     writer: dconf's service on that bus, to hear of changes; nil: nobody hears of them
--
-- The schema says what is possible and what the default is. A database can lock a setting: then it counts more than the person's own, which can't be changed.
-- All programs with GSettings hear of a change at once; what one makes of it is its own matter. Notes about databases other than the person's aren't followed.
local results_from_bus_calls = require("services.results_from_bus_calls")
local commands = require("commands.process_runner")
local dconf_made = require("commands.made.dconf")
local gsettings_made = require("commands.made.gsettings")
local gvariant = require("settings.gvariant")
local places = require("commands.path_capabilities")
local results = require("results")
local running = require("repositories.command_queue")
local services = require("dbus.service")
local settings = require("settings.setting")
local writer_made = require("dbus.made.ca_desrt_dconf_Writer")

local gsettings, dconf = gsettings_made.itself, dconf_made.itself

--: Database = { name = String, environment = List(String), is_own = Boolean }
--: Options = { tools = results.EventLoop, gsettings = commands.Program, dconf = commands.Program, place = places.PathCapability, environment = List(String), schema = String, databases = List(Database), writer = Optional(services.Service) }

-- What dconf-service calls the database of a person ("user-db:user" in dconf(7)).
local WRITER = "/ca/desrt/dconf/Writer/user"
-- GVariant's types of whole numbers, and what is in them; those with 64 bits can have more than a Number is exact for.
local WHOLE = { y = { 0, 255 }, n = { -32768, 32767 }, q = { 0, 65535 }, i = { -2147483648, 2147483647 }, u = { 0, 4294967295 }, x = { -2 ^ 63, 2 ^ 63 }, t = { 0, 2 ^ 64 } }
--: is(WHOLE, Map(String, List(Number)))

local function allowed_of(text)
	--: is(text, String)
	--: returns(settings.Allowed)
	local kind, rest = text:match("^(%S+)%s*(.-)%s*$")
	if kind == "enum" or kind == "flags" then
		local choices = {} --: is(choices, List(String))
		for line in (rest or ""):gmatch("[^\n]+") do
			local value = gvariant.read(line)
			choices[#choices + 1] = value.discriminator == "text" and value.text or nil
		end
		if kind == "enum" then return { discriminator = "choice", choices = choices } end
		return { discriminator = "texts", choices = choices }
	elseif kind == "range" and rest then
		local type_, least, most = rest:match("^(%S+) (%S+) (%S+)$")
		if type_ and least and most then return { discriminator = "number", least = tonumber(least), most = tonumber(most), is_whole = WHOLE[type_] ~= nil } end
	elseif rest == "b" then return { discriminator = "yes or no" }
	elseif rest == "s" then return { discriminator = "text" }
	elseif rest == "as" then return { discriminator = "texts", choices = nil }
	elseif rest == "d" then return { discriminator = "number", least = nil, most = nil, is_whole = false } end
	local whole = WHOLE[rest or ""]
	if whole then return { discriminator = "number", least = whole[1], most = whole[2], is_whole = true } end
	return { discriminator = "anything" }
end

return function(options)
	--: is(options, Options)
	local tools, schema, databases = options.tools, options.schema, options.databases
	local function runner_of(program, own)
		--: is(program, commands.Program)
		--: is(own, List(String))
		--: returns(running.Runner)
		-- If a variable is there twice, GLib goes by the first.
		local environment, is_own = {}, {}
		--: is(environment, List(String)); is(is_own, Set(String))
		for i, one in ipairs(own) do
			environment[i] = one
			is_own[one:match("^[^=]*") or one] = true
		end
		for _, one in ipairs(options.environment) do if not is_own[one:match("^[^=]*") or one] then environment[#environment + 1] = one end end
		return running.new({ event_loop = tools, program = program, working_directory = options.place, environment = environment, is_busy_message = function() return false end })
	end
	local of_gsettings, of_defaults, of_dconf = runner_of(options.gsettings, {}), runner_of(options.gsettings, { "GSETTINGS_BACKEND=memory" }), runner_of(options.dconf, {})
	local of_databases = {} --: is(of_databases, List(running.Runner))
	for i, database in ipairs(databases) do of_databases[i] = runner_of(options.dconf, database.environment) end

	local function ask(runner, steps, words, is_change, fail, next_)
		--: is(runner, running.Runner)
		--: is(steps, results.OperationSequence)
		--: is(words, List(gsettings_made.OfGsettings))
		--: is(is_change, Boolean)
		--: is(fail, Function({ results.ErrorResult }, {}))
		--: is(next_, Function({ String }, {}))
		--: returns()
		running.ask(runner, steps, gsettings.call(words), { has_side_effects = is_change }, fail, function(output) next_((output:gsub("\n$", ""))) end)
	end
	local function about(what, name)
		--: is(what, String); is(name, String)
		--: returns(List(gsettings_made.OfGsettings))
		return { gsettings.text(what), gsettings.text(schema), gsettings.text(name) }
	end

	local function setting_of(name, root, allowed, described)
		--: is(name, String)
		--: is(root, String)
		--: is(allowed, settings.Allowed)
		--: is(described, Optional(String))
		--: returns(settings.Setting)
		-- What is in each database, and whether one of them locks it.
		local function look(steps, fail, next_)
			--: is(steps, results.OperationSequence)
			--: is(fail, Function({ results.ErrorResult }, {}))
			--: is(next_, Function({ List(String), Boolean }, {}))
			--: returns()
			local found, at = {}, 0
			--: is(found, List(String))
			local function next_one()
				--: returns()
				at = at + 1
				local runner = of_databases[at]
				if not runner then
					return running.run_read_only(of_dconf, steps, dconf.call({ dconf.raw("list-locks"), dconf.raw(root) }), fail, function(output)
						next_(found, ("\n" .. output):find("\n" .. root .. name .. "\n", 1, true) ~= nil)
					end)
				end
				running.run_read_only(runner, steps, dconf.call({ dconf.raw("read"), dconf.raw(root .. name) }), fail, function(output)
					found[at] = output:gsub("\n$", "")
					next_one()
				end)
			end
			next_one()
		end
		local function forget(told)
			--: is(told, results.ResultCallback(settings.Changed))
			--: returns(results.Operation)
			return running.queued(of_gsettings, function(steps, told_)
				look(steps, told_, function(_, is_locked)
					if is_locked then return told_(results.failed("it's locked for everybody")) end
					ask(of_gsettings, steps, about("reset", name), true, told_, function() told_(settings.create_change_result("now", false)) end)
				end)
			end, told)
		end
		local function change(value, told)
			--: is(value, settings.Value)
			--: is(told, results.ResultCallback(settings.Changed))
			--: returns(results.Operation)
			local problem = settings.problem_of(value, allowed)
			if problem then return results.deliver_later(tools, told, results.failed(problem)) end
			return running.queued(of_gsettings, function(steps, told_)
				local words = about("set", name)
				words[#words + 1] = gsettings.raw(gvariant.write(value))
				ask(of_gsettings, steps, words, true, told_, function() told_(settings.create_change_result("now", false)) end)
			end, told)
		end
		local function find_state(told)
			--: is(told, results.ResultCallback(settings.State))
			--: returns(results.Operation)
			return running.queued(of_gsettings, function(steps, told_)
				look(steps, told_, function(found, is_locked)
					ask(of_gsettings, steps, about("get", name), false, told_, function(in_effect)
						-- A backend that begins empty each time has nothing but defaults.
						ask(of_defaults, steps, about("get", name), false, told_, function(default)
							local own, others, first = {}, {}, nil
							--: is(own, List(settings.Place)); is(others, List(settings.Place)); is(first, Optional(settings.Place))
							for i, database in ipairs(databases) do
								local text = found[i] or ""
								local value = nil
								--: is(value, Optional(settings.Value))
								if text ~= "" then value = gvariant.read(text) end
								local may = database.is_own and not is_locked
								local place = { name = database.name, value = value, change = may and change or nil, forget = may and value and forget or nil } --: is(place, settings.Place)
								if database.is_own and is_locked then others[#others + 1] = place else own[#own + 1] = place end
							end
							for _, place in ipairs(others) do own[#own + 1] = place end
							for _, place in ipairs(own) do if place.value and not first then first = place end end
							local state = { in_effect = gvariant.read(in_effect), default = gvariant.read(default), places = own, comes_from = first, waits_for = nil } --: is(state, settings.State)
							told_(results.success(state))
						end)
					end)
				end)
			end, told)
		end
		local writer = options.writer
		local function follow(follower)
			--: is(follower, results.EventListener(settings.State))
			--: returns(results.Operation)
			local steady, is_first, is_stopped = results.create_order_enforcing_listener(follower), true, false
			local looking, stop = { cancel = function() end }, function() end
			--: is(looking, results.Operation)
			local function look_again()
				looking = find_state(function(result)
					--: is(result, results.Result(settings.State))
					if is_stopped then return end
					if result.discriminator ~= "done" then return steady.on_interrupted(results.error_message_from_result(result)) end
					steady.on_started({ can_have_missed_events = not is_first })
					is_first = false
					steady.on_event(result.value)
				end)
			end
			if writer then
				-- The bus takes what is said to it in order, so all that is changed after this was heard, and gsettings begins later.
				stop = writer_made.hear.Notify(writer.object(WRITER), function(signal, problem)
					if is_stopped then return end
					if not signal then return steady.on_interrupted(results.error_message_from_result(results_from_bus_calls.error_result_from_problem(problem, false))) end
					local is_ours = false
					for _, change_ in ipairs(signal.changes) do
						local path = signal.prefix .. change_
						-- One that ends with "/" is all below it.
						is_ours = is_ours or path == root .. name or path:sub(-1) == "/" and (root .. name):sub(1, #path) == path
					end
					if is_ours then look_again() end
				end)
			end
			look_again()
			return { cancel = function()
				is_stopped = true
				stop()
				looking.cancel()
			end }
		end
		return { name = name, about = described, allowed = allowed, find_state = find_state, change = change, reset = forget, follow = writer and follow or nil }
	end

	return { list = function(told)
		--: is(told, results.ResultCallback(results.ListPage(settings.Setting)))
		return running.queued(of_gsettings, function(steps, told_)
			ask(of_gsettings, steps, { gsettings.text("list-schemas"), gsettings.print_paths() }, false, told_, function(schemas)
				local root = nil
				--: is(root, Optional(String))
				for id, path in schemas:gmatch("(%S+) (/%S*)") do if id == schema then root = path end end
				local place = root
				if not place then return told_(results.failed("there is no schema " .. schema)) end
				ask(of_gsettings, steps, { gsettings.text("list-keys"), gsettings.text(schema) }, false, told_, function(listed)
					local names, all = {}, {}
					--: is(names, List(String)); is(all, List(settings.Setting))
					for name in listed:gmatch("[^\n]+") do names[#names + 1] = name end
					table.sort(names, function(a, b) return a > b end)
					local function next_one()
						--: returns()
						local name = table.remove(names)
						if not name then return told_(results.success_with_list_page(all, nil)) end
						ask(of_gsettings, steps, about("range", name), false, told_, function(range)
							ask(of_gsettings, steps, about("describe", name), false, told_, function(described)
								-- What GLib prints for no text.
								local text = described ~= "" and described ~= "(null)" and described or nil
								all[#all + 1] = setting_of(name, place, allowed_of(range), text)
								next_one()
							end)
						end)
					end
					next_one()
				end)
			end)
		end, told)
	end }
end
