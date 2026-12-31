-- nix_programs({ tools, nix, nix_env, place, environment, profile, flakes }) -> a program_source.ProgramSource: a profile of Nix.
--   nix, nix_env: these programs, as linux.commands opens them. place: where to run them. environment: what they need, such as "HOME=..." or "NIX_CONFIG=..."
--   profile: the path of its link, such as ~/.local/state/nix/profile; the directory that it's in has to be there. flakes: where programs are looked for, such as { "nixpkgs" }
--
-- What a program is called here is its place in its flake, without the system: "ripgrep", "python3Packages.numpy". All that was in the profile stays in Nix's store until somebody collects garbage, so no plan has losses.
-- How big a program is isn't told: Nix only knows it together with what others need too. If something has to be built and not only fetched, download_bytes is nil. A flake can change between the plan and
-- its carrying out: that is noticed.
local commands = require("commands.process_runner")
local generations = require("change_plans.nix_generations")
local json = require("web.json")
local made = require("commands.made.nix")
local nix_env = require("commands.made.nix-env")
local places = require("commands.path_capabilities")
local plans = require("change_plans.change_plan")
local results = require("results")
local running = require("repositories.command_queue")
local schema = require("net.json_schema")
local sources = require("programs.package_source")
local words = require("commands.argument_list")

--: Options = { tools = results.EventLoop, nix = commands.Program, nix_env = commands.Program, place = places.PathCapability, environment = List(String), profile = String, flakes = List(String) }
--: Element = { name = String, path = String, original = Optional(String), attribute = Optional(String) }
--: Look = { path = String, download_bytes = Optional(Number) }

local UNITS = { B = 1, KiB = 1024, MiB = 1024 ^ 2, GiB = 1024 ^ 3, TiB = 1024 ^ 4 }
--: is(UNITS, Map(String, Number))

local NONE = {} --: is(NONE, schema.Fields)
local function fields_of(value)
	--: is(value, Optional(json.Json))
	--: returns(schema.Fields)
	return schema.fields_from_json(value) or NONE
end

-- "/nix/store/HASH-ripgrep-15.1.0" is version 15.1.0. As in parseDrvName of Nix, but only what begins with a number.
local function version_of(path)
	--: is(path, String)
	--: returns(Optional(String))
	return path:match("/%w+%-[^/]-%-(%d[^/]*)$")
end

-- "packages.x86_64-linux.one" -> "one"
local function short(attribute)
	--: is(attribute, String)
	--: returns(String)
	return attribute:match("^%a+%.[^.]+%.(.+)$") or attribute
end

