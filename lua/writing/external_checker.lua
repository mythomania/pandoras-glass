-- Finds the problems of a text with an installed program, such as a linter or a compiler. An ExternalChecker describes how one program is
-- called and what its output means; lua/writing/checkers has them.
local commands = require("commands.process_runner")
local language_assistants = require("writing.language_assistant")
local path_capabilities = require("commands.path_capabilities")
local results = require("results")

local M = {}

--: CheckerOutput = { stdout_text = String, stderr_text = String, exit_code = Number }
--: CheckerEdit = { start_byte = Number, end_byte = Number, new_text = String }
--: CheckerFix = { title = String, edits = List(CheckerEdit) }
--: CheckerProblem = {
--:     start_byte = Number,
--:     end_byte = Number,
--:     diagnostic_severity = language_assistants.DiagnosticSeverity,
--:     message = String,
--:     fixes = List(CheckerFix),
--: }
-- byte_offset_from_position(line, column): Both are from 1, the column in characters. Returns the end of the line for a column after it.
--: LineIndex = { byte_offset_from_position = Function({ Number, Number }, { Number }) }
-- name: The name in the settings. program: The name of its executable in PATH.
-- settings_files: The names of its settings files, which it reads from the folder of the checked file or a folder above.
-- home_settings, config_settings: The files and folders with the user's settings for it, relative to the home folder and to
-- XDG_CONFIG_HOME. The settings files are listed so that the sandboxed program can be allowed to read them.
-- fits(name, text): Returns whether it can check this text. The settings only choose by language, but a checker for shell scripts might not
-- know every shell.
-- words(name, text): Returns its arguments. It gets the text as its standard input, and runs in the folder of the file.
-- read(output, line_index): Returns the problems, or nil and an error message if the output isn't as expected.
--: ExternalChecker = {
--:     name = String,
--:     program = String,
--:     settings_files = List(String),
--:     home_settings = List(String),
--:     config_settings = List(String),
--:     fits = Function({ String, String }, { Boolean }),
--:     words = Function({ String, String }, { List(String) }),
--:     read = Function({ CheckerOutput, LineIndex }, { Optional(List(CheckerProblem)), Optional(String) }),
--: }
--: is_data_type(ExternalChecker)
-- readable_paths: What the program can read in addition to its folder.
--: CheckerLaunch = {
--:     program = commands.Program,
--:     directory = path_capabilities.PathCapability,
--:     readable_paths = List(path_capabilities.PathCapability),
--:     environment = List(String),
--: }
-- A run that exceeds one of them is stopped, and no problems are reported.
--: CheckerLimits = { max_duration_seconds = Number, max_output_bytes = Number }
-- start(name, text): Called for each run. Returns nil if the text shouldn't be checked or the program isn't installed. No problems are
-- reported then.
--: ExternalCheckerOptions = {
--:     event_loop = results.EventLoop,
--:     checker = ExternalChecker,
--:     start = Function({ String, String }, { Optional(CheckerLaunch) }),
--:     limits = Function({}, { CheckerLimits }),
--: }
--: is_data_type(ExternalCheckerOptions)

