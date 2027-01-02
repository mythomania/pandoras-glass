-- Implements terminals.starting: starts programs in pseudoterminals (pty.7), without blocking.
local bit = require("bit")
local libc = require("c.libc")
local linux_descriptors = require("linux.descriptors")
local linux_files = require("linux.files")
local memories = require("bind.memory")
local socket_event_loops = require("linux.socket_event_loop")
local starting = require("terminals.starting")
local termination_signals = require("linux.termination_signals")

--: local Size = starting.Size
--: local Command = starting.Command
--: local ExitStatus = starting.ExitStatus
--: local TerminalProcessListener = starting.TerminalProcessListener
-- watch_process: That of linux.watcher. Programs whose end it can't notify of are polled.
--: TerminalProcessDependencies = { c = libc.Library, memory = memories.Memory, socket_event_loop = socket_event_loops.SocketEventLoop, now_ms = Function({}, { Number }), watch_process = Function({ Number, Function({}, {}) }, { Optional(Function({}, {})), Optional(String) }) }
--: is_data_type(TerminalProcessDependencies)

local READ_BUFFER_BYTES = 65536
-- If the program doesn't read, write returns false once this much input is waiting.
local MAX_QUEUED_INPUT_BYTES = 16 * 1048576
-- Other handlers get their turn after this much output.
local MAX_BYTES_READ_IN_A_ROW = 262144
-- How long output is still read after the program has ended, if processes that it started keep writing.
local OUTPUT_TIMEOUT_AFTER_EXIT_MS = 100
local EXIT_CHECK_INTERVAL_MS, OUTPUT_CHECK_INTERVAL_MS = 5, 2
-- In canonical mode, the kernel accepts at most this much input at once (termios.3).
local INPUT_CHUNK_BYTES = 4096

local M = {}

