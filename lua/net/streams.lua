-- Bytes in both directions, whatever carries them: a network connection, one inside TLS, or another program.
local M = {}

-- linux.connections has the exact contract of a Stream. watch(on_ready, mode): on_ready replaces the previous one, and nil stops watching.
--: Stream = { read = Method({ Number }, { Optional(String), Optional(String) }), write = Method({ String }, { Optional(Number), Optional(String) }), watch = Method({ Optional(Function({}, {})), Optional(String) }, {}), close = Method({}, {}) }
--: StreamCallback = Function({ Optional(Stream), Optional(String) }, {})
-- Leads to one place and no other, so passing it on grants access to that place only.
-- name: For display, such as "example.org:443". open(callback): Returns a function that cancels the attempt. The callback is called later
-- and at most once, with a stream, or nil and an error message. It isn't called after canceling.
local Connector = {} --: is_interface(Connector)
Connector.name = {} --: is_interface_field(Connector.name, String)
function Connector.open(on_connected)
	--: is(on_connected, StreamCallback)
	--: returns(Function({}, {}))
end
-- on_ended(reason): Called once when the peer has closed the stream ("closed") or it failed (an error message). on_bytes_sent(byte_count):
-- Called when the stream has taken more bytes.
--: LinkHandlers = { on_data = Function({ String }, {}), on_ended = Function({ String }, {}), on_bytes_sent = Optional(Function({ Number }, {})) }
--: is_data_type(LinkHandlers)

-- How much is read at once, and how many reads follow each other before other work gets its turn. With much smaller pieces, the parts of a
-- large file would end up between strings that stay in memory, and LuaJIT couldn't return them to the system: only strings of more than 128
-- KB have memory of their own.
local MAX_PIECE_BYTES, MAX_READS_IN_A_ROW = 262144, 8

local Link = {}
Link.__index = Link

local function finish(self, reason)
	--: is(self, Link)
	--: is(reason, String)
	--: returns()
	if self.is_closed then return end
	self:close()
	self.handlers.on_ended(reason)
end

local function write(self)
	--: is(self, Link)
	--: returns()
	while #self.queued_data > 0 and not self.is_closed do
		local first_queued = self.queued_data[1] or ""
		-- Cutting a small piece off a long string again and again would copy the rest each time.
		local piece = first_queued:sub(self.queue_position, self.queue_position + MAX_PIECE_BYTES - 1)
		local written_bytes, error_message = self.stream:write(piece)
		if not written_bytes then
			-- The peer may have sent something before it closed the connection, so reading continues.
			self.queued_data, self.queue_position, self.write_error = {}, 1, error_message or "cannot write"
			return
		end
		if written_bytes == 0 then return end
		self.queue_position, self.buffered_byte_count = self.queue_position + written_bytes, self.buffered_byte_count - written_bytes
		if self.queue_position > #first_queued then
			table.remove(self.queued_data, 1)
			self.queue_position = 1
		end
		local on_bytes_sent = self.handlers.on_bytes_sent
		if on_bytes_sent then on_bytes_sent(written_bytes) end
	end
end

local function read(self)
	--: is(self, Link)
	--: returns()
	for _ = 1, MAX_READS_IN_A_ROW do
		if self.is_closed then return end
		local data, reason = self.stream:read(MAX_PIECE_BYTES)
		if not data then return finish(self, reason == "closed" and self.write_error or reason or "cannot read") end
		if data == "" then return end
		self.handlers.on_data(data)
	end
end

local function watch(self)
	--: is(self, Link)
	--: returns()
	if self.is_closed then return end
	self.stream:watch(function()
		local was_writing = #self.queued_data > 0
		write(self)
		read(self)
		if was_writing ~= (#self.queued_data > 0) then watch(self) end
	end, #self.queued_data > 0 and "both" or "read")
end

-- Takes over a stream: queues what is sent and calls the handlers with what arrives.
function M.create_link(stream, handlers)
	--: is(stream, Stream)
	--: is(handlers, LinkHandlers)
	--: returns(Link)
	local self = setmetatable({ stream = stream, handlers = handlers, queued_data = {}, queue_position = 1, buffered_byte_count = 0, is_closed = false, write_error = nil }, Link)
	--: is(self.queued_data, List(String))
	--: is(self.write_error, Optional(String))
	watch(self)
	return self
end

-- Queues data without a limit. Data is sent in order.
function Link:send(data)
	--: is(data, String)
	--: returns()
	if self.is_closed or data == "" or self.write_error then return end
	local was_empty = #self.queued_data == 0
	self.queued_data[#self.queued_data + 1] = data
	self.buffered_byte_count = self.buffered_byte_count + #data
	if was_empty then watch(self) end
end

function Link:get_buffered_byte_count()
	--: returns(Number)
	return self.buffered_byte_count
end

-- No handler is called afterward.
function Link:close()
	--: returns()
	if self.is_closed then return end
	self.is_closed = true
	self.stream:watch(nil)
	self.stream:close()
end

-- Gives the stream back, so that somebody else can read what arrives from now on. Returns nil if the link is closed.
function Link:release()
	--: returns(Optional(Stream))
	if self.is_closed then return nil end
	self.is_closed = true
	self.stream:watch(nil)
	return self.stream
end

M.Connector = Connector
return M
