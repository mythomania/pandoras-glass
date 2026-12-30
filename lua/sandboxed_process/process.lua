-- Programs that read what strangers made, each in a process of its own to which
-- the kernel refuses nearly everything else (docs/media.md, "The process that decodes"). linux.sandboxed_process and windows.sandboxed_process start them.
--
--   processes({ start, wake, now_ms, log }) -> start; start: a StartOther
--   start({ directory, module, libraries, film, readable, limits, start_ms }) -> a
--     Process, or nil and why. directory, module, libraries: as in child_start.lua;
--     film: a file for it to read (files.file_system), or nil. It stays the caller's, and
--     where it is in the file has nothing to do with where the process is;
--     readable: paths of more files that it may read, opened before it's locked. Not a user's files: whatever takes the process over can put what is in them into its answers;
--     limits: how much memory it may have, and how much may be in what it shares with this side (bytes); start_ms: how long it may calculate until it's locked. What only waits to be started has
--     minutes: a virus scanner can read a whole library first, which takes half a minute on a slow computer
--   Process:
--     ask(numbers, text, most_ms, done): done(answer, why) runs while a recv
--       waits: with { numbers, text }, or with nil and why it has none. It may
--       calculate for most_ms to find the answer, all its threads together: one
--       question after the other. If that isn't enough, the process is ended, and
--       with it all that was asked. Waiting for a slow disk doesn't count, but
--       if it neither calculates nor reads for 30 seconds, it is ended as well. Until it has started, nothing of that counts
--     calculated_ms() -> for how long it has calculated so far, in steps of 10
--     read(at, into) -> whether the file in its memory has bytes for all of
--       `into` (bind.memory's Bytes) from byte `at`, which are there then. They
--       can be anything, and change while it answers a question
--     problem() -> why it is no longer there, or nil
--     is_doubly_locked() -> whether all helps that the newest systems have (Landlock on Linux), once it has answered
--     close(): ends it
--   StartOther(work) -> an Other, the process as its system has it, or nil and why; it runs sandboxed_process/child_start.lua, and nothing if it couldn't be shut in
--     hear(handler): runs whenever there is something to read; nil: no more. read(max) -> bytes, "" if there are none now, or nil at the end. write(bytes): there's room for one message
--     settle(kind) -> whether all is right that came with a message of this kind
--     progress() -> for how long it has calculated (ms) and how many bytes it has read, also of one that has just ended; nil if the system doesn't say
--     look(at, into) -> as Process:read
--     leave(most_ms, told): waits for its end, and ends it after that time. told(how it ended). Nil: ends it now
--     close(): lets go of the connection and the memory
local memories = require("bind.memory")
local message = require("sandboxed_process.message")
local on_disk = require("files.file_system")

-- How long one that closed its socket has until it's told to end.
local LEAVE_MS = 200
-- How often one that hasn't answered yet is looked after, and after which time without any sign it won't answer any more.
-- START_STILL_MS: the same until it has started.
local LOOK_MS, STILL_MS, START_STILL_MS = 1000, 30000, 300000
local LEAST_MS = 10

-- compiles: whether LuaJIT may compile in it, which needs memory that can be executed. Only for a module in Lua without a C library: docs/media.md, "What it may still do"
--: Limits = { memory = Number, file = Number, compiles = Optional(Boolean) }
--: ProcessHandle = { set_readable_handler = Function({ Optional(Function({}, {})) }, {}), read = Function({ Number }, { Optional(String) }), write = Function({ String }, {}), accept_message_attachments = Function({ String }, { Boolean }), progress = Function({}, { Optional(Number), Number }), read_shared_memory = Function({ Number, memories.Bytes }, { Boolean }), terminate_after = Function({ Optional(Number), Function({ String }, {}) }, {}), close = Function({}, {}) }
--: StartProcess = Function({ SandboxedProcessOptions }, { Optional(ProcessHandle), Optional(String) })
--: Options = { start = StartProcess, schedule = Function({ Function({}, {}), Optional(Number) }, {}), now_ms = Function({}, { Number }), log = Function({ String }, {}) }
--: SandboxedProcessOptions = { directory = String, module = String, libraries = List(String), film = Optional(on_disk.File), readable = List(String), limits = Limits, start_ms = Number }
--: AnswerCallback = Function({ Optional(message.Message), Optional(String) }, {})
--: Question = { bytes = String, most_ms = Number, done = AnswerCallback }

local Process = {}
Process.__index = Process

local ended, next_question

-- Told what it asked, in the middle of other work, which goes on if that fails.
local function tell(self, done, answer, why)
	--: is(self, Process)
	--: is(done, AnswerCallback)
	--: is(answer, Optional(message.Message))
	--: is(why, Optional(String))
	--: returns()
	local ok, trouble = pcall(function()
		done(answer, why)
	end)
	if not ok then self.opts.log(trouble) end
end

-- From now on it has most_ms for what it does next.
local function give_time(self, most_ms)
	--: is(self, Process)
	--: is(most_ms, Number)
	--: returns()
	local now = self.opts.now_ms()
	self.most_ms, self.began_at, self.changed_at = most_ms, now, now
	self.calculated, self.read_bytes = self.other.progress()
	self.calculated_before = self.calculated or 0
	self.opts.schedule(self.on_time, now + math.min(most_ms, LOOK_MS))
end

-- Nothing is asked or read any more. why: for all that still wait.
function ended(self, why)
	--: is(self, Process)
	--: is(why, String)
	--: returns()
	if self.why then return end
	self.why = why
	self.opts.schedule(self.on_time, nil)
	self.other.close()
	local questions = self.questions
	self.questions = {}
	for _, question in ipairs(questions) do tell(self, question.done, nil, why) end
end

local function stop(self, why)
	--: is(self, Process)
	--: is(why, String)
	--: returns()
	if self.why or self.is_leaving then return ended(self, why) end
	self.other.terminate_after(nil, function() end)
	ended(self, why)
end

function next_question(self)
	--: is(self, Process)
	--: returns()
	local question = self.questions[1]
	if not question or not self.is_ready then return end
	give_time(self, question.most_ms)
	-- There is room for it, as it's the only one. If the other side is gone, a
	-- recv says so.
	self.other.write(question.bytes)
end

-- One message. Returns false if it isn't one that can come now.
local function hear(self, said)
	--: is(self, Process)
	--: is(said, message.Message)
	--: returns(Boolean)
	if not self.other.accept_message_attachments(said.kind) then return false end
	if said.kind == "p" then return not self.is_ready end
	if said.kind == "r" and not self.is_ready then
		self.is_ready, self.is_doubly = true, said.numbers[1] == 1
		self.opts.schedule(self.on_time, nil)
		next_question(self)
		return true
	elseif said.kind == "e" and not self.is_ready then
		stop(self, "it can't start: " .. said.text)
		return true
	elseif not self.is_ready or said.kind ~= "a" and said.kind ~= "e" or not self.questions[1] then
		return false
	end
	local question = table.remove(self.questions, 1)
	self.opts.schedule(self.on_time, nil)
	next_question(self)
	if question then
		tell(self, question.done, said.kind == "a" and said or nil, said.kind == "e" and said.text or nil)
	end
	return true
end

local function receive(self)
	--: is(self, Process)
	local got = self.other.read(message.SIZE - #self.heard)
	if not got then
		-- It closed the connection, and most likely ends now, or has, which says more.
		self.is_leaving = true
		self.other.set_readable_handler(nil)
		return self.other.terminate_after(LEAVE_MS, function(how) ended(self, how) end)
	end
	self.heard = self.heard .. got
	if #self.heard < message.SIZE then return end
	local said = message.read(self.heard)
	self.heard = ""
	if not said or not hear(self, said) then stop(self, "it sent nonsense") end
end

function Process:ask(numbers, text, most_ms, done)
	--: is(done, AnswerCallback)
	--: returns()
	local why = self.why
	if why then
		self.opts.schedule(function() done(nil, why) end, self.opts.now_ms())
		return
	end
	local question = { bytes = message.write("q", numbers, text), most_ms = most_ms, done = done }
	--: is(question, Question)
	self.questions[#self.questions + 1] = question
	if #self.questions == 1 then next_question(self) end
end

function Process:read(at, into)
	--: is(into, memories.Bytes)
	--: returns(Boolean)
	return not self.why and self.other.read_shared_memory(at, into)
end

function Process:calculated_ms() return self.why and 0 or (self.other.progress()) or 0 end

function Process:problem() return self.why end

function Process:is_doubly_locked() return self.is_doubly end

function Process:close() stop(self, "it was closed") end

return function(opts)
	--: is(opts, Options)
	local function start(work)
		--: is(work, SandboxedProcessOptions)
		--: returns(Optional(Process), Optional(String))
		local other, why = opts.start(work)
		if not other then return nil, why end
		-- heard: of a message that isn't whole yet. is_leaving: it closed the connection, and its end is waited for. why: it's no longer there.
		local self = setmetatable({ opts = opts, other = other, heard = "", questions = {}, is_ready = false, is_doubly = false, is_leaving = false, why = nil,
			on_time = function() end, most_ms = 0, began_at = 0, changed_at = 0, calculated = 0, calculated_before = 0, read_bytes = 0 }, Process)
		--: is(self.questions, List(Question))
		--: is(self.why, Optional(String))
		--: is(self.calculated, Optional(Number))
		function self.on_time()
			local now = opts.now_ms()
			local calculated, read_bytes = other.progress()
			if calculated ~= self.calculated or read_bytes ~= self.read_bytes then self.changed_at = now end
			self.calculated, self.read_bytes = calculated, read_bytes
			local spent = calculated and calculated - self.calculated_before or now - self.began_at
			if spent >= self.most_ms then return stop(self, "it took too long") end
			if now - self.changed_at >= (self.is_ready and STILL_MS or START_STILL_MS) then return stop(self, self.is_ready and "it has done nothing for 30 seconds" or "it hasn't started within 5 minutes") end
			opts.schedule(self.on_time, now + math.max(LEAST_MS, math.min(self.most_ms - spent, LOOK_MS)))
		end
		other.set_readable_handler(function() receive(self) end)
		give_time(self, work.start_ms)
		return self
	end
	return start
end
