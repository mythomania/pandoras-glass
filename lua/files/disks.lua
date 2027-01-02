-- Accesses disks without blocking the app. Separate processes do all blocking operations (files.disk_worker_tasks), so that a disk that
-- has to spin up, or an unreachable network drive, only delays what needs it.
local process_protocol = require("library_process.protocol")
local worker_processes = require("worker_process")
local streams = require("net.streams")

local M = {}

-- When a process without work ends.
local MAX_IDLE_MS = 10000
-- High, because a disk that doesn't respond can block each of them. Further clients wait.
local MAX_PROCESSES = 32

--: local Value = process_protocol.Value
-- callback(values, error_message): values: nil if the task failed. Both are nil if the process ended before it responded, so the outcome is
--   unknown.
--: TaskCallback = Function({ Optional(List(Value)), Optional(String) }, {})
-- has_low_priority: For the processes.
--: DiskClientOptions = { start_worker_process = worker_processes.StartWorkerProcess, schedule = Function({ Function({}, {}), Optional(Number) }, {}), now_ms = Function({}, { Number }), has_low_priority = Optional(Boolean) }
--: is_data_type(DiskClientOptions)
-- For one folder, so that a slow one only delays itself. One process carries out its tasks in order, and no other client uses that process
-- until all of them are finished.
-- run_task(task_name, values, callback)
-- acquire(), release(): Keep the process in between too, because it knows the files that are being written. Each acquire needs a release.
--: DiskClient = { run_task = Function({ String, List(Value), TaskCallback }, {}), acquire = Function({}, {}), release = Function({}, {}) }
--: TaskRequest = { task_name = String, values = List(Value), callback = TaskCallback }
-- on_responses_handled: Called after all responses that arrived together were handled.
--: DiskProcess = { link = Optional(streams.Link), callbacks_by_request_id = Map(Number, TaskCallback), last_request_id = Number, pending_request_count = Number, idle_since_ms = Number, on_responses_handled = Function({}, {}), on_ended = Function({}, {}) }