return function(options)
	--: is(options, Options)
	local tools, profile = options.tools, options.profile
	local function runner_of(program)
		--: is(program, commands.Program)
		--: returns(running.Runner)
		local environment = { "TZ=UTC" } --: is(environment, List(String))
		for _, one in ipairs(options.environment) do environment[#environment + 1] = one end
		return running.new({ event_loop = tools, program = program, working_directory = options.place, environment = environment, is_busy_message = generations.is_lock_error })
	end
	local runner, of_nix_env = runner_of(options.nix), runner_of(options.nix_env)

	local function read(steps, path, fail, next_)
		--: is(steps, results.OperationSequence)
		--: is(path, String)
		--: is(fail, Function({ results.ErrorResult }, {}))
		--: is(next_, Function({ List(Element) }, {}))
		--: returns()
		running.run_read_only(runner, steps, made.profile_list.call({ made.profile_list.json(), made.profile_list.raw("--profile"), made.profile_list.raw(path) }), fail, function(output)
			local value = json.parse(output)
			local top = schema.fields_from_json(value)
			local elements = schema.fields_from_json(top and top.elements)
			-- Before version 3 of its format a profile had a list.
			if not elements then return fail(results.failed("this profile is of another version of Nix")) end
			local all = {} --: is(all, List(Element))
			for name, one in pairs(elements) do
				local fields = fields_of(one)
				local path_ = schema.text_from_json((schema.items_from_json(fields.storePaths) or {})[1])
				if path_ and fields.active ~= false then all[#all + 1] = { name = name, path = path_, original = schema.text_from_json(fields.originalUrl), attribute = schema.text_from_json(fields.attrPath) } end
			end
			table.sort(all, function(a, b) return a.name < b.name end)
			next_(all)
		end)
	end

	local function snapshot(elements)
		--: is(elements, List(Element))
		--: returns(String)
		local all = {} --: is(all, List(String))
		for i, one in ipairs(elements) do all[i] = one.name .. " " .. one.path end
		return table.concat(all, "\n")
	end
	local function by_name(elements)
		--: is(elements, List(Element))
		--: returns(Map(String, Element))
		local all = {} --: is(all, Map(String, Element))
		for _, one in ipairs(elements) do all[one.name] = one end
		return all
	end

	-- What a program would be if it were installed now.
	local function look_at(steps, installable, fail, next_)
		--: is(steps, results.OperationSequence)
		--: is(installable, String)
		--: is(fail, Function({ results.ErrorResult }, {}))
		--: is(next_, Function({ Look }, {}))
		--: returns()
		local build = made.build
		running.ask(runner, steps, build.call({ build.dry_run(), build.json(), build.no_link(), build.text(installable) }), { has_side_effects = false, network = true }, fail, function(output, said)
			local value = json.parse(output)
			local first = fields_of((schema.items_from_json(value) or {})[1])
			local outputs = fields_of(first and first.outputs)
			local path = schema.text_from_json(outputs.out)
			-- Programs without an "out" have "bin".
			for _, name in ipairs({ "bin", "lib", "dev" }) do path = path or schema.text_from_json(outputs[name]) end
			if not path then return fail(results.failed("Nix doesn't know beforehand what " .. installable .. " will be")) end
			local bytes = nil
			--: is(bytes, Optional(Number))
			if not said:find("will be built", 1, true) then
				local count, unit = said:match("%(([%d.]+) (%a+) download")
				bytes = (tonumber(count or "0") or 0) * (UNITS[unit or "B"] or 1)
			end
			next_({ path = path, download_bytes = bytes })
		end)
	end

	-- A plan that calls Nix once, if the profile is still as it was and `again` finds nothing else than before.
	local function plan_of(changes, download_bytes, before, again, call)
		--: is(changes, List(plans.PlannedChange))
		--: is(download_bytes, Optional(Number))
		--: is(before, List(Element))
		--: is(again, Function({ results.OperationSequence, Function({ results.ErrorResult }, {}), Function({ Boolean }, {}) }, {}))
		--: is(call, words.Call)
		--: returns(plans.ChangePlan)
		local plan = { changes = changes, irreversible_losses = {}, unknown_effects = {}, download_size_bytes = download_bytes, apply_changes = plans.create_single_use_apply(tools, function(told)
			--: is(told, results.ResultCallback(results.NoValue))
			return running.queued(runner, function(steps, told_)
				read(steps, profile, told_, function(now)
					if snapshot(now) ~= snapshot(before) then return told_(results.failed("the profile has changed since this was planned")) end
					again(steps, told_, function(is_same)
						if not is_same then return told_(results.failed("there is another version now than when this was planned")) end
						if #changes == 0 then return told_(results.success_without_value) end
						running.ask(runner, steps, call, { has_side_effects = true, network = true }, told_, function() told_(results.success_without_value) end)
					end)
				end)
			end, told)
		end) } --: is(plan, plans.ChangePlan)
		return plan
	end
	local function nothing_more(_, _, next_)
		--: is(next_, Function({ Boolean }, {}))
		--: is(_, results.OperationSequence); is(_, Function({ results.ErrorResult }, {}))
		--: returns()
		next_(true)
	end

	local function removal(name)
		--: is(name, String)
		--: returns(Function({ results.ResultCallback(plans.ChangePlan) }, { results.Operation }))
		return function(told)
			--: is(told, results.ResultCallback(plans.ChangePlan))
			return running.queued(runner, function(steps, told_)
				read(steps, profile, told_, function(now)
					local own = by_name(now)[name]
					local remove, changes = made.profile_remove, {}
					--: is(changes, List(plans.PlannedChange))
					if own then changes[1] = { discriminator = "removes", label = name, previous_value = version_of(own.path) or own.path, new_value = nil, requires_restart = false } end
					told_(results.success(plan_of(changes, 0, now, nothing_more,
						remove.call({ remove.raw("--profile"), remove.raw(profile), remove.text(name) }))))
				end)
			end, told)
		end
	end

	-- names: nil for all
	local function update(only)
		--: is(only, Optional(String))
		--: returns(Function({ results.ResultCallback(plans.ChangePlan) }, { results.Operation }))
		return function(told)
			--: is(told, results.ResultCallback(plans.ChangePlan))
			return running.queued(runner, function(steps, told_)
				read(steps, profile, told_, function(now)
					local function find_new(own_steps, fail, next_)
						--: is(own_steps, results.OperationSequence)
						--: is(fail, Function({ results.ErrorResult }, {}))
						--: is(next_, Function({ List(plans.PlannedChange), Optional(Number), List(String), String }, {}))
						--: returns()
						local changes, names, found, bytes, at = {}, {}, {}, 0, 0
						--: is(changes, List(plans.PlannedChange)); is(names, List(String)); is(found, List(String)); is(bytes, Optional(Number))
						local function next_one()
							--: returns()
							at = at + 1
							local one = now[at]
							if not one then return next_(changes, bytes, names, table.concat(found, "\n")) end
							local original, attribute = one.original, one.attribute
							-- One that was installed as a path in the store has nowhere to come from again.
							if not original or not attribute or only and one.name ~= only then return next_one() end
							look_at(own_steps, original .. "#" .. attribute, fail, function(new)
								found[#found + 1] = new.path
								if new.path ~= one.path then
									names[#names + 1] = one.name
									local own_bytes, own = bytes, new.download_bytes
									bytes = own_bytes and own and own_bytes + own or nil
									-- The same version can be built from other things.
									local from, to = version_of(one.path), version_of(new.path)
									if not from or not to or from == to then from, to = one.path, new.path end
									changes[#changes + 1] = { discriminator = "changes", label = one.name, previous_value = from, new_value = to, requires_restart = false }
								end
								next_one()
							end)
						end
						next_one()
					end
					find_new(steps, told_, function(changes, bytes, names, found)
						local upgrade = made.profile_upgrade
						local call = { upgrade.raw("--profile"), upgrade.raw(profile) } --: is(call, List(made.OfNixProfileUpgrade))
						for _, name in ipairs(names) do call[#call + 1] = upgrade.text(name) end
						told_(results.success(plan_of(changes, bytes, now, function(own_steps, fail, next_)
							find_new(own_steps, fail, function(_, _, _, found_now) next_(found_now == found) end)
						end, upgrade.call(call))))
					end)
				end)
			end, told)
		end
	end

	local function installation(flake, attribute)
		--: is(flake, String)
		--: is(attribute, String)
		--: returns(Function({ results.ResultCallback(plans.ChangePlan) }, { results.Operation }))
		return function(told)
			--: is(told, results.ResultCallback(plans.ChangePlan))
			local installable = flake .. "#" .. attribute
			return running.queued(runner, function(steps, told_)
				read(steps, profile, told_, function(now)
					look_at(steps, installable, told_, function(new)
						local add, changes = made.profile_add, {}
						--: is(changes, List(plans.PlannedChange))
						local is_there = false
						for _, one in ipairs(now) do is_there = is_there or one.path == new.path end
						if not is_there then changes[1] = { discriminator = "adds", label = short(attribute), previous_value = nil, new_value = version_of(new.path) or new.path, requires_restart = false } end
						told_(results.success(plan_of(changes, new.download_bytes, now, function(own_steps, fail, next_)
							look_at(own_steps, installable, fail, function(again) next_(again.path == new.path) end)
						end, add.call({ add.raw("--profile"), add.raw(profile), add.text(installable) }))))
					end)
				end)
			end, told)
		end
	end

	local source = { list_installed = function(told)
		--: is(told, results.ResultCallback(List(sources.Installed)))
		return running.queued(runner, function(steps, told_)
			read(steps, profile, told_, function(now)
				local all = {} --: is(all, List(sources.Installed))
				for i, one in ipairs(now) do
					all[i] = { name = one.name, version = version_of(one.path), size_bytes = nil, plan_removal = removal(one.name), plan_update = one.original and one.attribute and update(one.name) or nil }
				end
				told_(results.success(all))
			end)
		end, told)
	end, search = function(text, told)
		--: is(text, String)
		--: is(told, results.ResultCallback(results.ListPage(sources.Available)))
		return running.queued(runner, function(steps, told_)
			read(steps, profile, told_, function(now)
				local all, at = {}, 0
				--: is(all, List(sources.Available))
				local function next_flake()
					--: returns()
					at = at + 1
					local flake = options.flakes[at]
					if not flake then
						table.sort(all, function(a, b) return a.name < b.name end)
						return told_(results.success_with_list_page(all, nil))
					end
					local search = made.search
					local call = { search.json(), search.text(flake) } --: is(call, List(made.OfNixSearch))
					-- They are regular expressions, all of which have to be found.
					for word in text:gmatch("%S+") do call[#call + 1] = search.raw((word:gsub("[^%w%s]", "\\%0"))) end
					if #call == 2 then call[3] = search.raw("^") end
					running.ask(runner, steps, search.call(call), { has_side_effects = false, network = true }, told_, function(output)
						local value, why = json.parse(output)
						local found = schema.fields_from_json(value)
						if not found then return told_(results.failed(why or "Nix told something else than a list")) end
						for attribute, one in pairs(found) do
							local fields, is_installed = fields_of(one), false
							--: is(is_installed, Optional(Boolean))
							for _, element in ipairs(now) do
								if element.attribute == attribute then
									local original = element.original
									-- The same flake can be written in several ways.
									if original == flake or original == "flake:" .. flake or original == "path:" .. flake then is_installed = true elseif not is_installed then is_installed = nil end
								end
							end
							local about, version = schema.text_from_json(fields.description), schema.text_from_json(fields.version)
							all[#all + 1] = { name = short(attribute), version = version ~= "" and version or nil, about = about ~= "" and about or nil, is_installed = is_installed, plan_installation = installation(flake, attribute) }
						end
						next_flake()
					end)
				end
				next_flake()
			end)
		end, told)
	end, plan_updates = update(nil), list_earlier = function(told)
		--: is(told, results.ResultCallback(List(plans.RestorableState)))
		return running.queued(runner, function(steps, told_)
			generations.list_generations(of_nix_env, profile, steps, told_, function(found)
				local all = {} --: is(all, List(plans.RestorableState))
				for i, one in ipairs(found) do
					all[i] = { name = ("%d"):format(one.number), made_at_unix_seconds = one.made_at_unix_seconds, is_current = one.is_current, plan_restore = function(told_plan)
						--: is(told_plan, results.ResultCallback(plans.ChangePlan))
						return running.queued(runner, function(own_steps, tell)
							read(own_steps, profile, tell, function(now)
								read(own_steps, ("%s-%d-link"):format(profile, one.number), tell, function(wanted)
									local is_now, is_wanted, changes = by_name(now), by_name(wanted), {}
									--: is(changes, List(plans.PlannedChange))
									for _, own in ipairs(now) do if not is_wanted[own.name] then changes[#changes + 1] = { discriminator = "removes", label = own.name, previous_value = version_of(own.path) or own.path, new_value = nil, requires_restart = false } end end
									for _, own in ipairs(wanted) do
										local before = is_now[own.name]
										if not before then changes[#changes + 1] = { discriminator = "adds", label = own.name, previous_value = nil, new_value = version_of(own.path) or own.path, requires_restart = false }
										elseif before.path ~= own.path then
											local from, to = version_of(before.path), version_of(own.path)
											if not from or not to or from == to then from, to = before.path, own.path end
											changes[#changes + 1] = { discriminator = "changes", label = own.name, previous_value = from, new_value = to, requires_restart = false }
										end
									end
									local rollback = made.profile_rollback
									tell(results.success(plan_of(changes, 0, now, nothing_more, rollback.call({ rollback.raw("--profile"), rollback.raw(profile), rollback.to(one.number) }))))
								end)
							end)
						end, told_plan)
					end }
				end
				told_(results.success(all))
			end)
		end, told)
	end } --: is(source, sources.ProgramSource)
	return source
end
