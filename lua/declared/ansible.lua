-- ansible({ tools, program, place, environment, playbook, inventory, connection }) -> a declared.declared.Declared: what a playbook says about some computers.
--   program: ansible-playbook, as linux.commands opens it. place: the directory that it's run in. environment: what it needs, such as "HOME=..." and "PATH=..."
--     Its modules are put below ~/.ansible/tmp of the account that it logs in as, whatever HOME says; ANSIBLE_REMOTE_TMP is another place for them
--   playbook: its path below place. inventory: a file with the computers, or their names with a comma after each: "localhost,". connection: such as "local"; nil for what the inventory says
--
-- The plan is what `--check` tells. Modules that can't say beforehand what they would do, such as commands, are in unknowns, and what later tasks make of the results of those is missing. Before a plan is carried
-- out it's made again, and if it's another one, nothing is done. Nothing is kept of how it was, so there is no list_earlier.
local ansible = require("commands.made.ansible-playbook").itself
local ansible_made = require("commands.made.ansible-playbook")
local commands = require("linux.commands")
local declared = require("declared.declared")
local json = require("web.json")
local places = require("commands.places")
local plans = require("plans.plan")
local results = require("results")
local running = require("repositories.running")
local schema = require("net.schema")
local whole_run = require("programs.whole_run")

--: Options = { tools = results.Tools, program = commands.Program, place = places.Place, environment = List(String), playbook = String, inventory = String, connection = Optional(String) }
--: Found = { changes = List(plans.Change), losses = List(plans.Lost), unknowns = List(String), problems = List(String), printed = String }

local NONE = {} --: is(NONE, schema.Fields)
local function fields_of(value)
	--: is(value, Optional(json.Json))
	return schema.fields(value) or NONE
end
--: is_function(fields_of, { Optional(json.Json) }, { schema.Fields })

-- One side of a diff: a text, or what a file is like.
local function side(value)
	--: is(value, Optional(json.Json))
	if value == nil or type(value) == "table" and value.is == "null" then return nil end
	if type(value) == "string" then return value ~= "" and value or nil end
	return json.write(value)
end
--: is_function(side, { Optional(json.Json) }, { Optional(String) })

