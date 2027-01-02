-- Running a script or a program file from the app (pdog.viewers.script): where it runs, and what the Way is handed of the computer.
--
--   running(create_terminal_process_starter, installed_programs, list_environment_variables, file_system, event_loop, get_path_from_address) -> the Way, or nil on a system that can't start programs in terminals
--
-- The programs are this process's own (terminals.local_terminals), so they end with it and are in the system's list of processes as its children. Left out of lua/terminals: the keeper process, in which they would go on
-- after the app ends (linux.daemon_launcher), tmux, and pictures in a terminal.
local file_systems = require("files.file_system")
local installed_program_lists = require("commands.installed_programs")
local kept = require("terminals.local_terminals")
local results = require("results")
local run = require("pdog.viewers.script")
local terminal_starting = require("terminals.starting")

-- How much each terminal keeps of what has scrolled away, in bytes.
local HISTORY = 4 * 2 ^ 20

return function(create_terminal_process_starter, installed_programs, list_environment_variables, file_system, event_loop, get_path_from_address)
	--: is(create_terminal_process_starter, Optional(Function({}, { terminal_starting.StartTerminalProcess }))); is(installed_programs, Optional(installed_program_lists.InstalledPrograms))
	--: is(list_environment_variables, Optional(Function({}, { List(String) }))); is(file_system, file_systems.FileSystem); is(event_loop, results.EventLoop); is(get_path_from_address, Function({ String }, { Optional(String) }))
	if not create_terminal_process_starter or not installed_programs or not list_environment_variables then return nil end
	local environment = {} --: is(environment, List(String))
	-- The desktop's token for bringing this app's window to the front isn't for what it starts.
	for _, one in ipairs(list_environment_variables()) do if not one:find("^XDG_ACTIVATION_TOKEN=") and not one:find("^DESKTOP_STARTUP_ID=") then environment[#environment + 1] = one end end
	local terminals = kept.new({ start = create_terminal_process_starter(), event_loop = event_loop, environment = environment, history_bytes = HISTORY, decompress = nil, on_terminal_count_changed = nil })
	return run.new({ tools = event_loop, terminals = terminals, installed = installed_programs, path_of = get_path_from_address, read_start = function(path)
		if file_system.find_file_type(path) ~= "file" then return nil end
		local file = file_system.open_file_for_reading(path)
		if not file then return nil end
		local start = file:read(run.START_BYTES)
		file:close()
		return start
	end, version_of = function(path)
		local status = file_system.status(path)
		return status and ("%d %d %d.%09d %d.%09d"):format(status.inode_number, status.size, status.mtime, status.mtime_nsec, status.ctime, status.ctime_nsec) or nil
	end })
end
