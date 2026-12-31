-- A D-Bus client on a Unix socket, spoken to over the wire protocol
-- directly ("D-Bus Specification", freedesktop.org): SASL EXTERNAL
-- authentication, little-endian marshaling of the basic and container
-- types, method calls answered through callbacks, answering those of others,
-- and signals both ways. No file descriptor passing.
--
--   dbus(opts) -> { connect(address, timeout_ms) -> connection, or nil and
--     why }; address: a bus address list ("unix:path=..." or
--     "unix:abstract=...", separated by ";"), of which the first usable one
--     is taken; opts:
--     connect(path, abstract) -> socket, watch(fd, handler): as
--       linux.sockets has them
--     uid: this process's user id, as which it authenticates
--     now_ms()
--     memory: bind.memory
-- Values are those of dbus.variant_values.
local libc = require("c.libc")
local memories = require("bind.memory")
local sockets = require("linux.sockets")
local value = require("dbus.variant_values")

local floor = math.floor

--: local Socket = sockets.Socket
--: PolledConnectionOptions = { connect = Function({ String, Boolean }, { Optional(Socket), Optional(String) }), watch = Function({ libc.Descriptor, Optional(Function({}, {})) }, {}), uid = Number, now_ms = Function({}, { Number }), memory = memories.Memory }

-- error: the name of what went wrong, when not ok.
--: IncomingReply = { is_success = Boolean, body = List(value.Value), error_name = Optional(String) }
-- sender: a unique name, as signals carry their sender's. args: string
-- arguments, from the first.
--: SignalMatchRule = { sender = Optional(String), path = Optional(String), interface = Optional(String), member = Optional(String), string_arguments = Optional(List(String)) }
--: SignalListener = Function({ List(value.Value) }, {})
--: SignalSubscription = { match_rule = SignalMatchRule, on_signal = SignalListener }
-- What somebody else calls, and what is answered; error: the name of what
-- went wrong, which body then explains.
--: IncomingCall = { path = String, interface = Optional(String), member = String, body = List(value.Value), sender = Optional(String) }
--: OutgoingReply = { signature = String, body = List(value.Value), error_name = Optional(String) }
--: MethodCallHandler = Function({ IncomingCall }, { OutgoingReply })

local PolledConnection = {}
PolledConnection.__index = PolledConnection

local METHOD_CALL, METHOD_RETURN, ERROR, SIGNAL = 1, 2, 3, 4
local NO_REPLY_EXPECTED = 1
local PATH, INTERFACE, MEMBER, ERROR_NAME, REPLY_SERIAL, DESTINATION, SENDER, SIGNATURE = 1, 2, 3, 4, 5, 6, 7, 8
local LITTLE_ENDIAN = 108 -- "l"

local BUS, BUS_PATH = "org.freedesktop.DBus", "/org/freedesktop/DBus"

local ALIGN = { y = 1, b = 4, n = 2, q = 2, i = 4, u = 4, x = 8, t = 8, d = 8, s = 4, o = 4, g = 1, v = 1, a = 4,
	["("] = 8, ["{"] = 8, h = 4 }
--: is(ALIGN, Map(String, Number))
-- Bytes of the integers.
local SIZE = { y = 1, n = 2, q = 2, i = 4, u = 4, h = 4, x = 8, t = 8 }
--: is(SIZE, Map(String, Number))



local function alignment(t)
	--: is(t, String)
	--: returns(Number)
	return ALIGN[t:sub(1, 1)] or 1
end

-- The complete type starting at position i of a signature, and the
-- position after it.
local function single(sig, i)
	--: is(sig, String)
	--: is(i, Number)
	--: returns(String, Number)
	local c = sig:sub(i, i)
	if c == "a" then
		local _, j = single(sig, i + 1)
		return sig:sub(i, j - 1), j
	elseif c == "(" or c == "{" then
		local close = c == "(" and ")" or "}"
		local j = i + 1
		while sig:sub(j, j) ~= close do
			if j > #sig then error("bad D-Bus signature " .. sig) end
			local _, after = single(sig, j)
			j = after
		end
		return sig:sub(i, j), j + 1
	end
	return c, i + 1
