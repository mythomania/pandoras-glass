-- Connections (TCP) from programs on this machine, and from no other machine:
-- it listens on 127.0.0.1 and ::1, and no other address can be named. Whatever
-- lets others in is a program in front, such as `tailscale serve`. Every user
-- and program of this machine can connect, also a page in a browser, so
-- whoever answers has to ask who is there.
--
--   listeners(c, memory, sockets, log) -> listen; c: the C library (c.libc);
--     memory: bind.memory; sockets: linux.sockets, by whose recv all of this
--     goes on; log(message) hears of what goes wrong without ending anything
--   listen(port, on_connection) -> a Listener, or nil and why. port: 0 for one
--     that is free. on_connection(connection) runs for each new one
--   Listener: port: the one it has. close(): takes no more connections; those
--     that are there stay
--   Connection, of which nothing waits:
--     read(max) -> a String of at most max bytes, "" if nothing is there now;
--       nil and "closed" once the other side sends no more, which may still
--       read; nil and why after an error
--     write(data) -> how many bytes of it were taken, from the front, which is
--       fewer than all if the other side doesn't read as fast; nil and why.
--       It's sent at once, however small it is
--     watch(handler, mode): calls handler() while there is something to read,
--       which the end and errors are too; mode "write": while there is room to
--       write; "both": either. It replaces the one before; nil stops it
--     close(): what was written still arrives, unless something is there that
--       wasn't read
local libc = require("c.libc")
local memories = require("bind.memory")
local processes = require("linux.processes")
local sockets = require("linux.sockets")

-- How many can wait to be taken, which the kernel limits as well.
local WAITING = 128
-- Taken in a row before others have their turn.
local AT_ONCE = 32
-- Until the next try when the system has no more descriptors or memory (ms).
local PAUSE_MS = 100
-- How often another free port is tried when the one that IPv4 got is taken for IPv6.
local TRIES = 20

