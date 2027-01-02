-- Runs code that reads untrusted files in separate processes, which the kernel denies nearly everything else (docs/media.md, "The process
-- that decodes"). linux.sandboxed_process and windows.sandboxed_process start them.
local memories = require("bind.memory")
local message = require("sandboxed_process.message")
local file_system = require("files.file_system")

-- How long the process may take to exit after it has closed its socket.
local EXIT_GRACE_MS = 200
-- CHECK_INTERVAL_MS: How often the limits are checked while a request is running.
-- MAX_INACTIVE_MS, MAX_INACTIVE_START_MS: How long the process may neither compute nor read, while it handles a request and while it
-- starts. Starting takes longer because a virus scanner may read a whole library first, which takes half a minute on a slow computer.
local CHECK_INTERVAL_MS, MAX_INACTIVE_MS, MAX_INACTIVE_START_MS = 1000, 30000, 300000
local MIN_CHECK_INTERVAL_MS = 10

-- allows_jit: Lets LuaJIT compile, which needs executable memory. Only for Lua modules that use no C library: docs/media.md, "What it may
-- still do".
--: SandboxLimits = { max_memory_bytes = Number, max_shared_memory_bytes = Number, allows_jit = Optional(Boolean) }
-- The process as the system's module provides it.
-- set_readable_handler(handler): Calls handler() whenever there is something to read; nil stops that.
-- read(max_byte_count): Returns "" if nothing is available, or nil at the end of the stream.
-- write(bytes): There is always space for one message.
-- accept_message_attachments(message_type_letter): Returns whether what was attached to a message of this type is valid.
-- get_progress(): Returns the CPU time in ms, or nil if the system doesn't provide it, and the number of bytes read. Also works right after
--   the process has exited.
-- read_shared_memory(offset, destination): As SandboxedProcess:read_from_shared_memory.
-- terminate_after(max_ms, callback): Waits for the process to exit, and kills it after this time. nil: kills it immediately. Calls
--   callback(exit_description).
-- close(): Closes the connection and releases the shared memory.
local ProcessHandle = {} --: is_interface(ProcessHandle)
function ProcessHandle.set_readable_handler(on_readable)
	--: is(on_readable, Optional(Function({}, {})))
	--: returns()
end
function ProcessHandle.read(max_byte_count)
	--: is(max_byte_count, Number)
	--: returns(Optional(String))
end
function ProcessHandle.write(written_bytes)
	--: is(written_bytes, String)
	--: returns()
end
function ProcessHandle.accept_message_attachments(message_type_letter)
	--: is(message_type_letter, String)
	--: returns(Boolean)
end
function ProcessHandle.get_progress()
	--: returns(Optional(Number), Number)
end
function ProcessHandle.read_shared_memory(byte_offset, destination)
	--: is(byte_offset, Number); is(destination, memories.Bytes)
	--: returns(Boolean)
end
function ProcessHandle.terminate_after(max_wait_ms, on_terminated)
	--: is(max_wait_ms, Optional(Number)); is(on_terminated, Function({ String }, {}))
	--: returns()
end
function ProcessHandle.close()
	--: returns()
end
-- Starts sandboxed_process/child_start.lua. Returns nil and the error if it couldn't be started or sandboxed.
--: StartProcess = Function({ SandboxedProcessOptions }, { Optional(ProcessHandle), Optional(String) })
-- log(message): Receives the errors of response callbacks.
--: ProcessStarterDependencies = { start_process = StartProcess, schedule = Function({ Function({}, {}), Optional(Number) }, {}), now_ms = Function({}, { Number }), log = Function({ String }, {}) }
--: is_data_type(ProcessStarterDependencies)
-- module_folder_path, module_name, libraries: As in child_start.lua.
-- input_file: Stays open and has to be closed by the caller. The process has its own position in it.
-- readable_file_paths: Further files that the process may read. They must not contain the user's data: an attacker who controls the process
--   can put their content into its answers.
-- max_start_cpu_ms: The CPU time that the process may use until it's ready.
--: SandboxedProcessOptions = { module_folder_path = String, module_name = String, libraries = List(String), input_file = Optional(file_system.OpenFile), readable_file_paths = List(String), limits = SandboxLimits, max_start_cpu_ms = Number }
-- Receives the answer, or nil and the error.
--: SandboxResponseCallback = Function({ Optional(message.Message), Optional(String) }, {})
--: PendingRequest = { message_bytes = String, max_request_cpu_ms = Number, on_response = SandboxResponseCallback }

local SandboxedProcess = {}
SandboxedProcess.__index = SandboxedProcess

local close_with_error, send_next_request

-- Logs errors of the callback, so that they don't interrupt the caller.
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

-- Limits the CPU time from now on to max_cpu_ms.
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

-- Closes the connection. All pending requests fail with this error.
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
	-- There is space for it, because no other request is being sent. If the process has exited, the next read detects that.
	self.process_handle.write(request.message_bytes)
end

-- Returns false if this message isn't valid in the current state.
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
		-- The process has closed the connection, so it has probably exited or is about to. Its exit status is a better error message.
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

-- Sends a request. The callback is called later, while the program waits for events. Requests are handled one after the other.
-- max_cpu_ms: The CPU time of all threads that the request may take, or the elapsed time if the system doesn't provide the CPU time.
-- Waiting for a slow disk doesn't count, but the process is also killed if it neither computes nor reads for 30 seconds. If it's killed,
-- all pending requests fail. The time before the process is ready doesn't count.
function SandboxedProcess:send_request(numbers, text, max_cpu_ms, callback)
	--: is(numbers, List(Number)); is(text, String); is(max_cpu_ms, Number)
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

-- Fills destination with the bytes from this offset (0-based). Returns false if the shared memory is shorter, or if the process has ended.
-- The content is untrusted, and can change while a request is running.
function SandboxedProcess:read_from_shared_memory(offset, destination)
	--: is(offset, Number)
	--: is(destination, memories.Bytes)
	--: returns(Boolean)
	return not self.end_error_message and self.process_handle.read_shared_memory(offset, destination)
end

-- Returns the CPU time used so far, or 0 if it's unknown or the process has ended. On Linux, in steps of 10 ms.
function SandboxedProcess:get_cpu_ms()
	--: returns(Number)
	return self.end_error_message and 0 or (self.process_handle.get_progress()) or 0
end

-- Returns why the process has ended, or nil while it runs.
function SandboxedProcess:find_exit_error_message()
	--: returns(Optional(String))
	return self.end_error_message
end

-- Returns whether all restrictions of the newest systems are active, such as Landlock on Linux. false until the process is ready.
function SandboxedProcess:is_fully_sandboxed()
	--: returns(Boolean)
	return self.is_fully_enforced
end

-- Kills the process. Pending requests fail.
function SandboxedProcess:close()
	--: returns()
	terminate(self, "it was closed")
end

-- Returns start(options), which returns a SandboxedProcess, or nil and the error.
return function(dependencies)
	--: is(dependencies, ProcessStarterDependencies)
	--: returns(Function({ SandboxedProcessOptions }, { Optional(SandboxedProcess), Optional(String) }))
	local function start_sandboxed_process(options)
		--: is(options, SandboxedProcessOptions)
		--: returns(Optional(SandboxedProcess), Optional(String))
		local process_handle, error_message = dependencies.start_process(options)
		if not process_handle then return nil, error_message end
		-- received_bytes: The start of a message that isn't complete yet.
		local function check_nothing()
			--: returns()
		end
		local self = setmetatable({ dependencies = dependencies, process_handle = process_handle, received_bytes = "", pending_requests = {}, is_ready = false, is_fully_enforced = false, is_waiting_for_exit = false, end_error_message = nil,
			check_time_limits = check_nothing, allowed_cpu_ms = 0, time_limit_started_at_ms = 0, last_activity_at_ms = 0, current_cpu_ms = 0, initial_cpu_ms = 0, read_byte_count = 0 }, SandboxedProcess)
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
