-- Running programs, on any system: linux.commands and windows.commands do it. Nothing here waits: what a program writes and how it ends is told while the program waits for something.
--
--   Commands: place(path, access) -> a Place (commands.path_capabilities), which is what a program can be given
--     open(path) -> a Program, or nil, why and a Refusal. path: absolute. Whoever has a Program can run that one and no other
--   Program: name. is_shut_in: whether it gets at nothing but the places it is given, and at the network only if a How says so. If not, it may do all that the user may
--     run(call, how, on) -> a Run, or nil, why and a Refusal; call: of commands.argument_list. Where it's to be shut in and can't be, it isn't run
--   Run: write(bytes), finish_input(), waiting() -> bytes that the program hasn't taken yet
--     hold(), go_on(): the program has to wait once its pipes are full, so nothing piles up here
--     stop(): asks it to end, and ends it if it hasn't after a while. The Ending says that it was stopped
local places = require("commands.path_capabilities")
local words = require("commands.argument_list")

--: local Place = places.Place

-- Why it can't be started: it isn't there, it may not be, or it could be later ("not_now": no memory, too many processes or files, or
-- the program is being replaced).
--: StartErrorCode = OneOf("missing", "not_allowed", "not_now", "wrong")
-- directory: where it runs. environment: more than all get. input: whether write is used; without, there's nothing to read.
-- network: whether it may use it, which only what shuts it in can refuse. notes_files: whether the Ending says which files changed. limits: nil: none
--: RunOptions = { directory = Place, environment = Optional(List(String)), input = Optional(Boolean), on_pipes_of_its_own = Optional(Boolean), network = Optional(Boolean), notes_files = Optional(Boolean), limits = Optional(Limits) }
-- memory_bytes: how much each of its processes can write to in memory; asking for more fails, and most programs end then. For one that is shut in, that's also how much there can be in its /tmp, if it has one. seconds: it's
-- stopped after so many; nil: it can go on. It's for programs that take more than they should, and no wall for one that wants to: it can start others
--: Limits = { memory_bytes = Number, seconds = Optional(Number) }
-- on_pipes_of_its_own: whether what is written to it and its output go through pipes beside its standard input and output, as web engines want it: descriptors 3 and 4. What it writes to its standard output is lost then.
-- name: below its place. is_whole: whether all files could be looked at
--: Change = { path = String, change_type = OneOf("new", "changed", "gone") }
--: FileChanges = { list = List(Change), is_complete = Boolean }
-- code: what it returned, or nil if something else ended it. signal: which one that was, on systems that have them. stopped: whether stop() was called. is_too_long: whether it was stopped after the seconds of its limits. files: if they were to be noted
--: ProcessResult = { code = Optional(Number), signal = Optional(Number), stopped = Boolean, is_too_long = Boolean, ms = Number, files = Optional(FileChanges) }
-- output: its standard output. said: its standard error output, which people are to read. A run without `output` drops it
--: ProcessListener = { output = Optional(Function({ String }, {})), on_stderr = Optional(Function({ String }, {})), on_exit = Function({ ProcessResult }, {}) }
--: RunningProcess = { write = Method({ String }, {}), finish_input = Method({}, {}), get_buffered_byte_count = Method({}, { Number }), pause_reading = Method({}, {}), resume_reading = Method({}, {}), stop = Method({}, {}) }
--: Program = { path = String, name = String, is_shut_in = Boolean, run = Method({ words.Call, RunOptions, ProcessListener }, { Optional(RunningProcess), Optional(String), Optional(StartErrorCode) }) }
--: Commands = { create_path_capability = Function({ String, places.Access }, { Place }), open = Function({ String }, { Optional(Program), Optional(String), Optional(StartErrorCode) }) }

return {}