function M.create_terminal_process_starter(dependencies)
	--: is(dependencies, TerminalProcessDependencies)
	--: returns(starting.StartTerminalProcess)
	local c, socket_event_loop, memory = dependencies.c, dependencies.socket_event_loop, dependencies.memory
	local files = linux_files(c, memory)
	local signals = termination_signals.create_termination_signals(c)
	local descriptor_functions = linux_descriptors.create_descriptor_functions(c, memory, socket_event_loop.watch_descriptor)
	local read_buffer = memory.Bytes(READ_BUFFER_BYTES)

	-- The first argument is an absolute path, or a name that is searched for in the PATH of the program's environment.
	local function find_program_path(command)
		--: is(command, Command)
		--: returns(Optional(String))
		local program = command.program_and_arguments[1] or ""
		if program:sub(1, 1) == "/" then return program end
		if program == "" or program:find("/", 1, true) then return nil end
		for _, variable in ipairs(command.environment) do
			for folder in (variable:match("^PATH=(.*)$") or ""):gmatch("[^:]+") do
				local path = folder .. "/" .. program
				if folder:sub(1, 1) == "/" and files.find_file_type(path) == "file" then return path end
			end
		end
		return nil
	end

	local TerminalProcess = {}
	TerminalProcess.__index = TerminalProcess

	local function set_size(fd, size)
		--: is(fd, libc.Descriptor)
		--: is(size, Size)
		--: returns()
		local window_size = c.new.winsize(1)
		window_size:set_ws_col(0, size.columns)
		window_size:set_ws_row(0, size.rows)
		window_size:set_ws_xpixel(0, math.min(65535, size.columns * size.cell_width))
		window_size:set_ws_ypixel(0, math.min(65535, size.rows * size.cell_height))
		c.tcsetwinsize(fd, window_size)
	end

	function TerminalProcess:watch()
		local fd = self.fd
		if not fd then return end
		if self.is_output_paused and #self.queued_input == 0 then return socket_event_loop.watch_descriptor(fd, nil, nil) end
		socket_event_loop.watch_descriptor(fd, function()
			if not self.is_output_paused then self:read() end
			self:send()
		end, #self.queued_input == 0 and "read" or self.is_output_paused and "write" or "both")
	end

	-- Returns whether everything was read.
	function TerminalProcess:read()
		local read_total = 0
		while read_total < MAX_BYTES_READ_IN_A_ROW do
			local fd = self.fd
			if not fd then return true end
			local read_bytes, errno = c.read(fd, read_buffer)
			if read_bytes and read_bytes > 0 then
				read_total = read_total + read_bytes
				self.listener.output(read_buffer:text(0, read_bytes))
			elseif errno ~= c.EINTR then
				-- EIO: no process has the terminal open. Until the program has ended, one can open it again.
				if errno ~= c.EAGAIN and not self.is_terminal_unused then
					self.is_terminal_unused = true
					socket_event_loop.watch_descriptor(fd, nil, nil)
				end
				return true
			end
		end
		return false
	end

	function TerminalProcess:send()
		local fd = self.fd
		while fd and #self.queued_input > 0 do
			local bytes = self.queued_input[1] or ""
			local written_bytes, errno = descriptor_functions.write(fd, memory.view(bytes))
			if written_bytes then
				self.queued_byte_count = self.queued_byte_count - written_bytes
				if written_bytes < #bytes then self.queued_input[1] = bytes:sub(written_bytes + 1) else table.remove(self.queued_input, 1) end
			elseif errno ~= c.EINTR then
				break
			end
		end
		if not self.is_terminal_unused or #self.queued_input > 0 then self:watch() end
	end

	function TerminalProcess:write(bytes)
		--: is(bytes, String)
		--: returns(Boolean)
		if not self.fd or self.queued_byte_count + #bytes > MAX_QUEUED_INPUT_BYTES then return false end
		if bytes == "" then return true end
		for position = 1, #bytes, INPUT_CHUNK_BYTES do self.queued_input[#self.queued_input + 1] = bytes:sub(position, position + INPUT_CHUNK_BYTES - 1) end
		self.queued_byte_count = self.queued_byte_count + #bytes
		self:send()
		return true
	end

	-- While paused, the program has to wait once the terminal's buffer is full.
	function TerminalProcess:pause_output()
		self.is_output_paused = true
		self:watch()
	end
	function TerminalProcess:resume_output()
		self.is_output_paused = false
		if not self.is_terminal_unused then self:watch() end
	end
	function TerminalProcess:resize(size)
		--: is(size, Size)
		--: returns()
		local fd = self.fd
		if fd then set_size(fd, size) end
	end

	-- Programs that read single keys turn off both ICANON and ECHO and display the input themselves. Password prompts only turn off ECHO.
	function TerminalProcess:is_typing_shown()
		local fd = self.fd
		if not fd then return true end
		local terminal_settings = c.new.termios(1)
		if not c.tcgetattr(fd, terminal_settings) then return true end
		local local_flags = terminal_settings:get_c_lflag(0)
		return bit.band(local_flags, c.ICANON) == 0 or bit.band(local_flags, c.ECHO) ~= 0
	end

	function TerminalProcess:close()
		local fd = self.fd
		self.fd, self.queued_input, self.queued_byte_count = nil, {}, 0
		if fd then
			socket_event_loop.watch_descriptor(fd, nil, nil)
			c.close(fd)
		end
	end
	-- Closes the terminal, as if its window was closed.
	function TerminalProcess:hang_up() if not self.has_exited then self:close() end end
	-- Kills the program and the processes in its process group.
	function TerminalProcess:end_now()
		if self.has_exited then return end
		c.kill(-self.process_id, c.SIGKILL)
		c.kill(self.process_id, c.SIGKILL)
	end

	local function start_terminal_process(command, size, listener)
		--: is(command, Command)
		--: is(size, Size)
		--: is(listener, TerminalProcessListener)
		local program_path = find_program_path(command)
		if not program_path then return nil, "there is no program " .. (command.program_and_arguments[1] or "") end
		local open_descriptor_entries, list_error = files.list_directory("/proc/self/fd")
		if not open_descriptor_entries then return nil, list_error end
		local fd, open_errno = c.posix_openpt(c.O_RDWR + c.O_NOCTTY + c.O_CLOEXEC + c.O_NONBLOCK)
		if not fd then return nil, "there is no terminal left: " .. (open_errno and c.strerror(open_errno) or "") end
		local name_buffer = memory.Bytes(64)
		local has_succeeded = c.unlockpt(fd) and c.ptsname_r(fd, name_buffer)
		if not has_succeeded then
			c.close(fd)
			return nil, "the terminal has no other side"
		end
		local terminal_path = name_buffer:text(0, 64):match("^%Z*") or ""
		-- One for each of the three standard descriptors, because the file actions own their descriptors.
		local terminal_descriptors = {}
		--: is(terminal_descriptors, List(libc.Descriptor))
		for _ = 1, 3 do terminal_descriptors[#terminal_descriptors + 1] = c.syscall_SYS_ioctl(fd, c.TIOCGPTPEER, c.O_RDWR + c.O_NOCTTY + c.O_CLOEXEC) end
		local function close_terminal_descriptors() for _, terminal_descriptor in ipairs(terminal_descriptors) do c.close(terminal_descriptor) end end
		if #terminal_descriptors < 3 then
			close_terminal_descriptors()
			c.close(fd)
			return nil, "the terminal has no other side"
		end
		set_size(fd, size)
		local _, actions = c.posix_spawn_file_actions_init()
		local _, attributes = c.posix_spawnattr_init()
		local errno = nil --: is(errno, Optional(Number))
		-- The first terminal that a session leader opens for reading becomes its controlling terminal (Linux 7.3.5, drivers/tty/tty_io.c,
		-- tty_open). This requires opening it by its path, which is only possible for reading (docs/c.md, "Files that lead into memory").
		-- So the program uses terminal_descriptors for reading and writing.
		has_succeeded, errno = c.posix_spawnattr_setflags(attributes, c.POSIX_SPAWN_SETSID)
		if has_succeeded then has_succeeded, errno = c.posix_spawn_file_actions_addopen(actions, 0, terminal_path, c.O_RDONLY, 0) end
		for index, terminal_descriptor in ipairs(terminal_descriptors) do if has_succeeded then has_succeeded, errno = c.posix_spawn_file_actions_adddup2(actions, terminal_descriptor, index - 1) end end
		for _, entry in ipairs(open_descriptor_entries) do
			local inherited_descriptor = tonumber(entry.name) or 0
			if has_succeeded and inherited_descriptor > 2 then has_succeeded, errno = c.posix_spawn_file_actions_addclose(actions, inherited_descriptor) end
		end
		-- `fd` and `terminal_descriptors` were opened after that list was read. O_CLOEXEC closes them.
		if has_succeeded then has_succeeded, errno = c.posix_spawn_file_actions_addchdir_np(actions, command.directory) end
		local started_process_id = nil --: is(started_process_id, Optional(Number))
		if has_succeeded then started_process_id, errno = signals.spawn_with_unblocked_signals(program_path, actions, attributes, command.program_and_arguments, command.environment) end
		c.posix_spawn_file_actions_destroy(actions)
		c.posix_spawnattr_destroy(attributes)
		close_terminal_descriptors()
		if not started_process_id then
			c.close(fd)
			return nil, "cannot start " .. (command.program_and_arguments[1] or "") .. ": " .. (errno and c.strerror(errno) or "")
		end
		local self = setmetatable({ fd = fd, process_id = started_process_id, listener = listener, queued_input = {}, queued_byte_count = 0, is_output_paused = false, is_terminal_unused = false, has_exited = false }, TerminalProcess)
		--: is(self.fd, Optional(libc.Descriptor)); is(self.queued_input, List(String)); is(self.listener, TerminalProcessListener)
		local process_id, exited_at_ms = started_process_id, dependencies.now_ms()
		local function check_exit()
			local exited_process_id, wait_status = c.waitpid(process_id, c.WNOHANG)
			if exited_process_id == 0 then return socket_event_loop.schedule(check_exit, dependencies.now_ms() + EXIT_CHECK_INTERVAL_MS) end
			-- WIFSIGNALED, WTERMSIG and WEXITSTATUS of sys/wait.h.
			local signal_number = (wait_status or 0) % 128
			local exit_status = { code = signal_number == 0 and math.floor((wait_status or 0) / 256) % 256 or nil, signal = signal_number > 0 and signal_number or nil }
			--: is(exit_status, ExitStatus)
			exited_at_ms = dependencies.now_ms()
			local function read_remaining_output()
				if not self.is_output_paused and self:read() or dependencies.now_ms() - exited_at_ms > OUTPUT_TIMEOUT_AFTER_EXIT_MS and not self.is_output_paused then
					if self.has_exited then return end
					self.has_exited = true
					self:close()
					listener.on_exit(exit_status)
				else
					socket_event_loop.schedule(read_remaining_output, dependencies.now_ms() + OUTPUT_CHECK_INTERVAL_MS)
				end
			end
			read_remaining_output()
		end
		local stop_watching = dependencies.watch_process(process_id, check_exit)
		if not stop_watching then socket_event_loop.schedule(check_exit, dependencies.now_ms() + EXIT_CHECK_INTERVAL_MS) end
		self:watch()
		return self
	end
	--: extends(TerminalProcess, starting.TerminalProcess)
	--: is(start_terminal_process, starting.StartTerminalProcess)
	return start_terminal_process
end

return M
