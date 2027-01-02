-- Running a script or a program file from the app (pdog.viewers.script): where it runs, and what the Way is handed of the computer.
--
--   running({ sys, path_of }) -> the Way, or nil on a system that can't start programs in terminals
--
-- The programs are this process's own (terminals.local_terminals), so they end with it and are in the system's list of processes as its children. Left out of lua/terminals: the keeper process, in which they would go on
-- after the app ends (linux.daemon_launcher), tmux, and pictures in a terminal.
local abilities = require("computer.platform_interface")
local kept = require("terminals.local_terminals")
local results = require("results")
local run = require("pdog.viewers.script")

-- How much each terminal keeps of what has scrolled away, in bytes.
local HISTORY = 4 * 2 ^ 20

--: Options = { sys = abilities.Computer, path_of = Function({ String }, { Optional(String) }) }
--: is_data_type(Options)

return function(o)
	--: is(o, Options)
	local sys = o.sys
	local terminal_programs, installed, list_environment = sys.create_terminal_process_starter, sys.installed_programs, sys.list_environment
	if not terminal_programs or not installed or not list_environment then return nil end
	local tools = { now_ms = sys.now_ms, schedule = sys.schedule } --: is(tools, results.EventLoop)
	local environment = {} --: is(environment, List(String))
	-- The desktop's token for bringing this app's window to the front isn't for what it starts.
	for _, one in ipairs(list_environment()) do if not one:find("^XDG_ACTIVATION_TOKEN=") and not one:find("^DESKTOP_STARTUP_ID=") then environment[#environment + 1] = one end end
	local terminals = kept.new({ start = terminal_programs(), event_loop = tools, environment = environment, history_bytes = HISTORY, decompress = nil, on_terminal_count_changed = nil })
	return run.new({ tools = tools, terminals = terminals, installed = installed, path_of = o.path_of, read_start = function(path)
		if sys.files.find_file_type(path) ~= "file" then return nil end
		local file = sys.files.open_file_for_reading(path)
		if not file then return nil end
		local start = file:read(run.START_BYTES)
		file:close()
		return start
	end, version_of = function(path)
		local status = sys.files.status(path)
		return status and ("%d %d %d.%09d %d.%09d"):format(status.inode_number, status.size, status.mtime, status.mtime_nsec, status.ctime, status.ctime_nsec) or nil
	end })
end
