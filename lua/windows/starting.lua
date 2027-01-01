-- Starts programs with pipes for their input and output (CreateProcessW).
local memories = require("bind.memory")
local stream_factories = require("windows.streams")
local net_streams = require("net.streams")
local buffer_strings = require("windows.buffer_strings")
local event_loops = require("windows.event_loop")
local win = require("c.win")

-- arguments: Without the name of the program.
-- environment: "NAME=value"; nil: inherited from this process.
-- container: The AppContainer that the program runs in; nil: none.
-- max_memory_bytes: nil: unlimited.
-- pipe_mode: Which handles the pipes are for the program: c.WIN_USUAL_PIPES, WIN_PIPES_3_AND_4 or WIN_PIPES_FOR_US, see win.h.
--: ProcessOptions = { program_path = String, arguments = List(String), working_directory_path = String, environment = Optional(List(String)), container = Optional(win.win_container), max_memory_bytes = Optional(Number), pipe_mode = Number }
-- close(): Closes the streams and ends the program with all programs that it has started.
--: StartedProcess = { win_program = win.win_program, input = net_streams.Stream, output = net_streams.Stream, stderr = net_streams.Stream, close = Function({}, {}) }

-- The parsing rules are in https://learn.microsoft.com/en-us/cpp/c-language/parsing-c-command-line-arguments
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
	-- The program name is parsed by simpler rules, without escapes. File names can't contain quotation marks.
	local parts = { '"' .. program_name:gsub('"', "") .. '"' }
	for _, argument in ipairs(arguments) do parts[#parts + 1] = quote_argument(argument) end
	return table.concat(parts, " ")
end

-- start_process(options): Returns the process, or nil, an error message, and the error code if Windows refused to start it.
-- format_command_line(program_name, arguments): Returns the command line from which the program parses exactly these arguments.
--: ProcessStarter = { start_process = Function({ ProcessOptions }, { Optional(StartedProcess), Optional(String), Optional(Number) }), format_command_line = Function({ String, List(String) }, { String }) }

return function(c, memory, event_loop)
	--: is(c, win.Library)
	--: is(memory, memories.Memory)
	--: is(event_loop, event_loops.WindowsEventLoop)
	--: returns(ProcessStarter)
	local error_message_from_code, create_stream = buffer_strings(c, memory).error_message_from_code, stream_factories(c, memory, event_loop)

	local function start_process(options)
		--: is(options, ProcessOptions)
		--: returns(Optional(StartedProcess), Optional(String), Optional(Number))
		-- CreateProcess runs these with cmd.exe, which parses arguments by its own rules, so that an argument could contain a command.
		if options.program_path:lower():find("%.bat$") or options.program_path:lower():find("%.cmd$") then return nil, "a script of cmd.exe can't be given words safely", nil end
		for _, argument in ipairs(options.arguments) do
			if argument:find("%z") then return nil, "a word can't have a zero in it", nil end
		end
		local environment_block = ""
		if options.environment then
			local parts = {}
			--: is(parts, List(String))
			for _, entry in ipairs(options.environment) do parts[#parts + 1] = entry .. "\0" end
			-- An empty environment block consists of two zeros. win_start adds the second one.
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
	return { start_process = start_process, format_command_line = format_command_line }
end
