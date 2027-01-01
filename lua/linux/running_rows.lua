-- What runs on this computer, as a list that can be followed.
--
--   running_rows({ c, memory, socket, now_ms, root }) -> rows(interval_ms) -> a processes.program_rows.Listing of all processes that /proc shows (processes.process_rows), as linux.system has it.
--     interval_ms(): between two times of looking. root: where the program's files are, of which it reads data/kernel/facts.tsv. Nothing is opened before the first call
--
-- A file of /proc is read with one buffer in three calls where it's shorter than that, which `stat`, `status` and `io` of a process are.
-- Names of users are those of /etc/passwd; one that only a directory service knows is said by its number.
local libc = require("c.libc")
local linux_files = require("linux.files")
local machine = require("linux.proc_and_sys")
local memories = require("bind.memory")
local process_rows = require("processes.process_rows")
local processes = require("processes.processes")
local results = require("results")
local signals = require("processes.signals")
local sockets = require("linux.sockets")
local watching = require("linux.watcher")

--: Options = {
--:   c = libc.Library,
--:   memory = memories.Memory,
--:   socket = sockets.SocketEventLoop,
--:   now_ms = Function({}, { Number }),
--:   root = String,
--: }

local MOST = 4096

return function(o)
	--: is(o, Options)
	local c = o.c
	return function(interval_ms)
		--: is(interval_ms, Function({}, { Number }))
		local files = linux_files(c, o.memory)
		local own = machine({ c = c, memory = o.memory, facts = files.read_file(o.root .. "/data/kernel/facts.tsv") or "" })
		local tools = { now_ms = o.now_ms, schedule = o.socket.schedule } --: is(tools, results.EventLoop)
		local room = o.memory.Bytes(MOST)
		local function read(path)
			--: is(path, String)
			--: returns(Optional(String))
			local fd = c.open(path, c.O_RDONLY + c.O_CLOEXEC + c.O_NONBLOCK)
			if not fd then return nil end
			local count = c.read(fd, room)
			c.close(fd)
			if count == MOST then return (files.read_file(path)) end
			return count and room:text(0, count) or nil
		end
		local programs = processes({ event_loop = tools, machine = { processes = own.processes, process = own.process }, read_file = read, watch = watching({ c = c, memory = o.memory, socket = o.socket }).process,
			signal = signals(c), user_id = nil, ancestor_pid = nil })
		local names = nil --: is(names, Optional(Map(Number, String)))
		local listing = process_rows({ event_loop = tools, numbers = own.processes, read_file = read, program = programs.one, interval_ms = interval_ms, user_name = function(id)
			local known = names
			if not known then
				known = {}
				for name, number in (files.read_file("/etc/passwd") or ""):gmatch("([^:\n]+):[^:\n]*:(%d+):") do known[tonumber(number) or -1] = name end
				names = known
			end
			return known[id]
		end })
		return listing
	end
end
