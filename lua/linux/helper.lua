-- The inside of the process that helps with a store (things.helping): what it needs of the system. linux.stores is the other side.
--
--   helper({ c, memory, library, path, parent }): returns when the process that started it is gone, or needs it no more
local c_rows = require("c.rows")
local contents = require("things.contents")
local files = require("linux.files")
local helping = require("things.helping")
local libc = require("c.libc")
local memories = require("bind.memory")
local messages = require("things.messages")
local processes = require("linux.processes")
local sockets = require("linux.sockets")

--: Options = { c = libc.Library, memory = memories.Memory, library = c_rows.Library, path = String, parent = Number }

return function(opts)
	--: is(opts, Options)
	local c = opts.c
	-- If the other side ends, so does this, whatever it does then: what it does can be cut off anywhere.
	assert((c.prctl_PR_SET_PDEATHSIG(c.SIGKILL)), "cannot end with the program")
	if c.getppid() ~= opts.parent then return end
	local fd = assert((c.dup(3)), "there is no socket")
	local socket = sockets(c, opts.memory, function() end)
	local connection, process = socket.socket(fd), processes(c)
	local heard, read, is_gone = {}, messages.reader(), false
	--: is(heard, List(String))
	socket.watch(fd, function()
		local got = connection:recv(4096, 0)
		if got then
			for _, message in ipairs(read(got.data)) do heard[#heard + 1] = message end
		else
			is_gone = true
			socket.watch(fd, nil)
		end
	end)
	local function random() error("nothing is made here", 0) end
	--: is_function(random, { Number }, { String })
	local ok, why = attempt(function()
		helping.serve({ library = opts.library, memory = opts.memory, path = opts.path, now_ms = process.now_ms, clock = process.unix_time, random = random,
		contents = contents.open({ files = files(c, opts.memory).on_disk(), memory = opts.memory, directory = opts.path .. "-contents", random = random, clock = process.unix_time }),
		wait = function(ms)
			if not is_gone then socket.wait(ms) end
			if is_gone then return nil end
			local said = heard
			heard = {}
			return said
		end, say = function(text) connection:send(messages.framed(text)) end })
		return true
	end)
	-- Whoever is there says it: nobody hears this process.
	if not ok and not is_gone then connection:send(messages.framed("e" .. (why or ""))) end
end
