-- A daemon that keeps processes running for all programs of this user (linux.daemon), so they continue when those programs end.
-- persistent_processes.client connects to it.
--
-- It does as little as possible, so that an app of a later version can rarely not use a running one (persistent_processes.protocol). It
-- writes nothing to the disk, because output can be secret. So when it ends, the processes end, and output that nobody has read is lost.
local daemon = require("linux.daemon")
local libc = require("c.libc")
local linux_commands = require("linux.commands")
local local_processes = require("persistent_processes.local_processes")
local memories = require("bind.memory")
local processes = require("linux.processes")
local server = require("persistent_processes.server")
local socket_event_loops = require("linux.socket_event_loop")
local watcher = require("linux.watcher")

local M = {}

-- Returns when the daemon may exit.
function M.run_process_daemon(c, memory, socket_event_loop, options, on_started)
	--: is(c, libc.Library); is(memory, memories.Memory); is(socket_event_loop, socket_event_loops.SocketEventLoop); is(options, daemon.DaemonOptions); is(on_started, daemon.DaemonStartedCallback)
	--: returns()
	daemon.run_daemon(c, memory, socket_event_loop, options, on_started, function(event_loop, on_kept_count_changed)
		local process_watcher = watcher.create_watcher({ c = c, memory = memory, socket_event_loop = socket_event_loop })
		local commands = linux_commands.create_command_runner({ c = c, memory = memory, socket_event_loop = socket_event_loop, now_ms = event_loop.now_ms, environment = {}, sandbox = nil, watch_process = process_watcher.watch_process })
		local held_processes = local_processes.new(event_loop, processes.create_process_functions(c).now_unix_seconds, commands, options.max_kept_bytes, on_kept_count_changed)
		return { serve_connection = server(held_processes.held_programs, event_loop), end_all_kept = function()
			held_processes.end_all_held()
			process_watcher.close()
		end }
	end)
end

return M
