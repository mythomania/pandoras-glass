-- TLS over anything that carries bytes: what is said can't be read or changed on the way, and the other side has proved to be who it says.
--
--   tls.trust(library, memory, pem) -> a Trust, or nil if there is no certificate in it. library: c.tls. pem: whom to believe who somebody is
--   tls.over(tools, trust, reach, host) -> a Reach (net.streams) to the same place, inside TLS. host: whom the other side has to
--     prove to be. tools: { wake } as linux.sockets has it
--   tls.upgrade(tools, trust, stream, host, done) -> cancel(): the same for a stream that is open already, as STARTTLS needs it
-- If the other side goes without saying that this was all, the reason isn't "closed": somebody on the way could have cut it.
local c_tls = require("c.tls")
local memories = require("bind.memory")
local streams = require("net.streams")

local M = {}

--: Trust = { library = c_tls.Library, memory = memories.Memory, certificates = c_tls.tls_trust }
--: Tools = { wake = Function({ Function({}, {}), Optional(Number) }, {}), now_ms = Function({}, { Number }) }

-- What waits below before no more is taken (bytes).
local MOST_WAITING = 262144
local ROOM = 16384
local CUT = "the connection ended without a word"

local Inside = {}
Inside.__index = Inside

function M.trust(library, memory, pem)
	--: is(library, c_tls.Library)
	--: is(memory, memories.Memory)
	--: is(pem, String)
	local certificates = library.tls_trust_these(memory.view(pem))
	return certificates and { library = library, memory = memory, certificates = certificates }
end
--: is_function(M.trust, { c_tls.Library, memories.Memory, String }, { Optional(Trust) })

local function why(self)
	--: is(self, Inside)
	return self.room:text(0, self.library.tls_why(self.session, self.room))
end

-- What the session wants to say goes on its way.
local function pump(self)
	--: is(self, Inside)
	local link = self.link
	while link and not self.is_closed do
		local n = self.library.tls_leaves(self.session, self.room)
		if n == 0 then return end
		link:send(self.room:text(0, n))
	end
end

-- Whoever listens hears of it later, and once however much happened.
local function tell(self)
	--: is(self, Inside)
	if self.is_told then return end
	self.is_told = true
	self.tools.wake(function()
		self.is_told, self.has_more = false, false
		local on_ready = self.on_ready
		if on_ready and not self.is_closed then
			on_ready()
			if self.has_more then tell(self) end
		end
	end, self.tools.now_ms())
end

function Inside:read(count)
	--: is(count, Number)
	if self.is_closed then return nil, "closed" end
	local n, code = self.library.tls_read(self.session, self.room:part(0, math.min(count, ROOM)))
	pump(self)
	if not n then
		if code == self.library.TLS_ENDED then return nil, "closed" end
		return nil, why(self)
	end
	if n > 0 then
		self.has_more = true
		return self.room:text(0, n), nil
	end
	local over = self.over
	if over then return nil, over == "closed" and CUT or over end
	return "", nil
end
--: is_function(Inside.read, { Inside, Number }, { Optional(String), Optional(String) })

function Inside:write(data)
	--: is(data, String)
	local link, over = self.link, self.over
	if self.is_closed or not link then return nil, "closed" end
	if over then return nil, over end
	if link:waiting() > MOST_WAITING then return 0, nil end
	local n = self.library.tls_write(self.session, self.memory.view(data))
	if not n then return nil, why(self) end
	pump(self)
	if n > 0 and n < #data then self.has_more = true end
	return n, nil
end
--: is_function(Inside.write, { Inside, String }, { Optional(Number), Optional(String) })

function Inside:watch(on_ready, _)
	--: is(on_ready, Optional(Function({}, {})))
	--: is(_, Optional(String))
	self.on_ready = on_ready
	if on_ready then tell(self) end
end
--: is_function(Inside.watch, { Inside, Optional(Function({}, {})), Optional(String) }, {})

function Inside:close()
	if self.is_closed then return end
	self.library.tls_end(self.session)
	pump(self)
	self.is_closed = true
	local link = self.link
	if link then
		-- As much as goes at once: nobody waits for a goodbye.
		link:close()
	end
	self.library.tls_close(self.session)
end
--: extends(Inside, streams.Stream)

function M.upgrade(tools, trust, stream, host, done)
	--: is(tools, Tools)
	--: is(trust, Trust)
	--: is(stream, streams.Stream)
	--: is(host, String)
	--: is(done, streams.Opened)
	local library = trust.library
	local session = library.tls_open(trust.certificates, host)
	if not session then
		stream:close()
		tools.wake(function() done(nil, "'" .. host .. "' is no name") end, tools.now_ms())
		return function() end
	end
	local self = setmetatable({ tools = tools, library = library, memory = trust.memory, session = session, room = trust.memory.Bytes(ROOM), link = nil, on_ready = nil,
		over = nil, is_closed = false, is_told = false, has_more = false }, Inside)
	--: is(self.link, Optional(streams.Link)); is(self.on_ready, Optional(Function({}, {}))); is(self.over, Optional(String))
	local is_done = false
	local function check()
		if is_done then return end
		if library.tls_is_ready(session) == 1 then
			is_done = true
			return done(self, nil)
		end
		local result, _ = library.tls_read(session, self.room)
		local over = self.over
		if not result or over then
			is_done = true
			local reason = not result and host .. " doesn't prove to be itself, or can't talk with us: " .. why(self) or over == "closed" and CUT or over
			self:close()
			done(nil, reason)
		end
	end
	self.link = streams.link(stream, {
		got = function(data)
			--: is(data, String)
			library.tls_came(session, trust.memory.view(data))
			pump(self)
			check()
			if not self.is_closed then tell(self) end
		end,
		ended = function(reason)
			--: is(reason, String)
			self.over = reason
			check()
			if not self.is_closed then tell(self) end
		end,
		sent = function()
			local link = self.link
			if link and not self.is_closed and link:waiting() < MOST_WAITING then tell(self) end
		end,
	})
	pump(self)
	return function()
		if is_done then return end
		is_done = true
		self:close()
	end
end
--: is_function(M.upgrade, { Tools, Trust, streams.Stream, String, streams.Opened }, { Function({}, {}) })

function M.over(tools, trust, reach, host)
	--: is(tools, Tools)
	--: is(trust, Trust)
	--: is(reach, streams.Reach)
	--: is(host, String)
	return { name = reach.name, open = function(done)
		--: is(done, streams.Opened)
		local stop = function() end
		stop = reach.open(function(stream, reason)
			if stream then stop = M.upgrade(tools, trust, stream, host, done) else done(nil, reason) end
		end)
		return function() stop() end
	end }
end
--: is_function(M.over, { Tools, Trust, streams.Reach, String }, { streams.Reach })

return M
