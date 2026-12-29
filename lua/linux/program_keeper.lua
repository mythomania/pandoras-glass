-- The inside of the process that keeps programs for all processes of this user, so that they go on when those end: linux.keepers starts it, and kept_programs.reaching is the other side.
-- It does as little as it can, so that it rarely has to be another one than the app that uses it (kept_programs.wire).
--
--   program_keeper(c, memory, place, say): linux.keeper's. keeper_numbers[1]: holding's most_kept_bytes
-- Nothing is written to the disk: what is said can be secret. So with this process the programs end, and what they have said and nobody has heard is gone.
local commands_of = require("linux.commands")
local holding = require("kept_programs.holding")
local keeper = require("linux.keeper")
local libc = require("c.libc")
local memories = require("bind.memory")
local processes = require("linux.processes")
local servings = require("kept_programs.serving")
local watchings = require("linux.watching")

return function(c, memory, place, say)
	--: is(c, libc.Library); is(memory, memories.Memory); is(place, keeper.KeeperPlace); is(say, Function({ String }, {}))
	keeper(c, memory, place, say, function(socket, tools, changed)
		local watching = watchings({ c = c, memory = memory, socket = socket })
		local commands = commands_of({ c = c, memory = memory, socket = socket, now_ms = tools.now_ms, environment = {}, shut_in = nil, watch_process = watching.process })
		local held = holding.new(tools, processes(c).unix_time, commands, place.keeper_numbers[1] or 0, changed)
		return { serve_connection = servings(held.held_programs, tools), end_all_kept = function()
			held.end_all_held()
			watching.close()
		end }
	end)
end
