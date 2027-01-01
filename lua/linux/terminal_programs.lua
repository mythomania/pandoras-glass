-- Starts programs that need a terminal: each gets a pseudo terminal of the kernel, whose other side is here. Nothing here waits.
--
--   terminal_programs(options) -> start; options: { c, memory, socket, now_ms, watch }: as linux.system has them; watch: linux.watcher's process
--   start(command, size, on) -> a Program, or nil and why
--     command: words: the first is the program: an absolute path, or a name that is looked for in the PATH of the environment. directory: absolute. environment:
--       "NAME=value", all that it gets
--     on.output(bytes): what it writes; on.ended(ending): once, after all of its output. What it started and left in its terminal is told then
--       that the terminal is gone, which ends most
--   Program:
--     write(bytes): what is typed. False if it doesn't read, and so much waits that nothing more is taken: MOST_WAITING
--     resize(size): it hears that. cell_width, cell_height: in pixels, or 0
--     hold(), go_on(): it has to wait once it has written much, so nothing piles up here
--     is_typing_shown(): whether what is typed is shown by the kernel or taken key by key, or, as for a password, neither
--     hang_up(): its terminal goes away, as when a window is closed. end_now(): it and all that it started and that hasn't left its session
local bit = require("bit")
local libc = require("c.libc")
local memories = require("bind.memory")
local sockets = require("linux.sockets")
local starting = require("terminals.starting")

--: local Size = starting.Size
--: local Command = starting.Command
-- code: what it returned, or nil if a signal ended it
--: local Ending = starting.ExitStatus
--: local On = starting.TerminalProcessListener
--: Options = { c = libc.Library, memory = memories.Memory, socket = sockets.SocketEventLoop, now_ms = Function({}, { Number }), watch = Function({ Number, Function({}, {}) }, { Optional(Function({}, {})), Optional(String) }) }

local CHUNK, MOST_WAITING = 65536, 16 * 1048576
-- How much is read before others have their turn, and how long what it has left behind can go on writing after its end.
local AT_ONCE, AFTER_END_MS = 262144, 100