-- Returns two functions: one that creates a client, and one that ends all processes.
function M.create_disk_client_factory(options)
	--: is(options, DiskClientOptions)
	--: returns(Function({}, { DiskClient }), Function({}, {}))
	-- idle_processes: The last one is used first, so that the others can end.
	local processes, idle_processes, waiting_clients = {}, {}, {}
	--: is(processes, List(DiskProcess)); is(idle_processes, List(DiskProcess)); is(waiting_clients, List(Function({}, {})))
	local is_closed = false
	local function remove_process(list, process)
		--: is(list, List(DiskProcess)); is(process, DiskProcess)
		--: returns()
		for i, other_process in ipairs(list) do if other_process == process then table.remove(list, i) return end end
	end
	local function end_process(process)
		--: is(process, DiskProcess)
		--: returns()
		local link = process.link
		if not link then return end
		process.link = nil
		link:close()
		remove_process(processes, process)
		remove_process(idle_processes, process)
		local pending_callbacks = process.callbacks_by_request_id
		process.callbacks_by_request_id, process.pending_request_count = {}, 0
		process.on_ended()
		for _, callback in pairs(pending_callbacks) do callback(nil, nil) end
		local start_next_client = table.remove(waiting_clients, 1)
		if start_next_client then start_next_client() end
	end
	local function end_idle_processes()
		--: returns()
		local max_idle_since_ms = options.now_ms() - MAX_IDLE_MS
		while idle_processes[1] and idle_processes[1].idle_since_ms <= max_idle_since_ms do end_process(idle_processes[1]) end
		options.schedule(end_idle_processes, idle_processes[1] and idle_processes[1].idle_since_ms + MAX_IDLE_MS or nil)
	end
	local function do_nothing() end
	local function add_idle_process(process)
		--: is(process, DiskProcess)
		--: returns()
		process.on_responses_handled, process.on_ended = do_nothing, do_nothing
		process.idle_since_ms = options.now_ms()
		idle_processes[#idle_processes + 1] = process
		local start_next_client = table.remove(waiting_clients, 1)
		if start_next_client then return start_next_client() end
		if #idle_processes == 1 then options.schedule(end_idle_processes, process.idle_since_ms + MAX_IDLE_MS) end
	end
	local function start_process()
		--: returns(Optional(DiskProcess), Optional(String))
		local stream, error_message = options.start_worker_process("files/disk_worker_start.lua", options.has_low_priority and { "low" } or {})
		if not stream then return nil, error_message end
		local decode_messages = process_protocol.reader()
		local process = { link = nil, callbacks_by_request_id = {}, last_request_id = 0, pending_request_count = 0, idle_since_ms = 0, on_responses_handled = do_nothing, on_ended = do_nothing } --: is(process, DiskProcess)
		process.link = streams.create_link(stream, { on_data = function(data)
			local messages = decode_messages(data)
			if not messages then return end_process(process) end
			for _, message in ipairs(messages) do
				local callback = process.callbacks_by_request_id[message.id]
				if callback then
					process.callbacks_by_request_id[message.id], process.pending_request_count = nil, process.pending_request_count - 1
					local task_error_message = message.values[1]
					if message.word == "done" then callback(message.values, nil) else callback(nil, type(task_error_message) == "string" and task_error_message or "unknown error") end
				end
			end
			process.on_responses_handled()
		end, on_ended = function() end_process(process) end })
		processes[#processes + 1] = process
		return process, nil
	end
	local function send_request(process, request)
		--: is(process, DiskProcess); is(request, TaskRequest)
		--: returns()
		local link = process.link
		if not link then return request.callback(nil, nil) end
		process.last_request_id, process.pending_request_count = process.last_request_id + 1, process.pending_request_count + 1
		process.callbacks_by_request_id[process.last_request_id] = request.callback
		local message = { word = "do", id = process.last_request_id, name = request.task_name, values = request.values } --: is(message, process_protocol.Message)
		link:send(process_protocol.write(message))
	end

	local function create_disk_client()
		--: returns(DiskClient)
		local current_process, acquire_count, waiting_requests = nil, 0, {}
		--: is(current_process, Optional(DiskProcess)); is(acquire_count, Number); is(waiting_requests, List(TaskRequest))
		local function release_process_if_finished()
			--: returns()
			local process = current_process
			if not process or process.pending_request_count > 0 or acquire_count > 0 then return end
			current_process = nil
			add_idle_process(process)
		end
		local function start_client()
			--: returns()
			if is_closed then return end
			local process, start_error = table.remove(idle_processes), nil
			if not process then process, start_error = start_process() end
			local requests = waiting_requests
			waiting_requests = {}
			if not process then
				local error_message = start_error or "the process for disk access couldn't be started"
				-- Calls back later, because the caller doesn't expect a response before run_task returns.
				return options.schedule(function() for _, request in ipairs(requests) do request.callback(nil, error_message) end end, options.now_ms())
			end
			current_process = process
			process.on_responses_handled, process.on_ended = release_process_if_finished, function() current_process, acquire_count = nil, 0 end
			for _, request in ipairs(requests) do send_request(process, request) end
		end
		local disk_client = { run_task = function(task_name, values, callback)
			local request = { task_name = task_name, values = values, callback = callback } --: is(request, TaskRequest)
			if current_process then return send_request(current_process, request) end
			waiting_requests[#waiting_requests + 1] = request
			if #waiting_requests > 1 then return end
			if #idle_processes > 0 or #processes < MAX_PROCESSES then return start_client() end
			waiting_clients[#waiting_clients + 1] = start_client
		end, acquire = function() acquire_count = acquire_count + 1 end, release = function()
			acquire_count = math.max(0, acquire_count - 1)
			release_process_if_finished()
		end } --: is(disk_client, DiskClient)
		return disk_client
	end
	return create_disk_client, function()
		is_closed = true
		options.schedule(end_idle_processes, nil)
		waiting_clients = {}
		while processes[1] do end_process(processes[1]) end
	end
end

return M
