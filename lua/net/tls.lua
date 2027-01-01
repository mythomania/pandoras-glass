-- TLS over any stream: nobody can read or change the data in transit, and the peer has to prove its identity.
--
-- If the peer closes the stream without a close_notify alert, the reason isn't "closed", because an attacker could have cut the data off.
local c_tls = require("c.tls")
local memories = require("bind.memory")
local results = require("results")
local streams = require("net.streams")

local M = {}

--: TrustStore = { library = c_tls.Library, memory = memories.Memory, certificates = c_tls.tls_trust }

-- Writing pauses while more than this waits in the stream below.
local MAX_BUFFERED_BYTES = 262144
local BUFFER_BYTES = 16384
local TRUNCATED_MESSAGE = "the connection was closed"

local TlsStream = {}
TlsStream.__index = TlsStream

-- Returns nil if there is no certificate in it. pem: The certificate authorities to trust.
function M.trust_store_from_pem(library, memory, pem)
	--: is(library, c_tls.Library)
	--: is(memory, memories.Memory)
	--: is(pem, String)
	--: returns(Optional(TrustStore))
	local certificates = library.tls_trust_these(memory.view(pem))
	return certificates and { library = library, memory = memory, certificates = certificates }
end

local function read_error_message(self)
	--: is(self, TlsStream)
	return self.room:text(0, self.library.tls_why(self.session, self.room))
end

-- Sends the records that the TLS session has produced.
local function send_pending_records(self)
	--: is(self, TlsStream)
	--: returns()
	local link = self.link
	while link and not self.is_closed do
		local byte_count = self.library.tls_leaves(self.session, self.room)
		if byte_count == 0 then return end
		link:send(self.room:text(0, byte_count))
	end
end

-- Calls the handler from the event loop, once for everything that has happened by then.
local function schedule_ready_callback(self)
	--: is(self, TlsStream)
	--: returns()
	if self.is_told then return end
	self.is_told = true
	self.tools.schedule(function()
		self.is_told, self.has_more = false, false
		local on_ready = self.on_ready
		if on_ready and not self.is_closed then
			on_ready()
			if self.has_more then schedule_ready_callback(self) end
		end
	end, self.tools.now_ms())
end

function TlsStream:read(max_bytes)
	--: is(max_bytes, Number)
	--: returns(Optional(String), Optional(String))
	if self.is_closed then return nil, "closed" end
	local byte_count, status = self.library.tls_read(self.session, self.room:subarray(0, math.min(max_bytes, BUFFER_BYTES)))
	send_pending_records(self)
	if not byte_count then
		if status == self.library.TLS_ENDED then return nil, "closed" end
		return nil, read_error_message(self)
	end
	if byte_count > 0 then
		self.has_more = true
		return self.room:text(0, byte_count), nil
	end
	local end_reason = self.over
	if end_reason then return nil, end_reason == "closed" and TRUNCATED_MESSAGE or end_reason end
	return "", nil
end

function TlsStream:write(data)
	--: is(data, String)
	--: returns(Optional(Number), Optional(String))
	local link, end_reason = self.link, self.over
	if self.is_closed or not link then return nil, "closed" end
	if end_reason then return nil, end_reason end
	if link:get_buffered_byte_count() > MAX_BUFFERED_BYTES then return 0, nil end
	local byte_count = self.library.tls_write(self.session, self.memory.view(data))
	if not byte_count then return nil, read_error_message(self) end
	send_pending_records(self)
	if byte_count > 0 and byte_count < #data then self.has_more = true end
	return byte_count, nil
end

function TlsStream:watch(on_ready, _)
	--: is(on_ready, Optional(Function({}, {})))
	--: is(_, Optional(String))
	--: returns()
	self.on_ready = on_ready
	if on_ready then schedule_ready_callback(self) end
end

function TlsStream:close()
	if self.is_closed then return end
	self.library.tls_end(self.session)
	send_pending_records(self)
	self.is_closed = true
	local link = self.link
	if link then
		-- The close_notify alert is only sent as far as possible at once. Nobody waits for it.
		link:close()
	end
	self.library.tls_close(self.session)
end
--: extends(TlsStream, streams.Stream)

-- Starts TLS on an open stream, such as after STARTTLS. host: The name that the peer has to prove. Returns a function that cancels it.
function M.create_tls_stream(event_loop, trust_store, stream, host, callback)
	--: is(event_loop, results.EventLoop)
	--: is(trust_store, TrustStore)
	--: is(stream, streams.Stream)
	--: is(host, String)
	--: is(callback, streams.StreamCallback)
	--: returns(Function({}, {}))
	local library = trust_store.library
	local session = library.tls_open(trust_store.certificates, host)
	if not session then
		stream:close()
		event_loop.schedule(function() callback(nil, "'" .. host .. "' isn't a host name") end, event_loop.now_ms())
		return function() end
	end
	local self = setmetatable({ tools = event_loop, library = library, memory = trust_store.memory, session = session, room = trust_store.memory.Bytes(BUFFER_BYTES), link = nil, on_ready = nil,
		over = nil, is_closed = false, is_told = false, has_more = false }, TlsStream)
	--: is(self.link, Optional(streams.Link)); is(self.on_ready, Optional(Function({}, {}))); is(self.over, Optional(String))
	local is_done = false
	local function check_handshake()
		if is_done then return end
		if library.tls_is_ready(session) == 1 then
			is_done = true
			return callback(self, nil)
		end
		local ok, _ = library.tls_read(session, self.room)
		local end_reason = self.over
		if not ok or end_reason then
			is_done = true
			local error_message = not ok and host .. ": TLS handshake failed: " .. read_error_message(self) or end_reason == "closed" and TRUNCATED_MESSAGE or end_reason
			self:close()
			callback(nil, error_message)
		end
	end
	self.link = streams.create_link(stream, {
		on_data = function(data)
			--: is(data, String)
			library.tls_came(session, trust_store.memory.view(data))
			send_pending_records(self)
			check_handshake()
			if not self.is_closed then schedule_ready_callback(self) end
		end,
		on_ended = function(reason)
			--: is(reason, String)
			self.over = reason
			check_handshake()
			if not self.is_closed then schedule_ready_callback(self) end
		end,
		on_bytes_sent = function()
			local link = self.link
			if link and not self.is_closed and link:get_buffered_byte_count() < MAX_BUFFERED_BYTES then schedule_ready_callback(self) end
		end,
	})
	send_pending_records(self)
	return function()
		if is_done then return end
		is_done = true
		self:close()
	end
end

-- Returns a connector to the same place inside TLS.
function M.create_tls_connector(event_loop, trust_store, connector, host)
	--: is(event_loop, results.EventLoop)
	--: is(trust_store, TrustStore)
	--: is(connector, streams.Connector)
	--: is(host, String)
	--: returns(streams.Connector)
	return { name = connector.name, open = function(callback)
		--: is(callback, streams.StreamCallback)
		local cancel = function() end
		cancel = connector.open(function(stream, error_message)
			if stream then cancel = M.create_tls_stream(event_loop, trust_store, stream, host, callback) else callback(nil, error_message) end
		end)
		return function() cancel() end
	end }
end

return M
