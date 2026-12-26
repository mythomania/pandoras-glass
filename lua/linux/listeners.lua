-- Connections from other programs. Unless another place is named, only those on this
-- machine can connect: it listens on 127.0.0.1 and ::1. Every user and program of this
-- machine can connect, also a page in a browser, so whoever answers has to ask who is there.
--
--   listeners(c, memory, sockets, log) -> listen; c: the C library (c.libc);
--     memory: bind.memory; sockets: linux.sockets, by whose recv all of this
--     goes on; log(message) hears of what goes wrong without ending anything
--   listen(port, on_connection, place) -> a Listener, or nil and why. port: 0 for one
--     that is free. on_connection(connection) runs for each new one
--     place: "localhost", also if it's nil; an address of this machine, such as "192.168.1.4" or
--     "fd00::4"; "0.0.0.0" for all its IPv4 addresses, "::" for all; or the path of a Unix socket,
--     which has no port. Everyone who may enter its directory can connect to it
--   Listener: port: the one it has, or 0. close(): takes no more connections; those
--     that are there stay
--   Connection: as linux.connections has it
local connections = require("linux.connections")
local dns = require("net.dns")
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

	local connection = connections(c, memory, socket)
	--: local Connection = connections.Connection

	local HERE, HERE_6 = "\127\0\0\1", ("\0"):rep(15) .. "\1"
	-- Bytes of a struct sockaddr_in or sockaddr_in6. The family is in the order of x86_64 and
	-- aarch64, the port and the host in the network's. host: 4 or 16 bytes
	local function address(host, port)
		--: is(host, String)
		--: is(port, Number)
		local start = string.char(#host == 4 and c.AF_INET or c.AF_INET6, 0, math.floor(port / 256), port % 256)
		if #host == 4 then return start .. host .. ("\0"):rep(8) end
		return start .. ("\0"):rep(4) .. host .. ("\0"):rep(4)
	end
	--: is_function(address, { String, Number }, { String })

	-- A descriptor that listens, or nil, the reason and what failed.
	local function open(family, name)
		--: is(family, Number)
		--: is(name, String)
		local fd, reason = c.socket(family, c.SOCK_STREAM + c.SOCK_CLOEXEC + c.SOCK_NONBLOCK, 0)
		if not fd then return nil, reason, "socket" end
		-- Otherwise a port can't be used for a minute after the last program that
		-- had it (socket.7).
		local set, what = c.setsockopt_SO_REUSEADDR(fd, c.SOL_SOCKET, memory.view("\1\0\0\0")), "setsockopt"
		local ok = set ~= nil
		if ok then ok, reason = c.bind(fd, memory.view(name)) what = "bind" end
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
			local first, reason, what = open(c.AF_INET, address(HERE, port))
			-- A machine can be without either.
			local is_missing = reason == c.EAFNOSUPPORT or reason == c.EADDRNOTAVAIL
			if not first and not is_missing then return nil, nil, message(what or "", reason) end
			local list = {}
			--: is(list, List(Descriptor))
			list[1] = first
			local own = first and port_of(first) or port
			local second
			second, reason, what = open(c.AF_INET6, address(HERE_6, own))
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

	-- The same for a single address.
	local function open_at(host, port)
		--: is(host, String)
		--: is(port, Number)
		local fd, reason, what = open(#host == 4 and c.AF_INET or c.AF_INET6, address(host, port))
		if not fd then return nil, nil, message(what or "", reason) end
		local list, own = { fd }, port_of(fd) or port
		--: is(list, List(Descriptor))
		-- Usually "::" takes IPv4 as well, and then its port is in use (ipv6.7, IPV6_V6ONLY).
		if host == ("\0"):rep(16) then list[2] = open(c.AF_INET, address("\0\0\0\0", own)) end
		return list, own
	end
	local function is_socket(path)
		--: is(path, String)
		local at, st = c.open(path, c.O_PATH + c.O_NOFOLLOW + c.O_CLOEXEC), c.new.statx(1)
		if not at then return false end
		local ok = c.statx(at, "", c.AT_EMPTY_PATH, c.STATX_BASIC_STATS, st)
		c.close(at)
		local mode = st:get_stx_mode(0)
		return ok ~= nil and mode - mode % 4096 == c.S_IFSOCK
	end
	--: is_function(is_socket, { String }, { Boolean })
	local function open_socket(path)
		--: is(path, String)
		if #path > 107 then return nil, nil, "socket path too long: " .. path end
		local name = string.char(c.AF_UNIX, 0) .. path .. "\0"
		local fd, reason, what = open(c.AF_UNIX, name)
		if not fd and reason == c.EADDRINUSE then
			-- One is left when a program was killed. A socket that somebody still listens at isn't touched, nor a file of another kind.
			local other = c.socket(c.AF_UNIX, c.SOCK_STREAM + c.SOCK_CLOEXEC + c.SOCK_NONBLOCK, 0)
			if other then
				local _, why = c.connect(other, memory.view(name))
				c.close(other)
				if why == c.ECONNREFUSED and is_socket(path) and c.unlink(path) then fd, reason, what = open(c.AF_UNIX, name) end
			end
		end
		if not fd then return nil, nil, message((what or "") .. " " .. path, reason) end
		-- A proxy usually runs as another user (0666). Who gets to it is up to the directory.
		local ok, problem = c.chmod(path, 438)
		if not ok then log(message("chmod " .. path, problem)) end
		return { fd }, 0
	end
	local function open_all(place, port)
		--: is(place, String)
		--: is(port, Number)
		if place == "localhost" then return open_both(port) end
		if place:sub(1, 1) == "/" then return open_socket(place) end
		local host = dns.address(place)
		if not host then return nil, nil, place .. " isn't an IP address, a path or “localhost”" end
		local list, own, why = open_at(host, port)
		return list, own, why and place .. ": " .. why
	end
	--: is_function(open_all, { String, Number }, { Optional(List(Descriptor)), Optional(Number), Optional(String) })

	local Listener = {}
	Listener.__index = Listener

	function Listener:close()
		local list = self.list
		self.list = {}
		for _, fd in ipairs(list) do
			socket.watch(fd, nil)
			c.close(fd)
		end
		if #list > 0 and self.path then c.unlink(self.path) end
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
				if not self.path then
					local set, problem = c.setsockopt_TCP_NODELAY(new, c.IPPROTO_TCP, memory.view("\1\0\0\0"))
					if not set then log(message("setsockopt", problem)) end
				end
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

	local function listen(port, on_connection, place)
		--: is(place, Optional(String))
		--: is(port, Number)
		--: is(on_connection, Function({ Connection }, {}))
		assert(port >= 0 and port <= 65535 and port % 1 == 0, "a port is a whole number up to 65535")
		local list, own, why = open_all(place or "localhost", port)
		if not list or not own then return nil, why end
		-- is_short: the last try failed. resume: goes on taking.
		local self = setmetatable({ path = place and place:sub(1, 1) == "/" and place or nil, port = own, list = list, on_connection = on_connection, is_short = false, resume = function() end }, Listener)
		function self.resume()
			for _, fd in ipairs(self.list) do
				socket.watch(fd, function() take(self, fd) end)
			end
		end
		self.resume()
		return self
	end
	--: is_function(listen, { Number, Function({ Connection }, {}), Optional(String) }, { Optional(Listener), Optional(String) })
	return listen
end
