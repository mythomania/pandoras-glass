-- Starts programs and connects to their standard input and output as a stream (net.streams), such as MCP servers, or ssh, which connects to
-- another computer.
local connections = require("linux.connections")
local libc = require("c.libc")
local memories = require("bind.memory")
local socket_event_loops = require("linux.socket_event_loop")
local streams = require("net.streams")

-- EXIT_TIMEOUT_MS: How long the program may take to exit after its input was closed, before it's killed.
local EXIT_TIMEOUT_MS, EXIT_CHECK_INTERVAL_MS = 2000, 20
local MAX_STDERR_BYTES = 4096

--: ProgramConnectorDependencies = { c = libc.Library, memory = memories.Memory, socket_event_loop = socket_event_loops.SocketEventLoop, now_ms = Function({}, { Number }) }
--: is_data_type(ProgramConnectorDependencies)

local M = {}

-- create_program_connector_factory(dependencies): Returns create_program_connector(path, arguments, environment).
-- create_program_connector: Returns a Connector whose open starts the program each time. path: Of the executable file. arguments: Without
--   the program's name. environment: The program's complete environment, as "NAME=value". When the program ends, read returns the last line
--   of its standard error as part of the error message.
function M.create_program_connector_factory(dependencies)
	--: is(dependencies, ProgramConnectorDependencies)
	--: returns(Function({ String, List(String), List(String) }, { streams.Connector }))
	local c, socket_event_loop = dependencies.c, dependencies.socket_event_loop
	local create_connection = connections.create_connection_factory(c, dependencies.memory, socket_event_loop)
	local files = require("linux.files")(c, dependencies.memory)
	local termination_signals = require("linux.termination_signals").create_termination_signals(c)

	local function start_program(path, arguments, environment, stdin_descriptor, stdout_descriptor, stderr_descriptor)
		--: is(path, String)
		--: is(arguments, List(String))
		--: is(environment, List(String))
		--: is(stdin_descriptor, libc.Descriptor)
		--: is(stdout_descriptor, libc.Descriptor)
		--: is(stderr_descriptor, libc.Descriptor)
		--: returns(Optional(Number), Optional(String))
		local open_descriptor_entries, error_message = files.list_directory("/proc/self/fd")
		if not open_descriptor_entries then return nil, error_message end
		local program_and_arguments = { path }
		--: is(program_and_arguments, List(String))
		for _, argument in ipairs(arguments) do program_and_arguments[#program_and_arguments + 1] = argument end
		local _, actions = c.posix_spawn_file_actions_init()
		local has_succeeded, errno = c.posix_spawn_file_actions_adddup2(actions, stdin_descriptor, 0)
		if has_succeeded then has_succeeded, errno = c.posix_spawn_file_actions_adddup2(actions, stdout_descriptor, 1) end
		if has_succeeded then has_succeeded, errno = c.posix_spawn_file_actions_adddup2(actions, stderr_descriptor, 2) end
		-- The program must not inherit any other descriptor of this process.
		for _, entry in ipairs(open_descriptor_entries) do
			local fd = tonumber(entry.name) or 0
			if has_succeeded and fd > 2 then has_succeeded, errno = c.posix_spawn_file_actions_addclose(actions, fd) end
		end
		local process_id
		if has_succeeded then process_id, errno = termination_signals.spawn_with_unblocked_signals(path, actions, nil, program_and_arguments, environment) end
		c.posix_spawn_file_actions_destroy(actions)
		return process_id, not process_id and "cannot start " .. path .. ": " .. (errno and c.strerror(errno) or "") or nil
	end

	local function wait_for_exit(process_id)
		--: is(process_id, Number)
		--: returns()
		local kill_at_ms, is_killed = dependencies.now_ms() + EXIT_TIMEOUT_MS, false
		local function check_exit()
			if c.waitpid(process_id, c.WNOHANG) ~= 0 then return end
			if not is_killed and dependencies.now_ms() >= kill_at_ms then
				is_killed = true
				c.kill(process_id, c.SIGKILL)
			end
			socket_event_loop.schedule(check_exit, dependencies.now_ms() + EXIT_CHECK_INTERVAL_MS)
		end
		check_exit()
	end

	local RunningProgram = {}
	RunningProgram.__index = RunningProgram
	function RunningProgram:read(max_bytes)
		--: is(max_bytes, Number)
		--: returns(Optional(String), Optional(String))
		local data, error_message = self.output:read(max_bytes)
		-- The last line of the standard error explains more than that the program ended.
		if not data and error_message == "closed" then
			local remaining_text = self.errors:read(MAX_STDERR_BYTES)
			local last_stderr_line = (self.stderr_text .. (remaining_text or "")):match("([^\n]*%S[^\n]*)%s*$")
			if last_stderr_line then error_message = "it ended: " .. last_stderr_line end
		end
		return data, error_message
	end
	function RunningProgram:write(data)
		--: is(data, String)
		--: returns(Optional(Number), Optional(String))
		return self.input:write(data)
	end
	function RunningProgram:watch(handler, mode)
		--: is(handler, Optional(Function({}, {})))
		--: is(mode, Optional(String))
		--: returns()
		self.output:watch(mode ~= "write" and handler or nil)
		self.input:watch((mode == "write" or mode == "both") and handler or nil, "write")
	end
	function RunningProgram:close()
		--: returns()
		local process_id = self.pid
		self.input:close()
		self.output:close()
		self.errors:close()
		self.pid = nil
		if process_id then wait_for_exit(process_id) end
	end
	--: extends(RunningProgram, streams.Stream)

	local function create_program_connector(path, arguments, environment)
		--: is(path, String)
		--: is(arguments, List(String))
		--: is(environment, List(String))
		--: returns(streams.Connector)
		return { name = path, open = function(callback)
			--: is(callback, streams.StreamCallback)
			local is_pending = true
			socket_event_loop.schedule(function()
				if not is_pending then return end
				local our_stdin, program_stdin = c.socketpair(c.AF_UNIX, c.SOCK_STREAM + c.SOCK_CLOEXEC, 0)
				if not our_stdin or not program_stdin then return callback(nil, "no socket for " .. path) end
				local our_stdout, program_stdout = c.socketpair(c.AF_UNIX, c.SOCK_STREAM + c.SOCK_CLOEXEC, 0)
				if not our_stdout or not program_stdout then
					c.close(our_stdin)
					c.close(program_stdin)
					return callback(nil, "no socket for " .. path)
				end
				local our_stderr, program_stderr = c.socketpair(c.AF_UNIX, c.SOCK_STREAM + c.SOCK_CLOEXEC, 0)
				if not our_stderr or not program_stderr then
					for _, descriptor in ipairs({ our_stdin, program_stdin, our_stdout, program_stdout }) do c.close(descriptor) end
					return callback(nil, "no socket for " .. path)
				end
				local process_id, error_message = start_program(path, arguments, environment, program_stdin, program_stdout, program_stderr)
				c.close(program_stdin)
				c.close(program_stdout)
				c.close(program_stderr)
				if not process_id then
					c.close(our_stdin)
					c.close(our_stdout)
					c.close(our_stderr)
					return callback(nil, error_message)
				end
				-- Only this end, because the program expects descriptors that block.
				c.fcntl_F_SETFL(our_stdin, c.O_NONBLOCK)
				c.fcntl_F_SETFL(our_stdout, c.O_NONBLOCK)
				c.fcntl_F_SETFL(our_stderr, c.O_NONBLOCK)
				local stderr_connection = create_connection(our_stderr)
				local running_program = setmetatable({ input = create_connection(our_stdin), output = create_connection(our_stdout), errors = stderr_connection, stderr_text = "", pid = process_id }, RunningProgram)
				-- Always reads the standard error. Otherwise the program would block once the buffer is full.
				stderr_connection:watch(function()
					local text = stderr_connection:read(MAX_STDERR_BYTES)
					if not text then return stderr_connection:close() end
					running_program.stderr_text = (running_program.stderr_text .. text):sub(-MAX_STDERR_BYTES)
				end)
				--: is(running_program.pid, Optional(Number))
				callback(running_program)
			end, dependencies.now_ms())
			return function() is_pending = false end
		end }
	end
	return create_program_connector
end

return M
