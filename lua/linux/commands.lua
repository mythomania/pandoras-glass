-- Runs programs, on Linux. Nothing here waits: what a program writes and how it ends is told while a recv or sockets.wait waits.
--
--   commands(opts) -> { place, open }; opts: { c, memory, socket, now_ms, environment, shut_in, watch_process }: as linux.system has them.
--     environment: "NAME=value", what every program gets; shut_in: a Wall, or nil: programs may then do all that the user may
--     watch_process: linux.watcher's process, which tells when a program has ended, for those that run for long. nil: it's asked again and again
--   what it gives is commands.process_runner's Commands
local libc = require("c.libc")
local descriptors_of = require("linux.descriptors")
local files_of = require("linux.files")
local memories = require("bind.memory")
local path = require("path")
local places_of = require("commands.path_capabilities")
local running = require("commands.process_runner")
local sockets = require("linux.sockets")
local words = require("commands.argument_list")

--: local Call = words.Call
--: local Place = places_of.PathCapability

--: local Refusal = running.StartErrorCode
--: local How = running.RunOptions
--: local Limits = running.ResourceLimits
--: local Change = running.ProcessFileChange
--: local Changes = running.FileChanges
--: local Ending = running.ProcessResult
--: local On = running.ProcessListener
-- The program that shuts others in, bubblewrap. reads: directories that every program may read, such as those with libraries
--: Wall = { path = String, reads = List(String) }
--: Options = { c = libc.Library, memory = memories.Memory, socket = sockets.SocketEventLoop, now_ms = Function({}, { Number }), environment = List(String), shut_in = Optional(Wall), watch_process = Optional(Function({ Number, Function({}, {}) }, { Optional(Function({}, {})), Optional(String) })) }
--: Seen = { size = Number, mtime = Number, mtime_nsec = Number }
--: Snapshot = { files = Map(String, Seen), is_whole = Boolean }

local CHUNK = 65536
-- How much of what a program writes is taken at once before others have their turn.
local MOST_AT_ONCE = 1048576
-- How often it's asked whether it ended (ms): soon at first, as most commands are short.
local FIRST_LOOK, LAST_LOOK = 2, 50
-- How long it has to end by itself after stop, and how long its pipes may stay open after it ended, which another process that it
-- left behind can do.
local GRACE_MS, LEFT_OPEN_MS = 3000, 500
-- More files than this aren't looked at before and after a run.
local MOST_FILES = 5000
-- posix_spawn can't set limits, but every shell can: of the data segment, in KiB, which on Linux is all that is private and can be written to (getrlimit(2), RLIMIT_DATA).
local SHELL = "/bin/sh"
local function limited(limits)
	--: is(limits, Limits)
	--: returns(List(String))
	return { SHELL, "-c", ('ulimit -d %d && exec "$0" "$@"'):format(math.max(1, math.floor(limits.max_memory_bytes / 1024))) }
end

