-- Runs programs, on Linux. Nothing here waits: what a program writes and how it ends is told while a recv or sockets.wait waits.
--
--   commands(opts) -> { place, open }; opts: { c, memory, socket, now_ms, environment, shut_in }: as linux.system has them.
--     environment: "NAME=value", what every program gets; shut_in: a Wall, or nil: programs may then do all that the user may
--   place(path, access) -> a Place (commands.places), which is what a program can be given
--   open(path) -> a Program, or nil, why and a Refusal. path: absolute. Whoever has a Program can run that one and no other
--   Program: name. is_shut_in: whether a Wall is around it, so that it gets at nothing but the places it is given, and at the network only if a How says so
--     run(call, how, on) -> a Run, or nil, why and a Refusal; call: of commands.words; how: How; on: On
--   Run: write(bytes), finish_input(), waiting() -> bytes that the program hasn't taken yet
--     hold(), go_on(): the program has to wait once its pipes are full, so nothing piles up here
--     stop(): asks it to end, and ends it if it hasn't after a while. The Ending says that it was stopped
--
-- On other systems this file is another one; the parts in commands/ stay.
local libc = require("c.libc")
local descriptors_of = require("linux.descriptors")
local files_of = require("linux.files")
local memories = require("bind.memory")
local path = require("path")
local places_of = require("commands.places")
local sockets = require("linux.sockets")
local words = require("commands.words")

--: local Call = words.Call
--: local Place = places_of.Place

-- Why it can't be started: it isn't there, it may not be, or it could be later ("not_now": no memory, too many processes or files, or
-- the program is being replaced).
--: Refusal = OneOf("missing", "not_allowed", "not_now", "wrong")
-- The program that shuts others in, bubblewrap. reads: directories that every program may read, such as those with libraries
--: Wall = { path = String, reads = List(String) }
-- directory: where it runs. environment: more than all get. input: whether write is used; without, there's nothing to read.
-- network: whether it may use it, which only a Wall can refuse. notes_files: whether the Ending says which files changed. limits: nil: none
--: How = { directory = Place, environment = Optional(List(String)), input = Optional(Boolean), on_3_and_4 = Optional(Boolean), network = Optional(Boolean), notes_files = Optional(Boolean), limits = Optional(Limits) }
-- memory_bytes: how much each of its processes can write to in memory; asking for more fails, and most programs end then. In a Wall, that's also how much there can be in its /tmp. seconds: it's
-- stopped after so many; nil: it can go on. It's for programs that take more than they should, and no wall for one that wants to: it can start others
--: Limits = { memory_bytes = Number, seconds = Optional(Number) }
-- on_3_and_4: whether the program reads what is written to it from its descriptor 3 and writes its output to 4, as web engines do. What it writes to 1 is lost then.
-- name: below its place. is_whole: whether all files could be looked at
--: Change = { path = String, how = OneOf("new", "changed", "gone") }
--: Changes = { list = List(Change), is_whole = Boolean }
-- code: what it returned, or nil if a signal ended it. stopped: whether stop() was called. is_too_long: whether it was stopped after the seconds of its limits. files: if they were to be noted
--: Ending = { code = Optional(Number), signal = Optional(Number), stopped = Boolean, is_too_long = Boolean, ms = Number, files = Optional(Changes) }
-- output: its descriptor 1. said: its descriptor 2, which people are to read. A run without `output` drops it
--: On = { output = Optional(Function({ String }, {})), said = Optional(Function({ String }, {})), ended = Function({ Ending }, {}) }
--: Options = { c = libc.Library, memory = memories.Memory, socket = sockets.M, now_ms = Function({}, { Number }), environment = List(String), shut_in = Optional(Wall) }
--: Seen = { size = Number, mtime = Number, mtime_ns = Number }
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
local function limited(limits) return { SHELL, "-c", ('ulimit -d %d && exec "$0" "$@"'):format(math.max(1, math.floor(limits.memory_bytes / 1024))) } end
--: is_function(limited, { Limits }, { List(String) })

