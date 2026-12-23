-- A D-Bus client on a Unix socket, spoken to over the wire protocol
-- directly ("D-Bus Specification", freedesktop.org): SASL EXTERNAL
-- authentication, little-endian marshaling of the basic and container
-- types, method calls answered through callbacks, and signals. No file
-- descriptor passing.
--
--   dbus(opts) -> { connect(address, timeout_ms) -> connection, or nil and
--     why }; address: a bus address list ("unix:path=..." or
--     "unix:abstract=...", separated by ";"), of which the first usable one
--     is taken; opts:
--     connect(path, abstract) -> socket, watch(fd, handler): as
--       system.sockets has them
--     uid: this process's user id, as which it authenticates
--     now_ms()
--     memory: system.memory's from_double and to_double
local Conn = {}
Conn.__index = Conn

local METHOD_CALL, METHOD_RETURN, ERROR, SIGNAL = 1, 2, 3, 4
local NO_REPLY_EXPECTED = 1
local FIELD = { path = 1, interface = 2, member = 3, error_name = 4, reply_serial = 5, destination = 6, sender = 7,
	signature = 8 }
local FIELD_TYPE = { "o", "s", "s", "s", "u", "s", "s", "g" }

local ALIGN = { y = 1, b = 4, n = 2, q = 2, i = 4, u = 4, x = 8, t = 8, d = 8, s = 4, o = 4, g = 1, v = 1, a = 4,
	["("] = 8, ["{"] = 8, h = 4 }

-- The complete type starting at position i of a signature, and the
-- position after it.
local function single(sig, i)
	local c = sig:sub(i, i)
	if c == "a" then
		local _, j = single(sig, i + 1)
		return sig:sub(i, j - 1), j
	elseif c == "(" or c == "{" then
		local close = c == "(" and ")" or "}"
		local j = i + 1
		while sig:sub(j, j) ~= close do
			if j > #sig then error("bad D-Bus signature " .. sig) end
			j = select(2, single(sig, j))
		end
		return sig:sub(i, j), j + 1
	end
	return c, i + 1
end

