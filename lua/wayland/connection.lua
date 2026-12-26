-- A connection to a Wayland compositor: objects, requests and events, and
-- the globals of its registry.
--
--   connection(socket, close_fd) -> conn
--     socket: a connected linux.sockets socket; close_fd(fd)
--   conn:await(): waits until the globals are known. Nothing else can be used
--     before. To do it without blocking, dispatch until conn.is_ready
--   conn:stay(is_wanted): instead of close, for a connection that still has to answer the compositor: it goes on without a window, and closes once
--     is_wanted() is false. conn:serve(): handles what has arrived for such a one, to be called when its socket is readable; nothing for others
--   conn.dead: why the connection ended, or nil while it works.
local libc = require("c.libc")
local sockets = require("linux.sockets")
local wire = require("wayland.wire")

local u32, read_u32, read_string = wire.u32, wire.read_u32, wire.read_string

--: local Descriptor = libc.Descriptor

local Connection = {}
Connection.__index = Connection

-- The ids of the objects there are from the start.
local DISPLAY, REGISTRY = 1, 2

-- A new object of this side. handler(opcode, payload, fd) gets its events.
-- fd_events: the set of opcodes of its events that carry a file descriptor,
-- which is the handler's to close; none when nil.
--
-- An id, with its fd_events, stays taken until the compositor confirms it
-- is gone (wl_display.delete_id), so a descriptor sent to an object already
-- destroyed on this side is still taken off the queue. Then it is used
-- again: libwayland's server refuses ids past 15.7 million. It also wants
-- the new ids in order, so the request that makes an object is sent before
-- the next new_id.
function Connection:new_id(handler, fd_events)
	--: is(handler, Optional(Function({ Number, String, Optional(Descriptor) }, {})))
	--: is(fd_events, Optional(Map(Number, Boolean)))
	local id = table.remove(self.free_ids)
	if not id then
		self.last_id = self.last_id + 1
		id = self.last_id
	end
	self.handlers[id], self.fd_events[id] = handler, fd_events
	return id
end

-- Sets the handler of an object made by an event (a new_id argument), or of
-- one whose handler needs its id.
function Connection:adopt(id, handler)
	--: is(handler, Function({ Number, String, Optional(Descriptor) }, {}))
	self.handlers[id] = handler
end

-- Ignores the events of obj from now on.
function Connection:forget(obj)
	self.handlers[obj] = nil
end

-- Destroys obj with its destructor request.
function Connection:destroy(obj, opcode)
	self:send(obj, opcode)
	self:forget(obj)
end

