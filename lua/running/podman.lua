-- podman_containers({ tools, program, place, environment }) -> the running.running_program.RunningPrograms that are containers of Podman: those of whoever runs program. program: podman, as
-- linux.commands opens it. place: where to run it. environment: what it needs besides, such as where its storage is
--
-- Asking waits as long as it takes, although podman itself would end a container after ten seconds. A container that is started again is another program, though podman calls it the same.
local commands = require("commands.running")
local json = require("web.json")
local places = require("commands.places")
local podman = require("commands.made.podman")
local results = require("results")
local running = require("running.running_program")
local runs = require("repositories.running")
local schema = require("net.schema")
local times = require("services.times")

--: Options = { tools = results.Tools, program = commands.Program, place = places.Place, environment = List(String) }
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
	local runner = runs.new({ tools = tools, program = options.program, place = options.place, environment = options.environment, is_busy = function() return false end })

	local function container(id, name, command, started)
		--: is(id, String)
		--: is(name, String)
		--: is(command, Optional(String))
		--: is(started, String)
		local function look(steps, fail, next_)
			--: is(steps, results.Steps)
			--: is(fail, Function({ results.Trouble }, {}))
			--: is(next_, Function({ running.State }, {}))
			runs.look(runner, steps, podman.inspect.call({ podman.inspect.type("container"), podman.inspect.format(HOW), podman.inspect.text(id) }), function(trouble)
				--: is(trouble, results.Trouble)
				-- One that was started with --rm is gone at its end.
				if trouble.is == "failed" and trouble.why:lower():find("no such", 1, true) then return next_("ended") end
				fail(trouble)
			end, function(output)
				local status, since = output:match('^(%S+) "([^"]*)"')
				if not status or not since then return fail(results.failed("podman told something else than how it is")) end
				next_(since == started and STATES[status] or "ended")
			end)
		end
		--: is_function(look, { results.Steps, Function({ results.Trouble }, {}), Function({ running.State }, {}) }, {})
		-- wanted: how it has to be for that. In any other state there is nothing to do.
		local function changing(wanted, change)
			--: is(wanted, running.State)
			--: is(change, Function({ results.Steps, results.Told(results.Nothing) }, {}))
			return function(told)
				--: is(told, results.Told(results.Nothing))
				local steps = results.steps()
				look(steps, told, function(state)
					if state == "ended" then return told(results.failed("it has ended")) end
					if state ~= wanted then return told(results.nothing) end
					change(steps, told)
				end)
				return steps.running
			end
		end
		--: is_function(changing, { running.State, Function({ results.Steps, results.Told(results.Nothing) }, {}) }, { Function({ results.Told(results.Nothing) }, { results.Running }) })
		local function ending(told, end_it)
			--: is(told, results.Told(results.Nothing))
			--: is(end_it, Function({ results.Steps, Function({ results.Trouble }, {}), Function({ String }, {}) }, {}))
			local steps, was_asked = results.steps(), false
			look(steps, told, function(state)
				if state == "ended" then return told(results.nothing) end
				local function ask()
					was_asked = true
					end_it(steps, function(trouble)
						-- podman was told to stop waiting, and says that in its own way.
						if steps.is_stopped() then return told({ is = "unclear", why = "it was asked to end, and may still do so" }) end
						told(trouble)
					end, function() told(results.nothing) end)
				end
				if state == "paused" then runs.run(runner, steps, podman.unpause.call({ podman.unpause.text(id) }), told, ask) else ask() end
			end)
			return steps.running
		end
		--: is_function(ending, { results.Told(results.Nothing), Function({ results.Steps, Function({ results.Trouble }, {}), Function({ String }, {}) }, {}) }, { results.Running })

		local program = { name = name, command = command, started_at_unix_seconds = times.seconds(started), find_state = function(told)
			local steps = results.steps()
			look(steps, told, function(state) told(results.done(state)) end)
			return steps.running
		end, measure = function(told)
			local steps = results.steps()
			look(steps, told, function(state)
				if state == "ended" then return told(results.failed("it has ended")) end
				runs.look(runner, steps, podman.stats.call({ podman.stats.no_stream(), podman.stats.format(USE), podman.stats.text(id) }), told, function(output)
					local nanoseconds, memory, read, written = output:match("^(%d+) (%d+) (%d+) (%d+)")
					if not nanoseconds then return told(results.failed("podman told something else than what it uses")) end
					local use = { processor_seconds = (tonumber(nanoseconds) or 0) / 1e9, memory_bytes = tonumber(memory) or 0, read_bytes = tonumber(read), written_bytes = tonumber(written) }
					--: is(use, running.Use)
					told(results.done(use))
				end)
			end)
			return steps.running
		end, pausing = { pause = changing("running", function(steps, told) runs.run(runner, steps, podman.pause.call({ podman.pause.text(id) }), told, function() told(results.nothing) end) end),
			go_on = changing("paused", function(steps, told) runs.run(runner, steps, podman.unpause.call({ podman.unpause.text(id) }), told, function() told(results.nothing) end) end) },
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
	--: is_function(container, { String, String, Optional(String), String }, { running.RunningProgram })

	return { list = function(told)
		--: is(told, results.Told(List(running.RunningProgram)))
		local steps, all, found = results.steps(), {}, {}
		--: is(all, List(running.RunningProgram)); is(found, List(json.Json))
		local function next_one()
			local fields = schema.fields(table.remove(found, 1))
			if not fields then return told(results.done(all)) end
			local id, names, words = schema.text(fields.Id), schema.items(fields.Names), {}
			--: is(words, List(String))
			for _, one in ipairs(schema.items(fields.Command) or {}) do words[#words + 1] = schema.text(one) or "" end
			if not id or not STATES[schema.text(fields.State) or ""] then return next_one() end
			-- `ps` writes when it began in whole seconds.
			runs.look(runner, steps, podman.inspect.call({ podman.inspect.type("container"), podman.inspect.format(HOW), podman.inspect.text(id) }), function(trouble)
				if trouble.is ~= "failed" then return told(trouble) end
				next_one()
			end, function(output)
				local started = output:match('"([^"]*)"')
				if started then all[#all + 1] = container(id, schema.text(names and names[1]) or id:sub(1, 12), #words > 0 and table.concat(words, " ") or nil, started) end
				next_one()
			end)
		end
		--: is_function(next_one, {}, {})
		runs.look(runner, steps, podman.ps.call({ podman.ps.all(), podman.ps.format("json") }), told, function(output)
			local items = schema.items((json.read(output)))
			if not items then return told(results.failed("podman told something else than its containers")) end
			for i, one in ipairs(items) do found[i] = one end
			next_one()
		end)
		return steps.running
	end }
end
