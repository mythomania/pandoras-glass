-- podman_containers({ tools, program, place, environment }) -> the processes.running_program.RunningPrograms that are containers of Podman: those of whoever runs program. program: podman, as
-- linux.commands opens it. place: where to run it. environment: what it needs besides, such as where its storage is
--
-- Asking waits as long as it takes, although podman itself would end a container after ten seconds. A container that is started again is another program, though podman calls it the same.
local commands = require("commands.process_runner")
local json = require("web.json")
local places = require("commands.path_capabilities")
local podman = require("commands.made.podman")
local results = require("results")
local running = require("processes.running_program")
local runs = require("repositories.command_queue")
local schema = require("net.json_schema")
local rfc3339 = require("services.rfc3339")

--: Options = { tools = results.EventLoop, program = commands.Program, place = places.PathCapability, environment = List(String) }
--: Known = { id = String, started = String }

local STATES = { running = "running", stopping = "running", paused = "paused" }
--: is(STATES, Map(String, running.State))
-- What it says in ContainerStats, whose numbers `stats` otherwise writes for people.
local USE = "{{.ContainerStats.CPUNano}} {{.ContainerStats.MemUsage}} {{.ContainerStats.BlockInput}} {{.ContainerStats.BlockOutput}}"
local HOW = "{{.State.Status}} {{json .State.StartedAt}}"