end

local function types(sig)
	--: is(sig, String)
	--: returns(List(String))
	local out, i = {}, 1
	while i <= #sig do
		local t, after = single(sig, i)
		out[#out + 1] = t
		i = after
	end
	return out
end

-- Marshaling ----------------------------------------------------------------

local Writer = {}
Writer.__index = Writer

-- n: the offset the writer starts at, which alignment is relative to.
local function writer(memory, n)
	--: is(memory, memories.Memory)
	--: returns(Writer)
	local parts = {}
	--: is(parts, List(String))
	return setmetatable({ memory = memory, parts = parts, n = n }, Writer)
end

function Writer:raw(s)
	--: is(s, String)
	--: returns()
	self.parts[#self.parts + 1] = s
	self.n = self.n + #s
end

function Writer:align(a)
	local pad = (a - self.n % a) % a
	if pad > 0 then self:raw(string.rep("\0", pad)) end
end

function Writer:integer(v, size)
	local b = {}
	for k = 1, size do
		b[k] = string.char(v % 256)
		v = floor(v / 256)
	end
	self:raw(table.concat(b))
end

-- Writes v as type t; a dictionary is a list of entries of a key and a value.
function Writer:value(t, v)
	--: is(t, String)
	--: is(v, value.Value)
	--: returns()
	local c = t:sub(1, 1)
	self:align(alignment(t))
	local size = SIZE[c]
	if size and v.discriminator == "number" then
		self:integer(v.number, size)
	elseif c == "b" and v.discriminator == "flag" then
		self:integer(v.flag and 1 or 0, 4)
	elseif c == "d" and v.discriminator == "number" then
		local double = self.memory.Doubles(1)
		double:set(0, v.number)
		self:raw(double:bytes():text(0, 8))
	elseif (c == "s" or c == "o") and v.discriminator == "text" then
		self:integer(#v.text, 4)
		self:raw(v.text .. "\0")
	elseif c == "g" and v.discriminator == "text" then
		self:integer(#v.text, 1)
		self:raw(v.text .. "\0")
	elseif c == "v" and v.discriminator == "variant" then
		self:value("g", value.text(v.signature))
		self:value(v.signature, v.value)
	elseif c == "a" and v.discriminator == "items" then
		-- The length excludes the padding before the first element.
		local elem = t:sub(2)
		local a = alignment(elem)
		local start = self.n + 4
		start = start + (a - start % a) % a
		local elems = writer(self.memory, start)
		for _, e in ipairs(v.items) do elems:value(elem, e) end
		self:integer(elems.n - start, 4)
		self:align(a)
		self:raw(elems:string())
	elseif (c == "(" or c == "{") and v.discriminator == "items" then
		self:values(t:sub(2, -2), v.items)
	else
		error("cannot marshal a " .. v.discriminator .. " as D-Bus type " .. t)
	end
end

-- Writes a list of values with these types.
function Writer:values(sig, list)
	--: is(list, List(value.Value))
	--: returns()
	for k, t in ipairs(types(sig)) do
		local v = list[k]
		if not v then error("too few values for D-Bus signature " .. sig) end
		self:value(t, v)
	end
end

function Writer:string() return table.concat(self.parts) end

-- Unmarshaling --------------------------------------------------------------

-- Reads message from byte pos (from 0) on. It fails where the message ends
-- too early or its types make no sense.
local Reader = {}
Reader.__index = Reader

local function reader(memory, message, pos)
	--: is(memory, memories.Memory)
	--: is(message, String)
	--: returns(Reader)
	return setmetatable({ memory = memory, message = message, pos = pos }, Reader)
end

function Reader:align(a) self.pos = self.pos + (a - self.pos % a) % a end

function Reader:bytes(n)
	local s = self.message:sub(self.pos + 1, self.pos + n)
	if #s < n then error("a D-Bus message is incomplete") end
	self.pos = self.pos + n
	return s
end

function Reader:integer(size)
	local v, scale = 0, 1
	for _, b in ipairs({ self:bytes(size):byte(1, -1) }) do
		v = v + b * scale
		scale = scale * 256
	end
	return v
end

local function signed(v, size) return v >= 2 ^ (8 * size - 1) and v - 2 ^ (8 * size) or v end

-- A text whose length takes size bytes.
function Reader:text(size)
	local s = self:bytes(self:integer(size))
	self:bytes(1)
	return s
end

function Reader:variant()
	local sig = self:text(1)
	return value.variant(sig, self:value(sig))
end

-- Where the array of elements of type elem ends, whose length comes next.
function Reader:array(elem)
	local n = self:integer(4)
	self:align(alignment(elem))
	return self.pos + n
end

function Reader:value(t)
	--: is(t, String)
	--: returns(value.Value)
	local c = t:sub(1, 1)
	self:align(alignment(t))
	local size = SIZE[c]
	if size == 8 then
		-- In halves: a small negative number has no exact unsigned one.
		local low, high = self:integer(4), self:integer(4)
		return value.number(low + (c == "x" and signed(high, 4) or high) * 2 ^ 32)
	elseif size then
		local v = self:integer(size)
		return value.number((c == "n" or c == "i") and signed(v, size) or v)
	elseif c == "b" then
		return value.flag(self:integer(4) ~= 0)
	elseif c == "d" then
		local double = self.memory.Doubles(1)
		double:bytes():write_string(0, self:bytes(8))
		return value.number(double:get(0))
	elseif c == "s" or c == "o" then
		return value.text(self:text(4))
	elseif c == "g" then
		return value.text(self:text(1))
	elseif c == "v" then
		return self:variant()
	elseif c == "a" then
		self:align(4)
		local elem = t:sub(2)
		local stop = self:array(elem)
		local out = {}
		--: is(out, List(value.Value))
		while self.pos < stop do
			local before = self.pos
			out[#out + 1] = self:value(elem)
			if self.pos == before then error("a D-Bus array of nothing") end
		end
		return value.items(out)
	elseif c == "(" or c == "{" then
		return value.items(self:values(t:sub(2, -2)))
	end
	error("cannot unmarshal D-Bus type " .. t)
end

function Reader:values(sig)
	local out = {}
	--: is(out, List(value.Value))
	for k, t in ipairs(types(sig)) do out[k] = self:value(t) end
	return out
end

-- body: what comes with it. id: its own serial, serial: that of the call
-- which it answers. silent: no answer is wanted. The rest of its header, each where it has it.
--: ParsedMessage = { kind = Number, body = List(value.Value), path = Optional(String), interface = Optional(String), member = Optional(String), error_name = Optional(String), id = Number, silent = Boolean, serial = Optional(Number), sender = Optional(String) }

local function read_message(memory, message)
	--: is(memory, memories.Memory); is(message, String)
	--: returns(ParsedMessage)
	local r = reader(memory, message, 1)
	local kind = r:integer(1)
	local silent = r:integer(1) % 2 == NO_REPLY_EXPECTED
	r.pos = 8
	local id = r:integer(4)
	local fields = {}
	--: is(fields, Map(Number, value.Value))
	local stop = r:array("(yv)")
	while r.pos < stop do
		r:align(8)
		local code = r:integer(1)
		fields[code] = r:variant().value
	end
	r:align(8)
	local sig = value.as_text(fields[SIGNATURE])
	return { kind = kind, id = id, silent = silent, body = r:values(sig or ""), path = value.as_text(fields[PATH]),
		interface = value.as_text(fields[INTERFACE]), member = value.as_text(fields[MEMBER]),
		error_name = value.as_text(fields[ERROR_NAME]), serial = value.as_number(fields[REPLY_SERIAL]),
		sender = value.as_text(fields[SENDER]) }
end

-- Connection ----------------------------------------------------------------

-- SASL EXTERNAL with this process's user id, then the Hello call that gives
-- the connection its name.
local function authenticate(opts, socket, timeout_ms)
	--: is(opts, PolledConnectionOptions)
	--: is(socket, Socket)
	local hex = {}
	for digit in tostring(opts.uid):gmatch("%d") do hex[#hex + 1] = "3" .. digit end
	local ok, err = socket:send("\0AUTH EXTERNAL " .. table.concat(hex) .. "\r\n")
	if not ok then return nil, err end
	local line = ""
	while not line:find("\r\n") do
		local got, why = socket:recv(512, timeout_ms)
		if not got then return nil, why end
		if got.data == "" then return nil, "no answer to authentication" end
		line = line .. got.data
	end
	if not line:find("^OK ") then return nil, "authentication refused: " .. line:gsub("%s+$", "") end
	socket:send("BEGIN\r\n")
	local waiting, subscriptions = {}, {}
	--: is(waiting, Map(Number, Function({ IncomingReply }, {})))
	--: is(subscriptions, List(SignalSubscription))
	local conn = setmetatable({ opts = opts, socket = socket, input = "", serial = 0, waiting = waiting,
		subscriptions = subscriptions, unique_name = "", handle_method_call = nil, disconnect_reason = nil }, PolledConnection)
	local hello = { answered = false, named = false }
	conn:call_method(BUS, BUS_PATH, BUS, "Hello", "", {}, function(reply)
		local name = reply.is_success and value.as_text(reply.body[1]) or nil
		conn.unique_name = name or ""
		hello.answered, hello.named = true, name ~= nil
	end)
	conn:dispatch_until(function() return hello.answered end, timeout_ms)
	if not hello.named then return nil, "the bus did not answer Hello" end
	return conn
end

local UNESCAPED = {}
for b = 0, 255 do UNESCAPED[("%02x"):format(b)] = string.char(b) end

local function connect(opts, address, timeout_ms)
	--: is(opts, PolledConnectionOptions)
	--: is(address, String)
	local errors = {}
	for entry in address:gmatch("[^;]+") do
		local kind, rest = entry:match("^(%w+):(.*)$")
		local keys = {}
		--: is(keys, Map(String, String))
		for k, v in (rest or ""):gmatch("([^,=]+)=([^,]*)") do
			keys[k] = v:gsub("%%(%x%x)", function(h) return UNESCAPED[h:lower()] end)
		end
		local err = "unsupported address " .. entry
		local place = keys.path or keys.abstract
		if kind == "unix" and place then
			local socket, why = opts.connect(place, not keys.path)
			if socket then
				local conn
				conn, why = authenticate(opts, socket, timeout_ms)
				if conn then return conn end
				socket:close()
			end
			err = why
		end
		errors[#errors + 1] = err
	end
	return nil, #errors > 0 and table.concat(errors, "; ") or "empty bus address"
end

-- fields: of the header, by their codes.
local function send(self, kind, flags, fields, sig, args)
	--: is(self, PolledConnection)
	--: is(fields, Map(Number, String))
	--: is(sig, String)
	--: is(args, List(value.Value))
	--: returns()
	self.serial = self.serial + 1
	local memory = self.opts.memory
	local body = writer(memory, 0)
	body:values(sig, args)
	local list = {}
	--: is(list, List(value.Value))
	local function field(code, t)
		--: is(t, String)
		--: returns()
		local text = fields[code]
		if text then list[#list + 1] = value.items({ value.number(code), value.variant(t, value.text(text)) }) end
	end
	field(PATH, "o")
	field(INTERFACE, "s")
	field(MEMBER, "s")
	field(ERROR_NAME, "s")
	field(DESTINATION, "s")
	local answered = tonumber(fields[REPLY_SERIAL])
	if answered then list[#list + 1] = value.items({ value.number(REPLY_SERIAL), value.variant("u", value.number(answered)) }) end
	if sig ~= "" then list[#list + 1] = value.items({ value.number(SIGNATURE), value.variant("g", value.text(sig)) }) end
	local head = writer(memory, 0)
	head:integer(LITTLE_ENDIAN, 1)
	head:integer(kind, 1)
	head:integer(flags, 1)
	head:integer(1, 1) -- the version of the protocol
	head:integer(body.n, 4)
	head:integer(self.serial, 4)
	head:value("a(yv)", value.items(list))
	head:align(8)
	local ok, err = self.socket:send(head:string() .. body:string())
	if not ok then self.disconnect_reason = err end
end

-- Calls a method; on_reply({ ok, body, error }) runs when the answer
-- arrives. Without on_reply no answer is asked for.
function PolledConnection:call_method(dest, path, iface, member, sig, args, on_reply)
	--: is(sig, String)
	--: is(args, List(value.Value))
	--: is(on_reply, Optional(Function({ IncomingReply }, {})))
	--: returns()
	self.waiting[self.serial + 1] = on_reply
	send(self, METHOD_CALL, on_reply and 0 or NO_REPLY_EXPECTED,
		{ [PATH] = path, [INTERFACE] = iface, [MEMBER] = member, [DESTINATION] = dest }, sig, args)
end

-- Tells everybody who listens for it.
function PolledConnection:emit_signal(path, iface, member, sig, args)
	--: is(sig, String)
	--: is(args, List(value.Value))
	--: returns()
	send(self, SIGNAL, NO_REPLY_EXPECTED, { [PATH] = path, [INTERFACE] = iface, [MEMBER] = member }, sig, args)
end

-- server(call) answers what others call from now on. If it fails, they are
-- told so.
function PolledConnection:set_method_call_handler(server)
	--: is(server, MethodCallHandler)
	--: returns()
	self.handle_method_call = server
end

local function answer(self, message)
	--: is(self, PolledConnection)
	--: is(message, ParsedMessage)
	--: returns()
	local server, sender = self.handle_method_call, message.sender
	local call = { path = message.path or "", interface = message.interface, member = message.member or "", body = message.body,
		sender = sender }
	--: is(call, IncomingCall)
	local said, why = nil, "nothing is served here"
	if server then
		local worked, answer_or_why = pcall(function() return server(call) end)
		if worked then said, why = answer_or_why, "" else why = answer_or_why end
	end
	if message.silent or not sender then return end
	local fields = { [DESTINATION] = sender, [REPLY_SERIAL] = tostring(message.id) }
	--: is(fields, Map(Number, String))
	if not said then
		fields[ERROR_NAME] = BUS .. (server and ".Error.Failed" or ".Error.UnknownObject")
		send(self, ERROR, NO_REPLY_EXPECTED, fields, "s", { value.text(why) })
	else
		fields[ERROR_NAME] = said.error_name
		send(self, said.error_name and ERROR or METHOD_RETURN, NO_REPLY_EXPECTED, fields, said.signature, said.body)
	end
end

-- Has the bus route the signals that match here (method "AddMatch") or not
-- any more ("RemoveMatch").
function PolledConnection:update_match_rule(method, match)
	--: is(match, SignalMatchRule)
	--: returns()
	local rule = { "type='signal'" }
	local function add(key, wanted)
		--: is(wanted, Optional(String))
		--: returns()
		if wanted then rule[#rule + 1] = key .. "='" .. wanted .. "'" end
	end
	add("sender", match.sender)
	add("path", match.path)
	add("interface", match.interface)
	add("member", match.member)
	for k, v in ipairs(match.string_arguments or {}) do add("arg" .. (k - 1), v) end
	self:call_method(BUS, BUS_PATH, BUS, method, "s", { value.text(table.concat(rule, ",")) })
end

-- fn(body) for every signal that matches: match is { sender, path,
-- interface, member, args }, each optional. Returns a function that ends it.
function PolledConnection:subscribe_to_signal(match, fn)
	--: is(match, SignalMatchRule)
	--: is(fn, SignalListener)
	--: returns(Function({}, {}))
	local sub = { match_rule = match, on_signal = fn }
	--: is(sub, SignalSubscription)
	self:update_match_rule("AddMatch", match)
	self.subscriptions[#self.subscriptions + 1] = sub
	return function()
		for i, s in ipairs(self.subscriptions) do
			if s == sub then
				table.remove(self.subscriptions, i)
				self:update_match_rule("RemoveMatch", match)
				return
			end
		end
	end
end

local function matches(match, message)
	--: is(match, SignalMatchRule)
	--: is(message, ParsedMessage)
	--: returns(Boolean)
	local function agrees(wanted, got)
		--: is(wanted, Optional(String))
		--: is(got, Optional(String))
		--: returns(Boolean)
		return wanted == nil or wanted == got
	end
	for k, v in ipairs(match.string_arguments or {}) do
		if value.as_text(message.body[k]) ~= v then return false end
	end
	return agrees(match.sender, message.sender) and agrees(match.path, message.path)
		and agrees(match.interface, message.interface) and agrees(match.member, message.member)
end

function PolledConnection:dispatch_message(bytes)
	--: is(bytes, String)
	--: returns()
	local worked, message = pcall(function() return read_message(self.opts.memory, bytes) end)
	if not worked then message = nil end
	-- One that can't be read is passed over: the next starts where it ends.
	if not message then return end
	local kind, serial = message.kind, message.serial
	if serial and (kind == METHOD_RETURN or kind == ERROR) then
		local fn = self.waiting[serial]
		self.waiting[serial] = nil
		local reply = { is_success = kind == METHOD_RETURN, body = message.body, error_name = message.error_name }
		--: is(reply, IncomingReply)
		if fn then fn(reply) end
	elseif kind == METHOD_CALL then
		answer(self, message)
	elseif kind == SIGNAL then
		for _, sub in ipairs({ unpack(self.subscriptions) }) do
			if matches(sub.match_rule, message) then sub.on_signal(message.body) end
		end
	end
end

-- Reads what arrives within timeout_ms and dispatches complete messages.
function PolledConnection:read_and_dispatch(timeout_ms)
	if self.disconnect_reason then return false end
	local got, why = self.socket:recv(65536, timeout_ms)
	if not got then
		self.disconnect_reason = why
		return false
	end
	self.input = self.input .. got.data
	while #self.input >= 16 do
		local r = reader(self.opts.memory, self.input, 0)
		if r:integer(1) ~= LITTLE_ENDIAN then
			self.disconnect_reason = "big-endian D-Bus messages are not supported"
			return false
		end
		r.pos = 4
		local body = r:integer(4)
		r.pos = 12
		local fields = r:integer(4)
		local total = 16 + fields + (8 - fields % 8) % 8 + body
		if #self.input < total then break end
		local message = self.input:sub(1, total)
		self.input = self.input:sub(total + 1)
		self:dispatch_message(message)
	end
	return got.data ~= ""
end

function PolledConnection:dispatch_until(done, timeout_ms)
	--: is(done, Function({}, { Boolean }))
	--: returns()
	local start = self.opts.now_ms()
	while not done() and not self.disconnect_reason do
		local left = timeout_ms - (self.opts.now_ms() - start)
		if left <= 0 then break end
		self:read_and_dispatch(math.max(1, floor(math.min(left, 50))))
	end
end

-- Calls handler() whenever something arrives while a socket of the program
-- waits; nil stops it.
function PolledConnection:set_readable_callback(handler)
	--: is(handler, Optional(Function({}, {})))
	--: returns()
	local fd = self.socket.fd
	if fd then self.opts.watch(fd, handler) end
end

function PolledConnection:close()
	self.socket:close()
	self.disconnect_reason = self.disconnect_reason or "closed"
end

return function(opts)
	--: is(opts, PolledConnectionOptions)
	return { connect = function(address, timeout_ms) return connect(opts, address, timeout_ms) end }
end