return function(opts)
	--: is(opts, Options)
	local c, socket = opts.c, opts.socket
	local descriptors = descriptors_of(c, opts.memory, socket.watch)
	local files = files_of(c, opts.memory)
	local places = places_of()
	local M = {}
	M.place = places.give

	local function refusal(reason)
		--: is(reason, Optional(Number))
		if reason == c.ENOENT or reason == c.ENOTDIR then return "missing" end
		if reason == c.EACCES or reason == c.EPERM then return "not_allowed" end
		if reason == c.EAGAIN or reason == c.ENOMEM or reason == c.EMFILE or reason == c.ENFILE or reason == c.ETXTBSY then return "not_now" end
		return "wrong"
	end
	--: is_function(refusal, { Optional(Number) }, { Refusal })

	-- What is there now, in the places that a program may write to.
	local function snapshot(wanted)
		--: is(wanted, List(Place))
		local seen = {} --: is(seen, Map(String, Seen))
		local count, is_whole = 0, true
		local function look(at)
			--: is(at, String)
			local kind = files.kind(at)
			if not kind then return end
			count = count + 1
			if count > MOST_FILES then
				is_whole = false
				return
			end
			if kind == "dir" and not files.is_link(at) then
				for _, entry in ipairs(files.list(at) or {}) do
					if count <= MOST_FILES then look(path.join(at, entry.name)) end
				end
			else
				local stat = files.stat(at)
				if stat then seen[at] = { size = stat.size, mtime = stat.mtime, mtime_ns = stat.mtime_ns } end
			end
		end
		--: is_function(look, { String }, {})
		for _, place in ipairs(wanted) do look(place.path) end
		return { files = seen, is_whole = is_whole }
	end
	--: is_function(snapshot, { List(Place) }, { Snapshot })

	local function compare(before, after)
		--: is(before, Snapshot)
		--: is(after, Snapshot)
		local list = {} --: is(list, List(Change))
		for at, now in pairs(after.files) do
			local then_ = before.files[at]
			if not then_ then list[#list + 1] = { path = at, how = "new" }
			elseif then_.size ~= now.size or then_.mtime ~= now.mtime or then_.mtime_ns ~= now.mtime_ns then list[#list + 1] = { path = at, how = "changed" } end
		end
		for at in pairs(before.files) do
			if not after.files[at] then list[#list + 1] = { path = at, how = "gone" } end
		end
		table.sort(list, function(a, b) return a.path < b.path end)
		return { list = list, is_whole = before.is_whole and after.is_whole }
	end
	--: is_function(compare, { Snapshot, Snapshot }, { Changes })

	-- A pipe whose one end is ours and doesn't block; the program's does, as it expects.
	local function pipe(for_input)
		--: is(for_input, Boolean)
		local read, write, reason = c.pipe2(c.O_CLOEXEC)
		if not read or not write then return nil, nil, reason end
		c.fcntl_F_SETFL(for_input and write or read, c.O_NONBLOCK)
		return read, write, nil
	end
	--: is_function(pipe, { Boolean }, { Optional(libc.Descriptor), Optional(libc.Descriptor), Optional(Number) })

	-- What bubblewrap is given so that the program sees only what it was handed.
	local function shut(wall, program, call, how)
		--: is(wall, Wall)
		--: is(program, String)
		--: is(call, Call)
		--: is(how, How)
		local list = { "bwrap", "--unshare-all", "--die-with-parent", "--proc", "/proc", "--dev", "/dev" }
		local function add(...)
			for _, word in ipairs({ ... }) do list[#list + 1] = word end
		end
		local limits = how.limits
		if limits then add("--size", ("%d"):format(limits.memory_bytes)) end
		add("--tmpfs", "/tmp")
		if how.network then add("--share-net") end
		for _, at in ipairs(wall.reads) do add("--ro-bind-try", at, at) end
		local bound = {} --: is(bound, Map(String, String))
		local wanted = { how.directory } --: is(wanted, List(Place))
		for _, place in ipairs(call.places) do wanted[#wanted + 1] = place end
		-- What may be written to comes last, as the later one counts.
		for _, access in ipairs({ "read", "write" }) do
			for _, place in ipairs(wanted) do
				if place.access == access and bound[place.root] ~= access then
					add(access == "read" and "--ro-bind" or "--bind", place.root, place.root)
					bound[place.root] = access
				end
			end
		end
		add("--chdir", how.directory.path, "--")
		if limits then for _, word in ipairs(limited(limits)) do add(word) end end
		add(program)
		return list
	end

	local Run = {}
	Run.__index = Run

	local function send(self)
		--: is(self, Run)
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
				return socket.watch(fd, function() send(self) end, "write")
			elseif reason ~= c.EINTR then
				-- It doesn't read any more, which is no failure: `head` does that.
				self.queue, self.queued, self.is_input_done = {}, 0, true
			end
		end
		socket.watch(fd, nil, nil)
		if self.is_input_done then
			c.close(fd)
			self.to = nil
		end
	end
	--: is_function(send, { Run }, {})

	function Run:write(bytes)
		--: is(bytes, String)
		if self.is_input_done or bytes == "" then return end
		self.queue[#self.queue + 1] = bytes
		self.queued = self.queued + #bytes
		send(self)
	end
	function Run:finish_input()
		self.is_input_done = true
		send(self)
	end
	function Run:waiting() return self.queued end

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
				socket.watch(fd, nil, nil)
				c.close(fd)
				self.from[which] = nil
				self.look_ms = FIRST_LOOK
				return self.look()
			elseif reason == c.EAGAIN then return end
		end
	end

	function Run:hold()
		self.is_held = true
		for _, fd in pairs(self.from) do socket.watch(fd, nil, nil) end
	end
	function Run:go_on()
		if not self.is_held then return end
		self.is_held = false
		for which, fd in pairs(self.from) do socket.watch(fd, function() take(self, which) end) end
	end

	function Run:stop()
		if self.is_over or self.stop_at then return end
		self.stop_at = opts.now_ms() + GRACE_MS
		c.kill(-self.pid, c.SIGTERM)
		self:go_on()
		self.look_ms = FIRST_LOOK
		self.look()
	end

	local Program = {}
	Program.__index = Program

	function Program:run(call, how, on)
		--: is(call, Call)
		--: is(how, How)
		--: is(on, On)
		if call.program ~= self.name then return nil, "this is " .. self.name .. ", and the call is for " .. call.program, "wrong" end
		local writable = {} --: is(writable, List(Place))
		local handed = { how.directory } --: is(handed, List(Place))
		for _, place in ipairs(call.places) do handed[#handed + 1] = place end
		for _, place in ipairs(handed) do
			if not places.is_given(place) then return nil, "nobody gave " .. place.path, "not_allowed" end
			if place.access == "write" then writable[#writable + 1] = place end
		end
		local wall, limits, start, arguments = opts.shut_in, how.limits, self.path, { self.name }
		--: is(arguments, List(String))
		if wall then start, arguments = wall.path, shut(wall, self.path, call, how)
		elseif limits then
			start, arguments = SHELL, limited(limits)
			arguments[#arguments + 1] = self.path
		end
		for _, word in ipairs(call.words) do arguments[#arguments + 1] = word end
		local environment = {} --: is(environment, List(String))
		for _, entry in ipairs(opts.environment) do environment[#environment + 1] = entry end
		for _, entry in ipairs(how.environment or {}) do environment[#environment + 1] = entry end

		local open, trouble = files.list("/proc/self/fd")
		if not open then return nil, trouble, "wrong" end
		local before = how.notes_files and snapshot(writable) or nil
		local opened = {} --: is(opened, List(libc.Descriptor))
		local function give_up(reason, what)
			--: is(reason, Optional(Number))
			--: is(what, String)
			for _, fd in ipairs(opened) do c.close(fd) end
			return nil, what .. ": " .. (reason and c.strerror(reason) or "no reason given"), refusal(reason)
		end
		--: is_function(give_up, { Optional(Number), String }, { Optional(Run), String, Refusal })
		-- It takes 3 and 4 if they are free. If one of the pipes were these, it would be gone before the program has it.
		local spare_read, spare_write = nil, nil --: is(spare_read, Optional(libc.Descriptor)); is(spare_write, Optional(libc.Descriptor))
		if how.on_3_and_4 then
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
		if how.input then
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
			if in_read and not how.on_3_and_4 then ok, why = c.posix_spawn_file_actions_adddup2(actions, in_read, 0)
			else ok, why = c.posix_spawn_file_actions_addopen(actions, 0, "/dev/null", c.O_RDONLY, 0) end
		end
		if ok then
			if how.on_3_and_4 then ok, why = c.posix_spawn_file_actions_addopen(actions, 1, "/dev/null", c.O_RDONLY, 0)
			else ok, why = c.posix_spawn_file_actions_adddup2(actions, out_write, 1) end
		end
		if ok then ok, why = c.posix_spawn_file_actions_adddup2(actions, said_write, 2) end
		for _, entry in ipairs(open) do
			local fd = tonumber(entry.name) or 0
			if ok and fd > 2 then ok, why = c.posix_spawn_file_actions_addclose(actions, fd) end
		end
		if how.on_3_and_4 and in_read then
			if ok then ok, why = c.posix_spawn_file_actions_adddup2(actions, in_read, 3) end
			if ok then ok, why = c.posix_spawn_file_actions_adddup2(actions, out_write, 4) end
		end
		if ok and not wall then ok, why = c.posix_spawn_file_actions_addchdir_np(actions, how.directory.path) end
		local began = opts.now_ms()
		local pid = nil --: is(pid, Optional(Number))
		if ok then pid, why = c.posix_spawn(start, actions, attributes, arguments, environment) end
		c.posix_spawn_file_actions_destroy(actions)
		c.posix_spawnattr_destroy(attributes)
		if not pid then return give_up(why, "cannot start " .. self.name) end
		local id = pid
		if spare_read then c.close(spare_read) end
		if spare_write then c.close(spare_write) end
		c.close(out_write)
		c.close(said_write)
		if in_read then c.close(in_read) end

		local run = setmetatable({ pid = id, from = { out_read, said_read }, told = {}, to = in_write, queue = {}, queued = 0, is_input_done = false, is_held = false, is_over = false, is_too_long = false, stop_at = nil,
			look_ms = FIRST_LOOK, look = function() end, room = opts.memory.Bytes(CHUNK) }, Run)
		--: is(run.from, Map(Number, libc.Descriptor))
		--: is(run.told, Map(Number, Function({ String }, {})))
		--: is(run.to, Optional(libc.Descriptor))
		--: is(run.queue, List(String))
		--: is(run.stop_at, Optional(Number))
		if on.output then run.told[1] = on.output end
		if on.said then run.told[2] = on.said end
		local ending, ended_at = nil, 0 --: is(ending, Optional(Ending))
		function run.look()
			local now = opts.now_ms()
			if run.is_over then return end
			if not ending then
				local gone, status = c.waitpid(id, c.WNOHANG)
				if gone == 0 then
					local seconds = limits and limits.seconds
					if seconds and not run.stop_at and now - began >= seconds * 1000 then
						run.is_too_long = true
						return run:stop()
					end
					if run.stop_at and now >= run.stop_at then c.kill(-id, c.SIGKILL) end
					socket.wake(run.look, now + run.look_ms)
					run.look_ms = math.min(run.look_ms * 2, LAST_LOOK)
					return
				end
				-- WIFSIGNALED, WTERMSIG and WEXITSTATUS of sys/wait.h.
				local signal = (status or 0) % 128
				ended_at = now
				ending = { code = signal == 0 and math.floor((status or 0) / 256) % 256 or nil, signal = signal > 0 and signal or nil, stopped = run.stop_at ~= nil and not run.is_too_long, is_too_long = run.is_too_long, ms = now - began, files = nil }
				-- What it started and left behind goes with it if it was told to stop.
				if run.stop_at then c.kill(-id, c.SIGKILL) end
			end
			-- The last it wrote may still be in the pipes.
			if next(run.from) and (run.is_held or now - ended_at < LEFT_OPEN_MS) then return socket.wake(run.look, now + FIRST_LOOK * 5) end
			run.is_over = true
			socket.wake(run.look, nil)
			for _, fd in pairs(run.from) do
				socket.watch(fd, nil, nil)
				c.close(fd)
			end
			run.from = {}
			run:finish_input()
			local told = ending
			if before and told then told.files = compare(before, snapshot(writable)) end
			if told then on.ended(told) end
		end
		socket.watch(out_read, function() take(run, 1) end)
		socket.watch(said_read, function() take(run, 2) end)
		socket.wake(run.look, began + FIRST_LOOK)
		return run
	end
	--: is_function(Program.run, { Program, Call, How, On }, { Optional(Run), Optional(String), Optional(Refusal) })

	function M.open(where)
		--: is(where, String)
		if not path.is_abs(where) then return nil, "a program needs an absolute path", "wrong" end
		if files.kind(where) ~= "file" then return nil, where .. " isn't there", "missing" end
		return setmetatable({ path = where, name = where:match("[^/]*$") or where, is_shut_in = opts.shut_in ~= nil }, Program)
	end
	--: is_function(M.open, { String }, { Optional(Program), Optional(String), Optional(Refusal) })

	return M
end
