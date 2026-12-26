-- A disk that nobody waits for: a process does everything with it (linux.disk_work), one thing after the other, and the program goes on. However long a disk
-- takes that has to start first, or that is on a network that is gone.
--
--   disks({ c, memory, architecture, root, socket, now_ms }) -> disk() -> a Disk, for one folder: a slow one holds up only itself. As linux.system has them
--   Disk: ask(name, given, done): done(values, why): values: nil if it wasn't done. why: nil if the process ended before it said so: nobody knows then
--     It starts with the first thing that is asked, and ends when nothing was for IDLE_MS, unless a file is being written: hold(), let_go()
--     close()
local apart_values = require("apart.values")
local connections = require("linux.connections")
local libc = require("c.libc")
local memories = require("bind.memory")
local programs = require("linux.programs")
local sockets = require("linux.sockets")
local streams = require("net.streams")

local IDLE_MS, LEAVE_MS = 10000, 2000

--: local Value = apart_values.Value
--: Options = { c = libc.Library, memory = memories.Memory, architecture = String, root = String, socket = sockets.M, now_ms = Function({}, { Number }) }
--: extends(connections.Connection, streams.Stream)
--: Disk = { ask = Function({ String, List(Value), Function({ Optional(List(Value)), Optional(String) }, {}) }, {}), hold = Function({}, {}), let_go = Function({}, {}), close = Function({}, {}) }

return function(opts)
	--: is(opts, Options)
	local c, socket = opts.c, opts.socket
	local program = programs({ c = c, memory = opts.memory, architecture = opts.architecture, root = opts.root, socket = socket, now_ms = opts.now_ms })
	local connect = connections(c, opts.memory, socket)

	return function()
		local link, pid, last, held = nil, nil, 0, 0
		--: is(link, Optional(streams.Link)); is(pid, Optional(Number))
		local waiting, count = {}, 0
		--: is(waiting, Map(Number, Function({ Optional(List(Value)), Optional(String) }, {})))
		local function finish()
			local own, id = link, pid
			link, pid = nil, nil
			if own then own:close() end
			if id then program.reap(id, opts.now_ms() + LEAVE_MS, function() end) end
			local left = waiting
			waiting, count, held = {}, 0, 0
			for _, done in pairs(left) do done(nil, nil) end
		end
		local function idle() if count == 0 and held == 0 then finish() end end
		local function rest() socket.wake(idle, count == 0 and held == 0 and opts.now_ms() + IDLE_MS or nil) end

		local function start()
			local ours, theirs, reason = c.socketpair(c.AF_UNIX, c.SOCK_STREAM + c.SOCK_CLOEXEC, 0)
			if not ours or not theirs then return nil, "cannot make sockets: " .. (reason and c.strerror(reason) or "") end
			local id, why = program.start({ opts.root .. "/lua/linux/disk_start.lua", opts.root, ("%d"):format(c.getpid()) }, nil, theirs)
			c.close(theirs)
			if not id then
				c.close(ours)
				return nil, why
			end
			c.fcntl_F_SETFL(ours, c.O_NONBLOCK)
			pid = id
			local read = apart_values.reader()
			local own = streams.link(connect(ours), { got = function(data)
				local messages = read(data)
				if not messages then return finish() end
				for _, message in ipairs(messages) do
					local done = waiting[message.id]
					if done then
						waiting[message.id], count = nil, count - 1
						local why_not = message.values[1]
						if message.word == "done" then done(message.values, nil) else done(nil, type(why_not) == "string" and why_not or "it can't be done") end
					end
				end
				rest()
			end, ended = finish })
			link = own
			return own, nil
		end
		--: is_function(start, {}, { Optional(streams.Link), Optional(String) })

		local disk = { ask = function(name, given, done)
			--: is(name, String)
			--: is(given, List(Value))
			--: is(done, Function({ Optional(List(Value)), Optional(String) }, {}))
			local own, why = link, nil
			if not own then own, why = start() end
			if not own then
				local reason = why or "the disk can't be asked"
				return socket.wake(function() done(nil, reason) end, opts.now_ms())
			end
			last, count = last + 1, count + 1
			waiting[last] = done
			local message = { word = "do", id = last, name = name, values = given }
			--: is(message, apart_values.Message)
			own:send(apart_values.write(message))
			socket.wake(idle, nil)
		end, hold = function() held = held + 1 end, let_go = function()
			held = math.max(0, held - 1)
			rest()
		end, close = function()
			socket.wake(idle, nil)
			finish()
		end } --: is(disk, Disk)
		return disk
	end
end
