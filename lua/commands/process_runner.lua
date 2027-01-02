-- The interface for running programs, implemented by linux.commands and windows.commands. No function waits. Output and exit are
-- reported to the ProcessListener from the event loop.
--
-- ProgramOpener.open(path): Returns a Program, which can only run this file, or nil, an error message and a StartErrorCode. path: absolute.
-- Program.is_sandboxed: Whether it can only access its path capabilities, and the network only with allows_network. Otherwise it has all
--   rights of the user.
-- Program.run(call, options, listener): Returns a RunningProcess, or nil, an error message and a StartErrorCode. Doesn't start the program
--   if it has to be sandboxed and can't be.
-- RunningProcess.get_buffered_byte_count(): Returns how much of what was written the program hasn't read yet.
-- RunningProcess.pause_reading(): Stops reading the output, so the program blocks once its pipes are full.
-- RunningProcess.stop(): Requests the program to exit, and kills it if it's still running after a grace period.
local path_capabilities = require("commands.path_capabilities")
local argument_list = require("commands.argument_list")

--: local PathCapability = path_capabilities.PathCapability

-- "not_now": A later attempt can succeed. There is too little memory, there are too many processes or open files, or the program file is
-- being replaced. "not_allowed": Also if a path capability is from another issuer. "wrong": Any other error.
--: StartErrorCode = OneOf("missing", "not_allowed", "not_now", "wrong")
-- environment: "NAME=value", in addition to the variables that all programs get.
-- accepts_input: Whether write is used. Otherwise the standard input is empty.
-- uses_separate_pipes: Input and output go through the file descriptors 3 and 4, as web engines require. The standard output is discarded.
-- allows_network: Only has an effect in a sandbox.
-- records_file_changes: Whether the ProcessResult lists what changed in the writable path capabilities.
--: RunOptions = { process_working_directory = PathCapability, environment = Optional(List(String)), accepts_input = Optional(Boolean), uses_separate_pipes = Optional(Boolean), allows_network = Optional(Boolean), records_file_changes = Optional(Boolean), resource_limits = Optional(ResourceLimits) }
-- Limits for programs that use too much by accident. They don't stop a malicious program, which can start others.
-- max_memory_bytes: How much writable memory each of its processes can allocate. Beyond that, allocations fail and most programs exit.
--   In the Linux sandbox it's also the maximum size of /tmp.
--: ResourceLimits = { max_memory_bytes = Number, max_duration_seconds = Optional(Number) }
-- path: absolute.
-- is_complete: Whether all files could be compared.
--: ProcessFileChange = { path = String, change_type = OneOf("new", "changed", "gone") }
--: FileChanges = { changed_files = List(ProcessFileChange), is_complete = Boolean }
-- process_exit_code: nil if the program was ended by a signal.
-- termination_signal: nil if it exited by itself, and on systems without signals.
-- was_stopped: Whether stop() was called. has_exceeded_time_limit: Whether it was stopped because of max_duration_seconds.
-- file_changes: nil unless records_file_changes was set.
--: ProcessResult = { process_exit_code = Optional(Number), termination_signal = Optional(Number), was_stopped = Boolean, has_exceeded_time_limit = Boolean, duration_ms = Number, file_changes = Optional(FileChanges) }
-- Without on_output or on_stderr, that output is discarded.
--: ProcessListener = { on_output = Optional(Function({ String }, {})), on_stderr = Optional(Function({ String }, {})), on_exit = Function({ ProcessResult }, {}) }
--: is_data_type(ProcessListener)
--: RunningProcess = { write = Method({ String }, {}), finish_input = Method({}, {}), get_buffered_byte_count = Method({}, { Number }), pause_reading = Method({}, {}), resume_reading = Method({}, {}), stop = Method({}, {}) }
--: Program = { path = String, name = String, is_sandboxed = Boolean, run = Method({ argument_list.Call, RunOptions, ProcessListener }, { Optional(RunningProcess), Optional(String), Optional(StartErrorCode) }) }
--: ProgramOpener = { create_path_capability = Function({ String, path_capabilities.Access }, { PathCapability }), open = Function({ String }, { Optional(Program), Optional(String), Optional(StartErrorCode) }) }

return {}
