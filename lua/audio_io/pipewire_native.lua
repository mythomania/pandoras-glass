-- A connection to a PipeWire server in its own protocol ("protocol-native", PipeWire 1.6: the frame in src/modules/module-protocol-native/connection.c, what each
-- message has in protocol-native.c there and in the extensions' protocol-native.c files). Only what needs no shared memory: looking at what there is, making and
-- removing objects, properties. Samples don't go this way.
--
--   connection(opts) -> conn. opts:
--     socket: connected to the server's socket file, of linux.sockets; watch: linux.sockets'; memory: bind.memory; close(descriptor)
--     properties: what the server and other programs see of this one ("application.name" and so on)
--     lost(why): nothing comes any more; not called for one that was closed on this side
--   conn:send(id, opcode, parts): a method of the object that has this id here. parts: values of audio_io.pipewire_pod
--   conn:claim(hear, fail) -> the id here for a new object, to be put into the message that makes it. hear(opcode, reader): its events.
--     fail(why): the server refused something about it; nil: such an error is dropped. The id is free again when the server says so
--   conn:sync(done): done() once the server has handled everything sent before
--   conn:close(); conn.dead: why it ended, or nil
--
-- The ids here start with the core (0) and the client (1) and have to be given out without gaps, as the server keeps them in a list.
local memories = require("bind.memory")
local pod = require("audio_io.pipewire_pod")
local sockets = require("linux.sockets")
local libc = require("c.libc")

--: local View = memories.View
--: Hear = Function({ Number, pod.Reader }, {})
--: Options = {
--:   socket = sockets.Socket,
--:   watch = Function({ libc.Descriptor, Optional(Function({}, {})), Optional(String) }, {}),
--:   memory = memories.Memory,
--:   close = Function({ libc.Descriptor }, {}),
--:   properties = Map(String, String),
--:   lost = Function({ String }, {}),
--: }

local M = {}

local HEAD, MOST = 16, 16777216
local CORE, CLIENT = 0, 1
-- Methods: number 0 of every interface is for listeners inside one program and never sent.
M.CORE = { hello = 1, sync = 2, pong = 3, get_registry = 5, create_object = 6 }
local CLIENT_UPDATE_PROPERTIES = 2
local CORE_EVENTS = { done = 1, ping = 2, error = 3, remove_id = 4 }
-- The version of the core's interface that this speaks (PW_VERSION_CORE of 0.3.x: 3; later ones only added events).
M.VERSION = 3

local Connection = {}
Connection.__index = Connection

local function lose(self, why)
	--: is(self, Connection); is(why, String)
	--: returns()
	if self.dead then return end
	self.dead = why
	self.socket:close()
	self.opts.lost(why)
end

local function flush(self)
	--: is(self, Connection)
	--: returns()
	local fd = self.socket.fd
	while not self.dead do
		local first = self.out[self.first]
		if not first then break end
		local size = first:size()
		local n, why = self.socket:offer(first)
		if not n then return lose(self, why or "sending failed") end
		if n < size then
			self.out[self.first] = first:view(n, size - n)
			if not self.is_full and fd then self.opts.watch(fd, self.on_ready, "both") end
			self.is_full = true
			return
		end
		self.out[self.first] = nil
		self.first = self.first + 1
	end
	if self.is_full and not self.dead and fd then self.opts.watch(fd, self.on_ready) end
	self.is_full = false
end

function Connection:send(id, opcode, parts)
	--: is(id, Number); is(opcode, Number); is(parts, List(String))
	--: returns()
	if self.dead then return end
	local body = pod.struct(parts)
	self.sent = self.sent + 1
	self.last = self.last + 1
	self.out[self.last] = self.opts.memory.view(pod.word(id) .. pod.word(opcode * 16777216 + #body) .. pod.word(self.sent) .. pod.word(0) .. body)
	flush(self)
end

function Connection:claim(hear, fail)
	--: is(hear, Hear); is(fail, Optional(Function({ String }, {})))
	--: returns(Number)
	local id = table.remove(self.free)
	if not id then
		id = self.next_id
		self.next_id = id + 1
	end
	self.hears[id], self.fails[id] = hear, fail
	return id
end

function Connection:sync(done)
	--: is(done, Function({}, {}))
	--: returns()
	self.syncs = self.syncs + 1
	self.synced[self.syncs] = done
	self:send(CORE, M.CORE.sync, { pod.int(CORE), pod.int(self.syncs) })
end

local function hear_core(self, opcode, r)
	--: is(self, Connection); is(opcode, Number); is(r, pod.Reader)
	--: returns()
	if opcode == CORE_EVENTS.done then
		local id, seq = r:int(), r:int()
		local done = id == CORE and self.synced[seq]
		if done then
			self.synced[seq] = nil
			done()
		end
	elseif opcode == CORE_EVENTS.ping then
		local id, seq = r:int(), r:int()
		self:send(CORE, M.CORE.pong, { pod.int(id), pod.int(seq) })
	elseif opcode == CORE_EVENTS.error then
		local id = r:int()
		r:skip()
		r:skip()
		local why = r:text() or "the server refused"
		-- About the core or the client itself: the server ends the connection after it.
		if id == CORE or id == CLIENT then return lose(self, why) end
		local fail = self.fails[id]
		if fail then fail(why) end
	elseif opcode == CORE_EVENTS.remove_id then
		local id = r:int()
		if self.hears[id] then
			self.hears[id], self.fails[id] = nil, nil
			self.free[#self.free + 1] = id
		end
	end
end

local function receive(self)
	--: is(self, Connection)
	--: returns()
	local got, why = self.socket:recv(65536, 0)
	if not got then return lose(self, why == "closed" and "the sound server went away" or why or "receiving failed") end
	-- Descriptors come with shared memory, which nothing here asks for.
	for _, descriptor in ipairs(got.fds) do self.opts.close(descriptor) end
	self.input = self.input .. got.data
	local at = 1
	while #self.input - at + 1 >= HEAD and not self.dead do
		local id, second = pod.read_word(self.input, at), pod.read_word(self.input, at + 4)
		local size, opcode = second % MOST, math.floor(second / MOST)
		if #self.input - at + 1 < HEAD + size then break end
		local body = self.input:sub(at + HEAD, at + HEAD + size - 1)
		at = at + HEAD + size
		local hear = self.hears[id]
		-- After the struct of the message can come another with footers, which is left unread.
		if id == CORE then hear_core(self, opcode, pod.reader(body):struct()) elseif hear then hear(opcode, pod.reader(body):struct()) end
	end
	self.input = self.input:sub(at)
end

function Connection:close()
	if self.dead then return end
	self.dead = "closed"
	self.socket:close()
end

function M.connection(opts)
	--: is(opts, Options)
	--: returns(Connection)
	local out, synced, hears, fails, free = {}, {}, {}, {}, {}
	--: is(out, Map(Number, View)); is(synced, Map(Number, Function({}, {}))); is(hears, Map(Number, Hear)); is(fails, Map(Number, Function({ String }, {}))); is(free, List(Number))
	local self = setmetatable({ opts = opts, socket = opts.socket, input = "", out = out, first = 1, last = 0, sent = 0, syncs = 0, synced = synced, hears = hears, fails = fails,
		free = free, next_id = 2, is_full = false, dead = nil, on_ready = function() end }, Connection)
	function self.on_ready()
		local ok, why = pcall(function()
			receive(self)
		end)
		if not ok then lose(self, "the sound server sends nonsense: " .. why) end
		flush(self)
	end
	local fd = opts.socket.fd
	if fd then opts.watch(fd, self.on_ready) end
	self:send(CORE, M.CORE.hello, { pod.int(M.VERSION) })
	self:send(CLIENT, CLIENT_UPDATE_PROPERTIES, { pod.dict(opts.properties) })
	return self
end

return M