function Connection:send(obj, opcode, payload, fds)
	--: is(payload, Optional(String))
	if self.dead then return end
	payload = payload or ""
	local ok, err = self.socket:send(u32(obj) .. u32((8 + #payload) * 65536 + opcode) .. payload, fds)
	if not ok then
		-- A compositor that ended the connection said why before.
		self.dead = err
		while self:dispatch(0) do end
	end
end

-- Reads and dispatches what arrives within timeout_ms (-1: until something
-- does). Returns whether anything did, and whether descriptors watched by
-- linux.sockets were served meanwhile.
function Connection:dispatch(timeout_ms)
	local got, why = self.socket:recv(65536, timeout_ms)
	if not got then
		self.dead = self.dead or why
		return false, false
	end
	for _, f in ipairs(got.fds) do self.fds[#self.fds + 1] = f end
	self.input = self.input .. got.data
	while #self.input >= 8 do
		local size = math.floor(read_u32(self.input, 4) / 65536)
		if size < 8 or #self.input < size then break end
		local obj, opcode = read_u32(self.input, 0), read_u32(self.input, 4) % 65536
		local payload = self.input:sub(9, size)
		self.input = self.input:sub(size + 1)
		local fd_events = self.fd_events[obj]
		local fd = fd_events and fd_events[opcode] and table.remove(self.fds, 1) or nil
		local handler = self.handlers[obj]
		-- Of a dead connection only why it ended matters.
		if self.dead and obj ~= DISPLAY then handler = nil end
		if handler then
			handler(opcode, payload, fd)
		elseif fd then
			self.close_fd(fd)
		end
	end
	return got.data ~= "", got.served
end

function Connection:await()
	while not self.is_ready and not self.dead do self:dispatch(-1) end
end

-- Waits until the compositor has handled everything sent.
function Connection:roundtrip()
	local done = false
	local callback = self:new_id(function() done = true end)
	self:send(DISPLAY, 0, u32(callback)) -- sync
	while not done and not self.dead do self:dispatch(-1) end
end

-- Calls fn once the compositor has handled everything sent, without waiting for it.
function Connection:after_all(fn)
	--: is(fn, Function({}, {}))
	local callback = self:new_id(function() fn() end)
	self:send(DISPLAY, 0, u32(callback)) -- sync
end

-- Binds a global at version or what it has, whichever is lower; returns the
-- object and its version.
function Connection:bind(global, version, handler)
	--: is(global, wire.Global)
	version = math.min(version, global.version)
	local id = self:new_id(handler)
	self:send(REGISTRY, 0, u32(global.name) .. wire.string(global.interface) .. u32(version) .. u32(id))
	return id, version
end

-- The first global of interface, { name, interface, version }, or nil.
function Connection:global(interface)
	for _, g in ipairs(self.globals) do
		if g.interface == interface then return g end
	end
	return nil
end

-- Calls added(global) for every global of interface, those there are and
-- those that come, and removed(global) when one goes.
function Connection:each_global(interface, added, removed)
	--: is(added, Function({ wire.Global }, {}))
	--: is(removed, Function({ wire.Global }, {}))
	self.watchers[interface] = { added = added, removed = removed }
	for _, g in ipairs({ unpack(self.globals) }) do
		if g.interface == interface then added(g) end
	end
end

function Connection:registry_event(opcode, payload)
	local name = read_u32(payload, 0)
	if opcode == 0 then
		local interface, o = read_string(payload, 4)
		local g = { name = name, interface = interface, version = read_u32(payload, o) }
		--: is(g, wire.Global)
		self.globals[#self.globals + 1] = g
		local watcher = self.watchers[interface]
		if watcher then watcher.added(g) end
	elseif opcode == 1 then
		for i, g in ipairs(self.globals) do
			if g.name == name then
				table.remove(self.globals, i)
				local watcher = self.watchers[g.interface]
				if watcher then watcher.removed(g) end
				break
			end
		end
	end
end

function Connection:display_event(opcode, payload)
	if opcode == 0 then
		self.dead = "Wayland error " .. read_u32(payload, 4) .. ": " .. (read_string(payload, 8))
	elseif opcode == 1 then -- delete_id
		local id = read_u32(payload, 0)
		self.handlers[id], self.fd_events[id] = nil, nil
		self.free_ids[#self.free_ids + 1] = id
	end
end

function Connection:stay(is_wanted)
	--: is(is_wanted, Function({}, { Boolean }))
	self.is_wanted = is_wanted
end

function Connection:serve()
	local is_wanted = self.is_wanted
	--: is(is_wanted, Optional(Function({}, { Boolean })))
	if not is_wanted then return end
	self:dispatch(0)
	if self.dead or not is_wanted() then
		self.is_wanted = nil
		self:close()
	end
end

function Connection:close()
	for _, fd in ipairs(self.fds) do self.close_fd(fd) end
	self.fds = {}
	self.socket:close()
	self.dead = self.dead or "closed"
end

return function(socket, close_fd)
	--: is(socket, sockets.Socket)
	--: is(close_fd, Function({ Descriptor }, {}))
	local self = setmetatable({ socket = socket, close_fd = close_fd, dead = nil, input = "", fds = {}, last_id = REGISTRY,
		is_ready = false, free_ids = {}, handlers = {}, fd_events = {}, globals = {}, watchers = {}, is_wanted = nil }, Connection)
	--: is(self.is_wanted, Optional(Function({}, { Boolean })))
	self.handlers[DISPLAY] = function(opcode, payload) self:display_event(opcode, payload) end
	self.handlers[REGISTRY] = function(opcode, payload) self:registry_event(opcode, payload) end
	self:send(DISPLAY, 1, u32(REGISTRY)) -- get_registry
	self:after_all(function() self.is_ready = true end)
	return self
end
