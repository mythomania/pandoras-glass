-- Running programs, on any system: linux.commands and windows.commands do it. Nothing here waits: what a program writes and how it ends is told while the program waits for something.
--
--   Commands: place(path, access) -> a Place (commands.path_capabilities), which is what a program can be given
--     open(path) -> a Program, or nil, why and a Refusal. path: absolute. Whoever has a Program can run that one and no other
--   Program: name. is_shut_in: whether it gets at nothing but the places it is given, and at the network only if a How says so. If not, it may do all that the user may
--     run(call, how, on) -> a Run, or nil, why and a Refusal; call: of commands.argument_list. Where it's to be shut in and can't be, it isn't run
--   Run: write(bytes), finish_input(), waiting() -> bytes that the program hasn't taken yet
--     hold(), go_on(): the program has to wait once its pipes are full, so nothing piles up here
--     stop(): asks it to end, and ends it if it hasn't after a while. The Ending says that it was stopped
local path_capabilities = require("commands.path_capabilities")
local argument_list = require("commands.argument_list")

--: local PathCapability = path_capabilities.PathCapability

-- Why it can't be started: it isn't there, it may not be, or it could be later ("not_now": no memory, too many processes or files, or
-- the program is being replaced).
--: StartErrorCode = OneOf("missing", "not_allowed", "not_now", "wrong")
-- directory: where it runs. environment: more than all get. input: whether write is used; without, there's nothing to read.
-- network: whether it may use it, which only what shuts it in can refuse. notes_files: whether the Ending says which files changed. limits: nil: none
--: RunOptions = { process_working_directory = PathCapability, environment = Optional(List(String)), accepts_input = Optional(Boolean), uses_separate_pipes = Optional(Boolean), allows_network = Optional(Boolean), records_file_changes = Optional(Boolean), resource_limits = Optional(ResourceLimits) }
-- memory_bytes: how much each of its processes can write to in memory; asking for more fails, and most programs end then. For one that is shut in, that's also how much there can be in its /tmp, if it has one. seconds: it's
-- stopped after so many; nil: it can go on. It's for programs that take more than they should, and no wall for one that wants to: it can start others
--: ResourceLimits = { max_memory_bytes = Number, max_duration_seconds = Optional(Number) }
-- on_pipes_of_its_own: whether what is written to it and its output go through pipes beside its standard input and output, as web engines want it: descriptors 3 and 4. What it writes to its standard output is lost then.
-- name: below its place. is_whole: whether all files could be looked at
--: ProcessFileChange = { path = String, change_type = OneOf("new", "changed", "gone") }
--: FileChanges = { changed_files = List(ProcessFileChange), is_complete = Boolean }
-- code: what it returned, or nil if something else ended it. signal: which one that was, on systems that have them. stopped: whether stop() was called. is_too_long: whether it was stopped after the seconds of its limits. files: if they were to be noted
--: ProcessResult = { process_exit_code = Optional(Number), termination_signal = Optional(Number), was_stopped = Boolean, has_exceeded_time_limit = Boolean, duration_ms = Number, file_changes = Optional(FileChanges) }
-- output: its standard output. said: its standard error output, which people are to read. A run without `output` drops it
--: ProcessListener = { on_output = Optional(Function({ String }, {})), on_stderr = Optional(Function({ String }, {})), on_exit = Function({ ProcessResult }, {}) }
--: RunningProcess = { write = Method({ String }, {}), finish_input = Method({}, {}), get_buffered_byte_count = Method({}, { Number }), pause_reading = Method({}, {}), resume_reading = Method({}, {}), stop = Method({}, {}) }
--: Program = { path = String, name = String, is_sandboxed = Boolean, run = Method({ argument_list.Call, RunOptions, ProcessListener }, { Optional(RunningProcess), Optional(String), Optional(StartErrorCode) }) }
--: ProgramOpener = { create_path_capability = Function({ String, path_capabilities.Access }, { PathCapability }), open = Function({ String }, { Optional(Program), Optional(String), Optional(StartErrorCode) }) }

return {}
