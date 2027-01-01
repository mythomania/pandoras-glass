-- ansible({ tools, program, place, environment, folder, playbook, inventory, connection }) -> a declarative_configuration.declared.Declared: what a playbook says about some computers.
--   program: ansible-playbook, as linux.commands opens it. place: the directory that it's run in. environment: what it needs, such as "HOME=..." and "PATH=..."
--   folder: the path of one that only this user can read, for all that Ansible keeps for itself. By itself it would take the home of the account, whatever HOME says
--   playbook: its path below place. inventory: a file with the computers, or their names with a comma after each: "localhost,". connection: such as "local"; nil for what the inventory says
--
-- What is run on this computer, which is all with a "local" connection, finds its files in the folder as well. On others they are below the home of the account that it logs in to, as always. Which it is, is known from
-- `connection`, from the inventory and for "localhost", but not if a play says `connection: local` itself: `connection` has to be "local" for such a playbook, or Ansible writes to ~/.ansible after all.
-- The variables ansible_remote_tmp and ansible_async_dir of an inventory don't count therefore.
--
-- The plan is what `--check` tells. Modules that can't say beforehand what they would do, such as commands, are in unknowns, and what later tasks make of the results of those is missing. Before a plan is carried
-- out it's made again, and if it's another one, nothing is done. Nothing is kept of how it was, so there is no list_earlier.
local ansible = require("commands.made.ansible-playbook").itself
local ansible_made = require("commands.made.ansible-playbook")
local commands = require("commands.process_runner")
local declared = require("declarative_configuration.declared")
local json = require("web.json")
local places = require("commands.path_capabilities")
local plans = require("change_plans.change_plan")
local results = require("results")
local running = require("repositories.command_queue")
local schema = require("net.json_schema")
local whole_run = require("programs.run_to_completion")

--: Options = { tools = results.EventLoop, program = commands.Program, place = places.PathCapability, environment = List(String), folder = String, playbook = String, inventory = String, connection = Optional(String) }
--: Found = { changes = List(plans.PlannedChange), losses = List(plans.IrreversibleLoss), unknowns = List(String), problems = List(String), printed = String }

local NONE = {} --: is(NONE, schema.Fields)
local function fields_of(value)
	--: is(value, Optional(json.Json))
	--: returns(schema.Fields)
	return schema.fields_from_json(value) or NONE
end

-- One side of a diff: a text, or what a file is like.
local function side(value)
	--: is(value, Optional(json.Json))
	--: returns(Optional(String))
	if value == nil or type(value) == "table" and value.discriminator == "null" then return nil end
	if type(value) == "string" then return value ~= "" and value or nil end
	return json.serialize(value)
end

