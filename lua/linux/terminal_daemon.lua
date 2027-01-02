-- A daemon that keeps terminals for all programs of this user (linux.daemon), so what runs in them continues when those programs end.
-- terminals.client connects to it.
--
-- It writes nothing to the disk, because output can be secret. So when it ends, the terminals end, and their content is lost.
local create_inflate = require("inflate")
local daemon = require("linux.daemon")
local libc = require("c.libc")
local local_terminals = require("terminals.local_terminals")
local memories = require("bind.memory")
local server = require("terminals.server")
local terminal_programs = require("linux.terminal_programs")
local socket_event_loops = require("linux.socket_event_loop")
local watcher = require("linux.watcher")

-- Larger images aren't displayed.
local MAX_DECOMPRESSED_IMAGE_BYTES = 32 * 1048576

local M = {}

-- Returns when the daemon may exit.
function M.run_terminal_daemon(c, memory, socket_event_loop, options, on_started)
	--: is(c, libc.Library); is(memory, memories.Memory); is(socket_event_loop, socket_event_loops.SocketEventLoop); is(options, daemon.DaemonOptions); is(on_started, daemon.DaemonStartedCallback)
	--: returns()
	daemon.run_daemon(c, memory, socket_event_loop, options, on_started, function(event_loop, on_kept_count_changed)
		local process_watcher = watcher.create_watcher({ c = c, memory = memory, socket_event_loop = socket_event_loop })
		local start_terminal_process = terminal_programs.create_terminal_process_starter({ c = c, memory = memory, socket_event_loop = socket_event_loop, now_ms = event_loop.now_ms, watch_process = process_watcher.watch_process })
		local inflate = create_inflate(memory)
		local function decompress(data)
			--: is(data, String)
			--: returns(Optional(String))
			return (inflate.decompress(data, MAX_DECOMPRESSED_IMAGE_BYTES))
		end
		local terminals, end_all_terminals = local_terminals.new({ start = start_terminal_process, event_loop = event_loop, environment = {}, history_bytes = options.max_kept_bytes, decompress = decompress, on_terminal_count_changed = on_kept_count_changed })
		return { serve_connection = server({ terminals = terminals, event_loop = event_loop, instance = ("%d %.3f"):format(c.getpid(), event_loop.now_ms()) }), end_all_kept = function()
			end_all_terminals()
			process_watcher.close()
		end }
	end)
end

return M
