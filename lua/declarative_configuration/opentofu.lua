-- opentofu({ tools, program, place, environment, make_memory_file }) -> a declarative_configuration.declared.Declared: what the .tf files in a place say, with OpenTofu, or with Terraform.
--   program: tofu, as linux.commands opens it. place: the directory with the files. environment: what it needs, such as "HOME=..." and what its providers want to know
--   make_memory_file: of declarative_configuration.memory_file
--
-- A plan of OpenTofu's says all that the state says, passwords as well. It's kept in memory only, and goes once it was carried out, whether that went well or not or was stopped, when it's given up, when the next
-- one is made, and when this program ends, also if it's killed. Where that isn't possible, nothing is planned. The state itself is where the .tf files say, in terraform.tfstate beside them if they say nothing.
-- `tofu init` isn't run here, as it fetches programs: where it's missing, the plan fails and says so. A new plan takes the place of the one before, whose carry_out fails from then on. What provisioners do isn't told.
-- Values that are marked as sensitive, and others that are the same, are only told as "(sensitive)". There is no list_earlier: a state that was isn't a state that can be made real again.
local commands = require("commands.process_runner")
local declared = require("declarative_configuration.declared")
local memory_file = require("declarative_configuration.memory_file")
local json = require("web.json")
local made = require("commands.made.tofu")
local places = require("commands.path_capabilities")
local plans = require("change_plans.change_plan")
local results = require("results")
local running = require("repositories.command_queue")
local schema = require("net.json_schema")

--: Options = { tools = results.EventLoop, program = commands.Program, place = places.PathCapability, environment = List(String), make_memory_file = Function({ String }, { Optional(memory_file.MemoryFile), Optional(String) }) }

local NONE = {} --: is(NONE, schema.Fields)
local function fields_of(value)
	--: is(value, Optional(json.Json))
	--: returns(schema.Fields)
	return schema.fields_from_json(value) or NONE
end

local function is_nothing(value)
	--: is(value, Optional(json.Json))
	--: returns(Boolean)
	return value == nil or type(value) == "table" and value.discriminator == "null"
end

-- Whether something in it is marked: true, or an object or list with a true in it.
local function is_marked(value)
	--: is(value, Optional(json.Json))
	--: returns(Boolean)
	if value == true then return true end
	for _, one in pairs(fields_of(value)) do if is_marked(one) then return true end end
	for _, one in ipairs(schema.items_from_json(value) or {}) do if is_marked(one) then return true end end
	return false
end

local function written(value, sensitive, unknown)
	--: is(value, Optional(json.Json))
	--: is(sensitive, Optional(json.Json))
	--: is(unknown, Optional(json.Json))
	--: returns(Optional(String))
	if is_marked(sensitive) then return "(sensitive)" end
	if is_marked(unknown) then return "(known afterwards)" end
	if value == nil or is_nothing(value) then return nil end
	return json.serialize(value)
end

