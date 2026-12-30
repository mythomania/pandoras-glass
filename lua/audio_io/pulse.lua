-- A connection to a sound server that speaks PulseAudio's native protocol,
-- as PipeWire's does too: questions with their answers, what the server says
-- by itself, and samples. Its messages are written down in PulseAudio 17's
-- source: the frame in src/pulsecore/pstream.c, values in tagstruct.c, the
-- commands in native-common.h and what comes with them in protocol-native.c.
--
--   connection(opts) -> conn, which still waits for whether it's let in; opts:
--     socket: connected, of linux.sockets; watch: linux.sockets' watch
--     memory: bind.memory
--     name, id: the program's name for the user, and its id
--     key: what the server has let its user's programs in with, 256 bytes; or nil
--     told(command, reader): what the server says by itself
--     recorded(channel, samples): what a stream that records got, as bytes; nil: nothing here records, and such a message ends the connection
--     let_in(): from now on it can be asked
--     named(): the server has taken the name, or nil. PipeWire's finds what other programs have only from here on
--     lost(why): nothing comes any more, maybe already before connection
--       returns. Not called for one that was closed on this side
--   conn.is_in, conn.dead (why it ended, or nil)
local memories = require("bind.memory")
local sockets = require("linux.sockets")
local libc = require("c.libc")

local char, floor = string.char, math.floor

--: local View = memories.View

local M = {}

M.COMMANDS = { error = 0, reply = 2, create = 3, delete = 4, create_recording = 5, delete_recording = 6, auth = 8, name = 9, drain = 12, latency = 14, info = 20, kill_recording = 50, request = 61, killed = 64,
	moved = 78, started = 86 }

-- PulseAudio 1.0's, since which all that is used here is there. PipeWire
-- says that a stream was ended only from it on.
local VERSION = 23
local CONTROL = 0xffffffff
M.ANY = 0xffffffff
-- Bytes: of the frame's head, the most of a message, and of samples in one,
-- and the key.
local HEAD, MOST, BLOCK, KEY = 20, 65536, 65536, 256
M.BLOCK = BLOCK

-- src/pulse/def.h, pa_error_code
local ERRORS = { "access denied", "unknown command", "invalid argument", "it exists already", "there is no such thing",
	"connection refused", "protocol error", "it took too long", "no key", "internal error", "connection ended", "it was ended",
	"invalid server", "a module failed", "bad state", "no data", "incompatible version", "too large", "not supported" }

-- Values --------------------------------------------------------------------

local function bytes4(v)
	return char(floor(v / 16777216) % 256, floor(v / 65536) % 256, floor(v / 256) % 256, v % 256)
end
function M.number(v) return "L" .. bytes4(v) end
function M.flag(v)
	--: is(v, Boolean)
	return v and "1" or "0"
end
-- nil: no text.
function M.text(s)
	--: is(s, Optional(String))
	--: returns(String)
	return s and "t" .. s .. "\0" or "N"