local function types(sig)
	local out, i = {}, 1
	while i <= #sig do
		local t
		t, i = single(sig, i)
		out[#out + 1] = t
	end
	return out
end

-- Marshaling ----------------------------------------------------------------

local Writer = {}
Writer.__index = Writer

-- n: the offset the writer starts at, which alignment is relative to.
local function writer(memory, n) return setmetatable({ memory = memory, parts = {}, n = n or 0 }, Writer) end

function Writer:raw(s)
	self.parts[#self.parts + 1] = s
	self.n = self.n + #s
end

function Writer:align(a)
	local pad = (a - self.n % a) % a
	if pad > 0 then self:raw(string.rep("\0", pad)) end
end

local function le(v, size)
	local b = {}
	for k = 1, size do
		b[k] = string.char(v % 256)
		v = math.floor(v / 256)
	end
	return table.concat(b)
end

-- value for "v" is { signature, value }; for "a{..}" a list of { key, value }.
function Writer:value(t, v)
	local c = t:sub(1, 1)
	self:align(ALIGN[c] or 1)
	if c == "y" then
		self:raw(string.char(v))
	elseif c == "b" then
		self:raw(le(v and 1 or 0, 4))
	elseif c == "n" or c == "q" then
		self:raw(le(v % 65536, 2))
	elseif c == "i" or c == "u" or c == "h" then
		self:raw(le(v % 4294967296, 4))
	elseif c == "x" or c == "t" then
		self:raw(le(v % 4294967296, 4) .. le(math.floor(v / 4294967296) % 4294967296, 4))
	elseif c == "d" then
		self:raw(self.memory.from_double(v))
	elseif c == "s" or c == "o" then
		self:raw(le(#v, 4) .. v .. "\0")
	elseif c == "g" then
		self:raw(string.char(#v) .. v .. "\0")
	elseif c == "v" then
		self:value("g", v[1])
		self:value(v[1], v[2])
	elseif c == "a" then
		-- The length excludes the padding before the first element.
		local elem = t:sub(2)
		local a = ALIGN[elem:sub(1, 1)] or 1
		local start = self.n + 4
		start = start + (a - start % a) % a
		local elems = writer(self.memory, start)
		for _, e in ipairs(v) do elems:value(elem, e) end
		self:raw(le(elems.n - start, 4))
		self:align(a)
		self:raw(elems:string())
	elseif c == "(" or c == "{" then
		local inner = types(t:sub(2, -2))
		for k, it in ipairs(inner) do self:value(it, v[k]) end
	else
		error("cannot marshal D-Bus type " .. t)
	end
end

function Writer:string() return table.concat(self.parts) end

-- Unmarshaling --------------------------------------------------------------

local function reader(memory, s)
	local r = { pos = 0 }
	local function u(o, size)
		local v = 0
		for k = size, 1, -1 do v = v * 256 + s:byte(o + k) end
		return v
	end
	function r.align(a) r.pos = r.pos + (a - r.pos % a) % a end
	function r.value(t)
		local c = t:sub(1, 1)
		r.align(ALIGN[c] or 1)
		local o = r.pos
		if c == "y" then
			r.pos = o + 1
			return s:byte(o + 1)
		elseif c == "b" then
			r.pos = o + 4
			return u(o, 4) ~= 0
		elseif c == "n" or c == "q" then
			r.pos = o + 2
			local v = u(o, 2)
			if c == "n" and v >= 32768 then v = v - 65536 end
			return v
		elseif c == "i" or c == "u" or c == "h" then
			r.pos = o + 4
			local v = u(o, 4)
			if c == "i" and v >= 2147483648 then v = v - 4294967296 end
			return v
		elseif c == "x" or c == "t" then
			r.pos = o + 8
			return u(o, 4) + u(o + 4, 4) * 4294967296
		elseif c == "d" then
			r.pos = o + 8
			return memory.to_double(s:sub(o + 1, o + 8))
		elseif c == "s" or c == "o" then
			local n = u(o, 4)
			r.pos = o + 4 + n + 1
			return s:sub(o + 5, o + 4 + n)
		elseif c == "g" then
			local n = s:byte(o + 1)
			r.pos = o + 1 + n + 1
			return s:sub(o + 2, o + 1 + n)
		elseif c == "v" then
			local sig = r.value("g")
			return { sig, r.value(sig) }
		elseif c == "a" then
			local n = u(o, 4)
			r.pos = o + 4
			local elem = t:sub(2)
			r.align(ALIGN[elem:sub(1, 1)] or 1)
			local stop = r.pos + n
			local out = {}
			while r.pos < stop do out[#out + 1] = r.value(elem) end
			return out
		elseif c == "(" or c == "{" then
			local out = {}
			for k, it in ipairs(types(t:sub(2, -2))) do out[k] = r.value(it) end
			return out
		end
		error("cannot unmarshal D-Bus type " .. t)
	end
	return r
end

-- Connection ----------------------------------------------------------------

-- SASL EXTERNAL with this process's user id, then the Hello call that gives
-- the connection its name.
local function authenticate(opts, socket, timeout_ms)
	local hex = tostring(opts.uid):gsub(".", function(ch) return string.format("%02x", ch:byte()) end)
	local ok, err = socket.send("\0AUTH EXTERNAL " .. hex .. "\r\n")
	if not ok then return nil, err end
	local line = ""
	while not line:find("\r\n") do
		local data, rerr = socket.recv(512, timeout_ms)
		if not data then return nil, rerr end
		if data == "" then return nil, "no answer to authentication" end
		line = line .. data
	end
	if not line:match("^OK ") then return nil, "authentication refused: " .. line:gsub("%s+$", "") end
	socket.send("BEGIN\r\n")
	local c = setmetatable({ opts = opts, socket = socket, input = "", serial = 0, waiting = {}, signals = {} }, Conn)
	local name
	c:call("org.freedesktop.DBus", "/org/freedesktop/DBus", "org.freedesktop.DBus", "Hello", "", {}, function(reply)
		name = reply.ok and reply.body[1] or false
	end)
	c:pump_until(function() return name ~= nil end, timeout_ms)
	if not name then return nil, "the bus did not answer Hello" end
	return c
end

local function connect(opts, address, timeout_ms)
	local errors = {}
	for entry in address:gmatch("[^;]+") do
		local kind, rest = entry:match("^(%w+):(.*)$")
		local keys = {}
		for k, v in (rest or ""):gmatch("([^,=]+)=([^,]*)") do
			keys[k] = v:gsub("%%(%x%x)", function(h) return string.char(tonumber(h, 16)) end)
		end
		local err = "unsupported address " .. entry
		if kind == "unix" and (keys.path or keys.abstract) then
			local socket, conn
			socket, err = opts.connect(keys.path or keys.abstract, not keys.path)
			if socket then
				conn, err = authenticate(opts, socket, timeout_ms)
				if conn then return conn end
				socket.close()
			end
		end
		errors[#errors + 1] = err
	end
	return nil, #errors > 0 and table.concat(errors, "; ") or "empty bus address"
end

function Conn:send(kind, fields, sig, args, flags)
	self.serial = self.serial + 1
	local body = writer(self.opts.memory)
	for k, t in ipairs(types(sig)) do body:value(t, args[k]) end
	local b = body:string()
	local list = {}
	for name, v in pairs(fields) do
		local code = FIELD[name]
		list[#list + 1] = { code, { FIELD_TYPE[code], v } }
	end
	if sig ~= "" then list[#list + 1] = { FIELD.signature, { "g", sig } } end
	table.sort(list, function(a, b2) return a[1] < b2[1] end)
	local head = writer(self.opts.memory)
	head:value("y", 108) -- 'l', little-endian
	head:value("y", kind)
	head:value("y", flags or 0)
	head:value("y", 1)
	head:value("u", #b)
	head:value("u", self.serial)
	head:value("a(yv)", list)
	head:align(8)
	local ok, err = self.socket.send(head:string() .. b)
	if not ok then self.dead = err end
	return self.serial
end

-- Calls a method; on_reply({ ok, body, error }) runs when the answer
-- arrives. Without on_reply no answer is asked for.
function Conn:call(dest, path, iface, member, sig, args, on_reply)
	local serial = self:send(METHOD_CALL, { destination = dest, path = path, interface = iface, member = member },
		sig, args, not on_reply and NO_REPLY_EXPECTED or 0)
	if on_reply then self.waiting[serial] = on_reply end
	return serial
end

local MATCH_KEYS = { "sender", "path", "interface", "member" }

-- fn(body, message) for every signal that matches: match is { sender
-- (a unique name: signals carry their sender's), path, interface, member,
-- args = { arg0, arg1, ... } (string arguments) }, each optional; message is
-- { sender, path, interface, member }. The bus is asked to route those
-- signals here. Returns a handle for unsubscribe.
function Conn:subscribe(match, fn)
	local rule = { "type='signal'" }
	for _, k in ipairs(MATCH_KEYS) do
		if match[k] then rule[#rule + 1] = k .. "='" .. match[k] .. "'" end
	end
	for k, v in ipairs(match.args or {}) do rule[#rule + 1] = "arg" .. (k - 1) .. "='" .. v .. "'" end
	local sub = { match = match, fn = fn, rule = table.concat(rule, ",") }
	self:call("org.freedesktop.DBus", "/org/freedesktop/DBus", "org.freedesktop.DBus", "AddMatch", "s", { sub.rule })
	self.signals[#self.signals + 1] = sub
	return sub
end

function Conn:unsubscribe(sub)
	for i, s in ipairs(self.signals) do
		if s == sub then
			table.remove(self.signals, i)
			self:call("org.freedesktop.DBus", "/org/freedesktop/DBus", "org.freedesktop.DBus", "RemoveMatch", "s",
				{ sub.rule })
			return
		end
	end
end

local function matches(sub, message, body)
	for _, k in ipairs(MATCH_KEYS) do
		if sub.match[k] and sub.match[k] ~= message[k] then return false end
	end
	for k, v in ipairs(sub.match.args or {}) do
		if body[k] ~= v then return false end
	end
	return true
end

function Conn:dispatch(msg)
	local r = reader(self.opts.memory, msg)
	local kind = msg:byte(2)
	r.pos = 12
	local fields = {}
	for _, f in ipairs(r.value("a(yv)")) do fields[f[1]] = f[2][2] end
	r.align(8)
	local sig = fields[FIELD.signature] or ""
	local body = {}
	local ok = pcall(function()
		for k, t in ipairs(types(sig)) do body[k] = r.value(t) end
	end)
	if not ok then return end
	if kind == METHOD_RETURN or kind == ERROR then
		local fn = self.waiting[fields[FIELD.reply_serial]]
		if fn then
			self.waiting[fields[FIELD.reply_serial]] = nil
			fn({ ok = kind == METHOD_RETURN, body = body, error = fields[FIELD.error_name] })
		end
	elseif kind == SIGNAL then
		local message = { sender = fields[FIELD.sender], path = fields[FIELD.path], interface = fields[FIELD.interface],
			member = fields[FIELD.member] }
		for _, sub in ipairs({ unpack(self.signals) }) do
			if matches(sub, message, body) then sub.fn(body, message) end
		end
	end
end

-- Reads what arrives within timeout_ms and dispatches complete messages.
function Conn:pump(timeout_ms)
	if self.dead then return false end
	local data, err = self.socket.recv(65536, timeout_ms)
	if not data then
		self.dead = err
		return false
	end
	self.input = self.input .. data
	while #self.input >= 16 do
		local r = reader(self.opts.memory, self.input)
		if self.input:byte(1) ~= 108 then
			self.dead = "big-endian D-Bus messages are not supported"
			return false
		end
		r.pos = 4
		local body_len = r.value("u")
		r.pos = 12
		local fields_len = r.value("u")
		local total = 16 + fields_len + (8 - (16 + fields_len) % 8) % 8 + body_len
		if #self.input < total then break end
		local msg = self.input:sub(1, total)
		self.input = self.input:sub(total + 1)
		self:dispatch(msg)
	end
	return data ~= ""
end

function Conn:pump_until(done, timeout_ms)
	local start = self.opts.now_ms()
	while not done() and not self.dead do
		local left = timeout_ms - (self.opts.now_ms() - start)
		if left <= 0 then break end
		self:pump(math.max(1, math.floor(math.min(left, 50))))
	end
end

-- Calls handler() whenever something arrives while a socket of the program
-- waits; nil stops it.
function Conn:watch(handler)
	self.opts.watch(self.socket.fd, handler)
end

function Conn:close()
	self.socket.close()
	self.dead = self.dead or "closed"
end

return function(opts)
	return { connect = function(address, timeout_ms) return connect(opts, address, timeout_ms) end }
end