local function create_line_index(text)
	--: is(text, String)
	--: returns(LineIndex)
	local line_starts = nil --: is(line_starts, Optional(List(Number)))
	local function byte_offset_from_position(line, column)
		--: is(line, Number); is(column, Number)
		--: returns(Number)
		local known_line_starts = line_starts
		if not known_line_starts then
			known_line_starts = { 0 }
			for next_line_position in text:gmatch("\n()") do known_line_starts[#known_line_starts + 1] = next_line_position - 1 end
			line_starts = known_line_starts
		end
		local start_byte = known_line_starts[math.max(1, math.min(line, #known_line_starts))] or 0
		local end_byte = (known_line_starts[line + 1] or #text + 1) - 1
		if end_byte > start_byte and text:byte(end_byte) == 13 then end_byte = end_byte - 1 end
		local byte_offset = start_byte
		for _ = 2, column do
			if byte_offset >= end_byte then break end
			byte_offset = byte_offset + 1
			-- Skip the continuation bytes of the character.
			while byte_offset < end_byte and (text:byte(byte_offset + 1) or 0) >= 128 and (text:byte(byte_offset + 1) or 0) < 192 do byte_offset = byte_offset + 1 end
		end
		return math.min(byte_offset, math.max(start_byte, end_byte))
	end
	return { byte_offset_from_position = byte_offset_from_position }
end

local OUTDATED_MESSAGE = "this text was changed or closed since"

-- Creates an assistant that runs the program each time that problems are requested. The run is stopped when the request is canceled.
function M.create_assistant(options)
	--: is(options, ExternalCheckerOptions)
	--: returns(language_assistants.LanguageAssistant)
	local event_loop, checker = options.event_loop, options.checker
	local is_closed = false
	local function open_text(text_to_open)
		--: is(text_to_open, language_assistants.TextToOpen)
		--: returns(language_assistants.OpenText)
		local is_outdated = false
		local function list_problems(callback)
			--: is(callback, results.ResultCallback(List(language_assistants.TextProblem)))
			--: returns(results.Operation)
			if is_outdated then return results.deliver_later(event_loop, callback, results.failed(OUTDATED_MESSAGE)) end
			local launch = checker.fits(text_to_open.relative_path, text_to_open.content) and options.start(text_to_open.relative_path, text_to_open.content) or nil
			if not launch then return results.deliver_later(event_loop, callback, results.success({})) end
			local limits = options.limits()
			local stdout_parts, stderr_parts, output_byte_count, is_over, was_stopped_by_limit = {}, {}, 0, false, false --: is(stdout_parts, List(String)); is(stderr_parts, List(String))
			local running_process = nil --: is(running_process, Optional(commands.RunningProcess))
			local function stop_at_limit()
				local started_process = running_process
				if is_over or was_stopped_by_limit or not started_process then return end
				was_stopped_by_limit = true
				started_process:stop()
			end
			local function add_output(parts, bytes)
				--: is(parts, List(String)); is(bytes, String)
				--: returns()
				output_byte_count = output_byte_count + #bytes
				if output_byte_count > limits.max_output_bytes then return stop_at_limit() end
				parts[#parts + 1] = bytes
			end
			local start_error
			running_process, start_error = launch.program:run({ program = launch.program.name, arguments = checker.words(text_to_open.relative_path, text_to_open.content), path_capabilities = launch.readable_paths }, { process_working_directory = launch.directory, environment = launch.environment, accepts_input = true, allows_network = false }, {
				on_output = function(bytes) add_output(stdout_parts, bytes) end, on_stderr = function(bytes) add_output(stderr_parts, bytes) end, on_exit = function(exit_status)
					is_over = true
					if exit_status.was_stopped and not was_stopped_by_limit then return callback({ discriminator = "stopped" }) end
					local exit_code = exit_status.process_exit_code
					if was_stopped_by_limit or not exit_code then return callback(results.success({})) end
					local checker_problems, error_message = checker.read({ stdout_text = table.concat(stdout_parts), stderr_text = table.concat(stderr_parts), exit_code = exit_code }, create_line_index(text_to_open.content))
					if not checker_problems then return callback(results.failed(checker.name .. ": " .. (error_message or "its output isn't understood"))) end
					local problems = {} --: is(problems, List(language_assistants.TextProblem))
					for i, checker_problem in ipairs(checker_problems) do
						local fixes = {} --: is(fixes, List(language_assistants.ProblemFix))
						for j, fix in ipairs(checker_problem.fixes) do
							local file_edits = {} --: is(file_edits, List(language_assistants.FileEdit))
							for k, checker_edit in ipairs(fix.edits) do file_edits[k] = { relative_path = text_to_open.relative_path, start_byte = checker_edit.start_byte, end_byte = checker_edit.end_byte, new_text = checker_edit.new_text } end
							fixes[j] = { title = fix.title, file_edits = file_edits }
						end
						problems[i] = { start_byte = checker_problem.start_byte, end_byte = checker_problem.end_byte, diagnostic_severity = checker_problem.diagnostic_severity, message = checker_problem.message, list_fixes = function(fixes_callback) return results.deliver_later(event_loop, fixes_callback, results.success(fixes)) end }
					end
					table.sort(problems, function(first, second) return first.start_byte < second.start_byte end)
					callback(results.success(problems))
				end })
			local started_process = running_process
			if not started_process then return results.deliver_later(event_loop, callback, results.failed(checker.name .. ": " .. (start_error or "it can't be started"))) end
			started_process:write(text_to_open.content)
			started_process:finish_input()
			event_loop.schedule(stop_at_limit, event_loop.now_ms() + limits.max_duration_seconds * 1000)
			return { cancel = function() if not is_over then started_process:stop() end end }
		end
		return { relative_path = text_to_open.relative_path, content = text_to_open.content, list_problems = list_problems, replace_content = function(content, callback)
			if is_outdated or is_closed then return results.deliver_later(event_loop, callback, results.failed(OUTDATED_MESSAGE)) end
			is_outdated = true
			return results.deliver_later(event_loop, callback, results.success(open_text({ relative_path = text_to_open.relative_path, content = content })))
		end, close = function(callback)
			is_outdated = true
			return results.deliver_later(event_loop, callback, results.success_without_value)
		end, apply_text_edits = nil, complete = nil, find_definitions = nil, find_references = nil, explain = nil, rename = nil }
	end
	return { open = function(text_to_open, callback)
		if is_closed then return results.deliver_later(event_loop, callback, results.failed("it's closed")) end
		return results.deliver_later(event_loop, callback, results.success(open_text(text_to_open)))
	end, close = function(callback)
		is_closed = true
		return results.deliver_later(event_loop, callback, results.success_without_value)
	end }
end

return M
