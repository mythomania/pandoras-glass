-- Runs the command-line programs of sound servers, such as pactl and pw-dump.
local argument_list = require("commands.argument_list")
local command_queue = require("repositories.command_queue")
local process_runner = require("commands.process_runner")
local results = require("results")

-- monitor_command: runs until it is stopped, and writes something whenever anything changes.
-- has_monitor_started(output): whether everything that the command has written so far shows that it is monitoring now.
-- probe_command: for a monitor_command that writes nothing until something changes: a command that the monitor reports as a change. It runs repeatedly until the monitor writes something. nil if the monitor_command says when it starts.
--: ChangeMonitorOptions = { runner = command_queue.Runner, monitor_command = argument_list.Call, has_monitor_started = Function({ String }, { Boolean }), probe_command = Optional(argument_list.Call) }
--: is_data_type(ChangeMonitorOptions)

local M = {}

-- Changes that occur within COALESCING_MS are reported once.
local COALESCING_MS, RESTART_DELAY_MS, PROBE_INTERVAL_MS = 50, 2000, 100
local MAX_ERROR_OUTPUT_LENGTH = 1000

-- Returns a function that subscribes to changes. event: what listeners get at each change. It is always the same, because the output of monitor_command isn't parsed.
function M.create_change_monitor(options, event)
	--: is(options, ChangeMonitorOptions); is(event, T)
	--: returns(Function({ results.EventListener(T) }, { results.Operation }))
	local runner = options.runner
	local event_loop = runner.event_loop
	return function(unordered_listener)
		--: is(unordered_listener, results.EventListener(T))
		--: returns(results.Operation)
		local listener, is_canceled, has_started_before, running_process = results.create_order_enforcing_listener(unordered_listener), false, false, nil
		--: is(running_process, Optional(process_runner.RunningProcess))
		local function report_change() listener.on_event(event) end
		local start = function() end
		start = function()
			if is_canceled then return end
			local initial_output, has_started, error_output = "", false, ""
			local started_process, error_message = runner.program:run(options.monitor_command, { process_working_directory = runner.working_directory, environment = runner.environment, accepts_input = nil, allows_network = nil, records_file_changes = nil }, { on_output = function(output)
				if is_canceled then return end
				if has_started then return event_loop.schedule(report_change, event_loop.now_ms() + COALESCING_MS) end
				initial_output = initial_output .. output
				if not options.has_monitor_started(initial_output) then return end
				has_started, initial_output = true, ""
				listener.on_started({ can_have_missed_events = has_started_before })
				has_started_before = true
			end, on_stderr = function(output) error_output = (error_output .. output):sub(-MAX_ERROR_OUTPUT_LENGTH) end, on_exit = function()
				if is_canceled then return end
				event_loop.schedule(report_change, nil)
				listener.on_interrupted(error_output ~= "" and error_output:gsub("%s+$", "") or "the sound server has ended")
				event_loop.schedule(start, event_loop.now_ms() + RESTART_DELAY_MS)
			end })
			running_process = started_process
			local function probe()
				local probe_command = options.probe_command
				if is_canceled or has_started or running_process ~= started_process or not probe_command then return end
				local function schedule_next_probe() event_loop.schedule(probe, event_loop.now_ms() + PROBE_INTERVAL_MS) end
				command_queue.run_read_only(runner, results.create_operation_sequence(), probe_command, schedule_next_probe, schedule_next_probe)
			end
			if started_process then return probe() end
			event_loop.schedule(function() if not is_canceled then listener.on_interrupted(error_message or "it can't be started") end end, event_loop.now_ms())
			event_loop.schedule(start, event_loop.now_ms() + RESTART_DELAY_MS)
		end
		start()
		return { cancel = function()
			is_canceled = true
			event_loop.schedule(start, nil)
			event_loop.schedule(report_change, nil)
			local stopped_process = running_process
			if stopped_process then stopped_process:stop() end
		end }
	end
end

-- What pw-dump, pw-link and pw-metadata write if there is no server, then pw-cli, wpctl, and pactl (PipeWire 1.6.11, WirePlumber 0.5.19, PulseAudio 17.0).
local NO_SERVER_MESSAGES = { "can't connect: ", "failed to connect: ", "Could not connect to PipeWire", "Connection failure: " }

-- Like command_queue.run_read_only, but the error is "not now" if there is no sound server, because one can start later.
function M.run_read_only(runner, operation_sequence, command, on_error, on_success)
	--: is(runner, command_queue.Runner)
	--: is(operation_sequence, results.OperationSequence)
	--: is(command, argument_list.Call)
	--: is(on_error, Function({ results.ErrorResult }, {}))
	--: is(on_success, Function({ String }, {}))
	--: returns()
	command_queue.run_read_only(runner, operation_sequence, command, function(error_result)
		local error_message = error_result.discriminator == "failed" and error_result.error_message or ""
		for _, no_server_message in ipairs(NO_SERVER_MESSAGES) do
			if error_message:find(no_server_message, 1, true) then return on_error({ discriminator = "not now", error_message = "there is no sound server: " .. error_message, retry_after_ms = nil }) end
		end
		on_error(error_result)
	end, on_success)
end

return M
