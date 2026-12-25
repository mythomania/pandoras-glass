-- Programs that read what strangers made, each in a process of its own to which
-- the kernel refuses nearly everything else (docs/media.md, "The process that decodes").
--
--   processes(opts) -> start; opts: { c, memory, architecture, root, socket,
--     read_file, now_ms, log }: as linux.system has them; socket: linux.sockets
--   start({ directory, module, libraries, film, limits, start_ms }) -> a
--     Process, or nil and why. directory, module, libraries: as in start.lua;
--     film: a file for it to read, or nil. The descriptor stays the caller's, and
--     where it is in the file has nothing to do with where the process is;
--     limits: of locked.lock; start_ms: how long it may take until it's locked
--   Process:
--     ask(numbers, text, most_ms, done): done(answer, why) runs while a recv
--       waits: with { numbers, text }, or with nil and why it has none. It may
--       calculate for most_ms to find the answer, all its threads together: one
--       question after the other. If that isn't enough, the process is ended, and
--       with it all that was asked. Waiting for a slow disk doesn't count, but
--       if it neither calculates nor reads for 30 seconds, it is ended as well
--     calculated_ms() -> for how long it has calculated so far, in steps of 10
--     read(at, into) -> whether the file in its memory has bytes for all of
--       `into` (bind.memory's Bytes) from byte `at`, which are there then. They
--       can be anything, and change while it answers a question
--     problem() -> why it is no longer there, or nil
--     is_doubly_locked() -> whether Landlock helps, once it has answered
--     close(): ends it
local libc = require("c.libc")
local memories = require("bind.memory")
local lock = require("locked.lock")
local message = require("locked.message")
local sockets = require("linux.sockets")

-- Until a process that was told to end is gone, it's asked about this often (ms).
local REAP_MS = 10
-- How long one that closed its socket has until it's told to end.
local LEAVE_MS = 200
-- How often one that hasn't answered yet is looked after, and after which time without any sign it won't answer any more.
local LOOK_MS, STILL_MS = 1000, 30000
-- What times in /proc/<pid>/stat are counted in: 100 a second for every program (USER_HZ in include/asm-generic/param.h).
local TICK_MS = 10

--: Options = { c = libc.Library, memory = memories.Memory, architecture = String, root = String, socket = sockets.M, read_file = Function({ String }, { Optional(String) }), now_ms = Function({}, { Number }), log = Function({ String }, {}) }
--: Work = { directory = String, module = String, libraries = List(String), film = Optional(libc.Descriptor), limits = lock.Limits, start_ms = Number }
--: Done = Function({ Optional(message.Message), Optional(String) }, {})
--: Question = { bytes = String, most_ms = Number, done = Done }

local Process = {}
Process.__index = Process

local ended, next_question

-- Told what it asked, in the middle of other work, which goes on if that fails.
local function tell(self, done, answer, why)
	--: is(self, Process)
	--: is(done, Done)
	--: is(answer, Optional(message.Message))
	--: is(why, Optional(String))
	local ok, trouble = attempt(function()
		done(answer, why)
		return true
	end)
	if not ok then self.opts.log(trouble or "") end
end

-- Asks for its end until it's there. kill_at: when it's told to, or nil if it
-- has been. told: gets how it ended, for people.
local function reap(self, kill_at, told)
	--: is(self, Process)
	--: is(kill_at, Optional(Number))
	--: is(told, Function({ String }, {}))
	local c, opts = self.opts.c, self.opts
	local function step()
		local pid, status = c.waitpid(self.pid, c.WNOHANG)
		if pid == 0 then
			local now = opts.now_ms()
			if kill_at and now >= kill_at then
				kill_at = nil
				c.kill(self.pid, c.SIGKILL)
			end
			return opts.socket.wake(step, now + REAP_MS)
		end
		-- WIFSIGNALED, WTERMSIG and WEXITSTATUS of sys/wait.h.
		local signal = (status or 0) % 128
		told(not pid and "it ended" or signal > 0 and "signal " .. signal .. " ended it"
			or "it ended with " .. math.floor((status or 0) / 256) % 256)
	end
	step()
end

-- For how long it has calculated (ms), and how many bytes it has read. Also of one that has just ended. Nil if this system doesn't
-- say, as with a /proc that hides it.
local function progress(self)
	--: is(self, Process)
	local stat = self.opts.read_file("/proc/" .. self.pid .. "/stat")
	-- Its name can have spaces and parentheses. Then utime and stime are the 12th and 13th (proc_pid_stat.5).
	local rest = stat and stat:match("^.*%) (.*)$")
	local user, system = (rest or ""):match("^" .. ("%S+ "):rep(11) .. "(%d+) (%d+)")
	local io = self.opts.read_file("/proc/" .. self.pid .. "/io")
	local calculated = user and system and (tonumber(user) or 0) + (tonumber(system) or 0)
	return calculated and calculated * TICK_MS or nil, tonumber((io or ""):match("rchar: (%d+)") or 0) or 0
end
--: is_function(progress, { Process }, { Optional(Number), Number })

-- From now on it has most_ms for what it does next.
local function give_time(self, most_ms)
	--: is(self, Process)
	--: is(most_ms, Number)
	local now = self.opts.now_ms()
	self.most_ms, self.began_at, self.changed_at = most_ms, now, now
	self.calculated, self.read_bytes = progress(self)
	self.calculated_before = self.calculated or 0
	self.opts.socket.wake(self.on_time, now + math.min(most_ms, LOOK_MS))
end

-- Nothing is asked or read any more. why: for all that still wait.
function ended(self, why)
	--: is(self, Process)
	--: is(why, String)
	if self.why then return end
	self.why = why
	self.opts.socket.wake(self.on_time, nil)
	self.conn:close()
	local place, questions = self.place, self.questions
	if place then self.opts.c.close(place) end
	self.place, self.questions = nil, {}
	for _, question in ipairs(questions) do tell(self, question.done, nil, why) end
end

local function stop(self, why)
	--: is(self, Process)
	--: is(why, String)
	if self.why or self.is_leaving then return ended(self, why) end
	self.opts.c.kill(self.pid, self.opts.c.SIGKILL)
	reap(self, nil, function() end)
	ended(self, why)
end

function next_question(self)
	--: is(self, Process)
	local question = self.questions[1]
	if not question or not self.is_ready then return end
	give_time(self, question.most_ms)
	-- There is room for it, as it's the only one. If the other side is gone, a
	-- recv says so.
	self.conn:send(question.bytes)
end

-- One message. Returns false if it isn't one that can come now.
local function hear(self, said, fds)
	--: is(self, Process)
	--: is(said, message.Message)
	--: is(fds, List(libc.Descriptor))
	if said.kind == "p" and not self.place and not self.is_ready and #fds == 1 then
		self.place = table.remove(fds)
		return true
	elseif #fds > 0 then
		return false
	elseif said.kind == "r" and self.place and not self.is_ready then
		self.is_ready, self.by_landlock = true, said.numbers[1] == 1
		self.opts.socket.wake(self.on_time, nil)
		next_question(self)
		return true
	elseif said.kind == "e" and not self.is_ready then
		stop(self, "it can't start: " .. said.text)
		return true
	elseif not self.is_ready or said.kind ~= "a" and said.kind ~= "e" or not self.questions[1] then
		return false
	end
	local question = table.remove(self.questions, 1)
	self.opts.socket.wake(self.on_time, nil)
	next_question(self)
	if question then
		tell(self, question.done, said.kind == "a" and said or nil, said.kind == "e" and said.text or nil)
	end
	return true
end

local function receive(self)
	--: is(self, Process)
	local got = self.conn:recv(message.SIZE - #self.heard, 0)
	if not got then
		-- It closed the socket, and most likely ends now, or has, which says more.
		self.is_leaving = true
		self.opts.socket.watch(self.fd, nil)
		return reap(self, self.opts.now_ms() + LEAVE_MS, function(how) ended(self, how) end)
	end
	self.heard = self.heard .. got.data
	for _, fd in ipairs(got.fds) do self.fds[#self.fds + 1] = fd end
	if #self.heard < message.SIZE and #self.fds <= 1 then return end
	local said, fds = message.read(self.heard), self.fds
	self.heard, self.fds = "", {}
	if not said or not hear(self, said, fds) then
		for _, fd in ipairs(fds) do self.opts.c.close(fd) end
		stop(self, "it sent nonsense")
	end
end

function Process:ask(numbers, text, most_ms, done)
	--: is(done, Done)
	local why = self.why
	if why then
		self.opts.socket.wake(function() done(nil, why) end, self.opts.now_ms())
		return
	end
	local question = { bytes = message.write("q", numbers, text), most_ms = most_ms, done = done }
	--: is(question, Question)
	self.questions[#self.questions + 1] = question
	if #self.questions == 1 then next_question(self) end
end

function Process:read(at, into)
	--: is(into, memories.Bytes)
	local c, place, got = self.opts.c, self.place, 0
	while place and got < into:size() do
		local n, reason = c.pread(place, into:part(got, into:size() - got), at + got)
		if n == 0 or not n and reason ~= c.EINTR then return false end
		got = got + (n or 0)
	end
	return place ~= nil
end

function Process:calculated_ms() return self.why and 0 or (progress(self)) or 0 end

function Process:problem() return self.why end

function Process:is_doubly_locked() return self.by_landlock end

function Process:close() stop(self, "it was closed") end

return function(opts)
	--: is(opts, Options)
	local c = opts.c
	local files = require("linux.files")(c, opts.memory)
	local bin = opts.root .. "/bin/"
	local loader = bin .. "ld-musl-" .. opts.architecture .. ".so.1"
	local luajit = bin .. (opts.architecture == "aarch64" and "luajit-aarch64-bin" or "luajit-bin")

	-- The process, with the film as its descriptor 0, where FFmpeg looks for it (fd_open in libavformat/file.c), `theirs`
	-- as 3, and nothing else that is open here. Returns its id, or nil and why.
	local function spawn(work, theirs)
		--: is(work, Work)
		--: is(theirs, libc.Descriptor)
		local arguments = { "luajit", luajit, opts.root .. "/lua/locked/start.lua", opts.root, work.directory, work.module,
			("%d"):format(c.getpid()), ("%d"):format(work.limits.memory), ("%d"):format(work.limits.file) }
		for _, library in ipairs(work.libraries) do arguments[#arguments + 1] = library end
		local open, trouble = files.list("/proc/self/fd")
		if not open then return nil, trouble end
		local _, actions = c.posix_spawn_file_actions_init()
		-- What is written to 1 and 2 goes nowhere, as they are opened for reading only.
		local paths, film = { [0] = "/dev/null", "/dev/null", "/dev/null" }, work.film
		local ok, reason = true, nil
		--: is(ok, Boolean); is(reason, Optional(Number))
		if film then
			-- First, as 3 can be the film. Opened anew, it has a position of its own, which FFmpeg moves.
			ok, reason = c.posix_spawn_file_actions_adddup2(actions, film, 0)
			paths[0] = "/proc/self/fd/0"
		end
		for fd = 0, 2 do
			if ok then ok, reason = c.posix_spawn_file_actions_addopen(actions, fd, paths[fd] or "", c.O_RDONLY, 0) end
		end
		if ok then ok, reason = c.posix_spawn_file_actions_adddup2(actions, theirs, 3) end
		-- Those without O_CLOEXEC too, such as what this program was started with.
		for _, entry in ipairs(open) do
			local fd = tonumber(entry.name) or 0
			if ok and fd > 3 then ok, reason = c.posix_spawn_file_actions_addclose(actions, fd) end
		end
		local pid
		if ok then pid, reason = c.posix_spawn(loader, actions, nil, arguments, {}) end
		c.posix_spawn_file_actions_destroy(actions)
		return pid, not pid and "cannot start a process: " .. (reason and c.strerror(reason) or "") or nil
	end

	local function start(work)
		--: is(work, Work)
		local ours, theirs, reason = c.socketpair(c.AF_UNIX, c.SOCK_STREAM + c.SOCK_CLOEXEC, 0)
		if not ours or not theirs then return nil, "cannot make sockets: " .. (reason and c.strerror(reason) or "") end
		local pid, why = spawn(work, theirs)
		c.close(theirs)
		if not pid then
			c.close(ours)
			return nil, why
		end
		-- heard, fds: of a message that isn't whole yet. is_leaving: the socket is
		-- closed, and its end is waited for. why: it's no longer there.
		local self = setmetatable({ opts = opts, pid = pid, conn = opts.socket.socket(ours), fd = ours, heard = "", fds = {},
			questions = {}, place = nil, is_ready = false, by_landlock = false, is_leaving = false, why = nil,
			on_time = function() end, most_ms = 0, began_at = 0, changed_at = 0, calculated = 0, calculated_before = 0, read_bytes = 0 }, Process)
		--: is(self.fds, List(libc.Descriptor))
		--: is(self.questions, List(Question))
		--: is(self.place, Optional(libc.Descriptor))
		--: is(self.why, Optional(String))
		--: is(self.calculated, Optional(Number))
		function self.on_time()
			local now = opts.now_ms()
			local calculated, read_bytes = progress(self)
			if calculated ~= self.calculated or read_bytes ~= self.read_bytes then self.changed_at = now end
			self.calculated, self.read_bytes = calculated, read_bytes
			local spent = calculated and calculated - self.calculated_before or now - self.began_at
			if spent >= self.most_ms then return stop(self, "it took too long") end
			if now - self.changed_at >= STILL_MS then return stop(self, "it has done nothing for 30 seconds") end
			opts.socket.wake(self.on_time, now + math.max(TICK_MS, math.min(self.most_ms - spent, LOOK_MS)))
		end
		opts.socket.watch(ours, function() receive(self) end)
		give_time(self, work.start_ms)

		return self
	end
	--: is_function(start, { Work }, { Optional(Process), Optional(String) })
	return start
end
