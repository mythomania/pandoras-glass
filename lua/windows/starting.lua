-- Starts programs, for the parts of windows.* that do something with one.
--
--   starting(c, memory, turns) -> { program, line, environment }
--   program(what) -> a Program, or nil, why and the code. what: path; words: without its name; directory; environment: "NAME=value", nil: what this program has;
--     container: a win_container, or nil; most_bytes: of memory, or nil; pipes: c.WIN_USUAL_PIPES and so on
--   Program: own: a win_program; to: a Stream to its input; from: of its output; said: of its error output; close(): it ends then, with all that it started
local memories = require("bind.memory")
local stream_factories = require("windows.streams")
local net_streams = require("net.streams")
local buffer_strings = require("windows.buffer_strings")
local event_loops = require("windows.event_loop")
local win = require("c.win")

--: ProcessOptions = { program_path = String, arguments = List(String), working_directory_path = String, environment = Optional(List(String)), container = Optional(win.win_container), max_memory_bytes = Optional(Number), pipe_mode = Number }
--: StartedProcess = { win_program = win.win_program, input = net_streams.Stream, output = net_streams.Stream, stderr = net_streams.Stream, close = Function({}, {}) }

-- How programs there take their words apart: https://learn.microsoft.com/en-us/cpp/c-language/parsing-c-command-line-arguments
local function quote_argument(argument)
	--: is(argument, String)
	--: returns(String)
	if argument ~= "" and not argument:find('[%s"]') then return argument end
	-- Backslashes only count before a quotation mark.
	return '"' .. argument:gsub('(\\*)"', '%1%1\\"'):gsub("(\\+)$", "%1%1") .. '"'
end

local function format_command_line(program_name, arguments)
	--: is(program_name, String); is(arguments, List(String))
	--: returns(String)
	-- The first is taken apart by simpler rules, and no file has a quotation mark in its name.
	local parts = { '"' .. program_name:gsub('"', "") .. '"' }
	for _, argument in ipairs(arguments) do parts[#parts + 1] = quote_argument(argument) end
	return table.concat(parts, " ")
end

return function(c, memory, event_loop)
	--: is(c, win.Library)
	--: is(memory, memories.Memory)
	--: is(event_loop, event_loops.WindowsEventLoop)
	local error_message_from_code, create_stream = buffer_strings(c, memory).error_message_from_code, stream_factories(c, memory, event_loop)
	local M = { format_command_line = format_command_line }

	function M.start_process(options)
		--: is(options, ProcessOptions)
		--: returns(Optional(StartedProcess), Optional(String), Optional(Number))
		-- CreateProcess hands those to cmd.exe, which takes the words apart by rules of its own: what's in one could be a command.
		if options.program_path:lower():find("%.bat$") or options.program_path:lower():find("%.cmd$") then return nil, "a script of cmd.exe can't be given words safely", nil end
		for _, argument in ipairs(options.arguments) do
			if argument:find("%z") then return nil, "a word can't have a zero in it", nil end
		end
		local environment_block = ""
		if options.environment then
			local parts = {}
			--: is(parts, List(String))
			for _, entry in ipairs(options.environment) do parts[#parts + 1] = entry .. "\0" end
			-- One that is empty has two zeros.
			environment_block = #parts > 0 and table.concat(parts) or "\0"
		end
		local win_program, error_code = c.win_start(options.program_path, format_command_line(options.program_path:match("[^/]*$") or options.program_path, options.arguments), options.working_directory_path, memory.view(environment_block), options.container, options.max_memory_bytes or 0, options.pipe_mode)
		if not win_program then return nil, "cannot start " .. options.program_path .. ": " .. error_message_from_code(error_code), error_code end
		local win_input, win_output, win_stderr = c.win_program_stream(win_program, 0), c.win_program_stream(win_program, 1), c.win_program_stream(win_program, 2)
		if not win_input or not win_output or not win_stderr then
			c.win_program_close(win_program)
			return nil, "there is no memory for its pipes", nil
		end
		local input, output, stderr, is_open = create_stream(win_input), create_stream(win_output), create_stream(win_stderr), true
		local started_process = { win_program = win_program, input = input, output = output, stderr = stderr, close = function()
			if not is_open then return end
			is_open = false
			input:close()
			output:close()
			stderr:close()
			c.win_program_close(win_program)
		end } --: is(started_process, StartedProcess)
		return started_process, nil, nil
	end
	return M
end
