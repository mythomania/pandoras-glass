-- Running a script or a program file from the app (everything.ways.run): where it runs, and what the Way is handed of the computer.
--
--   running({ sys, path_of }) -> the Way, or nil on a system that can't start programs in terminals
--
-- The programs are this process's own (terminals.kept), so they end with it and are in the system's list of processes as its children. Left out of lua/terminals: the keeper process, in which they would go on
-- after the app ends (linux.terminal_keepers), tmux, and pictures in a terminal.
local kept = require("terminals.kept")
local run = require("everything.ways.run")

-- How much each terminal keeps of what has scrolled away, in bytes.
local HISTORY = 4 * 2 ^ 20

return function(o)
	local sys = o.sys
	if not sys.terminal_programs or not sys.installed then return nil end
	local tools = { now_ms = sys.now_ms, wake = sys.wake }
	local environment = {}
	-- The desktop's token for bringing this app's window to the front isn't for what it starts.
	for one in (sys.files.read_file("/proc/self/environ") or ""):gmatch("[^%z]+") do if not one:find("^XDG_ACTIVATION_TOKEN=") and not one:find("^DESKTOP_STARTUP_ID=") then environment[#environment + 1] = one end end
	local terminals = kept.new({ start = sys.terminal_programs(), tools = tools, environment = environment, history_bytes = HISTORY, decompress = nil, changed = nil })
	return run.new({ tools = tools, terminals = terminals, installed = sys.installed, path_of = o.path_of, read_start = function(path)
		if sys.files.kind(path) ~= "file" then return nil end
		local file = sys.files.open(path)
		if not file then return nil end
		local start = file:read(run.START_BYTES)
		file:close()
		return start
	end, version_of = function(path)
		local status = sys.files.status(path)
		return status and ("%d %d %d.%09d %d.%09d"):format(status.number, status.size, status.mtime, status.mtime_ns, status.ctime, status.ctime_ns) or nil
	end })
end