return function(opts)
	--: is(opts, Options)
	local c, socket = opts.c, opts.socket
	local ending = require("linux.termination_signals").create_termination_signals(c)
	local descriptors = descriptors_of.create_descriptor_functions(c, opts.memory, socket.watch_descriptor)
	local files = files_of(c, opts.memory)
	local places = places_of()
	local M = {}
	M.place = places.issue_capability

	local function refusal(reason)
		--: is(reason, Optional(Number))
		--: returns(Refusal)
		if reason == c.ENOENT or reason == c.ENOTDIR then return "missing" end
		if reason == c.EACCES or reason == c.EPERM then return "not_allowed" end
		if reason == c.EAGAIN or reason == c.ENOMEM or reason == c.EMFILE or reason == c.ENFILE or reason == c.ETXTBSY then return "not_now" end
		return "wrong"
	end

	-- What is there now, in the places that a program may write to.
	local function snapshot(wanted)
		--: is(wanted, List(Place))
		--: returns(Snapshot)
		local seen = {} --: is(seen, Map(String, Seen))
		local count, is_whole = 0, true
		local function look(at)
			--: is(at, String)
			--: returns()
			local kind = files.find_file_type(at)
			if not kind then return end
			count = count + 1
			if count > MOST_FILES then
				is_whole = false
				return
			end
			if kind == "dir" and not files.is_link(at) then
				for _, entry in ipairs(files.list_directory(at) or {}) do
					if count <= MOST_FILES then look(path.join(at, entry.name)) end
				end
			else
				local stat = files.stat(at)
				if stat then seen[at] = { size = stat.size, mtime = stat.mtime, mtime_nsec = stat.mtime_nsec } end
			end
		end
		for _, place in ipairs(wanted) do look(place.path) end
		return { files = seen, is_whole = is_whole }
	end

	local function compare(before, after)
		--: is(before, Snapshot)
		--: is(after, Snapshot)
		--: returns(Changes)
		local list = {} --: is(list, List(Change))
		for at, now in pairs(after.files) do
			local then_ = before.files[at]
			if not then_ then list[#list + 1] = { path = at, change_type = "new" }
			elseif then_.size ~= now.size or then_.mtime ~= now.mtime or then_.mtime_nsec ~= now.mtime_nsec then list[#list + 1] = { path = at, change_type = "changed" } end
		end
		for at in pairs(before.files) do
			if not after.files[at] then list[#list + 1] = { path = at, change_type = "gone" } end
		end
		table.sort(list, function(a, b) return a.path < b.path end)
		return { changed_files = list, is_complete = before.is_whole and after.is_whole }
	end

	-- A pipe whose one end is ours and doesn't block; the program's does, as it expects.
	local function pipe(for_input)
		--: is(for_input, Boolean)
		--: returns(Optional(libc.Descriptor), Optional(libc.Descriptor), Optional(Number))
		local read, write, reason = c.pipe2(c.O_CLOEXEC)
		if not read or not write then return nil, nil, reason end
		c.fcntl_F_SETFL(for_input and write or read, c.O_NONBLOCK)
		return read, write, nil
	end

	-- What bubblewrap is given so that the program sees only what it was handed.
	-- handed: the capabilities that were checked, first that of the working directory.
	local function shut(wall, program, call, how, handed)
		--: is(wall, Wall)
		--: is(program, String)
		--: is(call, Call)
		--: is(how, How)
		--: is(handed, List(Place))
		--: returns(List(String))
		local list = { "bwrap", "--unshare-all", "--die-with-parent", "--proc", "/proc", "--dev", "/dev" }
		local function add(...)
			for _, word in ipairs({ ... }) do list[#list + 1] = word end
		end
		local limits = how.resource_limits
		if limits then add("--size", ("%d"):format(limits.max_memory_bytes)) end
		add("--tmpfs", "/tmp")
		if how.allows_network then add("--share-net") end
		for _, at in ipairs(wall.reads) do add("--ro-bind-try", at, at) end
		local bound = {} --: is(bound, Map(String, String))
		-- What may be written to comes last, as the later one counts.
		for _, access in ipairs({ "read", "write" }) do
			for _, place in ipairs(handed) do
				if place.access == access and bound[place.root_path] ~= access then
					add(access == "read" and "--ro-bind" or "--bind", place.root_path, place.root_path)
					bound[place.root_path] = access
				end
			end
		end
		add("--chdir", how.process_working_directory.path, "--")
		if limits then for _, word in ipairs(limited(limits)) do add(word) end end
		add(program)
		return list
	end

	local Run = {}
	Run.__index = Run

	local function send(self)
		--: is(self, Run)
		--: returns()
		local fd = self.to
		if not fd then return end
		while true do
			local first = self.queue[1]
			if not first then break end
			local n, reason = descriptors.write(fd, opts.memory.view(first))
			if n then
				self.queued = self.queued - n
				if n == #first then table.remove(self.queue, 1) else self.queue[1] = first:sub(n + 1) end
			elseif reason == c.EAGAIN then
				return socket.watch_descriptor(fd, function() send(self) end, "write")
			elseif reason ~= c.EINTR then
				-- It doesn't read any more, which is no failure: `head` does that.
				self.queue, self.queued, self.is_input_done = {}, 0, true
			end
		end
		socket.watch_descriptor(fd, nil, nil)
		if self.is_input_done then
			c.close(fd)
			self.to = nil
		end
	end

	function Run:write(bytes)
		--: is(bytes, String)
		--: returns()
		if self.is_input_done or bytes == "" then return end
		self.queue[#self.queue + 1] = bytes
		self.queued = self.queued + #bytes
		send(self)
	end
	function Run:finish_input()
		self.is_input_done = true
		send(self)
	end
	function Run:get_buffered_byte_count() return self.queued end

	-- Takes what a pipe has. told: nil if nobody wants it, but it has to be taken, or the program stands still.
	local function take(self, which)
		--: is(self, Run)
		--: is(which, Number)
		local fd = self.from[which]
		if not fd then return end
		local told = self.told[which]
		local room, got = self.room, 0
		while got < MOST_AT_ONCE and not self.is_held do
			local n, reason = c.read(fd, room)
			if n and n > 0 then
				got = got + n
				if told then told(room:text(0, n)) end
			elseif n == 0 or reason ~= c.EAGAIN and reason ~= c.EINTR then
				socket.watch_descriptor(fd, nil, nil)
				c.close(fd)
				self.from[which] = nil
				self.look_ms = FIRST_LOOK
				return self.look()
			elseif reason == c.EAGAIN then return end
		end
	end

	function Run:pause_reading()
		self.is_held = true
		for _, fd in pairs(self.from) do socket.watch_descriptor(fd, nil, nil) end
	end
	function Run:resume_reading()
		if not self.is_held then return end
		self.is_held = false
		for which, fd in pairs(self.from) do socket.watch_descriptor(fd, function() take(self, which) end) end
		-- If it ended meanwhile, what is left in its pipes is only read now.
		self.ended_at = opts.now_ms()
		socket.schedule(self.look, self.ended_at)
	end

	function Run:stop()
		if self.is_over or self.stop_at then return end
		self.stop_at = opts.now_ms() + GRACE_MS
		c.kill(-self.pid, c.SIGTERM)
		self:resume_reading()
		self.look_ms = FIRST_LOOK
		self.look()
	end

	local Program = {}
	Program.__index = Program

	function Program:run(call, how, on)
		--: is(call, Call)
		--: is(how, How)
		--: is(on, On)
		--: returns(Optional(Run), Optional(String), Optional(Refusal))
		if call.program ~= self.name then return nil, "this is " .. self.name .. ", and the call is for " .. call.program, "wrong" end
		local writable = {} --: is(writable, List(Place))
		local handed = { how.process_working_directory } --: is(handed, List(Place))
		for _, place in ipairs(call.path_capabilities) do handed[#handed + 1] = place end
		for _, place in ipairs(handed) do
			if not places.is_issued_capability(place) then return nil, "nobody gave " .. place.path, "not_allowed" end
			if place.access == "write" then writable[#writable + 1] = place end
		end
		local wall, limits, start, arguments = opts.shut_in, how.resource_limits, self.path, { self.name }
		--: is(arguments, List(String))
		if wall then start, arguments = wall.path, shut(wall, self.path, call, how, handed)
		elseif limits then
			start, arguments = SHELL, limited(limits)
			arguments[#arguments + 1] = self.path
		end
		for _, word in ipairs(call.arguments) do arguments[#arguments + 1] = word end
		local environment = {} --: is(environment, List(String))
		for _, entry in ipairs(opts.environment) do environment[#environment + 1] = entry end
		for _, entry in ipairs(how.environment or {}) do environment[#environment + 1] = entry end

		local open, trouble = files.list_directory("/proc/self/fd")
		if not open then return nil, trouble, "wrong" end
		local before = how.records_file_changes and snapshot(writable) or nil
		local opened = {} --: is(opened, List(libc.Descriptor))
		local function give_up(reason, what)
			--: is(reason, Optional(Number))
			--: is(what, String)
			--: returns(Optional(Run), String, Refusal)
			for _, fd in ipairs(opened) do c.close(fd) end
			return nil, what .. ": " .. (reason and c.strerror(reason) or "unknown error"), refusal(reason)
		end
		-- It takes 3 and 4 if they are free. If one of the pipes were these, it would be gone before the program has it.
		local spare_read, spare_write = nil, nil --: is(spare_read, Optional(libc.Descriptor)); is(spare_write, Optional(libc.Descriptor))
		if how.uses_separate_pipes then
			local spare_reason
			spare_read, spare_write, spare_reason = pipe(false)
			if not spare_read or not spare_write then return give_up(spare_reason, "cannot make a pipe") end
			opened[1], opened[2] = spare_read, spare_write
		end
		local out_read, out_write, reason = pipe(false)
		if not out_read or not out_write then return give_up(reason, "cannot make a pipe") end
		opened[#opened + 1] = out_read
		opened[#opened + 1] = out_write
		local said_read, said_write, second_reason = pipe(false)
		if not said_read or not said_write then return give_up(second_reason, "cannot make a pipe") end
		opened[#opened + 1] = said_read
		opened[#opened + 1] = said_write
		local in_read, in_write, third_reason = nil, nil, nil
		if how.accepts_input then
			in_read, in_write, third_reason = pipe(true)
			if not in_read or not in_write then return give_up(third_reason, "cannot make a pipe") end
			opened[#opened + 1] = in_read
			opened[#opened + 1] = in_write
		end

		local _, actions = c.posix_spawn_file_actions_init()
		local _, attributes = c.posix_spawnattr_init()
		-- A session of its own: all that it starts can be ended with it, and nothing can ask for a password on the terminal that
		-- this program was started in.
		local ok, why = c.posix_spawnattr_setflags(attributes, c.POSIX_SPAWN_SETSID)
		if ok then
			if in_read and not how.uses_separate_pipes then ok, why = c.posix_spawn_file_actions_adddup2(actions, in_read, 0)
			else ok, why = c.posix_spawn_file_actions_addopen(actions, 0, "/dev/null", c.O_RDONLY, 0) end
		end
		if ok then
			if how.uses_separate_pipes then ok, why = c.posix_spawn_file_actions_addopen(actions, 1, "/dev/null", c.O_RDONLY, 0)
			else ok, why = c.posix_spawn_file_actions_adddup2(actions, out_write, 1) end
		end
		if ok then ok, why = c.posix_spawn_file_actions_adddup2(actions, said_write, 2) end
		for _, entry in ipairs(open) do
			local fd = tonumber(entry.name) or 0
			if ok and fd > 2 then ok, why = c.posix_spawn_file_actions_addclose(actions, fd) end
		end
		if how.uses_separate_pipes and in_read then
			if ok then ok, why = c.posix_spawn_file_actions_adddup2(actions, in_read, 3) end
			if ok then ok, why = c.posix_spawn_file_actions_adddup2(actions, out_write, 4) end
		end
		if ok and not wall then ok, why = c.posix_spawn_file_actions_addchdir_np(actions, how.process_working_directory.path) end
		local began = opts.now_ms()
		local pid = nil --: is(pid, Optional(Number))
		if ok then pid, why = ending.spawn_with_unblocked_signals(start, actions, attributes, arguments, environment) end
		c.posix_spawn_file_actions_destroy(actions)
		c.posix_spawnattr_destroy(attributes)
		if not pid then return give_up(why, "cannot start " .. self.name) end
		local id = pid
		if spare_read then c.close(spare_read) end
		if spare_write then c.close(spare_write) end
		c.close(out_write)
		c.close(said_write)
		if in_read then c.close(in_read) end

		local run = setmetatable({ pid = id, from = { out_read, said_read }, told = {}, to = in_write, queue = {}, queued = 0, is_input_done = false, is_held = false, is_over = false, is_too_long = false, stop_at = nil, ended_at = 0,
			look_ms = FIRST_LOOK, look = function() end, room = opts.memory.Bytes(CHUNK) }, Run)
		--: is(run.from, Map(Number, libc.Descriptor))
		--: is(run.told, Map(Number, Function({ String }, {})))
		--: is(run.to, Optional(libc.Descriptor))
		--: is(run.queue, List(String))
		--: is(run.stop_at, Optional(Number))
		if on.on_output then run.told[1] = on.on_output end
		if on.on_stderr then run.told[2] = on.on_stderr end
		local ending, stop_watching = nil, nil --: is(ending, Optional(Ending)); is(stop_watching, Optional(Function({}, {})))
		function run.look()
			local now = opts.now_ms()
			if run.is_over then return end
			if not ending then
				local gone, status = c.waitpid(id, c.WNOHANG)
				if gone == 0 then
					local seconds = limits and limits.max_duration_seconds
					if seconds and not run.stop_at and now - began >= seconds * 1000 then
						run.is_too_long = true
						return run:stop()
					end
					if run.stop_at and now >= run.stop_at then c.kill(-id, c.SIGKILL) end
					if stop_watching then
						local last = run.stop_at or seconds and began + seconds * 1000
						return socket.schedule(run.look, last and math.max(last, now + LAST_LOOK) or nil)
					end
					socket.schedule(run.look, now + run.look_ms)
					run.look_ms = math.min(run.look_ms * 2, LAST_LOOK)
					return
				end
				-- WIFSIGNALED, WTERMSIG and WEXITSTATUS of sys/wait.h.
				local signal = (status or 0) % 128
				run.ended_at = now
				ending = { process_exit_code = signal == 0 and math.floor((status or 0) / 256) % 256 or nil, termination_signal = signal > 0 and signal or nil, was_stopped = run.stop_at ~= nil and not run.is_too_long, has_exceeded_time_limit = run.is_too_long, duration_ms = now - began, file_changes = nil }
				-- What it started and left behind goes with it if it was told to stop.
				if run.stop_at then c.kill(-id, c.SIGKILL) end
			end
			-- The last it wrote may still be in the pipes.
			if next(run.from) and run.is_held then return end
			if next(run.from) and now - run.ended_at < LEFT_OPEN_MS then return socket.schedule(run.look, now + FIRST_LOOK * 5) end
			run.is_over = true
			socket.schedule(run.look, nil)
			for _, fd in pairs(run.from) do
				socket.watch_descriptor(fd, nil, nil)
				c.close(fd)
			end
			run.from = {}
			run:finish_input()
			local told = ending
			if before and told then told.file_changes = compare(before, snapshot(writable)) end
			if told then on.on_exit(told) end
		end
		socket.watch_descriptor(out_read, function() take(run, 1) end)
		socket.watch_descriptor(said_read, function() take(run, 2) end)
		if opts.watch_process then stop_watching = opts.watch_process(id, run.look) end
		socket.schedule(run.look, began + FIRST_LOOK)
		return run
	end

	function M.open(where)
		--: is(where, String)
		--: returns(Optional(Program), Optional(String), Optional(Refusal))
		if not path.is_absolute(where) then return nil, "a program needs an absolute path", "wrong" end
		if files.find_file_type(where) ~= "file" then return nil, where .. " isn't there", "missing" end
		return setmetatable({ path = where, name = where:match("[^/]*$") or where, is_sandboxed = opts.shut_in ~= nil }, Program)
	end

	--: extends(Run, running.RunningProcess); extends(Program, running.Program)
	local own = { create_path_capability = M.place, open = M.open } --: is(own, running.ProgramOpener)
	return own
end
