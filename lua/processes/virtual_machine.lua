-- virtual_machine(tools, conversation, own_process) -> a processes.running_program.RunningPrograms with one virtual machine of QEMU in it, or none once it has ended. conversation: of
-- processes.qmp. own_process: QEMU itself as a RunningProgram of this computer, which knows what processor it uses, or nil: QMP doesn't say that
--
-- A machine that is off but still there for whoever wants to look at it (-no-shutdown) is "ended". One that was set up and not begun yet is "paused". When the conversation is
-- lost and there is one at the same socket afterwards, nobody can say whether it's the same machine, so a RunningProgram from before is of no use then.
local json = require("web.json")
local qmp = require("processes.qmp")
local results = require("results")
local running = require("processes.running_program")
local schema = require("net.json_schema")

-- qapi/run-state.json, RunState. All others stand still.
local RUNS = { running = true, suspended = true, ["finish-migrate"] = true }
--: is(RUNS, Set(String))
local ENDED = { shutdown = true, ["guest-panicked"] = true, postmigrate = true }
--: is(ENDED, Set(String))

return function(tools, conversation, own_process)
	--: is(tools, results.EventLoop)
	--: is(conversation, qmp.Conversation)
	--: is(own_process, Optional(running.RunningProgram))
	local knowns = weak_map() --: is(knowns, Map(running.RunningProgram, Number))

	local function look(steps, fail, next_)
		--: is(steps, results.OperationSequence)
		--: is(fail, Function({ results.ErrorResult }, {}))
		--: is(next_, Function({ running.State }, {}))
		--: returns()
		conversation.ask(steps, "query-status", {}, false, fail, function(answer)
			local fields = schema.fields_from_json(answer)
			local status = schema.text_from_json(fields and fields.status) or ""
			next_(ENDED[status] and "ended" or RUNS[status] and "running" or "paused")
		end)
	end

	local function machine(name, number)
		--: is(name, String)
		--: is(number, Number)
		--: returns(running.RunningProgram)
		-- Only while it's surely the same one. An unreachable one has ended.
		local function same(steps, fail, next_)
			--: is(steps, results.OperationSequence)
			--: is(fail, Function({ results.ErrorResult }, {}))
			--: is(next_, Function({ running.State }, {}))
			--: returns()
			look(steps, function(trouble)
				--: is(trouble, results.ErrorResult)
				if trouble.discriminator == "not now" and trouble.error_message ~= "it doesn't answer" then return next_("ended") end
				fail(trouble)
			end, function(state)
				if conversation.number() ~= number then return fail(results.failed("the connection was lost, and this could be another machine by now")) end
				next_(state)
			end)
		end
		local function doing(command)
			--: is(command, String)
			--: returns(Function({ results.ResultCallback(results.NoValue) }, { results.Operation }))
			return function(told)
				--: is(told, results.ResultCallback(results.NoValue))
				local steps = results.create_operation_sequence()
				same(steps, told, function(state)
					if state == "ended" then return told(results.failed("it has ended")) end
					conversation.ask(steps, command, {}, true, told, function() told(results.success_without_value) end)
				end)
				return steps.operation
			end
		end
		local function ending(command, told)
			--: is(command, String)
			--: is(told, results.ResultCallback(results.NoValue))
			--: returns(results.Operation)
			local steps, is_over, was_asked = results.create_operation_sequence(), false, false
			local stop_following = function() end
			local function tell(result)
				--: is(result, results.Result(results.NoValue))
				--: returns()
				if is_over then return end
				is_over = true
				stop_following()
				told(result)
			end
			stop_following = conversation.follow(function(event) if event == "SHUTDOWN" and was_asked then tell(results.success_without_value) end end, function()
				-- When it ends, so does the conversation.
				if was_asked then tell(results.success_without_value) end
			end)
			same(steps, tell, function(state)
				if state == "ended" then return tell(results.success_without_value) end
				local function ask()
					was_asked = true
					conversation.ask(steps, command, {}, true, tell, function() end)
				end
				if state == "paused" and command ~= "quit" then conversation.ask(steps, "cont", {}, true, tell, ask) else ask() end
			end)
			return { cancel = function()
				if is_over then return end
				steps.operation.cancel()
				tell(was_asked and { discriminator = "unclear", error_message = "it was asked to end, and may still do so" } or { discriminator = "stopped" })
			end }
		end

		local program = { name = name, command = own_process and own_process.command, started_at_unix_seconds = own_process and own_process.started_at_unix_seconds, find_state = function(told)
			local steps = results.create_operation_sequence()
			same(steps, told, function(state) told(results.success(state)) end)
			return steps.operation
		end, measure = function(told)
			if own_process then return own_process.measure(told) end
			local steps = results.create_operation_sequence()
			same(steps, told, function(state)
				if state == "ended" then return told(results.failed("it has ended")) end
				conversation.ask(steps, "query-memory-size-summary", {}, false, told, function(memory)
					conversation.ask(steps, "query-blockstats", {}, false, told, function(disks)
						local sizes, read, written = schema.fields_from_json(memory), 0, 0
						for _, one in ipairs(schema.items_from_json(disks) or {}) do
							local disk = schema.fields_from_json(one)
							local stats = schema.fields_from_json(disk and disk.stats)
							read, written = read + (schema.number_from_json(stats and stats.rd_bytes) or 0), written + (schema.number_from_json(stats and stats.wr_bytes) or 0)
						end
						-- What it was given: how much of that it has touched, only its process knows.
						local bytes = (schema.number_from_json(sizes and sizes["base-memory"]) or 0) + (schema.number_from_json(sizes and sizes["plugged-memory"]) or 0)
						local use = { processor_seconds = nil, memory_bytes = bytes, read_bytes = read, written_bytes = written } --: is(use, running.Use)
						told(results.success(use))
					end)
				end)
			end)
			return steps.operation
		end, pausing = { pause = doing("stop"), go_on = doing("cont") }, ask_to_end = function(told) return ending("system_powerdown", told) end,
			end_now = function(told) return ending("quit", told) end, is_same_as = function(other) return knowns[other] == number end }
		--: is(program, running.RunningProgram)
		knowns[program] = number
		return program
	end

	return { list = function(told)
		--: is(told, results.ResultCallback(List(running.RunningProgram)))
		local steps = results.create_operation_sequence()
		look(steps, function(trouble)
			-- Nobody listens there: it has ended, or was never begun.
			if trouble.discriminator == "not now" and trouble.error_message ~= "it doesn't answer" then return told(results.success({})) end
			told(trouble)
		end, function(state)
			if state == "ended" then return told(results.success({})) end
			conversation.ask(steps, "query-name", {}, false, told, function(answer)
				local fields = schema.fields_from_json(answer)
				told(results.success({ machine(schema.text_from_json(fields and fields.name) or "virtual machine", conversation.number()) }))
			end)
		end)
		return steps.operation
	end }
end
