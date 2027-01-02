-- linux.listeners: that it can only be reached from this machine, and that
-- reading and writing never wait.
local listeners = require("linux.listeners")
local support = ...
local eq, c, memory = support.eq, support.libc, support.memory

local log = {}
local sockets, _, pair = support.connections(function(text) log[#log + 1] = text end)
local listen = listeners.create_listen_function(c, memory, sockets, function(text) log[#log + 1] = text end)
-- To wait with. Without its other end it would be closed.
local idle, other_end = pair()

local function wait_for(is_done)
	local give_up = support.now_ms() + 30000
	while not is_done() do
		assert(other_end.fd and support.now_ms() < give_up, "nothing happens")
		idle:receive(16, 50)
	end
end

local FOUR, SIX = "\127\0\0\1" .. ("\0"):rep(8), ("\0"):rep(4) .. ("\0"):rep(15) .. "\1" .. ("\0"):rep(4)

local function bytes(family, port, rest)
	return memory.view(string.char(family, 0, math.floor(port / 256), port % 256) .. rest)
end

-- A client: a socket of linux.socket_event_loop, or nil and the reason.
local function connect(port, family)
	family = family or c.AF_INET
	local fd = assert(c.socket(family, c.SOCK_STREAM + c.SOCK_CLOEXEC, 0))
	local ok, reason = c.connect(fd, bytes(family, port, family == c.AF_INET and FOUR or SIX))
	if ok then return sockets.socket_from_descriptor(fd) end
	c.close(fd)
	return nil, reason
end

local function has_ipv6()
	local fd = c.socket(c.AF_INET6, c.SOCK_STREAM + c.SOCK_CLOEXEC, 0)
	local ok = fd and c.bind(fd, bytes(c.AF_INET6, 0, SIX))
	if fd then c.close(fd) end
	return ok
end

-- What listens at a port, from the kernel's lists: { address = true }.
local function listening(port)
	local found = {}
	for _, list in ipairs({ "/proc/net/tcp", "/proc/net/tcp6" }) do
		for address, own, state in (support.files.read_file(list) or ""):gmatch("%d+: (%x+):(%x+) %x+:%x+ (%x+)") do
			if tonumber(own, 16) == port and state == "0A" then found[address] = true end
		end
	end
	return found
end

-- A listener and a connection between both ends.
local function connected(family)
	local got
	local listener = assert(listen(0, function(one) got = one end))
	local client = assert(connect(listener.port, family))
	wait_for(function() return got end)
	return got, client, listener
end

local T = {}

T.waiting_without_a_window = function()
	local now_ms = support.now_ms
	-- What the tests before this one left.
	while sockets.wait_for_events(0) do end
	local begun = now_ms()
	eq(sockets.wait_for_events(30), false)
	assert(now_ms() - begun >= 29)
	-- A time, without any limit.
	local rung = 0
	local function ring() rung = rung + 1 end
	begun = now_ms()
	sockets.schedule(ring, begun + 20)
	eq(sockets.wait_for_events(-1), true) eq(rung, 1)
	assert(now_ms() - begun >= 20)
	eq(sockets.wait_for_events(0), false)
	-- A server.
	local listener = assert(listen(0, function(one)
		one:watch(function()
			local got = one:read(100)
			if got then one:write(got:upper()) else one:close() end
		end)
	end))
	local client = assert(connect(listener.port))
	client:send("hello")
	local told
	sockets.watch_descriptor(client.fd, function() told = c.read(client.fd, memory.Bytes(5)) end)
	while not told do eq(sockets.wait_for_events(30000), true) end
	eq(told, 5)
	client:close()
	eq(sockets.wait_for_events(30000), true)
	listener:close()
	-- One in a handler would wait for what can't run.
	local ok, why
	sockets.schedule(function() ok, why = pcall(sockets.wait_for_events, -1) end, 0)
	eq(sockets.wait_for_events(-1), true) eq(ok, false)
	assert(tostring(why):find("a handler can't wait", 1, true), why)
end

T.small_writes_go_at_once = function()
	local one, client, listener = connected()
	-- 20 pairs of small writes, each answered only after its second one: with Nagle's algorithm, the second would wait for
	-- the other side to acknowledge the first, which Linux puts off by at least 40 ms (net/tcp.h, TCP_DELACK_MIN).
	client:send("x")
	wait_for(function() return one:read(10) == "x" end)
	local times = {}
	for i = 1, 20 do
		local begun = support.now_ms()
		one:write("a")
		one:write("b")
		local got = ""
		while #got < 2 do got = got .. assert(client:receive(10, 30000)).data end
		times[i] = support.now_ms() - begun
		client:send("c")
		wait_for(function() return one:read(10) == "c" end)
	end
	table.sort(times)
	assert(times[5] < 35, times[5])
	one:close() client:close() listener:close()
end

T.only_this_machine = function()
	local listener = assert(listen(0, function() end))
	local found, count = listening(listener.port), 0
	for address in pairs(found) do
		assert(address == "0100007F" or address == "00000000000000000000000001000000", address)
		count = count + 1
	end
	eq(count, has_ipv6() and 2 or 1)
	listener:close()
	eq(next(listening(listener.port)), nil)
	eq(select(2, connect(listener.port)), c.ECONNREFUSED)
	listener:close()
end

T.both_ways = function()
	for _, family in ipairs(has_ipv6() and { c.AF_INET, c.AF_INET6 } or { c.AF_INET }) do
		local one, client, listener = connected(family)
		eq(support.is_close_on_exec(one.fd), true)
		eq(one:read(100), "")
		client:send("hello")
		local heard = ""
		one:watch(function() heard = heard .. one:read(3) end)
		wait_for(function() return heard == "hello" end)
		eq(one:write("good\0day"), 8)
		eq(client:receive(100, 5000).data, "good\0day")
		-- Those that are there stay.
		listener:close()
		eq(one:write("x"), 1)
		eq(client:receive(100, 5000).data, "x")
		one:close()
		one:close()
		eq(select(2, client:receive(100, 5000)), "closed")
		eq(one:read(1), nil)
		eq(one:write("x"), nil)
		client:close()
	end
end

T.writing_does_not_wait = function()
	local one, client, listener = connected()
	local data, sent = ("0123456789abcdef"):rep(2 ^ 20), 0
	-- Nobody reads yet, so not all has room.
	repeat
		local n = assert(one:write(data:sub(sent + 1, sent + 2 ^ 20)))
		sent = sent + n
	until n == 0
	assert(sent > 0 and sent < #data)
	one:watch(function()
		sent = sent + assert(one:write(data:sub(sent + 1, sent + 2 ^ 18)))
		if sent == #data then one:close() end
	end, "write")
	local parts = {}
	while true do
		local got = client:receive(2 ^ 18, 5000)
		if not got then break end
		parts[#parts + 1] = got.data
	end
	eq(table.concat(parts) == data, true)
	client:close()
	listener:close()
end

T.the_end_and_errors = function()
	local one, client, listener = connected()
	client:send("last")
	client:close()
	local text, why = "", nil
	one:watch(function()
		local got, trouble = one:read(100)
		text, why = text .. (got or ""), trouble
		if trouble then one:close() end
	end)
	wait_for(function() return why end)
	eq(text, "last")
	eq(why, "closed")
	-- Closed with something unread, which is an error for the other side, and no signal.
	one, client = connected()
	one:write("unread")
	assert(client:receive(1, 5000))
	client:close()
	wait_for(function()
		local n, trouble = one:write("x")
		return not n and trouble
	end)
	one:close()
	listener:close()
end

T.a_port_that_is_taken = function()
	local listener = assert(listen(0, function() end))
	local second, why = listen(listener.port, function() end)
	eq(second, nil)
	eq(why, "bind: Address in use")
	local port = listener.port
	listener:close()
	-- Again at once, also while the kernel still knows connections of the one before.
	local one, client, again = connected()
	one:close()
	client:close()
	again:close()
	again = assert(listen(again.port, function() end))
	again:close()
	if has_ipv6() then
		-- Somebody else at ::1 would get what is meant for this one.
		local other = assert(c.socket(c.AF_INET6, c.SOCK_STREAM + c.SOCK_CLOEXEC, 0))
		assert(c.bind(other, bytes(c.AF_INET6, port, SIX)))
		assert(c.listen(other, 1))
		eq(select(2, listen(port, function() end)), "bind: Address in use")
		eq(listening(port)["0100007F"], nil)
		c.close(other)
	end
	for _, wrong in ipairs({ -1, 65536, 1.5 }) do
		eq((pcall(function() return listen(wrong, function() end) end)), false)
	end
end

T.a_handler_that_fails_ends_only_its_connection = function()
	local count, before = 0, #log
	local listener = assert(listen(0, function(one)
		count = count + 1
		if count == 1 then error("not this one", 0) end
		one:write("yes")
	end))
	local first, second = assert(connect(listener.port)), assert(connect(listener.port))
	wait_for(function() return count == 2 end)
	eq(select(2, first:receive(10, 5000)), "closed")
	eq(second:receive(10, 5000).data, "yes")
	eq(#log, before + 1)
	eq(log[#log], "not this one")
	first:close()
	second:close()
	listener:close()
end

T.many_at_once = function()
	local got = {}
	local listener = assert(listen(0, function(one) got[#got + 1] = one end))
	local clients = {}
	for i = 1, 100 do clients[i] = assert(connect(listener.port)) end
	wait_for(function() return #got == 100 end)
	for i = 1, 100 do
		got[i]:close()
		clients[i]:close()
	end
	listener:close()
end

T.without_descriptors_it_tries_again_later = function()
	-- The C library, of which accept4 fails at first.
	local short, tries = setmetatable({}, { __index = c }), 0
	function short.accept4(fd, flags)
		tries = tries + 1
		if tries < 3 then return nil, c.EMFILE end
		return c.accept4(fd, flags)
	end
	local got
	local before = #log
	local listener = assert(listeners.create_listen_function(short, memory, sockets, function(text) log[#log + 1] = text end)(0, function(one) got = one end))
	local client = assert(connect(listener.port))
	local start = support.now_ms()
	wait_for(function() return got end)
	assert(support.now_ms() - start >= 190)
	eq(tries < 6, true)
	eq(#log, before + 1)
	got:close()
	client:close()
	listener:close()
end

return T
