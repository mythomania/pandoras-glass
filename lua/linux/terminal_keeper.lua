-- The inside of the process that keeps terminals for all programs of this user, so that what runs in them goes on when those end: linux.terminal_keepers starts it, and is
-- the other side.
--
--   terminal_keeper(options): returns when no terminal is left and nobody has been connected for leave_ms, or if there is one already for this directory
--     options: c, memory; directory: one that only this user can use, which is made sure of. The socket is in it, called "socket"
--     history_bytes: how much each terminal keeps of what has scrolled away. leave_ms
--     say(word): once: "there": it can be connected to, also if it's another one. Or why not
-- Nothing is written to the disk: what programs show can be secret. So with this process the terminals end, and what they have shown is gone.
local connections = require("linux.connections")
local inflates = require("inflate")
local kept = require("terminals.kept")
local libc = require("c.libc")
local linux_files = require("linux.files")
local memories = require("bind.memory")
local processes = require("linux.processes")
local results = require("results")
local servings = require("terminals.serving")
local sockets = require("linux.sockets")
local starting = require("terminals.starting")
local streams = require("net.streams")
local terminal_programs = require("linux.terminal_programs")
local watchings = require("linux.watching")

--: Options = { c = libc.Library, memory = memories.Memory, directory = String, history_bytes = Number, leave_ms = Number, say = Function({ String }, {}) }

--: extends(connections.Connection, streams.Stream); extends(terminal_programs.Program, starting.Started)

-- A picture that unpacks to more isn't shown (bytes), and so much of it is unpacked before it's looked at again.
local MOST_UNPACKED, PIECE = 32 * 1048576, 1024
-- How many can wait to be taken.
local WAITING = 32

return function(options)
	--: is(options, Options)
	local c, memory, say = options.c, options.memory, options.say
	local files = linux_files(c, memory)
	-- Its own session, so that nothing that ends the one it was started from ends this, too.
	c.setsid()
	-- Only whoever a directory belongs to can say who may use it, so it isn't somebody else's afterwards.
	local ok, why = files.make_private(options.directory)
	if ok then ok, why = files.set_rights(options.directory, 448) end -- 0700
	local place, trouble = files.open(options.directory)
	if not ok or not place then return say(why or trouble or "") end
	local lock = place.fd
	if not lock then return say("the directory is closed") end
	if not c.flock(lock, c.LOCK_EX + c.LOCK_NB) then return say("there") end

	local process = processes(c)
	-- Nobody reads what goes wrong in a handler, which isn't called again then.
	local socket = sockets(c, memory, function() end)
	local tools = { now_ms = process.now_ms, wake = socket.wake } --: is(tools, results.Tools)
	local watching = watchings({ c = c, memory = memory, socket = socket })
	local start = terminal_programs({ c = c, memory = memory, socket = socket, now_ms = process.now_ms, watch = watching.process })
	local inflate, count, connected, quiet_since = inflates(memory), 0, 0, process.now_ms()
	-- A few bytes can be made to unpack to very many.
	local function decompress(data)
		--: is(data, String)
		local decoder, parts, size = inflate.decoder(), {}, 0
		--: is(parts, List(String))
		local function add(chunk)
			--: is(chunk, String)
			parts[#parts + 1], size = chunk, size + #chunk
		end
		for at = 1, #data, PIECE do
			if not decoder:push(data:sub(at, at + PIECE - 1), add) or size > MOST_UNPACKED then return nil end
		end
		if not decoder:finish() then return nil end
		return table.concat(parts)
	end
	--: is_function(decompress, { String }, { Optional(String) })
	local terminals, end_all = kept.new({ start = start, tools = tools, environment = {}, history_bytes = options.history_bytes, decompress = decompress, changed = function(now)
		count, quiet_since = now, process.now_ms()
	end })
	local serve = servings({ terminals = terminals, tools = tools, instance = ("%d %.3f"):format(c.getpid(), process.now_ms()) })
	local connection, path = connections(c, memory, socket), options.directory .. "/socket"

	local function take(from)
		--: is(from, libc.Descriptor)
		local is_any = false
		for _ = 1, WAITING do
			local new = c.accept4(from, c.SOCK_CLOEXEC + c.SOCK_NONBLOCK)
			if not new then break end
			is_any, connected = true, connected + 1
			serve(connection(new), function() connected, quiet_since = connected - 1, process.now_ms() end)
		end
		return is_any
	end
	local function listen()
		-- What an earlier one has left, which has the lock no more.
		if files.status(path) then files.remove(path) end
		if #path > 107 then return nil, "the path is too long for a socket: " .. path end
		local fd, reason = c.socket(c.AF_UNIX, c.SOCK_STREAM + c.SOCK_CLOEXEC + c.SOCK_NONBLOCK, 0)
		if not fd then return nil, "cannot make a socket: " .. (reason and c.strerror(reason) or "") end
		-- As in linux.sockets' connect.
		local is_bound, what = c.bind(fd, memory.view(string.char(c.AF_UNIX, 0) .. path .. "\0"))
		if is_bound then is_bound, what = c.listen(fd, WAITING) end
		if not is_bound then
			c.close(fd)
			return nil, "cannot listen at " .. path .. ": " .. (what and c.strerror(what) or "")
		end
		local own = fd
		socket.watch(own, function() take(own) end)
		return own
	end
	--: is_function(listen, {}, { Optional(libc.Descriptor), Optional(String) })

	local listener, problem = listen()
	if not listener then return say(problem or "") end
	say("there")
	while true do
		socket.wait(math.min(1000, options.leave_ms))
		if count == 0 and connected == 0 and process.now_ms() - quiet_since >= options.leave_ms then
			-- Nobody finds it from now on. Who came just before still gets in, and then it stays.
			files.remove(path)
			local is_any = take(listener)
			socket.watch(listener, nil)
			c.close(listener)
			if not is_any then break end
			listener, problem = listen()
			if not listener then break end
		end
	end
	end_all()
	watching.close()
end
