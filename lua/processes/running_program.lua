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
--: Pausing = { pause = results.Idempotent(Function({ results.ResultCallback(Nothing) }, { Running })), go_on = results.Idempotent(Function({ results.ResultCallback(Nothing) }, { Running })) }
--: RunningProgram = { name = String, command = Optional(String), started_at_unix_seconds = Optional(Number), find_state = results.ReadOnly(Function({ results.ResultCallback(State) }, { Running })), measure = results.ReadOnly(Function({ results.ResultCallback(Use) }, { Running })), pausing = Optional(Pausing), ask_to_end = results.Idempotent(Function({ results.ResultCallback(Nothing) }, { Running })), end_now = results.Idempotent(results.Destructive(Function({ results.ResultCallback(Nothing) }, { Running }))), is_same_as = Function({ RunningProgram }, { Boolean }) }
--: RunningPrograms = { list = results.ReadOnly(Function({ results.ResultCallback(List(RunningProgram)) }, { Running })) }

return {}
