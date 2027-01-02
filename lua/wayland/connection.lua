-- A client connection to a Wayland compositor: objects, requests, events and the globals of the registry.
local libc = require("c.libc")
local socket_event_loops = require("linux.socket_event_loop")
local wire = require("wayland.wire_format")

local u32, read_u32, read_string = wire.u32, wire.read_u32, wire.read_string

--: local Descriptor = libc.Descriptor
-- Receives the opcode, the payload and the file descriptor of an event.
--: EventHandler = Function({ Number, String, Optional(Descriptor) }, {})

-- disconnect_reason: Set when the connection has ended.
-- owns_clipboard: Whether it stays open because the clipboard still has what was copied in its window. The program can't exit until then.
local Connection = {}
Connection.__index = Connection

-- The objects that exist from the start.
local DISPLAY_ID, REGISTRY_ID = 1, 2

-- Returns the id for a new object.
-- descriptor_events: The opcodes of events that carry a file descriptor, which the handler has to close.
--
-- An id and its descriptor_events stay reserved until the compositor confirms that the object is gone (wl_display.delete_id), so that
-- descriptors for a destroyed object are still removed from the queue. After that, the id is reused, because libwayland's server refuses
-- ids above 15.7 million. The server also requires new ids in order: send the request that creates an object before you call new_id again.
function Connection:new_id(handler, descriptor_events)
	--: is(handler, Optional(EventHandler)); is(descriptor_events, Optional(Map(Number, Boolean)))
	--: returns(Number)
	local id = table.remove(self.free_ids)
	if not id then
		self.last_id = self.last_id + 1
		id = self.last_id
	end
	self.handlers[id], self.descriptor_events[id] = handler, descriptor_events
	return id
end

-- Sets the handler of an object that an event created (a new_id argument), or whose handler needs its id.
function Connection:set_event_handler(object_id, handler)
	--: is(object_id, Number); is(handler, EventHandler)
	--: returns()
	self.handlers[object_id] = handler
end

function Connection:remove_event_handler(object_id)
	--: is(object_id, Number)
	--: returns()
	self.handlers[object_id] = nil
end

-- Destroys an object with its destructor request, which must not have arguments.
function Connection:destroy(object_id, opcode)
	--: is(object_id, Number); is(opcode, Number)
	--: returns()
	self:send(object_id, opcode)
	self:remove_event_handler(object_id)
end

