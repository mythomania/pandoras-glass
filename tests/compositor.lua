-- A Wayland compositor for the tests of window.window, which tests/run.lua
-- hands them as support.compositor: it answers a socket object of
-- linux.sockets' shape within the process, on a clock of its own, and is as
-- strict about object ids as libwayland's server.
--
--   compositor.new(opts) -> comp; opts: { globals = { [interface] = version },
--     states (a list of xdg_toplevel states), width, height (0: the client's
--     choice), decoration (its mode, 1 client side, 2 server side) }
--   comp:open(opts) -> window: a window.window on it; opts: { width, height,
--     and any of the window's read_keymap, cursor_image and input_method }
--   comp.requests: { { interface, id, opcode, payload } }, all it got
--   comp:find(interface, opcode) -> the last such request, or nil
--   comp:id(interface) -> the newest object of interface; comp.surface: the
--     window's wl_surface
--   comp:event(id, opcode, payload, fds)
--   comp:frame(): answers the frame callbacks of what was committed
--   comp:release(): lets go of all the buffers it holds but the last
--   comp:shown() -> the pixels of the buffer committed last, bind.memory's
--   comp.now: the clock (ms), moved on by waits that time out
--   comp.waiting: called when the window waits with nothing to read; it may
--     return true to have served another connection meanwhile
local window = require("window.window")
local wire = require("window.wire")
local support = ...

local u32, read_u32, read_string = wire.u32, wire.read_u32, wire.read_string

local M = {}
local Compositor = {}
Compositor.__index = Compositor

-- The objects a request makes: [interface][opcode] = { interface made, the
-- byte offset of its id }.
local MAKES = {
	wl_display = { [0] = { "wl_callback", 0 }, { "wl_registry", 0 } },
	wl_compositor = { [0] = { "wl_surface", 0 } },
	wl_shm = { [0] = { "wl_shm_pool", 0 } },
	wl_shm_pool = { [0] = { "wl_buffer", 0 } },
	wl_surface = { [3] = { "wl_callback", 0 } },
	wl_seat = { [0] = { "wl_pointer", 0 }, { "wl_keyboard", 0 } },
	xdg_wm_base = { [2] = { "xdg_surface", 0 } },
	xdg_surface = { { "xdg_toplevel", 0 } },
	zxdg_decoration_manager_v1 = { { "zxdg_toplevel_decoration_v1", 0 } },
	wp_fractional_scale_manager_v1 = { { "wp_fractional_scale_v1", 0 } },
	wp_viewporter = { { "wp_viewport", 0 } },
	wl_data_device_manager = { [0] = { "wl_data_source", 0 }, { "wl_data_device", 0 } },
	zwp_text_input_manager_v3 = { { "zwp_text_input_v3", 0 } },
}
local DESTROYS = {
	wl_shm_pool = 1, wl_buffer = 0, wl_pointer = 1, wl_keyboard = 0, wl_output = 0, wl_data_source = 1, wl_data_offer = 2,
	wl_surface = 0,
}

local GLOBALS = { wl_compositor = 6, wl_shm = 1, xdg_wm_base = 2 }

function M.new(opts)
	local self = setmetatable({ opts = opts or {}, requests = {}, objects = { "wl_display" }, last_id = 1, freed = {},
		out = {}, input = "", now = 0, held = {}, fds = {}, pixels = {}, callbacks = {}, globals = {}, names = 0 }, Compositor)
	for interface, version in pairs(self.opts.globals or {}) do self:add_global(interface, version) end
	for interface, version in pairs(GLOBALS) do
		if not (self.opts.globals or {})[interface] then self:add_global(interface, version) end
	end
	return self
end

function Compositor:event(id, opcode, payload, fds)
	payload = payload or ""
	self.out[#self.out + 1] = { u32(id) .. u32((8 + #payload) * 65536 + opcode) .. payload, fds or {} }
end

local function announce(self, g)
	self:event(self.registry, 0, u32(g.name) .. wire.string(g.interface) .. u32(g.version))
end

function Compositor:add_global(interface, version)
	self.names = self.names + 1
	local g = { name = self.names, interface = interface, version = version }
	self.globals[#self.globals + 1] = g
	if self.registry then announce(self, g) end
	return g.name
end

function Compositor:remove_global(name) self:event(self.registry, 1, u32(name)) end

function Compositor:make(id, interface)
	if self.freed[id] then
		self.freed[id] = nil
	else
		self.last_id = self.last_id + 1
		assert(id == self.last_id, "object id " .. id .. ", not " .. self.last_id .. ", for a " .. interface)
	end
	self.objects[id] = interface
	if interface == "wl_surface" then self.surface = self.surface or id end
end

function Compositor:destroy(id)
	self.objects[id] = nil
	self.freed[id] = true
	for i = #self.held, 1, -1 do
		if self.held[i] == id then table.remove(self.held, i) end
	end
	self:event(1, 1, u32(id)) -- delete_id
end

function Compositor:configure(w, h, states)
	local s = {}
	for i, v in ipairs(states or self.opts.states or {}) do s[i] = u32(v) end
	s = table.concat(s)
	self:event(self:id("xdg_toplevel"), 0, u32(w) .. u32(h) .. u32(#s) .. s)
	self:event(self:id("xdg_surface"), 0, u32(1))
end

function Compositor:request(id, opcode, payload)
	local interface = assert(self.objects[id], "a request on no object " .. id)
	self.requests[#self.requests + 1] = { interface = interface, id = id, opcode = opcode, payload = payload }
	local makes = (MAKES[interface] or {})[opcode]
	if makes then
		local made = read_u32(payload, makes[2])
		self:make(made, makes[1])
		-- A pool's descriptor is its memory here, and a buffer has the pool's.
		if interface == "wl_shm" then self.pixels[made] = table.remove(self.fds, 1) end
		if interface == "wl_shm_pool" then self.pixels[made] = self.pixels[id] end
	end
	if interface == "wl_display" and opcode == 0 then
		local callback = read_u32(payload, 0)
		self:event(callback, 0, u32(0))
		self:destroy(callback)
	elseif interface == "wl_display" then
		self.registry = read_u32(payload, 0)
		for _, g in ipairs(self.globals) do announce(self, g) end
	elseif interface == "wl_registry" then
		local bound, o = read_string(payload, 4)
		self:make(read_u32(payload, o + 4), bound)
	elseif interface == "zxdg_toplevel_decoration_v1" and opcode == 1 then
		self:event(id, 0, u32(self.opts.decoration or 2))
	elseif id == self.surface then
		if opcode == 1 then
			self.attached = read_u32(payload, 0)
		elseif opcode == 3 then
			self.callbacks[#self.callbacks + 1] = read_u32(payload, 0)
		elseif opcode == 6 then
			if not self.configured then
				self.configured = true
				self:configure(self.opts.width or 0, self.opts.height or 0)
			elseif self.attached then
				self.held[#self.held + 1] = self.attached
				self.attached = nil
			end
		end
	end
	if DESTROYS[interface] == opcode then self:destroy(id) end
end

function Compositor:frame()
	for _, id in ipairs(self.callbacks) do
		self:event(id, 0, u32(0))
		self:destroy(id)
	end
	self.callbacks = {}
end

function Compositor:release()
	while #self.held > 1 do
		self:event(table.remove(self.held, 1), 0)
	end
end

function Compositor:shown() return self.pixels[self.held[#self.held]] end

function Compositor:find(interface, opcode)
	for i = #self.requests, 1, -1 do
		local r = self.requests[i]
		if r.interface == interface and r.opcode == opcode then return r end
	end
end

function Compositor:id(interface)
	local found
	for id, i in pairs(self.objects) do
		if i == interface and (not found or id > found) then found = id end
	end
	return assert(found, "no " .. interface)
end

local function socket(self)
	return {
		fd = -1,
		send = function(_, data, fds)
			self.input = self.input .. data
			for _, fd in ipairs(fds or {}) do self.fds[#self.fds + 1] = fd end
			while #self.input >= 8 do
				local word = read_u32(self.input, 4)
				local size = math.floor(word / 65536)
				if #self.input < size then break end
				local id, payload = read_u32(self.input, 0), self.input:sub(9, size)
				self.input = self.input:sub(size + 1)
				self:request(id, word % 65536, payload)
			end
			return true
		end,
		recv = function(_, _, timeout)
			local served = false
			if #self.out == 0 and timeout ~= 0 then
				served = self.waiting and self.waiting(timeout) or false
				if #self.out == 0 and not served then
					assert(timeout > 0, "the window waits for something that never comes")
					self.now = self.now + timeout
				end
			end
			local e = table.remove(self.out, 1)
			return { data = e and e[1] or "", fds = e and e[2] or {}, served = served }
		end,
		close = function() self.closed = true end,
	}
end

function Compositor:open(opts)
	opts = opts or {}
	return assert(window.open({
		socket = socket(self), memory = support.memory, now_ms = function() return self.now end,
		log = function(message) error(message) end,
		descriptors = {
			shared_memory = function(_, size)
				local pixels = support.memory.UInt32s(size / 4)
				local bytes = pixels:bytes()
				return { fd = pixels, size = size, free = function() end, write = function(_, at, source, from, count)
					bytes:copy(at, source, from, count)
					return true
				end }
			end,
			take = function(fd) return fd end,
			close = function() end,
		},
		read_keymap = opts.read_keymap, cursor_image = opts.cursor_image or function() end, input_method = opts.input_method,
	}, { title = "Test", app_id = "org.example.Test", shm_name = "test", width = opts.width or 100,
		height = opts.height or 80, min_width = 50, min_height = 40 }))
end

-- Draws and presents a frame of win, which must be ready for one.
function M.draw(win)
	assert(win:buffer(), "a frame can be drawn")
	win:present({ { 0, 0, win.w, win.h } })
end

-- The first event of type among events, or nil.
function M.pick(events, type_)
	for _, e in ipairs(events) do
		if e.type == type_ then return e end
	end
end

return M