return function(options)
	--: is(options, Options)
	local tools = options.tools
	local environment = { "ANSIBLE_STDOUT_CALLBACK=json", "ANSIBLE_RETRY_FILES_ENABLED=false", "ANSIBLE_NOCOLOR=1" } --: is(environment, List(String))
	for _, one in ipairs(options.environment) do environment[#environment + 1] = one end
	local runner = running.new({ tools = tools, program = options.program, place = options.place, environment = environment, is_busy = function() return false end })
	local general = { ansible.diff(), ansible.inventory_file(options.inventory) } --: is(general, List(ansible_made.OfAnsiblePlaybook))
	if options.connection then general[#general + 1] = ansible.connection(options.connection) end

	local function add_one(found, where, result)
		--: is(found, Found)
		--: is(where, String)
		--: is(result, schema.Fields)
		local message = schema.text(result.msg) or ""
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
		local list = schema.items(result.diff) or {}
		if schema.fields(result.diff) and result.diff then list = { result.diff } end
		-- In check mode copies don't say where, but what is above a diff does.
		local first = fields_of(list[1])
		local header = schema.text(first.after_header) or schema.text(first.before_header)
		-- For an empty file it's Ansible's own one, with another name each time.
		if header and header:find("/ansible-local-", 1, true) then header = nil end
		local path = schema.text(result.path) or schema.text(result.dest) or header
		local what = path and where .. ": " .. path or where
		local before, after, is_gone, is_new = {}, {}, false, false
		--: is(before, List(String)); is(after, List(String))
		for _, one in ipairs(list) do
			local diff = fields_of(one)
			before[#before + 1] = side(diff.before)
			after[#after + 1] = side(diff.after) or schema.text(diff.prepared)
			is_gone = is_gone or schema.text(fields_of(diff.after).state) == "absent"
			is_new = is_new or schema.text(fields_of(diff.before).state) == "absent" or diff.before == "" and diff.after ~= nil and diff.after ~= ""
		end
		local kind = is_gone and "removes" or is_new and "adds" or "changes" --: is(kind, plans.ChangeKind)
		found.changes[#found.changes + 1] = { is = kind, what = what, from = not is_new and #before > 0 and table.concat(before, "\n") or nil, to = not is_gone and #after > 0 and table.concat(after, "\n") or nil, waits_for_restart = false }
		if is_gone then found.losses[#found.losses + 1] = { what = what, why = "it's deleted" } end
	end
	--: is_function(add_one, { Found, String, schema.Fields }, {})

	local function run(steps, is_check, fail, next_)
		--: is(steps, results.Steps)
		--: is(is_check, Boolean)
		--: is(fail, Function({ results.Trouble }, {}))
		--: is(next_, Function({ Found }, {}))
		local call = {} --: is(call, List(ansible_made.OfAnsiblePlaybook))
		for i, one in ipairs(general) do call[i] = one end
		if is_check then call[#call + 1] = ansible.check() end
		call[#call + 1] = ansible.text(options.playbook)
		whole_run.run(runner, steps, ansible.call(call), { is_change = not is_check, network = true }, fail, function(whole)
			-- Warnings and other callbacks can print before it.
			local start = whole.output:find("{", 1, true)
			local top = schema.fields((json.read(whole.output:sub(start or 1))))
			if not top or not start then
				local text = whole_run.plain(whole.said:find("%S") and whole.said or whole.output)
				return fail(results.failed(text ~= "" and text or ("ansible-playbook ended with %d"):format(whole.code)))
			end
			local found = { changes = {}, losses = {}, unknowns = {}, problems = {}, printed = "" } --: is(found, Found)
			for _, play in ipairs(schema.items(top.plays) or {}) do
				for _, task in ipairs(schema.items(fields_of(play).tasks) or {}) do
					local own = fields_of(task)
					local name, hosts = schema.text(fields_of(own.task).name) or "?", {}
					--: is(hosts, List(String))
					for host in pairs(fields_of(own.hosts)) do hosts[#hosts + 1] = host end
					table.sort(hosts)
					for _, host in ipairs(hosts) do
						local result = fields_of(fields_of(own.hosts)[host])
						local where, items = host .. ": " .. name, schema.items(result.results)
						-- Of a loop each has its own.
						if items then for _, one in ipairs(items) do add_one(found, where, fields_of(one)) end
						-- Its failure is followed by what is there for that.
						elseif not (result.failed == true and result.ignore_errors == true) then add_one(found, where, result) end
					end
				end
			end
			local printed = {} --: is(printed, List(String))
			for _, one in ipairs(found.changes) do printed[#printed + 1] = ("%s\1%s\1%s\1%s"):format(one.is, one.what, one.from or "", one.to or "") end
			for _, one in ipairs(found.unknowns) do printed[#printed + 1] = one end
			found.printed = table.concat(printed, "\2")
			if whole.code ~= 0 then
				local why = #found.problems > 0 and table.concat(found.problems, "\n") or whole_run.plain(whole.said)
				if not is_check then why = ("%s\n%d changes were made before that"):format(why, #found.changes) end
				return fail(results.failed(why))
			end
			next_(found)
		end)
	end
	--: is_function(run, { results.Steps, Boolean, Function({ results.Trouble }, {}), Function({ Found }, {}) }, {})

	local all = { list_earlier = nil, plan = function(told)
		--: is(told, results.Told(plans.Plan))
		return running.queued(runner, function(steps, told_)
			run(steps, true, told_, function(found)
				local plan = { changes = found.changes, losses = found.losses, unknowns = found.unknowns, download_bytes = nil, carry_out = plans.once(tools, function(told_end)
					--: is(told_end, results.Told(results.Nothing))
					return running.queued(runner, function(own_steps, tell)
						run(own_steps, true, tell, function(now)
							if now.printed ~= found.printed then return tell(results.failed("something else would be changed now than when this was planned")) end
							run(own_steps, false, tell, function() tell(results.nothing) end)
						end)
					end, told_end)
				end) } --: is(plan, plans.Plan)
				told_(results.done(plan))
			end)
		end, told)
	end } --: is(all, declared.Declared)
	return all
end
