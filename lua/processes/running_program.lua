-- What runs: programs, containers, virtual machines.
--
--   RunningPrograms:
--     list(told): what runs now, also what is paused
--   RunningProgram:
--     name: for people. command: what it was started with, nil if nobody knows. It can have private things in it. started_at_unix_seconds: nil if nobody knows
--     find_state(told): "ended" also if something else runs in its place by now: this is never about another one
--     measure(told): what it has used so far, and uses now
--     pausing: nil where it can't be paused. Paused is all that belongs to it, at any point, without it knowing: it uses no processor and its memory stays. Who talks to it
--       waits, and may give up. go_on(told): from the same point. Both are done if it's so already. Finishing what runs and starting nothing new is something else:
--       schedules.task has hold
--     ask_to_end(told): so that it can save things first; one that is paused goes on for that. done once it's gone. Some never go: stopping this only stops
--       waiting, which is unclear
--     end_now(told): without asking. What it had not saved is lost
--     is_same_as(other): whether both are the same one, as two lists have the same ones
--   Use: processor_seconds: of one processor, since it began: the difference of two is what it uses. nil if nobody knows. memory_bytes: now, without what others would have to
--     load anyway, as far as that can be told. read_bytes, written_bytes: from and to disks, nil if nobody knows
local results = require("results")

--: local Running = results.Operation
--: local Nothing = results.NoValue
--: State = OneOf("running", "paused", "ended")
--: Use = { processor_seconds = Optional(Number), memory_bytes = Number, read_bytes = Optional(Number), written_bytes = Optional(Number) }
local Pausing = {} --: is_interface(Pausing)
function Pausing.pause(on_pausing_pause_result)
	--: is(on_pausing_pause_result, results.ResultCallback(Nothing))
	--: returns(Running)
end
function Pausing.go_on(on_pausing_go_on_result)
	--: is(on_pausing_go_on_result, results.ResultCallback(Nothing))
	--: returns(Running)
end
local RunningProgram = {} --: is_interface(RunningProgram)
RunningProgram.name = {} --: is_interface_field(RunningProgram.name, String)
RunningProgram.command = {} --: is_interface_field(RunningProgram.command, Optional(String))
RunningProgram.started_at_unix_seconds = {} --: is_interface_field(RunningProgram.started_at_unix_seconds, Optional(Number))
function RunningProgram.find_state(on_running_program_find_state_result)
	--: is(on_running_program_find_state_result, results.ResultCallback(State))
	--: returns(Running)
end
function RunningProgram.measure(on_running_program_measure_result)
	--: is(on_running_program_measure_result, results.ResultCallback(Use))
	--: returns(Running)
end
RunningProgram.pausing = {} --: is_interface_field(RunningProgram.pausing, Optional(Pausing))
function RunningProgram.ask_to_end(on_running_program_ask_to_end_result)
	--: is(on_running_program_ask_to_end_result, results.ResultCallback(Nothing))
	--: returns(Running)
end
function RunningProgram.end_now(on_running_program_end_now_result)
	--: is(on_running_program_end_now_result, results.ResultCallback(Nothing))
	--: returns(Running)
end
function RunningProgram.is_same_as(other_running_program)
	--: is(other_running_program, RunningProgram)
	--: returns(Boolean)
end
local RunningPrograms = {} --: is_interface(RunningPrograms)
function RunningPrograms.list(on_running_programs_list_result)
	--: is(on_running_programs_list_result, results.ResultCallback(List(RunningProgram)))
	--: returns(Running)
end

local running_program_interface_function_effects = {
	[Pausing.pause] = { is_safe_to_repeat = true },
	[Pausing.go_on] = { is_safe_to_repeat = true },
	[RunningProgram.find_state] = { changes_nothing_observable = true },
	[RunningProgram.measure] = { changes_nothing_observable = true },
	[RunningProgram.ask_to_end] = { is_safe_to_repeat = true },
	[RunningProgram.end_now] = { is_safe_to_repeat = true, destroys_irrecoverably = true },
	[RunningPrograms.list] = { changes_nothing_observable = true },
}
--: is(running_program_interface_function_effects, Map(InterfaceMember, results.InterfaceFunctionEffects))

return { Pausing = Pausing, RunningProgram = RunningProgram, RunningPrograms = RunningPrograms, running_program_interface_function_effects = running_program_interface_function_effects }
