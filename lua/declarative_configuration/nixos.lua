-- nixos({ tools, nix, nix_env, open, find_real_path, place, environment, installable, profile, current, booted }) -> a declarative_configuration.declared.Declared: a computer with NixOS, the one that this runs on.
--   nix, nix_env: these programs, as linux.commands opens them; open: its `open`, for the program that each system brings to switch to it. find_real_path(path): where links lead to in the end, or nil
--   place: where to run them. environment: what they need. installable: what is to be real, such as "/etc/nixos#nixosConfigurations.name.config.system.build.toplevel", or a path in the store
--   profile: usually "/nix/var/nix/profiles/system". current, booted: "/run/current-system" and "/run/booted-system"
--
-- Planning builds the system, which can take long and fills the store, but changes nothing of this computer. It has to ask what would be done with the services, which needs the rights of root, as carrying out does.
-- A plan is about the system that was built for it, also if what is written down has changed since. What stops while it's carried out can be the program that this runs in: then nobody hears how it ended.
-- Not told: what the scripts at activation do, what programs make of their new settings, and services that are new: NixOS only says so once they are started.
local commands = require("commands.process_runner")
local declared = require("declarative_configuration.declared")
local generations = require("change_plans.nix_generations")
local made = require("commands.made.nix")
local nix_env_made = require("commands.made.nix-env")
local places = require("commands.path_capabilities")
local plans = require("change_plans.change_plan")
local results = require("results")
local running = require("repositories.command_queue")
local whole_run = require("programs.run_to_completion")
local words = require("commands.argument_list")

local nix_env = nix_env_made.itself

--: Options = { tools = results.EventLoop, nix = commands.Program, nix_env = commands.Program, open = Function({ String }, { Optional(commands.Program), Optional(String) }), find_real_path = Function({ String }, { Optional(String) }), place = places.PathCapability, environment = List(String), installable = String, profile = String, current = String, booted = String }

-- What only the start of the computer takes from a system.
local AT_START = { { "kernel", "the kernel" }, { "kernel-modules", "the kernel's modules" }, { "initrd", "what starts first" } }
--: is(AT_START, List(List(String)))
-- What switch-to-configuration prints, and the word for it.
local DOES = { stop = "stop", restart = "restart", start = "start", reload = "reload" }
--: is(DOES, Map(String, String))