return function(options)
	--: is(options, Options)
	local tools, folder = options.tools, options.folder
	local environment = { "ANSIBLE_STDOUT_CALLBACK=json", "ANSIBLE_RETRY_FILES_ENABLED=false", "ANSIBLE_NOCOLOR=1", "ANSIBLE_HOME=" .. folder, "ANSIBLE_LOCAL_TEMP=" .. folder .. "/local" } --: is(environment, List(String))
	for _, one in ipairs(options.environment) do environment[#environment + 1] = one end
	local runner = running.new({ event_loop = tools, program = options.program, working_directory = options.place, environment = environment, is_busy_message = function() return false end })
	-- Variables, as only they can differ from computer to computer. The names and places are those of Ansible's shell plugin "sh".
	local function here_or(name, elsewhere)
		--: is(name, String)
		--: is(elsewhere, String)
		--: returns(String)
		local function quoted(text)
			--: is(text, String)
			--: returns(String)
			return "'" .. text:gsub("[\\']", "\\%0") .. "'"
		end
		return ("{{ %s if ansible_connection | default(%s) == 'local' else %s }}"):format(quoted(folder .. "/" .. name), quoted(options.connection or "ssh"), quoted(elsewhere))
	end
	local own_places = { discriminator = "object", fields = { ansible_remote_tmp = here_or("remote", "~/.ansible/tmp"), ansible_async_dir = here_or("async", "~/.ansible_async") } } --: is(own_places, json.Json)
	local general = { ansible.extra_vars(json.serialize(own_places)), ansible.diff(), ansible.inventory_file(options.inventory) } --: is(general, List(ansible_made.OfAnsiblePlaybook))
	if options.connection then general[#general + 1] = ansible.connection(options.connection) end

	local function add_one(found, where, result)
		--: is(found, Found)
		--: is(where, String)
		--: is(result, schema.Fields)
		--: returns()
		local message = schema.text_from_json(result.msg) or ""
		-- What modules say in check mode: "Command would have run if not in check mode", "remote module (x) does not support check mode"
		if result.skipped == true then
			if message:find("check mode", 1, true) then found.unknowns[#found.unknowns + 1] = where .. ": " .. message end
			return
		end
		if result.failed == true or result.unreachable == true then
			-- With no_log there is only a note about that.
			found.problems[#found.problems + 1] = where .. ": " .. (message ~= "" and message or "it failed")
			return
		end
		if result.changed ~= true then return end
		local list = schema.items_from_json(result.diff) or {}
		if schema.fields_from_json(result.diff) and result.diff then list = { result.diff } end
		-- In check mode copies don't say where, but what is above a diff does.
		local first = fields_of(list[1])
		local header = schema.text_from_json(first.after_header) or schema.text_from_json(first.before_header)
		-- For an empty file it's Ansible's own one, with another name each time.
		if header and header:find("/ansible-local-", 1, true) then header = nil end
		local path = schema.text_from_json(result.path) or schema.text_from_json(result.dest) or header
		local what = path and where .. ": " .. path or where
		local before, after, is_gone, is_new = {}, {}, false, false
		--: is(before, List(String)); is(after, List(String))
		for _, one in ipairs(list) do
			local diff = fields_of(one)
			before[#before + 1] = side(diff.before)
			after[#after + 1] = side(diff.after) or schema.text_from_json(diff.prepared)
			is_gone = is_gone or schema.text_from_json(fields_of(diff.after).state) == "absent"
			is_new = is_new or schema.text_from_json(fields_of(diff.before).state) == "absent" or diff.before == "" and diff.after ~= nil and diff.after ~= ""
		end
		local kind = is_gone and "removes" or is_new and "adds" or "changes" --: is(kind, plans.ChangeAction)
		found.changes[#found.changes + 1] = { discriminator = kind, label = what, previous_value = not is_new and #before > 0 and table.concat(before, "\n") or nil, new_value = not is_gone and #after > 0 and table.concat(after, "\n") or nil, requires_restart = false }
		if is_gone then found.losses[#found.losses + 1] = { lost_item_description = what, reason = "it's deleted" } end
	end

	local function run(steps, is_check, fail, next_)
		--: is(steps, results.OperationSequence)
		--: is(is_check, Boolean)
		--: is(fail, Function({ results.ErrorResult }, {}))
		--: is(next_, Function({ Found }, {}))
		--: returns()
		local call = {} --: is(call, List(ansible_made.OfAnsiblePlaybook))
		for i, one in ipairs(general) do call[i] = one end
		if is_check then call[#call + 1] = ansible.check() end
		call[#call + 1] = ansible.text(options.playbook)
		whole_run.run(runner, steps, ansible.call(call), { has_side_effects = not is_check, network = true }, fail, function(whole)
			-- Warnings and other callbacks can print before it.
			local start = whole.output:find("{", 1, true)
			local top = schema.fields_from_json((json.parse(whole.output:sub(start or 1))))
			if not top or not start then
				local text = whole_run.plain(whole.stderr_text:find("%S") and whole.stderr_text or whole.output)
				return fail(results.failed(text ~= "" and text or ("ansible-playbook ended with %d"):format(whole.code)))
			end
			local found = { changes = {}, losses = {}, unknowns = {}, problems = {}, printed = "" } --: is(found, Found)
			for _, play in ipairs(schema.items_from_json(top.plays) or {}) do
				for _, task in ipairs(schema.items_from_json(fields_of(play).tasks) or {}) do
					local own = fields_of(task)
					local name, hosts = schema.text_from_json(fields_of(own.task).name) or "?", {}
					--: is(hosts, List(String))
					for host in pairs(fields_of(own.hosts)) do hosts[#hosts + 1] = host end
					table.sort(hosts)
					for _, host in ipairs(hosts) do
						local result = fields_of(fields_of(own.hosts)[host])
						local where, items = host .. ": " .. name, schema.items_from_json(result.results)
						-- Of a loop each has its own.
						if items then for _, one in ipairs(items) do add_one(found, where, fields_of(one)) end
						-- Its failure is followed by what is there for that.
						elseif not (result.failed == true and result.ignore_errors == true) then add_one(found, where, result) end
					end
				end
			end
			local printed = {} --: is(printed, List(String))
			for _, one in ipairs(found.changes) do printed[#printed + 1] = ("%s\1%s\1%s\1%s"):format(one.discriminator, one.label, one.previous_value or "", one.new_value or "") end
			for _, one in ipairs(found.unknowns) do printed[#printed + 1] = one end
			found.printed = table.concat(printed, "\2")
			if whole.code ~= 0 then
				local why = #found.problems > 0 and table.concat(found.problems, "\n") or whole_run.plain(whole.stderr_text)
				if not is_check then why = ("%s\n%d changes were made before that"):format(why, #found.changes) end
				return fail(results.failed(why))
			end
			next_(found)
		end)
	end

	local all = { list_earlier = nil, plan = function(told)
		--: is(told, results.ResultCallback(plans.ChangePlan))
		return running.queued(runner, function(steps, told_)
			run(steps, true, told_, function(found)
				local plan = { changes = found.changes, irreversible_losses = found.losses, unknown_effects = found.unknowns, download_size_bytes = nil, apply_changes = plans.create_single_use_apply(tools, function(told_end)
					--: is(told_end, results.ResultCallback(results.NoValue))
					return running.queued(runner, function(own_steps, tell)
						run(own_steps, true, tell, function(now)
							if now.printed ~= found.printed then return tell(results.failed("something else would be changed now than when this was planned")) end
							run(own_steps, false, tell, function() tell(results.success_without_value) end)
						end)
					end, told_end)
				end) } --: is(plan, plans.ChangePlan)
				told_(results.success(plan))
			end)
		end, told)
	end } --: is(all, declared.Declared)
	return all
end
