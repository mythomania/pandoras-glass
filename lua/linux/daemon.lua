-- What every process that keeps something for all programs of this user does, whatever it keeps: there is one for each directory, it listens at a socket there, and it ends once nothing is
-- left to keep and nobody is connected. linux.daemon_launcher starts it, and is the other side.
--
--   keeper(c, memory, place, say, begin): returns when nothing is kept and nobody has been connected for stays_ms, or if there is one already for this directory
--     KeeperPlace: private_directory: one that only this user can use, which is made sure of. The socket is in it, called "socket". keeper_numbers: for what is kept
--     say(word): once: "there": it can be connected to, also if it's another one. Or why not
--     begin(socket, tools, changed) -> KeptForAll. socket, tools: of this process. changed(count): how much is kept now
--   KeptForAll: serve_connection(stream, ended): has this connection from then on. ended(): once it's over. end_all_kept(): before it returns
local connections = require("linux.connections")
local libc = require("c.libc")
local linux_files = require("linux.files")
local memories = require("bind.memory")
local processes = require("linux.processes")
local results = require("results")
local sockets = require("linux.sockets")
local streams = require("net.streams")

--: KeptForAll = { serve_connection = Function({ streams.Stream, Function({}, {}) }, {}), end_all_kept = Function({}, {}) }
--: KeeperPlace = { private_directory = String, stays_ms = Number, keeper_numbers = List(Number) }


-- How many can wait to be taken.
local WAITING = 32

return function(c, memory, place, say, begin)
	--: is(c, libc.Library); is(memory, memories.Memory); is(place, KeeperPlace); is(say, Function({ String }, {})); is(begin, Function({ sockets.SocketEventLoop, results.EventLoop, Function({ Number }, {}) }, { KeptForAll }))
	local files = linux_files(c, memory)
	-- Its own session, so that nothing that ends the one it was started from ends this, too.
	c.setsid()
	-- Only whoever a directory belongs to can say who may use it, so it isn't somebody else's afterwards.
	local ok, why = files.create_private_directories(place.private_directory)
	if ok then ok, why = files.set_permissions(place.private_directory, 448) end -- 0700
	local directory, trouble = files.open_file_for_reading(place.private_directory)
	if not ok or not directory then return say(why or trouble or "") end
	local lock = directory.fd
	if not lock then return say("the directory is closed") end
	if not c.flock(lock, c.LOCK_EX + c.LOCK_NB) then return say("there") end

	local process = processes.create_process_functions(c)
	-- Nobody reads what goes wrong in a handler, which isn't called again then.
	local socket = sockets.create_socket_event_loop(c, memory, function() end)
	local tools = { now_ms = process.now_ms, schedule = socket.schedule } --: is(tools, results.EventLoop)
	local count, connected, quiet_since = 0, 0, process.now_ms()
	local kept = begin(socket, tools, function(now) count, quiet_since = now, process.now_ms() end)
	local connection, path = connections.create_connection_factory(c, memory, socket), place.private_directory .. "/socket"

	local function take(from)
		--: is(from, libc.Descriptor)
		--: returns(Boolean)
		local is_any = false
		for _ = 1, WAITING do
			local new = c.accept4(from, c.SOCK_CLOEXEC + c.SOCK_NONBLOCK)
			if not new then break end
			is_any, connected = true, connected + 1
			kept.serve_connection(connection(new), function() connected, quiet_since = connected - 1, process.now_ms() end)
		end
		return is_any
	end
	local function listen()
		--: returns(Optional(libc.Descriptor), Optional(String))
		-- What an earlier one has left, which has the lock no more.
		if files.status(path) then files.remove_file_or_link(path) end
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
		socket.watch_descriptor(own, function() take(own) end)
		return own
	end

	local listener, problem = listen()
	if not listener then return say(problem or "") end
	say("there")
	while true do
		socket.wait_for_events(math.min(1000, place.stays_ms))
		if count == 0 and connected == 0 and process.now_ms() - quiet_since >= place.stays_ms then
			-- Nobody finds it from now on. Who came just before still gets in, and then it stays.
			files.remove_file_or_link(path)
			local is_any = take(listener)
			socket.watch_descriptor(listener, nil)
			c.close(listener)
			if not is_any then break end
			listener, problem = listen()
			if not listener then break end
		end
	end
	kept.end_all_kept()
end
