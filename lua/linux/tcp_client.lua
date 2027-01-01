-- Connections (TCP) to other machines, and to this one.
--
--   dialing(opts) -> to; opts: { c, memory, socket, now_ms, read_file, random }: as linux.system has them; socket: linux.sockets
--   to(host, port, is_allowed) -> a Reach (net.streams) to that place alone. is_allowed(address): whether it may go to these 4 or 16 bytes, which is asked for each that the host turns out to have; nil: to all. host: a name, or an address that is written out. Nothing happens
--     until it's opened
--
-- It asks the name servers of resolv.conf itself, as getaddrinfo would let everything else wait. So names that only another
-- part of the system knows (nsswitch.conf: mDNS, NIS) are only found if the name server knows them, as systemd-resolved does.
-- It asks them over TCP, which all of them have to take (RFC 7766, section 5). Some small routers don't: data/c/claims doesn't have
-- datagram sockets yet, which is what they would need.
local connections = require("linux.connections")
local dns = require("net.dns")
local libc = require("c.libc")
local memories = require("bind.memory")
local sockets = require("linux.sockets")
local streams = require("net.streams")

-- After how long the next address is tried as well (RFC 8305, section 5), the next name server is asked (resolv.conf.5: 5 s; other
-- resolvers use less), and all of it is given up (ms).
local NEXT_MS, ASK_MS, GIVE_UP_MS = 250, 2000, 30000
-- The length before a message (RFC 1035, section 4.2.2) allows no more.
local ANSWER = 65536
local DNS_PORT = 53

--: Options = { c = libc.Library, memory = memories.Memory, socket = sockets.SocketEventLoop, now_ms = Function({}, { Number }), read_file = Function({ String }, { Optional(String) }), random_bytes = Function({ Number }, { String }) }
--: Allowed = Optional(Function({ String }, { Boolean }))