-- Sends a request. Does nothing if the connection has ended.
function Connection:send(object_id, opcode, payload, descriptors)
	--: is(object_id, Number); is(opcode, Number); is(payload, Optional(String)); is(descriptors, Optional(List(Descriptor)))
	--: returns()
	if self.disconnect_reason then return end
	payload = payload or ""
	local ok, error_message = self.socket:send(u32(object_id) .. u32((8 + #payload) * 65536 + opcode) .. payload, descriptors)
	if not ok then
		-- If the compositor ended the connection, it sent the reason before.
		self.disconnect_reason = error_message
		while self:dispatch_events(0) do end
	end
end

-- Calls the handlers of the events that arrive within timeout_ms. -1: Waits until something arrives.
-- Returns whether anything arrived, and whether linux.socket_event_loop served other descriptors meanwhile.
function Connection:dispatch_events(timeout_ms)
	--: is(timeout_ms, Number)
	--: returns(Boolean, Boolean)
	local received, error_message = self.socket:receive(65536, timeout_ms)
	if not received then
		self.disconnect_reason = self.disconnect_reason or error_message
		return false, false
	end
	for _, descriptor in ipairs(received.received_descriptors) do self.received_descriptors[#self.received_descriptors + 1] = descriptor end
	self.input = self.input .. received.data
	while #self.input >= 8 do
		local size = math.floor(read_u32(self.input, 4) / 65536)
		if size < 8 or #self.input < size then break end
		local object_id, opcode = read_u32(self.input, 0), read_u32(self.input, 4) % 65536
		local payload = self.input:sub(9, size)
		self.input = self.input:sub(size + 1)
		local descriptor_events = self.descriptor_events[object_id]
		local descriptor = descriptor_events and descriptor_events[opcode] and table.remove(self.received_descriptors, 1) or nil
		local handler = self.handlers[object_id]
		-- For a closed connection, only the reason is relevant.
		if self.disconnect_reason and object_id ~= DISPLAY_ID then handler = nil end
		if handler then
			handler(opcode, payload, descriptor)
		elseif descriptor then
			self.close_descriptor(descriptor)
		end
	end
	return received.data ~= "", received.has_served_others
end

-- Waits until the globals are known. Nothing else can be used before. To do this without blocking, call dispatch_events until is_ready.
function Connection:wait_until_ready()
	--: returns()
	while not self.is_ready and not self.disconnect_reason do self:dispatch_events(-1) end
end

-- Waits until the compositor has processed everything that was sent.
function Connection:roundtrip()
	--: returns()
	local is_processed = false
	local callback_id = self:new_id(function() is_processed = true end)
	self:send(DISPLAY_ID, 0, u32(callback_id)) -- sync
	while not is_processed and not self.disconnect_reason do self:dispatch_events(-1) end
end

-- Calls on_processed when the compositor has processed everything that was sent.
function Connection:call_after_sync(on_processed)
	--: is(on_processed, Function({}, {}))
	--: returns()
	local callback_id = self:new_id(function() on_processed() end)
	self:send(DISPLAY_ID, 0, u32(callback_id)) -- sync
end

-- Binds a global. Returns the object's id and its version: max_version, or the compositor's if that is lower.
function Connection:bind(global, max_version, handler)
	--: is(global, wire.Global); is(max_version, Number); is(handler, Optional(EventHandler))
	--: returns(Number, Number)
	local version = math.min(max_version, global.version)
	local id = self:new_id(handler)
	self:send(REGISTRY_ID, 0, u32(global.name) .. wire.string(global.interface) .. u32(version) .. u32(id))
	return id, version
end

-- Returns the first global of an interface.
function Connection:find_global(interface)
	--: is(interface, String)
	--: returns(Optional(wire.Global))
	for _, global in ipairs(self.globals) do
		if global.interface == interface then return global end
	end
	return nil
end

-- Calls on_added for every existing and future global of an interface, and on_removed when one is removed. An interface has one watcher.
function Connection:watch_globals(interface, on_added, on_removed)
	--: is(interface, String); is(on_added, Function({ wire.Global }, {})); is(on_removed, Function({ wire.Global }, {}))
	--: returns()
	self.watchers[interface] = { on_added = on_added, on_removed = on_removed }
	for _, global in ipairs({ unpack(self.globals) }) do
		if global.interface == interface then on_added(global) end
	end
end

function Connection:handle_registry_event(opcode, payload)
	--: is(opcode, Number); is(payload, String)
	--: returns()
	local name = read_u32(payload, 0)
	if opcode == 0 then -- global
		local interface, version_offset = read_string(payload, 4)
		local global = { name = name, interface = interface, version = read_u32(payload, version_offset) }
		--: is(global, wire.Global)
		self.globals[#self.globals + 1] = global
		local watcher = self.watchers[interface]
		if watcher then watcher.on_added(global) end
	elseif opcode == 1 then -- global_remove
		for i, global in ipairs(self.globals) do
			if global.name == name then
				table.remove(self.globals, i)
				local watcher = self.watchers[global.interface]
				if watcher then watcher.on_removed(global) end
				break
			end
		end
	end
end

function Connection:handle_display_event(opcode, payload)
	--: is(opcode, Number); is(payload, String)
	--: returns()
	if opcode == 0 then -- error
		self.disconnect_reason = "Wayland error " .. read_u32(payload, 4) .. ": " .. (read_string(payload, 8))
	elseif opcode == 1 then -- delete_id
		local id = read_u32(payload, 0)
		self.handlers[id], self.descriptor_events[id] = nil, nil
		self.free_ids[#self.free_ids + 1] = id
	end
end

-- Call this instead of close if the connection still has to answer the compositor, such as for the clipboard. It closes when is_needed()
-- returns false.
function Connection:keep_open_while(is_needed)
	--: is(is_needed, Function({}, { Boolean }))
	--: returns()
	self.should_stay_connected = is_needed
end

-- Handles the events that have arrived if keep_open_while was called. Call this when the socket is readable.
function Connection:dispatch_while_kept_open()
	--: returns()
	local is_needed = self.should_stay_connected
	if not is_needed then return end
	self:dispatch_events(0)
	if self.disconnect_reason or not is_needed() then
		self.should_stay_connected = nil
		self:close()
	end
end

function Connection:close()
	--: returns()
	for _, descriptor in ipairs(self.received_descriptors) do self.close_descriptor(descriptor) end
	self.received_descriptors = {}
	self.socket:close()
	self.disconnect_reason = self.disconnect_reason or "closed"
	-- The handlers reference the window, which would otherwise live as long as the connection.
	self.handlers, self.watchers = {}, {}
end

-- socket: Connected to the compositor.
return function(socket, close_descriptor)
	--: is(socket, socket_event_loops.Socket); is(close_descriptor, Function({ Descriptor }, {}))
	--: returns(Connection)
	local self = setmetatable({ socket = socket, close_descriptor = close_descriptor, disconnect_reason = nil, input = "",
		received_descriptors = {}, last_id = REGISTRY_ID, is_ready = false, free_ids = {}, handlers = {}, descriptor_events = {}, globals = {},
		watchers = {}, should_stay_connected = nil, owns_clipboard = false }, Connection)
	--: is(self.should_stay_connected, Optional(Function({}, { Boolean })))
	self.handlers[DISPLAY_ID] = function(opcode, payload)
		--: is(opcode, Number); is(payload, String)
		--: returns()
		self:handle_display_event(opcode, payload)
	end
	self.handlers[REGISTRY_ID] = function(opcode, payload)
		--: is(opcode, Number); is(payload, String)
		--: returns()
		self:handle_registry_event(opcode, payload)
	end
	self:send(DISPLAY_ID, 1, u32(REGISTRY_ID)) -- get_registry
	self:call_after_sync(function() self.is_ready = true end)
	return self
end