return function(options)
	--: is(options, Options)
	local tools, profile = options.tools, options.profile
	local environment = { "TZ=UTC", "LC_ALL=C.UTF-8" } --: is(environment, List(String))
	for _, one in ipairs(options.environment) do environment[#environment + 1] = one end
	local function runner_of(program)
		--: is(program, commands.Program)
		--: returns(running.Runner)
		return running.new({ event_loop = tools, program = program, working_directory = options.place, environment = environment, is_busy_message = function(said)
			return generations.is_lock_error(said) or said:find("Could not acquire lock", 1, true) ~= nil
		end })
	end
	local runner, of_nix_env = runner_of(options.nix), runner_of(options.nix_env)

	local function switcher(system, action)
		--: is(system, String)
		--: is(action, String)
		--: returns(Optional(running.Runner), Optional(words.Call), Optional(String))
		local program, why = options.open(system .. "/bin/switch-to-configuration")
		if not program then return nil, nil, why end
		return runner_of(program), words.create_call("switch-to-configuration", { action }, {}), nil
	end

	-- set: what makes nix-env take this system for the next start
	local function plan_to(steps, system, set, fail, next_)
		--: is(steps, results.OperationSequence)
		--: is(system, String)
		--: is(set, List(nix_env_made.OfNixEnv))
		--: is(fail, Function({ results.ErrorResult }, {}))
		--: is(next_, Function({ plans.ChangePlan }, {}))
		--: returns()
		local current, kept = options.find_real_path(options.current), options.find_real_path(profile)
		if not current then return fail(results.failed("this isn't NixOS: there is no " .. options.current)) end
		local changes = {} --: is(changes, List(plans.PlannedChange))
		local function finish()
			next_({ changes = changes, irreversible_losses = {}, unknown_effects = {}, download_size_bytes = nil, apply_changes = plans.create_single_use_apply(tools, function(told)
				--: is(told, results.ResultCallback(results.NoValue))
				return running.queued(runner, function(own_steps, tell)
					if options.find_real_path(options.current) ~= current or options.find_real_path(profile) ~= kept then return tell(results.failed("the system has changed since this was planned")) end
					if #changes == 0 then return tell(results.success_without_value) end
					local call = { nix_env.raw("--profile"), nix_env.raw(profile) } --: is(call, List(nix_env_made.OfNixEnv))
					for _, one in ipairs(set) do call[#call + 1] = one end
					local own, switch, why = switcher(system, "switch")
					if not own or not switch then return tell(results.failed(why or "it can't be switched to")) end
					running.run(of_nix_env, own_steps, nix_env.call(call), tell, function()
						whole_run.run(own, own_steps, switch, { has_side_effects = true, network = true }, tell, function(whole)
							if whole.code == 0 then return tell(results.success_without_value) end
							tell(results.failed("it was switched, but not all went well: " .. whole_run.plain(whole.stderr_text .. whole.output)))
						end)
					end)
				end, told)
			end) })
		end
		if system == current then
			if system ~= kept then changes[1] = { discriminator = "changes", label = "what the computer starts with", previous_value = kept, new_value = system, requires_restart = true } end
			return finish()
		end
		running.run_read_only(runner, steps, made.store_diff_closures.call({ made.store_diff_closures.text(current), made.store_diff_closures.text(system) }), fail, function(output)
			for line in whole_run.plain(output):gmatch("[^\n]+") do
				local name, rest = line:match("^(%S+): (.*)$")
				if name and rest then
					local from, to = rest:match("^(.-) → ([^,]*)")
					-- Without versions there is only how much bigger it is.
					local kind = from == "∅" and "adds" or to == "∅" and "removes" or "changes" --: is(kind, plans.ChangeAction)
					changes[#changes + 1] = { discriminator = kind, label = name, previous_value = from ~= "∅" and from or nil, new_value = to ~= "∅" and to or nil, requires_restart = false }
				end
			end
			for _, one in ipairs(AT_START) do
				local file, name = one[1] or "", one[2] or ""
				local before, after = options.find_real_path(options.booted .. "/" .. file), options.find_real_path(system .. "/" .. file)
				if before ~= after then changes[#changes + 1] = { discriminator = "changes", label = name, previous_value = before, new_value = after, requires_restart = true } end
			end
			local own, call, why = switcher(system, "dry-activate")
			if not own or not call then return fail(results.failed(why or "it can't be asked what it would do")) end
			whole_run.expect(own, steps, call, { has_side_effects = false }, fail, function(whole)
				-- "would restart the following units: a.service, b.service"
				for line in (whole.stderr_text .. "\n" .. whole.output):gmatch("[^\n]+") do
					local verb, units = line:match("^would (%l+) the following units: (.*)$")
					local does = DOES[verb or ""]
					if does and units then for unit in units:gmatch("[^, ]+") do changes[#changes + 1] = { discriminator = "runs", label = does .. " " .. unit, previous_value = nil, new_value = nil, requires_restart = false } end end
				end
				-- Settings that no service has can differ alone.
				if #changes == 0 then changes[1] = { discriminator = "changes", label = "the system", previous_value = current, new_value = system, requires_restart = false } end
				finish()
			end)
		end)
	end

	local all = { plan = function(told)
		--: is(told, results.ResultCallback(plans.ChangePlan))
		return running.queued(runner, function(steps, told_)
			local build = made.build
			running.ask(runner, steps, build.call({ build.no_link(), build.print_out_paths(), build.text(options.installable) }), { has_side_effects = false, network = true }, told_, function(output)
				local system = output:match("^(/[^\n]+)\n*$")
				if type(system) ~= "string" then return told_(results.failed(options.installable .. " isn't one system")) end
				plan_to(steps, system, { nix_env.set(system) }, told_, function(plan) told_(results.success(plan)) end)
			end)
		end, told)
	end, list_earlier = function(told)
		--: is(told, results.ResultCallback(List(plans.RestorableState)))
		return running.queued(runner, function(steps, told_)
			generations.list_generations(of_nix_env, profile, steps, told_, function(found)
				local list = {} --: is(list, List(plans.RestorableState))
				for i, one in ipairs(found) do
					list[i] = { name = ("%d"):format(one.number), made_at_unix_seconds = one.made_at_unix_seconds, is_current = one.is_current, plan_restore = function(told_plan)
						--: is(told_plan, results.ResultCallback(plans.ChangePlan))
						return running.queued(runner, function(own_steps, tell)
							local system = options.find_real_path(("%s-%d-link"):format(profile, one.number))
							if not system then return tell(results.failed(("number %d is no longer there"):format(one.number))) end
							plan_to(own_steps, system, { nix_env.switch_generation(one.number) }, tell, function(plan) tell(results.success(plan)) end)
						end, told_plan)
					end }
				end
				told_(results.success(list))
			end)
		end, told)
	end } --: is(all, declared.Declared)
	return all
end
