-- A connection to a bus of D-Bus. Nothing here waits: what arrives is handled while the program waits for anything else, and each
-- function that is handed in runs then, never before the call it was handed to has returned.
--
--   connections(opts) -> connect(address) -> a Connection at once, which may turn out to lead nowhere; opts:
--     sockets: linux.sockets. now_ms(). uid: the user id of this process. close(fd): closes a descriptor
--     memory: bind.memory. log(message): hears of a function handed in that failed, which stops nothing else
--   address: as in the variables DBUS_SESSION_BUS_ADDRESS and so on: several separated by ";", of which the first that can be
--     reached is taken. Only sockets of Unix, with a path or an abstract name
--
-- Whoever holds a Connection can reach everything on the bus. dbus.service hands out single programs, and less.
--
--   connection:call(request, done) -> stop. done(got, problem) runs once: got.message and got.body, or nil and a Problem. After stop() it
--     never runs. D-Bus has no way to call a call back: the program goes on with it
--   connection:listen(rule, heard) -> stop. heard(got) for each signal that fits; heard(nil, problem) if the bus refuses or is lost, and
--     then never again
--   connection:owner(name, tell) -> stop. tell(owner) once it's known who has that name, and whenever that changes: a unique name, or
--     nil if nobody has it; tell(nil, problem) once the connection is lost
--   connection:state(tell) -> stop. tell("open") and tell("lost", why), each at most once
--   connection:signal(path, interface, member, signature, write): tells everybody who listens for it
--   connection:answer(serve): serve(call) for everything that others call from now on; nil for none
--   connection:later(f): runs f() like all of these. connection:close()
-- A Request: to, path, interface, member; signature and write(writer) for the arguments, whose descriptors are the connection's
--   from then on; within: how long to wait for the answer, in ms, or nil for as long as it takes. If the program goes away, the bus says
--   so. no_start: don't start the program for it. may_ask: the program may ask the person for a password.
--   silent: no answer is wanted, and done(got) with an empty one runs once the message is on its way: nobody knows what became of it
--   A bus lets a connection wait for only so many answers at a time (128 for dbus-daemon, unless it is told otherwise); one more is the
--   problem "not_now"
-- A Rule: each optional: from (a name), path, below (a path: it and all under it), interface, member, first (the first argument, a text)
local libc = require("c.libc")
local memories = require("bind.memory")
local messages = require("dbus.messages")
local problems = require("dbus.call_errors")
local sockets = require("linux.sockets")
local values = require("dbus.variant_values")
local wire = require("dbus.marshaling")

local BUS, BUS_PATH = "org.freedesktop.DBus", "/org/freedesktop/DBus"
local CALL, RETURN, ERROR, SIGNAL = 1, 2, 3, 4
local SILENT, NO_START, MAY_ASK = 1, 2, 4
local CHUNK = 65536
-- "Authentication Protocol" sets no limit; no line of it is anywhere near this long.
local LONGEST_LINE = 16384

--: local Descriptor = libc.Descriptor
--: local Problem = problems.Problem
--: local Message = messages.Message
--: local Got = messages.ReceivedMessage
--: local Writer = wire.Writer
--: Options = { sockets = sockets.SocketEventLoop, now_ms = Function({}, { Number }), uid = Number, close = Function({ Descriptor }, {}), memory = memories.Memory, log = Function({ String }, {}) }
--: Request = { to = String, path = String, interface = String, member = String, signature = String, write = Function({ Writer }, {}), within = Optional(Number), no_start = Optional(Boolean), may_ask = Optional(Boolean), silent = Optional(Boolean) }
--: Done = Function({ Optional(Got), Optional(Problem) }, {})
--: Rule = { from = Optional(String), path = Optional(String), below = Optional(String), interface = Optional(String), member = Optional(String), first = Optional(String) }
--: Listening = { rule = Rule, heard = Done, text = String }
--: Owner = { name = Optional(String), is_known = Boolean, tells = List(Teller), stops = List(Function({}, {})) }
--: Teller = { tell = Function({ Optional(String), Optional(Problem) }, {}) }
--: Waiting = { done = Done, expire = Optional(Function({}, {})) }
--: Sending = { bytes = String, fds = List(Descriptor) }
-- answer(signature, write) or refuse(name, text), once, now or later. Neither does anything if the caller wants no answer.
--: Call = { message = Message, body = wire.Reader, reply = Function({ String, Function({ Writer }, {}) }, {}), refuse = Function({ String, String }, {}) }
--: Serve = Function({ Call }, {})

