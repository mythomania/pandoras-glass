-- The inside of the process that keeps programs for all processes of this user, so that they go on when those end: linux.daemon_launcher starts it, and persistent_processes.client is the other side.
-- It does as little as it can, so that it rarely has to be another one than the app that uses it (persistent_processes.protocol).
--
--   program_keeper(c, memory, place, say): linux.daemon's. keeper_numbers[1]: holding's most_kept_bytes
-- Nothing is written to the disk: what is said can be secret. So with this process the programs end, and what they have said and nobody has heard is gone.
local commands_of = require("linux.commands")
local holding = require("persistent_processes.local_processes")
local keeper = require("linux.daemon")
local libc = require("c.libc")
local memories = require("bind.memory")
local processes = require("linux.processes")
local servings = require("persistent_processes.server")
local watchings = require("linux.watcher")

return function(c, memory, place, say)
	--: is(c, libc.Library); is(memory, memories.Memory); is(place, keeper.KeeperPlace); is(say, Function({ String }, {}))
	keeper(c, memory, place, say, function(socket, tools, changed)
		local watching = watchings({ c = c, memory = memory, socket = socket })
		local commands = commands_of({ c = c, memory = memory, socket = socket, now_ms = tools.now_ms, environment = {}, shut_in = nil, watch_process = watching.process })
		local held = holding.new(tools, processes.create_process_functions(c).now_unix_seconds, commands, place.keeper_numbers[1] or 0, changed)
		return { serve_connection = servings(held.held_programs, tools), end_all_kept = function()
			held.end_all_held()
			watching.close()
		end }
	end)
end
