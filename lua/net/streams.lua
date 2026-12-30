-- Bytes in both directions, from wherever they come: a connection over the network, one inside TLS, another program. And who may
-- open one: a Reach leads to one place and to no other, so to hand it to somebody is to allow them that place.
--
--   Stream: as linux.connections describes it
--   Reach: name: for people, such as "example.org:443". open(done) -> cancel(). done(stream, why) comes later, once: nil and why if
--     there is none. After cancel it isn't called
--   streams.link(stream, hearing) -> a Link, which has the stream from then on. hearing: got(data): what arrived; ended(why): the
--     other side is done, or it failed, once. why: "closed", or what went wrong. sent(count): so many bytes more were taken
--   Link: send(data): in order, however much. It waits in memory. waiting() -> how many bytes do. close(): nothing is heard after it
--     release() -> the stream, which is somebody else's from then on
local M = {}

--: Stream = { read = Method({ Number }, { Optional(String), Optional(String) }), write = Method({ String }, { Optional(Number), Optional(String) }), watch = Method({ Optional(Function({}, {})), Optional(String) }, {}), close = Method({}, {}) }
--: StreamCallback = Function({ Optional(Stream), Optional(String) }, {})
--: Connector = { name = String, open = Function({ StreamCallback }, { Function({}, {}) }) }
--: Hearing = { on_data = Function({ String }, {}), on_ended = Function({ String }, {}), on_bytes_sent = Optional(Function({ Number }, {})) }

-- Taken from the stream at once, and in a row before others have their turn. Much smaller pieces of a large file would come to lie between what stays, where LuaJIT
-- can't give their memory back: only strings of more than 128 KB have memory of their own.
local PIECE, IN_A_ROW = 262144, 8

local Link = {}
Link.__index = Link

local function finish(self, why)
	--: is(self, Link)
	--: is(why, String)
	--: returns()
	if self.is_closed then return end
	self:close()
	self.hearing.on_ended(why)
end

local function write(self)
	--: is(self, Link)
	--: returns()
	while #self.queue > 0 and not self.is_closed do
		local first = self.queue[1] or ""
		-- Only so much, as cutting a long text again and again would copy it each time.
		local piece = first:sub(self.at, self.at + PIECE - 1)
		local n, why = self.stream:write(piece)
		if not n then
			-- What the other side said before it left is still to be read.
			self.queue, self.at, self.trouble = {}, 1, why or "cannot write"
			return
		end
		if n == 0 then return end
		self.at, self.left = self.at + n, self.left - n
		if self.at > #first then
			table.remove(self.queue, 1)
			self.at = 1
		end
		local sent = self.hearing.on_bytes_sent
		if sent then sent(n) end
	end
end

local function read(self)
	--: is(self, Link)
	--: returns()
	for _ = 1, IN_A_ROW do
		if self.is_closed then return end
		local data, why = self.stream:read(PIECE)
		if not data then return finish(self, why == "closed" and self.trouble or why or "cannot read") end
		if data == "" then return end
		self.hearing.on_data(data)
	end
end

local function watch(self)
	--: is(self, Link)
	--: returns()
	if self.is_closed then return end
	self.stream:watch(function()
		local had = #self.queue > 0
		write(self)
		read(self)
		if had ~= (#self.queue > 0) then watch(self) end
	end, #self.queue > 0 and "both" or "read")
end

function M.link(stream, hearing)
	--: is(stream, Stream)
	--: is(hearing, Hearing)
	--: returns(Link)
	local self = setmetatable({ stream = stream, hearing = hearing, queue = {}, at = 1, left = 0, is_closed = false, trouble = nil }, Link)
	--: is(self.queue, List(String))
	--: is(self.trouble, Optional(String))
	watch(self)
	return self
end

function Link:send(data)
	--: is(data, String)
	--: returns()
	if self.is_closed or data == "" or self.trouble then return end
	local was_empty = #self.queue == 0
	self.queue[#self.queue + 1] = data
	self.left = self.left + #data
	if was_empty then watch(self) end
end

function Link:get_buffered_byte_count() return self.left end

function Link:close()
	if self.is_closed then return end
	self.is_closed = true
	self.stream:watch(nil)
	self.stream:close()
end

-- Hands the stream on to somebody else, who hears everything that comes from now on.
function Link:release()
	if self.is_closed then return nil end
	self.is_closed = true
	self.stream:watch(nil)
	return self.stream
end

return M
