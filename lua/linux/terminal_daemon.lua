-- The inside of the process that keeps terminals for all programs of this user, so that what runs in them goes on when those end: linux.daemon_launcher starts it, and terminals.client is
-- the other side.
--
--   terminal_keeper(c, memory, place, say): linux.daemon's. keeper_numbers[1]: how many bytes each terminal keeps of what has scrolled away
-- Nothing is written to the disk: what programs show can be secret. So with this process the terminals end, and what they have shown is gone.
local create_inflate = require("inflate")
local keeper = require("linux.daemon")
local kept = require("terminals.local_terminals")
local libc = require("c.libc")
local memories = require("bind.memory")
local servings = require("terminals.server")
local starting = require("terminals.starting")
local terminal_programs = require("linux.terminal_programs")
local watchings = require("linux.watcher")

--: extends(terminal_programs.Program, starting.TerminalProcess)

-- A picture that unpacks to more isn't shown (bytes), and so much of it is unpacked before it's looked at again.
local MOST_UNPACKED, PIECE = 32 * 1048576, 1024

return function(c, memory, place, say)
	--: is(c, libc.Library); is(memory, memories.Memory); is(place, keeper.KeeperPlace); is(say, Function({ String }, {}))
	keeper(c, memory, place, say, function(socket, tools, changed)
		local watching = watchings({ c = c, memory = memory, socket = socket })
		local start = terminal_programs({ c = c, memory = memory, socket = socket, now_ms = tools.now_ms, watch = watching.process })
		local inflate = create_inflate(memory)
		-- A few bytes can be made to unpack to very many.
		local function decompress(data)
			--: is(data, String)
			--: returns(Optional(String))
			local decoder, pieces, size = inflate.create_decoder(), {}, 0
			--: is(pieces, List(String))
			local function add(chunk)
				--: is(chunk, String)
				--: returns()
				pieces[#pieces + 1], size = chunk, size + #chunk
			end
			for at = 1, #data, PIECE do
				if not decoder:push(data:sub(at, at + PIECE - 1), add) or size > MOST_UNPACKED then return nil end
			end
			if not decoder:finish() then return nil end
			return table.concat(pieces)
		end
		local terminals, end_all = kept.new({ start = start, event_loop = tools, environment = {}, history_bytes = place.keeper_numbers[1] or 0, decompress = decompress, on_terminal_count_changed = changed })
		return { serve_connection = servings({ terminals = terminals, event_loop = tools, instance = ("%d %.3f"):format(c.getpid(), tools.now_ms()) }), end_all_kept = function()
			end_all()
			watching.close()
		end }
	end)
end