return function(options)
	--: is(options, Options)
	local c, socket, memory = options.c, options.socket, options.memory
	local files = require("linux.files")(c, memory)
	local ending = require("linux.termination_signals").create_termination_signals(c)
	local descriptors = require("linux.descriptors").create_descriptor_functions(c, memory, socket.watch_descriptor)
	local room = memory.Bytes(CHUNK)

	local function found(command)
		--: is(command, Command)
		--: returns(Optional(String))
		local name = command.program_and_arguments[1] or ""
		if name:sub(1, 1) == "/" then return name end
		if name == "" or name:find("/", 1, true) then return nil end
		for _, entry in ipairs(command.environment) do
			for directory in (entry:match("^PATH=(.*)$") or ""):gmatch("[^:]+") do
				local path = directory .. "/" .. name
				if directory:sub(1, 1) == "/" and files.find_file_type(path) == "file" then return path end
			end
		end
		return nil
	end

	local Program = {}
	Program.__index = Program

	local function set_size(fd, size)
		--: is(fd, libc.Descriptor)
		--: is(size, Size)
		--: returns()
		local given = c.new.winsize(1)
		given:set_ws_col(0, size.columns)
		given:set_ws_row(0, size.rows)
		given:set_ws_xpixel(0, math.min(65535, size.columns * size.cell_width))
		given:set_ws_ypixel(0, math.min(65535, size.rows * size.cell_height))
		c.tcsetwinsize(fd, given)
	end

	function Program:watch()
		local fd = self.fd
		if not fd then return end
		if self.is_held and #self.queue == 0 then return socket.watch_descriptor(fd, nil, nil) end
		socket.watch_descriptor(fd, function()
			if not self.is_held then self:read() end
			self:send()
		end, #self.queue == 0 and "read" or self.is_held and "write" or "both")
	end

	-- Whether there was nothing more.
	function Program:read()
		local got = 0
		while got < AT_ONCE do
			local fd = self.fd
			if not fd then return true end
			local n, reason = c.read(fd, room)
			if n and n > 0 then
				got = got + n
				self.on.output(room:text(0, n))
			elseif reason ~= c.EINTR then
				-- EIO: nobody has the other side open any more, which can change until the program has ended.
				if reason ~= c.EAGAIN and not self.is_silent then
					self.is_silent = true
					socket.watch_descriptor(fd, nil, nil)
				end
				return true
			end
		end
		return false
	end

	function Program:send()
		local fd = self.fd
		while fd and #self.queue > 0 do
			local bytes = self.queue[1] or ""
			local n, reason = descriptors.write(fd, memory.view(bytes))
			if n then
				self.waiting = self.waiting - n
				if n < #bytes then self.queue[1] = bytes:sub(n + 1) else table.remove(self.queue, 1) end
			elseif reason ~= c.EINTR then
				break
			end
		end
		if not self.is_silent or #self.queue > 0 then self:watch() end
	end

	function Program:write(bytes)
		--: is(bytes, String)
		--: returns(Boolean)
		if not self.fd or self.waiting + #bytes > MOST_WAITING then return false end
		if bytes == "" then return true end
		-- The kernel takes 4095 bytes at once for one that reads line by line.
		for at = 1, #bytes, 4096 do self.queue[#self.queue + 1] = bytes:sub(at, at + 4095) end
		self.waiting = self.waiting + #bytes
		self:send()
		return true
	end

	function Program:hold()
		self.is_held = true
		self:watch()
	end
	function Program:go_on()
		self.is_held = false
		if not self.is_silent then self:watch() end
	end
	function Program:resize(size)
		--: is(size, Size)
		--: returns()
		local fd = self.fd
		if fd then set_size(fd, size) end
	end

	function Program:is_typing_shown()
		local fd = self.fd
		if not fd then return true end
		local settings = c.new.termios(1)
		if not c.tcgetattr(fd, settings) then return true end
		local flags = settings:get_c_lflag(0)
		return bit.band(flags, c.ICANON) == 0 or bit.band(flags, c.ECHO) ~= 0
	end

	function Program:close()
		local fd = self.fd
		self.fd, self.queue, self.waiting = nil, {}, 0
		if fd then
			socket.watch_descriptor(fd, nil, nil)
			c.close(fd)
		end
	end
	function Program:hang_up() if not self.is_over then self:close() end end
	function Program:end_now()
		if self.is_over then return end
		c.kill(-self.pid, c.SIGKILL)
		c.kill(self.pid, c.SIGKILL)
	end

	local function start(command, size, on)
		--: is(command, Command)
		--: is(size, Size)
		--: is(on, On)
		local path = found(command)
		if not path then return nil, "there is no program " .. (command.program_and_arguments[1] or "") end
		local open, trouble = files.list_directory("/proc/self/fd")
		if not open then return nil, trouble end
		local fd, reason = c.posix_openpt(c.O_RDWR + c.O_NOCTTY + c.O_CLOEXEC + c.O_NONBLOCK)
		if not fd then return nil, "there is no terminal left: " .. (reason and c.strerror(reason) or "") end
		local name = memory.Bytes(64)
		local ok = c.unlockpt(fd) and c.ptsname_r(fd, name)
		if not ok then
			c.close(fd)
			return nil, "the terminal has no other side"
		end
		local theirs = name:text(0, 64):match("^%Z*") or ""
		-- One for each of its three: the actions keep what they are given.
		local peers = {}
		--: is(peers, List(libc.Descriptor))
		for _ = 1, 3 do peers[#peers + 1] = c.syscall_SYS_ioctl(fd, c.TIOCGPTPEER, c.O_RDWR + c.O_NOCTTY + c.O_CLOEXEC) end
		local function let_go() for _, peer in ipairs(peers) do c.close(peer) end end
		if #peers < 3 then
			let_go()
			c.close(fd)
			return nil, "the terminal has no other side"
		end
		set_size(fd, size)
		local _, actions = c.posix_spawn_file_actions_init()
		local _, attributes = c.posix_spawnattr_init()
		local why = nil --: is(why, Optional(Number))
		-- The first terminal that who leads a session opens for reading is the one it belongs to (Linux 7.3.5, drivers/tty/tty_io.c, tty_open). It can only be opened by its
		-- name for that, and only for reading (docs/c.md, "Files that lead into memory"). So what it uses are `peers`.
		ok, why = c.posix_spawnattr_setflags(attributes, c.POSIX_SPAWN_SETSID)
		if ok then ok, why = c.posix_spawn_file_actions_addopen(actions, 0, theirs, c.O_RDONLY, 0) end
		for i, peer in ipairs(peers) do if ok then ok, why = c.posix_spawn_file_actions_adddup2(actions, peer, i - 1) end end
		for _, entry in ipairs(open) do
			local other = tonumber(entry.name) or 0
			if ok and other > 2 then ok, why = c.posix_spawn_file_actions_addclose(actions, other) end
		end
		-- `fd` and `peers` came after that list, and O_CLOEXEC closes them.
		if ok then ok, why = c.posix_spawn_file_actions_addchdir_np(actions, command.directory) end
		local pid = nil --: is(pid, Optional(Number))
		if ok then pid, why = ending.spawn_with_unblocked_signals(path, actions, attributes, command.program_and_arguments, command.environment) end
		c.posix_spawn_file_actions_destroy(actions)
		c.posix_spawnattr_destroy(attributes)
		let_go()
		if not pid then
			c.close(fd)
			return nil, "cannot start " .. (command.program_and_arguments[1] or "") .. ": " .. (why and c.strerror(why) or "")
		end
		local self = setmetatable({ fd = fd, pid = pid, on = on, queue = {}, waiting = 0, is_held = false, is_silent = false, is_over = false }, Program)
		--: is(self.fd, Optional(libc.Descriptor)); is(self.queue, List(String)); is(self.on, On)
		local id, first_look = pid, options.now_ms()
		local function finish()
			local gone, status = c.waitpid(id, c.WNOHANG)
			if gone == 0 then return socket.schedule(finish, options.now_ms() + 5) end
			-- WIFSIGNALED, WTERMSIG and WEXITSTATUS of sys/wait.h.
			local signal = (status or 0) % 128
			local ending = { code = signal == 0 and math.floor((status or 0) / 256) % 256 or nil, signal = signal > 0 and signal or nil }
			--: is(ending, Ending)
			first_look = options.now_ms()
			local function last_words()
				-- What was written before the end is still there, also if nobody was listening.
				if not self.is_held and self:read() or options.now_ms() - first_look > AFTER_END_MS and not self.is_held then
					if self.is_over then return end
					self.is_over = true
					self:close()
					on.on_exit(ending)
				else
					socket.schedule(last_words, options.now_ms() + 2)
				end
			end
			last_words()
		end
		local stop = options.watch(id, finish)
		if not stop then socket.schedule(finish, options.now_ms() + 5) end
		self:watch()
		return self
	end
	--: extends(Program, starting.TerminalProcess)
	--: is(start, starting.StartTerminalProcess)
	return start
end