--: local Descriptor = libc.Descriptor
return function(c, memory, socket, log)
	--: is(c, libc.Library)
	--: is(memory, memories.Memory)
	--: is(socket, sockets.M)
	--: is(log, Function({ String }, {}))
	local now_ms = processes(c).now_ms

	local function message(what, reason)
		--: is(what, String)
		--: is(reason, Optional(Number))
		return what .. ": " .. (reason and c.strerror(reason) or "no reason given")
	end

	-- Without `c` in it, as programs get it.
	local Connection = {}
	Connection.__index = Connection
	--: OnConnection = Function({ Connection }, {})

	function Connection:read(max)
		--: is(max, Number)
		local fd = self.fd
		if not fd then return nil, "the connection is closed" end
		local room = memory.Bytes(max)
		local n, reason = c.read(fd, room)
		if n == 0 and max > 0 then return nil, "closed" end
		if n then return room:text(0, n) end
		if reason == c.EAGAIN or reason == c.EINTR then return "" end
		return nil, message("read", reason)
	end

	function Connection:write(data)
		--: is(data, String)
		return self.socket:offer(memory.view(data))
	end

	function Connection:watch(handler, mode)
		--: is(handler, Optional(Function({}, {})))
		--: is(mode, Optional(String))
		local fd = self.fd
		if fd then socket.watch(fd, handler, mode) end
	end

	function Connection:close()
		self.socket:close()
		self.fd = nil
	end

	local function connection(fd)
		--: is(fd, Descriptor)
		local self = setmetatable({ fd = fd, socket = socket.socket(fd) }, Connection)
		--: is(self.fd, Optional(Descriptor))
		return self
	end

	-- Bytes of a struct sockaddr_in or sockaddr_in6 for this machine. The family
	-- is in the order of x86_64 and aarch64, the port in the network's.
	local function address(family, port)
		--: is(family, Number)
		--: is(port, Number)
		local start = string.char(family, 0, math.floor(port / 256), port % 256)
		if family == c.AF_INET then return start .. "\127\0\0\1" .. ("\0"):rep(8) end
		return start .. ("\0"):rep(4) .. ("\0"):rep(15) .. "\1" .. ("\0"):rep(4)
	end

	-- A descriptor that listens, or nil, the reason and what failed.
	local function open(family, port)
		--: is(family, Number)
		--: is(port, Number)
		local fd, reason = c.socket(family, c.SOCK_STREAM + c.SOCK_CLOEXEC + c.SOCK_NONBLOCK, 0)
		if not fd then return nil, reason, "socket" end
		-- Otherwise a port can't be used for a minute after the last program that
		-- had it (socket.7).
		local set, what = c.setsockopt_SO_REUSEADDR(fd, c.SOL_SOCKET, memory.view("\1\0\0\0")), "setsockopt"
		local ok = set ~= nil
		if ok then ok, reason = c.bind(fd, memory.view(address(family, port))) what = "bind" end
		if ok then ok, reason = c.listen(fd, WAITING) what = "listen" end
		if ok then return fd end
		c.close(fd)
		return nil, reason, what
	end

	local function port_of(fd)
		--: is(fd, Descriptor)
		local room = memory.Bytes(28)
		if not c.getsockname(fd, room) then return nil end
		return room:get(2) * 256 + room:get(3)
	end

	-- The descriptors for both, and the port; or nil, nil and why.
	local function open_both(port)
		--: is(port, Number)
		local why = ""
		for _ = 1, port == 0 and TRIES or 1 do
			local first, reason, what = open(c.AF_INET, port)
			-- A machine can be without either.
			local is_missing = reason == c.EAFNOSUPPORT or reason == c.EADDRNOTAVAIL
			if not first and not is_missing then return nil, nil, message(what or "", reason) end
			local list = {}
			--: is(list, List(Descriptor))
			list[1] = first
			local own = first and port_of(first) or port
			local second
			second, reason, what = open(c.AF_INET6, own)
			list[#list + 1] = second
			if second or first and (reason == c.EAFNOSUPPORT or reason == c.EADDRNOTAVAIL) then
				return list, second and port_of(second) or own
			end
			-- What is at only one of the two would be another program for some.
			if first then c.close(first) end
			why = message(what or "", reason)
			if reason ~= c.EADDRINUSE then break end
		end
		return nil, nil, why
	end

	local Listener = {}
	Listener.__index = Listener

	function Listener:close()
		local list = self.list
		self.list = {}
		for _, fd in ipairs(list) do
			socket.watch(fd, nil)
			c.close(fd)
		end
		socket.wake(self.resume, nil)
	end

	local function take(self, fd)
		--: is(self, Listener)
		--: is(fd, Descriptor)
		for _ = 1, AT_ONCE do
			-- on_connection may have closed it.
			if #self.list == 0 then return end
			local new, reason = c.accept4(fd, c.SOCK_CLOEXEC + c.SOCK_NONBLOCK)
			if new then
				self.is_short = false
				-- Otherwise a small write can wait until the other side has acknowledged the one before (tcp.7).
				local set, problem = c.setsockopt_TCP_NODELAY(new, c.IPPROTO_TCP, memory.view("\1\0\0\0"))
				if not set then log(message("setsockopt", problem)) end
				local one = connection(new)
				local ok, trouble = attempt(function()
					self.on_connection(one)
					return true
				end)
				if not ok then
					one:close()
					log(trouble or "")
				end
			elseif reason == c.EAGAIN then
				return
			elseif reason ~= c.EINTR and reason ~= c.ECONNABORTED then
				-- It would be told of the same one again at once.
				if not self.is_short then log(message("cannot take connections", reason)) end
				self.is_short = true
				for _, each in ipairs(self.list) do socket.watch(each, nil) end
				return socket.wake(self.resume, now_ms() + PAUSE_MS)
			end
		end
	end

	local function listen(port, on_connection)
		--: is(port, Number)
		--: is(on_connection, OnConnection)
		assert(port >= 0 and port <= 65535 and port % 1 == 0, "a port is a whole number up to 65535")
		local list, own, why = open_both(port)
		if not list or not own then return nil, why end
		-- is_short: the last try failed. resume: goes on taking.
		local self = setmetatable({ port = own, list = list, on_connection = on_connection, is_short = false, resume = function() end }, Listener)
		function self.resume()
			for _, fd in ipairs(self.list) do
				socket.watch(fd, function() take(self, fd) end)
			end
		end
		self.resume()
		return self
	end
	--: is_function(listen, { Number, OnConnection }, { Optional(Listener), Optional(String) })
	return listen
end
