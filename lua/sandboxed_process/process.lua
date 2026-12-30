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
local file_system = require("files.file_system")

-- How long one that closed its socket has until it's told to end.
local EXIT_GRACE_MS = 200
-- How often one that hasn't answered yet is looked after, and after which time without any sign it won't answer any more.
-- START_STILL_MS: the same until it has started.
local CHECK_INTERVAL_MS, MAX_INACTIVE_MS, MAX_INACTIVE_START_MS = 1000, 30000, 300000
local MIN_CHECK_INTERVAL_MS = 10

-- compiles: whether LuaJIT may compile in it, which needs memory that can be executed. Only for a module in Lua without a C library: docs/media.md, "What it may still do"
--: SandboxLimits = { max_memory_bytes = Number, max_shared_memory_bytes = Number, allows_jit = Optional(Boolean) }
--: ProcessHandle = { set_readable_handler = Function({ Optional(Function({}, {})) }, {}), read = Function({ Number }, { Optional(String) }), write = Function({ String }, {}), accept_message_attachments = Function({ String }, { Boolean }), get_progress = Function({}, { Optional(Number), Number }), read_shared_memory = Function({ Number, memories.Bytes }, { Boolean }), terminate_after = Function({ Optional(Number), Function({ String }, {}) }, {}), close = Function({}, {}) }
--: StartProcess = Function({ SandboxedProcessOptions }, { Optional(ProcessHandle), Optional(String) })
--: ProcessStarterDependencies = { start_process = StartProcess, schedule = Function({ Function({}, {}), Optional(Number) }, {}), now_ms = Function({}, { Number }), log = Function({ String }, {}) }
--: SandboxedProcessOptions = { module_folder_path = String, module_name = String, libraries = List(String), input_file = Optional(file_system.File), readable_file_paths = List(String), limits = SandboxLimits, max_start_cpu_ms = Number }
--: SandboxResponseCallback = Function({ Optional(message.Message), Optional(String) }, {})
--: PendingRequest = { message_bytes = String, max_request_cpu_ms = Number, on_response = SandboxResponseCallback }

local SandboxedProcess = {}
SandboxedProcess.__index = SandboxedProcess

local close_with_error, send_next_request

-- Told what it asked, in the middle of other work, which goes on if that fails.
local function call_response_callback(self, callback, response, error_message)
	--: is(self, SandboxedProcess)
	--: is(callback, SandboxResponseCallback)
	--: is(response, Optional(message.Message))
	--: is(error_message, Optional(String))
	--: returns()
	local is_success, callback_error_message = pcall(function()
		callback(response, error_message)
	end)
	if not is_success then self.dependencies.log(callback_error_message) end
end

-- From now on it has most_ms for what it does next.
local function start_time_limit(self, max_cpu_ms)
	--: is(self, SandboxedProcess)
	--: is(max_cpu_ms, Number)
	--: returns()
	local now_ms = self.dependencies.now_ms()
	self.allowed_cpu_ms, self.time_limit_started_at_ms, self.last_activity_at_ms = max_cpu_ms, now_ms, now_ms
	self.current_cpu_ms, self.read_byte_count = self.process_handle.get_progress()
	self.initial_cpu_ms = self.current_cpu_ms or 0
	self.dependencies.schedule(self.check_time_limits, now_ms + math.min(max_cpu_ms, CHECK_INTERVAL_MS))
end

-- Nothing is asked or read any more. why: for all that still wait.
function close_with_error(self, error_message)
	--: is(self, SandboxedProcess)
	--: is(error_message, String)
	--: returns()
	if self.end_error_message then return end
	self.end_error_message = error_message
	self.dependencies.schedule(self.check_time_limits, nil)
	self.process_handle.close()
	local requests = self.pending_requests
	self.pending_requests = {}
	for _, request in ipairs(requests) do call_response_callback(self, request.on_response, nil, error_message) end
end

local function terminate(self, error_message)
	--: is(self, SandboxedProcess)
	--: is(error_message, String)
	--: returns()
	if self.end_error_message or self.is_waiting_for_exit then return close_with_error(self, error_message) end
	self.process_handle.terminate_after(nil, function() end)
	close_with_error(self, error_message)
end

function send_next_request(self)
	--: is(self, SandboxedProcess)
	--: returns()
	local request = self.pending_requests[1]
	if not request or not self.is_ready then return end
	start_time_limit(self, request.max_request_cpu_ms)
	-- There is room for it, as it's the only one. If the other side is gone, a
	-- recv says so.
	self.process_handle.write(request.message_bytes)
end