return function(options)
	--: is(options, Options)
	local tools = options.tools
	local knowns = weak_map() --: is(knowns, Map(running.RunningProgram, Known))
	local runner = runs.new({ event_loop = tools, program = options.program, working_directory = options.place, environment = options.environment, is_busy_message = function() return false end })

	local function container(id, name, command, started)
		--: is(id, String)
		--: is(name, String)
		--: is(command, Optional(String))
		--: is(started, String)
		--: returns(running.RunningProgram)
		local function look(steps, fail, next_)
			--: is(steps, results.OperationSequence)
			--: is(fail, Function({ results.ErrorResult }, {}))
			--: is(next_, Function({ running.State }, {}))
			--: returns()
			runs.run_read_only(runner, steps, podman.inspect.call({ podman.inspect.type("container"), podman.inspect.format(HOW), podman.inspect.text(id) }), function(trouble)
				--: is(trouble, results.ErrorResult)
				-- One that was started with --rm is gone at its end.
				if trouble.discriminator == "failed" and trouble.error_message:lower():find("no such", 1, true) then return next_("ended") end
				fail(trouble)
			end, function(output)
				local status, since = output:match('^(%S+) "([^"]*)"')
				if not status or not since then return fail(results.failed("podman told something else than how it is")) end
				next_(since == started and STATES[status] or "ended")
			end)
		end
		-- wanted: how it has to be for that. In any other state there is nothing to do.
		local function changing(wanted, change)
			--: is(wanted, running.State)
			--: is(change, Function({ results.OperationSequence, results.ResultCallback(results.NoValue) }, {}))
			--: returns(Function({ results.ResultCallback(results.NoValue) }, { results.Operation }))
			return function(told)
				--: is(told, results.ResultCallback(results.NoValue))
				local steps = results.create_operation_sequence()
				look(steps, told, function(state)
					if state == "ended" then return told(results.failed("it has ended")) end
					if state ~= wanted then return told(results.success_without_value) end
					change(steps, told)
				end)
				return steps.operation
			end
		end
		local function ending(told, end_it)
			--: is(told, results.ResultCallback(results.NoValue))
			--: is(end_it, Function({ results.OperationSequence, Function({ results.ErrorResult }, {}), Function({ String }, {}) }, {}))
			--: returns(results.Operation)
			local steps, was_asked = results.create_operation_sequence(), false
			look(steps, told, function(state)
				if state == "ended" then return told(results.success_without_value) end
				local function ask()
					was_asked = true
					end_it(steps, function(trouble)
						-- podman was told to stop waiting, and says that in its own way.
						if steps.is_canceled() then return told({ discriminator = "unclear", error_message = "it was asked to end, and may still do so" }) end
						told(trouble)
					end, function() told(results.success_without_value) end)
				end
				if state == "paused" then runs.run(runner, steps, podman.unpause.call({ podman.unpause.text(id) }), told, ask) else ask() end
			end)
			return steps.operation
		end

		local program = { name = name, command = command, started_at_unix_seconds = rfc3339.unix_seconds_from_timestamp(started), find_state = function(told)
			local steps = results.create_operation_sequence()
			look(steps, told, function(state) told(results.success(state)) end)
			return steps.operation
		end, measure = function(told)
			local steps = results.create_operation_sequence()
			look(steps, told, function(state)
				if state == "ended" then return told(results.failed("it has ended")) end
				runs.run_read_only(runner, steps, podman.stats.call({ podman.stats.no_stream(), podman.stats.format(USE), podman.stats.text(id) }), told, function(output)
					local nanoseconds, memory, read, written = output:match("^(%d+) (%d+) (%d+) (%d+)")
					if not nanoseconds then return told(results.failed("podman told something else than what it uses")) end
					local use = { processor_seconds = (tonumber(nanoseconds) or 0) / 1e9, memory_bytes = tonumber(memory) or 0, read_bytes = tonumber(read), written_bytes = tonumber(written) }
					--: is(use, running.Use)
					told(results.success(use))
				end)
			end)
			return steps.operation
		end, pausing = { pause = changing("running", function(steps, told) runs.run(runner, steps, podman.pause.call({ podman.pause.text(id) }), told, function() told(results.success_without_value) end) end),
			go_on = changing("paused", function(steps, told) runs.run(runner, steps, podman.unpause.call({ podman.unpause.text(id) }), told, function() told(results.success_without_value) end) end) },
		ask_to_end = function(told)
			return ending(told, function(steps, fail, next_) runs.run(runner, steps, podman.stop.call({ podman.stop.time(-1), podman.stop.text(id) }), fail, next_) end)
		end, end_now = function(told)
			return ending(told, function(steps, fail, next_) runs.run(runner, steps, podman.stop.call({ podman.stop.time(0), podman.stop.text(id) }), fail, next_) end)
		end, is_same_as = function(other)
			local theirs = knowns[other]
			return theirs ~= nil and theirs.id == id and theirs.started == started
		end }
		--: is(program, running.RunningProgram)
		knowns[program] = { id = id, started = started }
		return program
	end

	return { list = function(told)
		--: is(told, results.ResultCallback(List(running.RunningProgram)))
		local steps, all, found = results.create_operation_sequence(), {}, {}
		--: is(all, List(running.RunningProgram)); is(found, List(json.Json))
		local function next_one()
			--: returns()
			local fields = schema.fields_from_json(table.remove(found, 1))
			if not fields then return told(results.success(all)) end
			local id, names, words = schema.text_from_json(fields.Id), schema.items_from_json(fields.Names), {}
			--: is(words, List(String))
			for _, one in ipairs(schema.items_from_json(fields.Command) or {}) do words[#words + 1] = schema.text_from_json(one) or "" end
			if not id or not STATES[schema.text_from_json(fields.State) or ""] then return next_one() end
			-- `ps` writes when it began in whole seconds.
			runs.run_read_only(runner, steps, podman.inspect.call({ podman.inspect.type("container"), podman.inspect.format(HOW), podman.inspect.text(id) }), function(trouble)
				if trouble.discriminator ~= "failed" then return told(trouble) end
				next_one()
			end, function(output)
				local started = output:match('"([^"]*)"')
				if started then all[#all + 1] = container(id, schema.text_from_json(names and names[1]) or id:sub(1, 12), #words > 0 and table.concat(words, " ") or nil, started) end
				next_one()
			end)
		end
		runs.run_read_only(runner, steps, podman.ps.call({ podman.ps.all(), podman.ps.format("json") }), told, function(output)
			local items = schema.items_from_json((json.parse(output)))
			if not items then return told(results.failed("podman told something else than its containers")) end
			for i, one in ipairs(items) do found[i] = one end
			next_one()
		end)
		return steps.operation
	end }
end