end
-- Floats, the lowest byte first.
function M.format(rate, channels) return "a" .. char(5, channels) .. bytes4(rate) end
-- Where each channel is heard.
function M.encode_channel_map(places)
	--: is(places, List(Number))
	--: returns(String)
	local out = { "m", char(#places) }
	for _, place in ipairs(places) do out[#out + 1] = char(place) end
	return table.concat(out)
end
-- As loud as it is, for so many channels.
function M.volume(channels) return "v" .. char(channels) .. bytes4(0x10000):rep(channels) end
-- What is known of something: { { key, text } }.
function M.properties(list)
	--: is(list, List({ key = String, text = String }))
	local out = {}
	for i, one in ipairs(list) do
		local text = one.text .. "\0"
		out[i] = M.text(one.key) .. M.number(#text) .. "x" .. bytes4(#text) .. text
	end
	return "P" .. table.concat(out) .. "N"
end
-- Two times that the server only gives back.
M.NO_TIME = "T" .. bytes4(0) .. bytes4(0)

-- Reads what came with a command, and fails where that isn't what is asked for.
local Reader = {}
Reader.__index = Reader

function Reader:take(tag, size)
	--: is(tag, String)
	--: returns(Number)
	local s, pos = self.message, self.pos
	if s:sub(pos, pos) ~= tag or #s < pos + size then error("a message isn't as the protocol says") end
	self.pos = pos + 1 + size
	return pos + 1
end

local function word(s, pos)
	--: is(s, String)
	--: returns(Number)
	local a, b, c, d = s:byte(pos, pos + 3)
	if not (a and b and c and d) then error("a message is incomplete") end
	return a * 16777216 + b * 65536 + c * 256 + d
end

function Reader:number() return word(self.message, self:take("L", 4)) end
function Reader:flag()
	if self.message:sub(self.pos, self.pos) == "1" then
		self:take("1", 0)
		return true
	end
	self:take("0", 0)
	return false
end
-- 64 bits, exact up to 2^53. tag: "U" for microseconds, "r" with a sign.
function Reader:long(tag)
	--: is(tag, String)
	--: returns(Number)
	local pos = self:take(tag, 8)
	local high = word(self.message, pos)
	if tag == "r" and high >= 2147483648 then high = high - 4294967296 end
	return high * 4294967296 + word(self.message, pos + 4)
end
function Reader:time() self:take("T", 8) end
-- A text, or nil for none.
function Reader:text()
	--: returns(Optional(String))
	local s, pos = self.message, self.pos
	if s:sub(pos, pos) == "N" then
		self:take("N", 0)
		return nil
	end
	local last = s:find("\0", pos, true)
	if not last then error("a message is incomplete") end
	pos = self:take("t", last - pos)
	return s:sub(pos, last - 1)
end
-- What format() and places() write.
function Reader:format() self:take("a", 6) end
function Reader:places()
	local count = self.message:byte(self:take("m", 1))
	self.pos = self.pos + (count or 0)
end

local function reader(message)
	--: is(message, String)
	--: returns(Reader)
	return setmetatable({ message = message, pos = 1 }, Reader)
end

-- Connection ----------------------------------------------------------------

-- Either what came with the answer, or why the server refused.
--: Answered = Function({ Optional(Reader), Optional(String) }, {})
--: Told = Function({ Number, Reader }, {})
--: Options = { socket = sockets.Socket, watch = Function({ libc.Descriptor, Optional(Function({}, {})), Optional(String) }, {}), memory = memories.Memory, key = Optional(String), name = String, id = String, on_server_message = Told, on_authenticated = Function({}, {}), named = Optional(Function({}, {})), on_disconnected = Function({ String }, {}), recorded = Optional(Function({ Number, String }, {})) }

local Connection = {}
Connection.__index = Connection

local function lose(self, why)
	--: is(self, Connection)
	--: is(why, String)
	--: returns()
	if self.dead then return end
	self.dead = why
	self.socket:close()
	self.opts.on_disconnected(why)
end

-- Sends what there's room for, and the rest when there is again.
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

local function push(self, view)
	--: is(self, Connection)
	--: is(view, View)
	--: returns()
	self.last = self.last + 1
	self.out[self.last] = view
end

local function head(size, channel) return bytes4(size) .. bytes4(channel) .. ("\0"):rep(12) end

-- answered(reader), or answered(nil, why) if the server refuses. If the
-- connection ends before, it isn't called.
function Connection:ask(command, arguments, answered)
	--: is(arguments, String)
	--: is(answered, Answered)
	--: returns()
	if self.dead then return end
	self.tag = self.tag + 1
	self.waiting[self.tag] = answered
	local message = M.number(command) .. M.number(self.tag) .. arguments
	push(self, self.opts.memory.view(head(#message, CONTROL) .. message))
	flush(self)
end

-- samples: at most BLOCK bytes, not to be written to any more. They go after
-- those that the stream has.
function Connection:send(stream, samples)
	--: is(samples, View)
	--: returns()
	if self.dead then return end
	push(self, self.opts.memory.view(head(samples:size(), stream)))
	push(self, samples)
	flush(self)
end

local function read(self, message)
	--: is(self, Connection)
	--: is(message, String)
	--: returns()
	local r = reader(message)
	local command, tag = r:number(), r:number()
	if command ~= M.COMMANDS.reply and command ~= M.COMMANDS.error then
		if self.is_in then self.opts.on_server_message(command, r) end
		return
	end
	local answered = self.waiting[tag]
	if not answered then error("an answer to nothing") end
	self.waiting[tag] = nil
	if command == M.COMMANDS.reply then
		answered(r)
	else
		local code = r:number()
		answered(nil, ERRORS[code] or "error " .. code)
	end
end

-- Reads some of what has arrived. If there's more, on_ready is called again.
local function receive(self)
	--: is(self, Connection)
	--: returns()
	local got, why = self.socket:recv(4096, 0)
	if not got then return lose(self, why == "closed" and "the sound server went away" or why or "receiving failed") end
	self.input = self.input .. got.data
	while #self.input >= HEAD and not self.dead do
		local size = word(self.input, 1)
		local channel, recorded = word(self.input, 5), self.opts.recorded
		if channel ~= CONTROL and not recorded or size > MOST then error("a message isn't as the protocol says") end
		if #self.input < HEAD + size then break end
		local message = self.input:sub(HEAD + 1, HEAD + size)
		self.input = self.input:sub(HEAD + size + 1)
		if channel ~= CONTROL and recorded then recorded(channel, message) else read(self, message) end
	end
end

function Connection:close()
	if self.dead then return end
	self.dead = "closed"
	self.socket:close()
end

function M.connection(opts)
	--: is(opts, Options)
	--: returns(Connection)
	local out, waiting = {}, {}
	--: is(out, Map(Number, View))
	--: is(waiting, Map(Number, Answered))
	-- What waits to be sent: out[first..last].
	local self = setmetatable({ opts = opts, socket = opts.socket, input = "", out = out, first = 1, last = 0, tag = 0, waiting = waiting,
		is_full = false, is_in = false, dead = nil, on_ready = function() end }, Connection)
	function self.on_ready()
		local ok, why = pcall(function()
			receive(self)
		end)
		if not ok then lose(self, "the sound server sends nonsense: " .. why) end
		flush(self)
	end
	local fd = opts.socket.fd
	if fd then opts.watch(fd, self.on_ready) end
	-- PipeWire's server and mostly PulseAudio's too look at which user is on
	-- the other side of the socket, whatever the key is (command_auth).
	local key = opts.key
	if not key or #key ~= KEY then key = ("\0"):rep(KEY) end
	self:ask(M.COMMANDS.auth, M.number(VERSION) .. "x" .. bytes4(KEY) .. key, function(answer, why)
		if not answer then return lose(self, "the sound server doesn't let this program in: " .. (why or "")) end
		-- Above it are flags for sharing memory.
		local version = answer:number() % 65536
		if version < VERSION then return lose(self, "the sound server is too old: its protocol is " .. version .. ", " .. VERSION .. " is needed") end
		self:ask(M.COMMANDS.name, M.properties({ { key = "application.name", text = opts.name }, { key = "application.id", text = opts.id } }),
			function() if opts.named then opts.named() end end)
		self.is_in = true
		opts.on_authenticated()
	end)
	return self
end

return M