-- One message. Returns false if it isn't one that can come now.
local function handle_message(self, received_message)
	--: is(self, SandboxedProcess)
	--: is(received_message, message.Message)
	--: returns(Boolean)
	if not self.process_handle.accept_message_attachments(received_message.message_type_letter) then return false end
	if received_message.message_type_letter == "p" then return not self.is_ready end
	if received_message.message_type_letter == "r" and not self.is_ready then
		self.is_ready, self.is_fully_enforced = true, received_message.numbers[1] == 1
		self.dependencies.schedule(self.check_time_limits, nil)
		send_next_request(self)
		return true
	elseif received_message.message_type_letter == "e" and not self.is_ready then
		terminate(self, "it can't start: " .. received_message.text)
		return true
	elseif not self.is_ready or received_message.message_type_letter ~= "a" and received_message.message_type_letter ~= "e" or not self.pending_requests[1] then
		return false
	end
	local request = table.remove(self.pending_requests, 1)
	self.dependencies.schedule(self.check_time_limits, nil)
	send_next_request(self)
	if request then
		call_response_callback(self, request.on_response, received_message.message_type_letter == "a" and received_message or nil, received_message.message_type_letter == "e" and received_message.text or nil)
	end
	return true
end

local function receive_message_bytes(self)
	--: is(self, SandboxedProcess)
	local bytes = self.process_handle.read(message.SIZE_BYTES - #self.received_bytes)
	if not bytes then
		-- It closed the connection, and most likely ends now, or has, which says more.
		self.is_waiting_for_exit = true
		self.process_handle.set_readable_handler(nil)
		return self.process_handle.terminate_after(EXIT_GRACE_MS, function(exit_description) close_with_error(self, exit_description) end)
	end
	self.received_bytes = self.received_bytes .. bytes
	if #self.received_bytes < message.SIZE_BYTES then return end
	local received_message = message.parse(self.received_bytes)
	self.received_bytes = ""
	if not received_message or not handle_message(self, received_message) then terminate(self, "it sent nonsense") end
end

function SandboxedProcess:send_request(numbers, text, max_cpu_ms, callback)
	--: is(callback, SandboxResponseCallback)
	--: returns()
	local error_message = self.end_error_message
	if error_message then
		self.dependencies.schedule(function() callback(nil, error_message) end, self.dependencies.now_ms())
		return
	end
	local request = { message_bytes = message.serialize("q", numbers, text), max_request_cpu_ms = max_cpu_ms, on_response = callback }
	--: is(request, PendingRequest)
	self.pending_requests[#self.pending_requests + 1] = request
	if #self.pending_requests == 1 then send_next_request(self) end
end

function SandboxedProcess:read_from_shared_memory(offset, destination)
	--: is(destination, memories.Bytes)
	--: returns(Boolean)
	return not self.end_error_message and self.process_handle.read_shared_memory(offset, destination)
end

function SandboxedProcess:get_cpu_ms() return self.end_error_message and 0 or (self.process_handle.get_progress()) or 0 end

function SandboxedProcess:get_error_message() return self.end_error_message end

function SandboxedProcess:is_fully_sandboxed() return self.is_fully_enforced end

function SandboxedProcess:close() terminate(self, "it was closed") end

return function(dependencies)
	--: is(dependencies, ProcessStarterDependencies)
	local function start_sandboxed_process(options)
		--: is(options, SandboxedProcessOptions)
		--: returns(Optional(SandboxedProcess), Optional(String))
		local process_handle, error_message = dependencies.start_process(options)
		if not process_handle then return nil, error_message end
		-- heard: of a message that isn't whole yet. is_leaving: it closed the connection, and its end is waited for. why: it's no longer there.
		local self = setmetatable({ dependencies = dependencies, process_handle = process_handle, received_bytes = "", pending_requests = {}, is_ready = false, is_fully_enforced = false, is_waiting_for_exit = false, end_error_message = nil,
			check_time_limits = function() end, allowed_cpu_ms = 0, time_limit_started_at_ms = 0, last_activity_at_ms = 0, current_cpu_ms = 0, initial_cpu_ms = 0, read_byte_count = 0 }, SandboxedProcess)
		--: is(self.pending_requests, List(PendingRequest))
		--: is(self.end_error_message, Optional(String))
		--: is(self.current_cpu_ms, Optional(Number))
		function self.check_time_limits()
			local now_ms = dependencies.now_ms()
			local cpu_ms, read_bytes = process_handle.get_progress()
			if cpu_ms ~= self.current_cpu_ms or read_bytes ~= self.read_byte_count then self.last_activity_at_ms = now_ms end
			self.current_cpu_ms, self.read_byte_count = cpu_ms, read_bytes
			local used_ms = cpu_ms and cpu_ms - self.initial_cpu_ms or now_ms - self.time_limit_started_at_ms
			if used_ms >= self.allowed_cpu_ms then return terminate(self, "it took too long") end
			if now_ms - self.last_activity_at_ms >= (self.is_ready and MAX_INACTIVE_MS or MAX_INACTIVE_START_MS) then return terminate(self, self.is_ready and "it has done nothing for 30 seconds" or "it hasn't started within 5 minutes") end
			dependencies.schedule(self.check_time_limits, now_ms + math.max(MIN_CHECK_INTERVAL_MS, math.min(self.allowed_cpu_ms - used_ms, CHECK_INTERVAL_MS)))
		end
		process_handle.set_readable_handler(function() receive_message_bytes(self) end)
		start_time_limit(self, options.max_start_cpu_ms)
		return self
	end
	return start_sandboxed_process
end