return function(opts)
	--: is(opts, Options)
	local memory, now_ms = opts.memory, opts.now_ms
	local message = messages(memory)

	local Connection = {}
	Connection.__index = Connection

	local function run(what, f)
		--: is(what, String)
		--: is(f, Function({}, {}))
		--: returns()
		local ok, why = pcall(function()
			f()
		end)
		if not ok then opts.log(what .. ": " .. why) end
	end

	-- Runs f from the wait of the program.
	local function soon(self, f)
		--: is(self, Connection)
		--: is(f, Function({}, {}))
		--: returns()
		self.soon[#self.soon + 1] = f
		opts.sockets.schedule(self.run_soon, now_ms())
	end

	local function no_arguments(_) end

	-- Going away -------------------------------------------------------------

	local function lose(self, why)
		--: is(self, Connection)
		--: is(why, String)
		--: returns()
		if self.phase == "lost" then return end
		self.phase = "lost"
		self.why = why
		local socket = self.socket
		if socket then socket:close() end
		self.socket = nil
		for _, each in ipairs(self.sending) do
			for _, fd in ipairs(each.fds) do opts.close(fd) end
		end
		for _, fd in ipairs(self.fds) do opts.close(fd) end
		self.sending, self.fds = {}, {}
		local problem = problems.new("lost", why)
		local waiting, listening, owners, states = self.waiting, self.listening, self.owners, self.states
		self.waiting, self.listening, self.owners, self.states = {}, {}, {}, {}
		soon(self, function()
			for _, each in pairs(waiting) do
				local expire = each.expire
				if expire then opts.sockets.schedule(expire, nil) end
				run("what waits for an answer", function() each.done(nil, problem) end)
			end
			for _, list in pairs(listening) do
				for _, each in ipairs(list) do run("a listener", function() each.heard(nil, problem) end) end
			end
			for _, owner in pairs(owners) do
				for _, each in ipairs(owner.tells) do run("what follows a name", function() each.tell(nil, problem) end) end
			end
			for _, tell in ipairs(states) do run("what follows the connection", function() tell("lost", why) end) end
		end)
	end

	-- Sending ----------------------------------------------------------------

	-- Sends as much as there is room for, and the rest when there is.
	local function flush(self)
		--: is(self, Connection)
		--: returns()
		local socket = self.socket
		if not socket then return end
		while self.phase == "open" and self.sending[1] do
			local first = self.sending[1]
			local rest = memory.view(first.bytes):view(self.sent, #first.bytes - self.sent)
			local count, why = socket:send_without_waiting(rest, self.sent == 0 and first.fds or nil)
			if not count then return lose(self, why or "it can't be written to") end
			if count == 0 then break end
			if self.sent == 0 then
				for _, fd in ipairs(first.fds) do opts.close(fd) end
				first.fds = {}
			end
			self.sent = self.sent + count
			if self.sent == #first.bytes then
				table.remove(self.sending, 1)
				self.sent = 0
			end
		end
		local fd = socket.fd
		if fd then opts.sockets.watch_descriptor(fd, self.go_on, self.phase == "open" and self.sending[1] and "both" or "read") end
	end

	-- Puts a message behind the others -> its serial, or nil and why it can't be sent.
	local function send(self, head, write)
		--: is(self, Connection)
		--: is(head, Message)
		--: is(write, Function({ Writer }, {}))
		--: returns(Optional(Number), Optional(String))
		local body = wire.writer(memory)
		local serial = self.serial + 1
		local worked, bytes_or_why = pcall(function()
			write(body)
			return message.write(head, body, serial)
		end)
		if not worked or #body.fds > 0 and self.passes_fds == false then
			for _, fd in ipairs(body.fds) do opts.close(fd) end
			return nil, worked and "this bus passes no file descriptors on" or bytes_or_why
		end
		local bytes = bytes_or_why
		self.serial = serial
		local one = { bytes = bytes, fds = body.fds }
		--: is(one, Sending)
		self.sending[#self.sending + 1] = one
		flush(self)
		return serial
	end

	function Connection:call(request, done)
		--: is(request, Request)
		--: is(done, Done)
		--: returns(Function({}, {}))
		local is_stopped = false
		local function fail(kind, why)
			soon(self, function()
				if not is_stopped then done(nil, problems.new(kind, why)) end
			end)
			return function() is_stopped = true end
		end
		if self.phase == "lost" then return fail("lost", self.why) end
		local head = { kind = CALL, flags = (request.no_start and NO_START or 0) + (request.may_ask and MAY_ASK or 0) + (request.silent and SILENT or 0), to = request.to, path = request.path,
			interface = request.interface, member = request.member, signature = request.signature }
		--: is(head, Message)
		local serial, why = send(self, head, request.write)
		if not serial then return fail("misused", why or "") end
		if request.silent then
			local nothing = { message = { kind = RETURN, flags = 0, signature = "" }, serial = 0, body = wire.reader(memory, "", true, { list = {}, taken = {} }) }
			--: is(nothing, Got)
			soon(self, function()
				if not is_stopped then done(nothing, nil) end
			end)
			return function() is_stopped = true end
		end
		local one = { done = done, expire = nil }
		--: is(one, Waiting)
		-- If the connection was lost while sending, nobody has been told of this call.
		if self.phase == "lost" then return fail("lost", self.why) end
		local function stop()
			self.waiting[serial] = nil
			local expire = one.expire
			if expire then opts.sockets.schedule(expire, nil) end
		end
		local within = request.within
		if within then
			local function expire()
				if self.waiting[serial] ~= one then return end
				self.waiting[serial] = nil
				run("what waits for an answer", function() done(nil, problems.new("late", ("no answer in %d ms"):format(within))) end)
			end
			one.expire = expire
			opts.sockets.schedule(expire, now_ms() + within)
		end
		self.waiting[serial] = one
		return stop
	end

	-- A call of the bus itself.
	local function ask(self, member, signature, write, done)
		--: is(self, Connection)
		--: is(member, String)
		--: is(signature, String)
		--: is(write, Function({ Writer }, {}))
		--: is(done, Done)
		--: returns(Function({}, {}))
		local request = { to = BUS, path = BUS_PATH, interface = BUS, member = member, signature = signature, write = write }
		--: is(request, Request)
		return self:call(request, done)
	end

	-- Returns nil, or why it can't be sent.
	function Connection:signal(path, interface, member, signature, write)
		--: is(path, String)
		--: is(interface, String)
		--: is(member, String)
		--: is(signature, String)
		--: is(write, Function({ Writer }, {}))
		--: returns(Optional(String))
		if self.phase == "lost" then return self.why end
		local _, why = send(self, { kind = SIGNAL, flags = SILENT, path = path, interface = interface, member = member, signature = signature }, write)
		return why
	end

	-- Listening --------------------------------------------------------------

	local function rule_text(rule)
		--: is(rule, Rule)
		--: returns(String)
		local parts = { "type='signal'" }
		local function add(key, value)
			--: is(value, Optional(String))
			--: returns()
			-- "Match Rules": within quotes only the quote itself has to be written differently.
			if value then parts[#parts + 1] = key .. "='" .. value:gsub("'", "'\\''") .. "'" end
		end
		add("sender", rule.from)
		add("path", rule.path)
		add("path_namespace", rule.below)
		add("interface", rule.interface)
		add("member", rule.member)
		add("arg0", rule.first)
		return table.concat(parts, ",")
	end

	-- Under what a rule is found: many objects can have a listener each.
	local function place_of(path, member) return (path or "") .. " " .. (member or "") end

	local function fits(self, rule, got)
		--: is(self, Connection)
		--: is(rule, Rule)
		--: is(got, Got)
		--: returns(Boolean)
		local head, from = got.message, rule.from
		if from and from ~= head.sender then
			local owner = self.owners[from]
			if not owner or owner.name ~= head.sender then return false end
		end
		local below, path = rule.below, head.path or ""
		if below and below ~= "/" and path ~= below and path:sub(1, #below + 1) ~= below .. "/" then return false end
		if rule.interface and rule.interface ~= head.interface then return false end
		local first = rule.first
		if first then
			if head.signature:sub(1, 1) ~= "s" then return false end
			got.body.at = 0
			local text = got.body:s()
			got.body.at = 0
			if text ~= first then return false end
		end
		return true
	end

	local function add_listener(self, rule, heard)
		--: is(self, Connection)
		--: is(rule, Rule)
		--: is(heard, Done)
		--: returns(Function({}, {}))
		local one = { rule = rule, heard = heard, text = rule_text(rule) }
		--: is(one, Listening)
		local place = place_of(rule.path, rule.member)
		local list = self.listening[place] or {}
		list[#list + 1] = one
		self.listening[place] = list
		local is_on = true
		local function forget()
			if not is_on then return end
			is_on = false
			-- A new list, as the old one may be gone through right now.
			local rest = {}
			--: is(rest, List(Listening))
			for _, each in ipairs(self.listening[place] or {}) do
				if each ~= one then rest[#rest + 1] = each end
			end
			self.listening[place] = #rest > 0 and rest or nil
		end
		-- The bus counts rules that are the same.
		ask(self, "AddMatch", "s", function(to) to:s(one.text) end, function(got, problem)
			if got or not is_on then return end
			forget()
			heard(nil, problem)
		end)
		return function()
			if not is_on then return end
			forget()
			if self.phase ~= "lost" then ask(self, "RemoveMatch", "s", function(to) to:s(one.text) end, function() end) end
		end
	end

	local function set_owner(owner, name)
		--: is(owner, Owner)
		--: is(name, Optional(String))
		--: returns()
		if owner.is_known and owner.name == name then return end
		owner.name, owner.is_known = name, true
		for _, each in ipairs({ unpack(owner.tells) }) do
			if each then run("what follows a name", function() each.tell(name, nil) end) end
		end
	end

	function Connection:owner(name, tell)
		--: is(name, String)
		--: is(tell, Function({ Optional(String), Optional(Problem) }, {}))
		--: returns(Function({}, {}))
		local one = { tell = tell }
		--: is(one, Teller)
		if self.phase == "lost" then
			local is_stopped = false
			soon(self, function()
				if not is_stopped then tell(nil, problems.new("lost", self.why)) end
			end)
			return function() is_stopped = true end
		end
		local owners = self.owners
		local found = owners[name]
		local owner = found or { name = nil, is_known = false, tells = {}, stops = {} }
		--: is(owner, Owner)
		owner.tells[#owner.tells + 1] = one
		if not found then
			owners[name] = owner
			local stops = owners[name].stops
			-- In this order nothing is missed: the bus handles one message after the other.
			stops[1] = add_listener(self, { from = BUS, member = "NameOwnerChanged", interface = BUS, first = name }, function(got)
				if not got then return end
				local body = got.body
				body:s()
				body:s()
				local new = body:s()
				set_owner(owner, new ~= "" and new or nil)
			end)
			stops[2] = ask(self, "GetNameOwner", "s", function(to) to:s(name) end, function(got)
				set_owner(owner, got and got.body:s() or nil)
			end)
		elseif owner.is_known then
			soon(self, function()
				for _, each in ipairs(owner.tells) do
					if each == one then return tell(owner.name, nil) end
				end
			end)
		end
		return function()
			for place, each in ipairs(owner.tells) do
				if each == one then
					table.remove(owner.tells, place)
					break
				end
			end
			if #owner.tells == 0 and self.owners[name] == owner then
				self.owners[name] = nil
				for _, stop in ipairs(owner.stops) do stop() end
			end
		end
	end

	function Connection:listen(rule, heard)
		--: is(rule, Rule)
		--: is(heard, Done)
		--: returns(Function({}, {}))
		if self.phase == "lost" then
			local is_stopped = false
			soon(self, function()
				if not is_stopped then heard(nil, problems.new("lost", self.why)) end
			end)
			return function() is_stopped = true end
		end
		-- Signals carry the unique name of their sender, so whose that is has to be known.
		local from = rule.from
		local forget_owner = from and from ~= BUS and from:sub(1, 1) ~= ":" and self:owner(from, function() end) or function() end
		local stop = add_listener(self, rule, heard)
		return function()
			stop()
			forget_owner()
		end
	end

	function Connection:state(tell)
		--: is(tell, Function({ String, Optional(String) }, {}))
		--: returns(Function({}, {}))
		local is_stopped = false
		local function hear(what, why)
			--: is(why, Optional(String))
			--: returns()
			if not is_stopped then tell(what, why) end
		end
		if self.phase == "lost" then
			soon(self, function() hear("lost", self.why) end)
		else
			self.states[#self.states + 1] = hear
			if self.name ~= "" then soon(self, function() hear("open", nil) end) end
		end
		return function() is_stopped = true end
	end

	function Connection:answer(serve)
		--: is(serve, Optional(Serve))
		--: returns()
		self.serve = serve
	end

	-- Receiving --------------------------------------------------------------

	local function answer_call(self, got)
		--: is(self, Connection)
		--: is(got, Got)
		--: returns()
		local head, is_answered = got.message, message.flag(got.message, SILENT)
		local function reply(kind, name, signature, write)
			--: is(name, Optional(String))
			--: is(signature, String)
			--: is(write, Function({ Writer }, {}))
			--: returns()
			if is_answered or self.phase == "lost" then return end
			is_answered = true
			local flags = SILENT
			local ok, why = send(self, { kind = kind, flags = flags, to = head.sender, answers = got.serial, error = name, signature = signature }, write)
			if not ok then
				opts.log("an answer that can't be sent: " .. (why or ""))
				send(self, { kind = ERROR, flags = flags, to = head.sender, answers = got.serial, error = BUS .. ".Error.Failed", signature = "" }, no_arguments)
			end
		end
		local call = { message = head, body = got.body, reply = function(signature, write) reply(RETURN, nil, signature, write) end,
			refuse = function(name, text) reply(ERROR, name, "s", function(to) to:s(wire.is_text(text) and text or "") end) end }
		--: is(call, Call)
		local serve = self.serve
		if not serve then return call.refuse(BUS .. ".Error.UnknownObject", "nothing is offered here") end
		local ok, why = pcall(function()
			serve(call)
		end)
		if not ok then
			opts.log("answering a call: " .. why)
			call.refuse(BUS .. ".Error.Failed", "it failed")
		end
	end

	local function handle(self, got)
		--: is(self, Connection)
		--: is(got, Got)
		--: returns()
		local head = got.message
		local answers = head.answers
		if answers and (head.kind == RETURN or head.kind == ERROR) then
			local waiting = self.waiting[answers]
			if not waiting then return end
			self.waiting[answers] = nil
			local expire = waiting.expire
			if expire then opts.sockets.schedule(expire, nil) end
			run("what waits for an answer", function()
				if head.kind == RETURN then return waiting.done(got, nil) end
				local text = head.signature:sub(1, 1) == "s" and got.body:s() or ""
				waiting.done(nil, problems.call_error_from_dbus_error(head.error or "", text, {}))
			end)
		elseif head.kind == SIGNAL then
			local path, member = head.path, head.member
			for _, place in ipairs({ place_of(path, member), place_of(nil, member), place_of(path, nil), place_of(nil, nil) }) do
				for _, each in ipairs(self.listening[place] or {}) do
					run("a listener", function()
						if not fits(self, each.rule, got) then return end
						got.body.at = 0
						each.heard(got, nil)
					end)
				end
			end
		elseif head.kind == CALL then
			answer_call(self, got)
		end
	end

	-- What is there of `input` from `at` on, as messages. Returns where the first incomplete one starts, and how long it is, if
	-- that can be seen.
	local function take_messages(self, input)
		--: is(self, Connection)
		--: is(input, String)
		--: returns(Number, Optional(Number))
		local at = 1
		while true do
			local size = message.size(input:sub(at, at + 15))
			if not size or #input - at + 1 < size then return at, size end
			local own = {}
			--: is(own, List(Descriptor))
			local worked, got = pcall(function()
				return message.read(input:sub(at, at + size - 1), function(count)
					for _ = 1, count do own[#own + 1] = table.remove(self.fds, 1) end
					return own
				end)
			end)
			at = at + size
			if worked then handle(self, got) else opts.log("a message that can't be read: " .. got) end
			for place, fd in ipairs(own) do
				if not (worked and got.body.fds.taken[place]) then opts.close(fd) end
			end
			if self.phase == "lost" then return at, nil end
		end
	end

	-- "Authentication Protocol": what the server said, line by line.
	local function say(self, text)
		--: is(self, Connection)
		--: is(text, String)
		--: returns()
		local socket = self.socket
		if not socket then return end
		-- These few bytes always have room.
		local count, why = socket:send_without_waiting(memory.view(text))
		if count ~= #text then lose(self, why or "it can't be written to") end
	end

	local function take_line(self, line)
		--: is(self, Connection)
		--: is(line, String)
		--: returns()
		if self.phase == "asking" then
			if not line:find("^OK ") then return lose(self, "the bus doesn't let this user in: " .. line) end
			self.phase = "asking for descriptors"
			return say(self, "NEGOTIATE_UNIX_FD\r\n")
		end
		self.passes_fds = line:find("^AGREE_UNIX_FD") ~= nil
		say(self, "BEGIN\r\n")
		if self.phase == "lost" then return end
		self.phase = "open"
		flush(self)
	end

	local function receive(self)
		--: is(self, Connection)
		--: returns()
		local socket = self.socket
		if not socket then return end
		local got, why = socket:receive(CHUNK, 0)
		if not got then return lose(self, why or "the bus ended the connection") end
		for _, fd in ipairs(got.received_descriptors) do self.fds[#self.fds + 1] = fd end
		if got.data == "" then return end
		self.parts[#self.parts + 1] = got.data
		self.have = self.have + #got.data
		if self.have < self.needs then return end
		local input = table.concat(self.parts)
		while self.phase ~= "open" and self.phase ~= "lost" do
			local line, after = input:match("^([^\r\n]*)\r\n()")
			if type(line) ~= "string" or type(after) ~= "number" then
				if #input > LONGEST_LINE then return lose(self, "this isn't a bus") end
				break
			end
			input = input:sub(after)
			take_line(self, line)
		end
		self.needs = 0
		if self.phase == "open" then
			local at, needs = take_messages(self, input)
			input = input:sub(at)
			self.needs = needs or 0
		end
		self.parts, self.have = { input }, #input
	end

	function Connection:close() lose(self, "it was closed here") end

	-- Runs f() from the wait of the program, as everything that arrives does.
	function Connection:later(f)
		--: is(f, Function({}, {}))
		--: returns()
		soon(self, f)
	end

	-- The first socket of an address that can be reached, or nil and why none can.
	local function reach(address)
		--: is(address, String)
		--: returns(Optional(sockets.Socket), Optional(String))
		local reasons = {}
		for entry in address:gmatch("[^;]+") do
			local kind, rest = entry:match("^([^:]*):(.*)$")
			local keys = {}
			--: is(keys, Map(String, String))
			for key, value in (rest or ""):gmatch("([^,=]+)=([^,]*)") do
				keys[key] = value:gsub("%%(%x%x)", function(hex) return string.char(tonumber(hex, 16) or 0) end)
			end
			local place = keys.path or keys.abstract
			local why
			if kind == "unix" and place then
				local socket
				socket, why = (keys.path and opts.sockets.connect_to_path_without_waiting or opts.sockets.connect_to_abstract_name_without_waiting)(place)
				if socket then return socket end
			end
			reasons[#reasons + 1] = why or "no way to connect to " .. entry
		end
		return nil, #reasons > 0 and table.concat(reasons, "; ") or "no address of a bus"
	end

	return function(address)
		--: is(address, String)
		local socket, why = reach(address)
		local waiting, listening, owners, states, later = {}, {}, {}, {}, {}
		--: is(waiting, Map(Number, Waiting))
		--: is(listening, Map(String, List(Listening)))
		--: is(owners, Map(String, Owner))
		--: is(states, List(Function({ String, Optional(String) }, {})))
		--: is(later, List(Function({}, {})))
		local sending, fds, parts = {}, {}, {}
		--: is(sending, List(Sending))
		--: is(fds, List(Descriptor))
		--: is(parts, List(String))
		local self = setmetatable({ socket = socket, phase = "asking", why = "", name = "", passes_fds = nil, serial = 0, sent = 0, have = 0, needs = 0,
			waiting = waiting, listening = listening, owners = owners, states = states, soon = later, sending = sending, fds = fds, parts = parts,
			serve = nil, go_on = function() end, run_soon = function() end }, Connection)
		--: is(self.passes_fds, Optional(Boolean))
		--: is(self.socket, Optional(sockets.Socket))
		--: is(self.serve, Optional(Serve))
		function self.run_soon()
			local list = self.soon
			self.soon = {}
			for _, f in ipairs(list) do run("what was to be told", f) end
		end
		function self.go_on()
			if self.phase == "open" and self.sending[1] then flush(self) end
			if self.phase ~= "lost" then
				local ok, trouble = pcall(function()
					receive(self)
				end)
				if not ok then lose(self, trouble) end
			end
		end
		if not socket then
			lose(self, why or "")
			return self
		end
		-- The digits of the id, each as the hexadecimal number of its character.
		say(self, "\0AUTH EXTERNAL " .. tostring(opts.uid):gsub("%d", "3%0") .. "\r\n")
		-- The bus wants this first, and what is asked before it has answered goes behind it.
		ask(self, "Hello", "", no_arguments, function(got, problem)
			if not got then return lose(self, "the bus doesn't greet: " .. (problem and problem.text or "")) end
			self.name = got.body:s()
			for _, tell in ipairs(self.states) do run("what follows the connection", function() tell("open", nil) end) end
		end)
		return self
	end
end