return function(opts)
	--: is(opts, Options)
	local c, socket, memory, now_ms = opts.c, opts.socket, opts.memory, opts.now_ms
	local connection = connections.create_connection_factory(c, memory, socket)

	local function reason_of(reason)
		--: is(reason, Optional(Number))
		--: returns(String)
		return reason and c.strerror(reason) or "unknown error"
	end

	-- Bytes of a struct sockaddr_in or sockaddr_in6. The family is in the order of x86_64 and aarch64.
	local function place(address, port)
		--: is(address, String)
		--: is(port, Number)
		--: returns(memories.View)
		local rest = string.char(math.floor(port / 256), port % 256)
		if #address == 4 then return memory.view(string.char(c.AF_INET, 0) .. rest .. address .. ("\0"):rep(8)) end
		return memory.view(string.char(c.AF_INET6, 0) .. rest .. ("\0"):rep(4) .. address .. ("\0"):rep(4))
	end

	-- done(addresses) or done(nil, why), later or at once.
	--: Found = Function({ Optional(List(String)), Optional(String) }, {})
	local function look_up(host, done)
		--: is(host, String)
		--: is(done, Found)
		--: returns(Function({}, {}))
		local written = dns.parse_ip_address(host)
		if written then
			done({ written })
			return function() end
		end
		local known = dns.find_addresses_in_hosts_file(opts.read_file("/etc/hosts") or "", host)
		-- Never asked of anyone else (RFC 6761, section 6.3).
		if #known == 0 and (host == "localhost" or host:find("%.localhost$")) then known = { "\127\0\0\1", ("\0"):rep(15) .. "\1" } end
		if #known > 0 then
			done(known)
			return function() end
		end
		local servers = dns.list_name_servers(opts.read_file("/etc/resolv.conf") or "")
		if #servers == 0 then servers = { "\127\0\0\1" } end
		local open_ones = {}
		--: is(open_ones, List(connections.SocketConnection))
		local at, is_done, waiting, found, last_why = 0, false, 2, {}, nil
		--: is(found, List(String))
		--: is(last_why, Optional(String))
		local function ask_next() end
		local function finish(why)
			--: is(why, Optional(String))
			--: returns()
			if is_done then return end
			is_done = true
			socket.schedule(ask_next, nil)
			for _, each in ipairs(open_ones) do each:close() end
			if #found > 0 then done(found) else done(nil, why) end
		end
		local function ask(server, is_six)
			--: is(server, String)
			--: is(is_six, Boolean)
			--: returns()
			local fd = c.socket(#server == 4 and c.AF_INET or c.AF_INET6, c.SOCK_STREAM + c.SOCK_CLOEXEC + c.SOCK_NONBLOCK, 0)
			if not fd then return end
			local one = connection(fd)
			open_ones[#open_ones + 1] = one
			local first, second = opts.random_bytes(2):byte(1, 2)
			local id = (first or 0) * 256 + (second or 0)
			local question = dns.create_query(id, host, is_six and "AAAA" or "A")
			local got = ""
			local function hear()
				local piece, trouble = one:read(ANSWER)
				if trouble then
					last_why = "the name server: " .. trouble
					one:close()
					waiting = waiting - 1
					-- The next server needn't wait for its time.
					if waiting == 0 then ask_next() end
					return
				end
				got = got .. (piece or "")
				local high, low = got:byte(1, 2)
				local length = (high or 0) * 256 + (low or 0)
				if #got < 2 or #got < length + 2 then return end
				local message = got:sub(3, length + 2)
				local addresses, why = dns.parse_response(message, id)
				if not addresses and not why then return end
				last_why = why or last_why
				for _, address in ipairs(addresses or {}) do found[#found + 1] = address end
				one:close()
				waiting = waiting - 1
				if waiting == 0 then finish(last_why or "the host has no address") end
			end
			local goal = place(server, DNS_PORT)
			local function step()
				local ok, trouble = c.connect(fd, goal)
				if trouble == c.EINPROGRESS or trouble == c.EALREADY or trouble == c.EINTR then return one:watch(step, "write") end
				if ok or trouble == c.EISCONN then one:write(string.char(math.floor(#question / 256), #question % 256) .. question) end
				-- If it failed, reading says so.
				one:watch(hear)
			end
			step()
		end
		function ask_next()
			-- One of the two questions may have been answered.
			if #found > 0 then return finish() end
			at = at + 1
			local server = servers[at]
			if not server then return finish(last_why or "no DNS server responds") end
			waiting = 2
			ask(server, false)
			ask(server, true)
			socket.schedule(ask_next, now_ms() + ASK_MS)
		end
		local fine, trouble = pcall(function()
			ask_next()
		end)
		if not fine then finish(trouble) end
		return function()
			done = function() end
			finish()
		end
	end

	local function open(host, port, is_allowed, done)
		--: is(host, String)
		--: is(port, Number)
		--: is(is_allowed, Allowed)
		--: is(done, streams.StreamCallback)
		--: returns(Function({}, {}))
		local tried, is_done, at, going, addresses = {}, false, 0, 0, {}
		--: is(tried, List(connections.SocketConnection))
		--: is(addresses, List(String))
		local why = "no address"
		local function next_one() end
		local function give_up() end
		local function finish(stream, trouble)
			--: is(stream, Optional(connections.SocketConnection))
			--: is(trouble, Optional(String))
			--: returns()
			if is_done then return end
			is_done = true
			socket.schedule(next_one, nil)
			socket.schedule(give_up, nil)
			for _, each in ipairs(tried) do
				if each ~= stream then each:close() end
			end
			if stream then stream:watch(nil) end
			done(stream, trouble)
		end
		function give_up() finish(nil, "no response within " .. GIVE_UP_MS / 1000 .. " s") end
		local function failed(trouble)
			--: is(trouble, String)
			--: returns()
			why = trouble
			if at < #addresses then next_one() elseif going == 0 then finish(nil, why) end
		end
		function next_one()
			at = at + 1
			local address = addresses[at]
			if is_done or not address then return end
			if at < #addresses then socket.schedule(next_one, now_ms() + NEXT_MS) end
			local fd, reason = c.socket(#address == 4 and c.AF_INET or c.AF_INET6, c.SOCK_STREAM + c.SOCK_CLOEXEC + c.SOCK_NONBLOCK, 0)
			if not fd then return failed("socket: " .. reason_of(reason)) end
			local one, goal = connection(fd), place(address, port)
			tried[#tried + 1] = one
			going = going + 1
			local function step()
				local ok, trouble = c.connect(fd, goal)
				-- Asked again, it says what became of the first (Linux and the BSDs).
				if ok or trouble == c.EISCONN then
					c.setsockopt_TCP_NODELAY(fd, c.IPPROTO_TCP, memory.view("\1\0\0\0"))
					return finish(one)
				end
				if trouble == c.EINPROGRESS or trouble == c.EALREADY or trouble == c.EINTR then return one:watch(step, "write") end
				one:close()
				going = going - 1
				failed(reason_of(trouble))
			end
			step()
		end
		socket.schedule(give_up, now_ms() + GIVE_UP_MS)
		local stop_looking = function() end
		-- From the next turn on, so that done never runs before this has returned.
		local function begin()
			stop_looking = look_up(host, function(found, trouble)
				if not found then return finish(nil, trouble or "no address") end
				if is_allowed then
					for _, one in ipairs(found) do if is_allowed(one) then addresses[#addresses + 1] = one end end
					if #addresses == 0 then return finish(nil, "it's an address on this computer or the local network") end
				else addresses = found end
				next_one()
			end)
		end
		socket.schedule(begin, now_ms())
		return function()
			done = function() end
			socket.schedule(begin, nil)
			stop_looking()
			finish(nil)
		end
	end

	local function to(host, port, is_allowed)
		--: is(host, String)
		--: is(port, Number)
		--: is(is_allowed, Allowed)
		--: returns(streams.Connector)
		assert(port > 0 and port <= 65535 and port % 1 == 0, "a port is a whole number up to 65535")
		return { name = host .. ":" .. port, open = function(done) return open(host, port, is_allowed, done) end }
	end
	return to
end
