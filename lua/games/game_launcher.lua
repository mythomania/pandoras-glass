-- Launches games that are programs on this computer. Only knows the sessions that it launched itself.
local process_runner = require("commands.process_runner")
local games = require("games.game")
local path_capabilities = require("commands.path_capabilities")
local results = require("results")
local argument_list = require("commands.argument_list")

-- open_program: Commands.open of commands.process_runner.
-- environment: Additional environment variables as "NAME=value", such as the display.
-- startup_grace_ms: A launch succeeds when the program has run for this long. If it exits with an error before that, as many do if
--   something is missing, the launch fails with the last line of its output.
--: GameLauncherOptions = { event_loop = results.EventLoop, open_program = Function({ String }, { Optional(process_runner.Program), Optional(String), Optional(process_runner.StartErrorCode) }), environment = List(String), startup_grace_ms = Number }
--: LaunchRequest = { game_key = String, game_program_path = String, program_arguments = List(String), working_directory = path_capabilities.PathCapability }
--: local EndCallback = results.ResultCallback(results.NoValue)
--: GameLauncher = { launch = Function({ LaunchRequest, results.ResultCallback(games.GameSession) }, { results.Operation }), get_running_sessions = Function({ String }, { List(games.GameSession) }) }

-- How much of the end of the output is kept for the error message.
local MAX_OUTPUT_BYTES = 2000

return function(options)
	--: is(options, GameLauncherOptions)
	local event_loop, sessions_by_game_key = options.event_loop, {}
	--: is(sessions_by_game_key, Map(String, List(games.GameSession)))
	return { launch = function(launch_request, callback)
		--: is(launch_request, LaunchRequest)
		--: is(callback, results.ResultCallback(games.GameSession))
		local program, error_message, start_error_code = options.open_program(launch_request.game_program_path)
		if not program then return results.deliver_later(event_loop, callback, start_error_code == "not_now" and { discriminator = "not now", error_message = error_message or "" } or results.failed(error_message or "")) end
		local command_arguments, output_tail, process_result, is_launch_reported, end_callbacks = {}, "", nil, false, {}
		--: is(command_arguments, List(argument_list.Argument)); is(process_result, Optional(process_runner.ProcessResult)); is(end_callbacks, List(EndCallback))
		for i, program_argument in ipairs(launch_request.program_arguments) do command_arguments[i] = argument_list.create_raw_argument(program_argument) end
		local function result_from_exit(exit_result)
			--: is(exit_result, process_runner.ProcessResult)
			--: returns(results.Result(results.NoValue))
			if exit_result.was_stopped or exit_result.process_exit_code == 0 then return results.success_without_value end
			local last_line = output_tail:match("([^\n]*%S[^\n]*)%s*$") or ""
			return results.failed((exit_result.process_exit_code and "exit code " .. exit_result.process_exit_code or "ended by signal " .. (exit_result.termination_signal or 0)) .. (last_line ~= "" and ": " .. last_line or ""))
		end
		local function wait_for_end(on_ended)
			--: is(on_ended, EndCallback)
			--: returns(results.Operation)
			local exit_result = process_result
			if exit_result then return results.deliver_later(event_loop, on_ended, result_from_exit(exit_result)) end
			end_callbacks[#end_callbacks + 1] = on_ended
			return { cancel = function() for index, end_callback in ipairs(end_callbacks) do if end_callback == on_ended then return table.remove(end_callbacks, index) end end end }
		end
		local running_process = nil
		--: is(running_process, Optional(process_runner.RunningProcess))
		local session = { wait_for_end = wait_for_end, quit = function(on_ended)
			local process_to_stop = running_process
			if process_to_stop then process_to_stop:stop() end
			return wait_for_end(on_ended)
		end } --: is(session, games.GameSession)
		local game_sessions = sessions_by_game_key[launch_request.game_key] or {}
		local function append_output(output_bytes)
			--: is(output_bytes, String)
			--: returns()
			output_tail = (output_tail .. output_bytes):sub(-MAX_OUTPUT_BYTES)
		end
		local started_process, start_error_message = program:run(argument_list.create_call(program.name, {}, command_arguments), { process_working_directory = launch_request.working_directory, environment = options.environment }, { on_output = append_output, on_stderr = append_output, on_exit = function(exit_result)
			process_result = exit_result
			for index, game_session in ipairs(game_sessions) do if game_session == session then
				table.remove(game_sessions, index)
				break
			end end
			local callbacks_to_call = end_callbacks
			end_callbacks = {}
			for _, on_ended in ipairs(callbacks_to_call) do on_ended(result_from_exit(exit_result)) end
			if not is_launch_reported then
				is_launch_reported = true
				local result = result_from_exit(exit_result)
				if result.discriminator == "failed" then callback(result) else callback(results.success(session)) end
			end
		end })
		if not started_process then return results.deliver_later(event_loop, callback, results.failed(start_error_message or "")) end
		running_process = started_process
		game_sessions[#game_sessions + 1] = session
		sessions_by_game_key[launch_request.game_key] = game_sessions
		event_loop.schedule(function()
			if is_launch_reported then return end
			is_launch_reported = true
			callback(results.success(session))
		end, event_loop.now_ms() + options.startup_grace_ms)
		return { cancel = function()
			is_launch_reported = true
			started_process:stop()
		end }
	end, get_running_sessions = function(game_key)
		local session_list = {}
		--: is(session_list, List(games.GameSession))
		for index, game_session in ipairs(sessions_by_game_key[game_key] or {}) do session_list[index] = game_session end
		return session_list
	end }
end
