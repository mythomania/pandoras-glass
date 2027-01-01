-- That a program runs once for each user and each of its stores, and that starting it again reaches the one that runs.
--
--   only_one(c, memory, sockets, log) -> function; c: the C library (c.libc); memory: bind.memory; sockets: linux.sockets
--   only_one(name, asked) -> an end, to be called when the program is over, if this is the first of that name; asked(): somebody has started
--     it again. nil and why if there is one already, which is told
-- The name is one of the abstract namespace (unix.7), which goes with the process however that ends, so nothing is left of one that was
-- killed. linux.instance_name makes it fit, however long it is. Every program of this machine can take a name or reach it, so nothing but that
-- somebody was there is learned from it.
local libc = require("c.libc")
local memories = require("bind.memory")
local sockets = require("linux.sockets")
local one_name = require("linux.instance_name")

-- How many can wait to be taken, and are taken at once.
local WAITING = 8

return function(c, memory, socket, log)
	--: is(c, libc.Library)
	--: is(memory, memories.Memory)
	--: is(socket, sockets.SocketEventLoop)
	--: is(log, Function({ String }, {}))
	return function(name, asked)
		--: is(name, String)
		--: is(asked, Function({}, {}))
		name = one_name(name, c.getuid())
		local fd, reason = c.socket(c.AF_UNIX, c.SOCK_STREAM + c.SOCK_CLOEXEC + c.SOCK_NONBLOCK, 0)
		if not fd then return nil, "cannot see whether it runs already: " .. (reason and c.strerror(reason) or "") end
		-- As in linux.sockets' connect.
		local ok, why = c.bind(fd, memory.view(string.char(c.AF_UNIX, 0) .. "\0" .. name))
		if ok then ok, why = c.listen(fd, WAITING) end
		if not ok then
			c.close(fd)
			if why ~= c.EADDRINUSE then return nil, "cannot see whether it runs already: " .. (why and c.strerror(why) or "") end
			local other, trouble = socket.connect_to_abstract_name_without_waiting(name)
			if other then other:close() else log(trouble or "") end
			return nil, "it runs already"
		end
		socket.watch_descriptor(fd, function()
			local is_asked = false
			for _ = 1, WAITING do
				local new = c.accept4(fd, c.SOCK_CLOEXEC + c.SOCK_NONBLOCK)
				if not new then break end
				c.close(new)
				is_asked = true
			end
			if is_asked then asked() end
		end)
		return function()
			socket.watch_descriptor(fd, nil)
			c.close(fd)
		end
	end
end
