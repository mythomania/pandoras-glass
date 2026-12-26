-- The inside of the process that files what is known about things (finding.filing): what it needs of the system. linux.indexes is the other side.
--
--   index_helper({ c, memory, library, parent }): returns when the process that started it is gone, or needs it no more
local c_rows = require("c.rows")
local filing = require("finding.filing")
local libc = require("c.libc")
local memories = require("bind.memory")
local processes = require("linux.processes")
local sockets = require("linux.sockets")
local telling = require("finding.telling")

--: Options = { c = libc.Library, memory = memories.Memory, library = c_rows.Library, parent = Number }

local ROOM = 65536

return function(opts)
	--: is(opts, Options)
	local c = opts.c
	-- What it's in the middle of when the other side ends is taken back by SQLite the next time.
	assert((c.prctl_PR_SET_PDEATHSIG(c.SIGKILL)), "cannot end with the program")
	if c.getppid() ~= opts.parent then return end
	local fd = assert((c.dup(3)), "there is no socket")
	local socket = sockets(c, opts.memory, function() end)
	local connection, process = socket.socket(fd), processes(c)
	local heard, read, is_gone = {}, telling.reader(), false
	--: is(heard, List(String))
	socket.watch(fd, function()
		local got = connection:recv(ROOM, 0)
		if got then
			for _, message in ipairs(read(got.data)) do heard[#heard + 1] = message end
		else
			is_gone = true
			socket.watch(fd, nil)
		end
	end)
	filing.serve({ library = opts.library, memory = opts.memory, now_ms = process.now_ms, wait = function(ms)
		local until_ms = process.now_ms() + ms
		-- A part of a question isn't one yet.
		while #heard == 0 and not is_gone do
			local left = ms < 0 and -1 or math.ceil(until_ms - process.now_ms())
			if ms >= 0 and left <= 0 then break end
			socket.wait(left)
		end
		if is_gone then return nil end
		local said = heard
		heard = {}
		return said
	end, say = function(text) connection:send(telling.packed({ text })) end, remove = function(path)
		for _, behind in ipairs({ "", "-wal", "-shm" }) do c.unlink(path .. behind) end
	end })
end