-- The attributes that aren't the same, one in each line: before and after. nil where there is none.
local function differences(change)
	--: is(change, schema.Fields)
	--: returns(Optional(String), Optional(String))
	local before, after, unknown = schema.fields_from_json(change.before), schema.fields_from_json(change.after), fields_of(change.after_unknown)
	local hidden_before, hidden_after = change.before_sensitive, change.after_sensitive
	if not before and not after then
		-- An output has one value.
		return written(change.before, hidden_before, nil), written(change.after, hidden_after, change.after_unknown)
	end
	-- Providers copy what they are given into other attributes, which aren't marked.
	local is_secret = {} --: is(is_secret, Set(String))
	for name, value in pairs(before or NONE) do if hidden_before == true or is_marked(fields_of(hidden_before)[name]) then is_secret[json.serialize(value)] = true end end
	for name, value in pairs(after or NONE) do if hidden_after == true or is_marked(fields_of(hidden_after)[name]) then is_secret[json.serialize(value)] = true end end
	local function is_hidden(value, marks, name)
		--: is(value, Optional(json.Json))
		--: is(marks, Optional(json.Json))
		--: is(name, String)
		--: returns(Boolean)
		return marks == true or is_marked(fields_of(marks)[name]) or value ~= nil and not is_nothing(value) and is_secret[json.serialize(value)] == true
	end
	local names, from, to = {}, {}, {}
	--: is(names, Set(String)); is(from, List(String)); is(to, List(String))
	for _, all in ipairs({ before or NONE, after or NONE, unknown }) do for name in pairs(all) do names[name] = true end end
	local sorted = {} --: is(sorted, List(String))
	for name in pairs(names) do sorted[#sorted + 1] = name end
	table.sort(sorted)
	for _, name in ipairs(sorted) do
		local old, new = (before or NONE)[name], (after or NONE)[name]
		local is_same = not is_marked(unknown[name]) and (is_nothing(old) and is_nothing(new) or old ~= nil and new ~= nil and json.serialize(old) == json.serialize(new))
		if not is_same then
			local old_text, new_text = written(old, is_hidden(old, hidden_before, name), nil), written(new, is_hidden(new, hidden_after, name), unknown[name])
			if old_text then from[#from + 1] = name .. " = " .. old_text end
			if new_text then to[#to + 1] = name .. " = " .. new_text end
		end
	end
	return before and table.concat(from, "\n") or nil, after and table.concat(to, "\n") or nil
end

return function(options)
	--: is(options, Options)
	local tools, tofu = options.tools, made
	local environment = { "CHECKPOINT_DISABLE=1" } --: is(environment, List(String))
	for _, one in ipairs(options.environment) do environment[#environment + 1] = one end
	local runner = running.new({ event_loop = tools, program = options.program, working_directory = options.place, environment = environment,
		is_busy_message = function(said) return said:find("Error acquiring the state lock", 1, true) ~= nil end })

	-- The one plan that there is.
	local kept = nil --: is(kept, Optional(memory_file.MemoryFile))
	local function forget(file)
		--: is(file, memory_file.MemoryFile)
		--: returns()
		file.close()
		if kept == file then kept = nil end
	end

	local all = { list_earlier = nil, plan = function(told)
		--: is(told, results.ResultCallback(plans.ChangePlan))
		return running.queued(runner, function(steps, told_plan)
			if kept then forget(kept) end
			local made_file, trouble = options.make_memory_file("plan")
			if not made_file then return told_plan(results.failed("a plan contains secrets, and can't be kept in memory here: " .. (trouble or "unknown error"))) end
			local file = made_file
			kept = file
			local function told_(result)
				--: is(result, results.Result(plans.ChangePlan))
				--: returns()
				if result.discriminator == "done" then return told_plan(result) end
				forget(file)
				told_plan(result)
			end
			running.ask(runner, steps, tofu.plan.call({ tofu.plan.input("false"), tofu.plan.no_color(), tofu.plan.raw("-out=" .. file.path) }), { has_side_effects = false, network = true }, told_, function()
				running.run_read_only(runner, steps, tofu.show.call({ tofu.show.json(), tofu.show.no_color(), tofu.show.text(file.path) }), told_, function(shown)
					local value, why = json.parse(shown)
					local top = schema.fields_from_json(value)
					if not top then return told_(results.failed(why or "the plan can't be read")) end
					local changes, losses, unknowns = {}, {}, {}
					--: is(changes, List(plans.PlannedChange)); is(losses, List(plans.IrreversibleLoss)); is(unknowns, List(String))
					local function add(what, change, is_resource)
						--: is(what, String)
						--: is(change, schema.Fields)
						--: is(is_resource, Boolean)
						--: returns()
						local does = {} --: is(does, Set(String))
						for _, one in ipairs(schema.items_from_json(change.actions) or {}) do does[schema.text_from_json(one) or ""] = true end
						if does["no-op"] then return end
						if does.read then
							unknowns[#unknowns + 1] = what .. " is only read while it's carried out"
							return
						end
						local from, to = differences(change)
						local kind = "changes" --: is(kind, plans.ChangeAction)
						if does.create and does.delete then kind = "replaces" elseif does.create then kind = "adds" elseif does.delete then kind = "removes" end
						if does.forget then to = "no longer looked after" end
						changes[#changes + 1] = { discriminator = kind, label = what, previous_value = from, new_value = to, requires_restart = false }
						if is_resource and does.delete then losses[#losses + 1] = { lost_item_description = what, reason = does.create and "it's deleted and created again" or "it's deleted" } end
					end
					for _, one in ipairs(schema.items_from_json(top.resource_changes) or {}) do
						local fields = fields_of(one)
						add(schema.text_from_json(fields.address) or "?", fields_of(fields.change), true)
					end
					local outputs = {} --: is(outputs, List(String))
					for output in pairs(fields_of(top.output_changes)) do outputs[#outputs + 1] = output end
					table.sort(outputs)
					for _, output in ipairs(outputs) do add("output." .. output, fields_of(fields_of(top.output_changes)[output]), false) end
					local is_begun = false
					local plan = { changes = changes, irreversible_losses = losses, unknown_effects = unknowns, download_size_bytes = nil, discard = function(told_up)
						--: is(told_up, results.ResultCallback(results.NoValue))
						if not is_begun then forget(file) end
						return results.deliver_later(tools, told_up, results.success_without_value)
					end, apply_changes = plans.create_single_use_apply(tools, function(told_end)
						--: is(told_end, results.ResultCallback(results.NoValue))
						is_begun = true
						return running.queued(runner, function(own_steps, tell)
							if kept ~= file then return tell(results.failed("this plan was given up, or there is a newer one")) end
							-- It fails by itself if the state has changed since.
							running.run(runner, own_steps, tofu.apply.call({ tofu.apply.input("false"), tofu.apply.no_color(), tofu.apply.text(file.path) }), tell, function() tell(results.success_without_value) end)
						end, function(result)
							--: is(result, results.Result(results.NoValue))
							-- Also if it was stopped before its turn.
							forget(file)
							told_end(result)
						end)
					end) } --: is(plan, plans.ChangePlan)
					told_(results.success(plan))
				end)
			end)
		end, told)
	end } --: is(all, declared.Declared)
	return all
end
