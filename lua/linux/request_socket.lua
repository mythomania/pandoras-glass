-- A socket file at which other processes wait for an answer, and by which each side learns that the other is gone. Who may connect is decided by the folder
-- that the file is in: one that only this user can use.
--
--   answering(c, memory, sockets, log) -> serve; c: the C library (c.libc); memory: bind.memory; sockets: linux.sockets
--   serve(path, came) -> an end, to be called when the program is over; nil and why if nobody can wait there
--     came(line, waiter): somebody connected and sent a line, which comes without its newline
--     Waiter: answer(text): sends it and ends the connection. end_unanswered(): ends it without an answer. gone(heard): heard() is called once if the other side ends it before there's an answer
--       process: the id of the process at the other end, as it was when it connected; nil if the system doesn't say
--   awaiting(c, memory, sockets)(path, line, within_ms) -> all that was answered, or nil and why: "nobody is there" if nobody listens within that time,
--     "it ended" if the connection ended without an answer
local libc = require("c.libc")
local memories = require("bind.memory")
local sockets = require("linux.sockets")

local M = {}

-- How many can wait to be taken, and the longest line that is read.
local WAITING, LINE = 8, 4096
-- Between two attempts to connect (ms).
local AGAIN_MS = 30

--: RequestConnection = { send_response = Function({ String }, {}), end_unanswered = Function({}, {}), set_disconnect_callback = Function({ Function({}, {}) }, {}), process = Optional(Number) }

local function address(c, path)
	--: is(c, libc.Library); is(path, String)
	--: returns(String)
	-- A struct sockaddr_un, as in linux.sockets' connect.
	return string.char(c.AF_UNIX, 0) .. path .. "\0"
end

function M.answering(c, memory, socket, log)
	--: is(c, libc.Library); is(memory, memories.Memory); is(socket, sockets.SocketEventLoop); is(log, Function({ String }, {}))
	return function(path, came)
		--: is(path, String); is(came, Function({ String, RequestConnection }, {}))
		if #path > 107 then return nil, "the path of the socket is too long: " .. path end
		local fd, reason = c.socket(c.AF_UNIX, c.SOCK_STREAM + c.SOCK_CLOEXEC + c.SOCK_NONBLOCK, 0)
		if not fd then return nil, "no socket: " .. (reason and c.strerror(reason) or "") end
		-- One that a process left which was killed. only_one has made sure that no other instance uses it.
		c.unlink(path)
		local ok, why = c.bind(fd, memory.view(address(c, path)))
		if ok then ok, why = c.listen(fd, WAITING) end
		if not ok then
			c.close(fd)
			return nil, "nobody can wait at " .. path .. ": " .. (why and c.strerror(why) or "")
		end
		local function take(new)
			--: is(new, libc.Descriptor)
			--: returns()
			local one, line, heard, is_over = socket.socket_from_descriptor(new), "", nil, false
			--: is(heard, Optional(Function({}, {})))
			local process = nil --: is(process, Optional(Number))
			-- A struct ucred: three numbers of 32 bits, the lowest byte first on what this runs on; the first is the process. 0: it's in a namespace that this one doesn't see.
			local credentials = memory.Bytes(12)
			if c.getsockopt_SO_PEERCRED(new, c.SOL_SOCKET, credentials) then process = credentials:get(0) + credentials:get(1) * 256 + credentials:get(2) * 65536 + credentials:get(3) * 16777216 end
			if process == 0 then process = nil end
			local waiter = { process = process, send_response = function(text)
				if is_over then return end
				is_over = true
				local sent, trouble = one:send(text)
				if not sent then log(trouble or "") end
				one:close()
			end, end_unanswered = function()
				if is_over then return end
				is_over = true
				one:close()
			end, set_disconnect_callback = function(fn) heard = fn end } --: is(waiter, RequestConnection)
			local is_asked = false
			socket.watch_descriptor(new, function()
				local got, trouble = one:receive(LINE, 0)
				if got then
					if is_asked or got.data == "" then return end
					line = line .. got.data
					local whole = line:match("^([^\n]*)\n")
					if whole then
						is_asked = true
						came(whole, waiter)
					elseif #line > LINE then
						is_over = true
						one:close()
					end
					return
				end
				if is_over then return end
				is_over = true
				if trouble ~= "closed" then log(trouble or "") end
				one:close()
				if heard then heard() end
			end)
		end
		socket.watch_descriptor(fd, function()
			for _ = 1, WAITING do
				local new = c.accept4(fd, c.SOCK_CLOEXEC + c.SOCK_NONBLOCK)
				if not new then break end
				take(new)
			end
		end)
		return function()
			socket.watch_descriptor(fd, nil)
			c.close(fd)
			c.unlink(path)
		end
	end
end

function M.awaiting(c, memory, socket)
	--: is(c, libc.Library); is(memory, memories.Memory); is(socket, sockets.SocketEventLoop)
	return function(path, line, within_ms)
		--: is(path, String); is(line, String); is(within_ms, Number)
		local one = nil --: is(one, Optional(sockets.Socket))
		local left = within_ms
		while not one do
			one = socket.connect_to_path(path)
			if not one then
				if left <= 0 then return nil, "nobody is there" end
				socket.wait_for_events(AGAIN_MS)
				left = left - AGAIN_MS
			end
		end
		local ok, why = one:send(line .. "\n")
		if not ok then
			one:close()
			return nil, why
		end
		local all = {} --: is(all, List(String))
		while true do
			local got, trouble = one:receive(65536, -1)
			if not got then
				one:close()
				if trouble ~= "closed" then return nil, trouble end
				if #all == 0 then return nil, "it ended" end
				return table.concat(all)
			end
			all[#all + 1] = got.data
		end
	end
end

return M
