-- The pointer's shape over the window: the compositor's images if it supports
-- cursor-shape-v1, otherwise those of the cursor theme on our own surface.
--
--   cursor(conn, opts) -> cursor; conn: wayland.connection; opts:
--     compositor, compositor_version, shm: the bound globals
--     image(shape, scale) -> an image of wayland.cursor_theme, or nil
--     memory: bind.memory; shared_memory(size): as wayland.buffers takes it
local cursor_theme = require("wayland.cursor_theme")
local descriptors = require("linux.descriptors")
local libc = require("c.libc")
local memory = require("bind.memory")
local wire = require("wayland.wire_format")

local u32 = wire.u32

--: Connection = { new_id = Method({ Optional(Function({ Number, String }, {})), Optional(Map(Number, Boolean)) }, { Number }), send = Method({ Number, Number, Optional(String), Optional(List(libc.Descriptor)) }, {}), destroy = Method({ Number, Number }, {}), global = Method({ String }, { Optional(wire.Global) }), bind = Method({ wire.Global, Number, Optional(Function({ Number, String }, {})) }, { Number, Number }) }
--: local Image = cursor_theme.Image
--: Options = { compositor = Number, compositor_version = Number, shm = Number, image = Function({ String, Number }, { Optional(Image) }), memory = memory.Memory, shared_memory = Function({ Number }, { Optional(descriptors.SharedMemory), Optional(String) }) }

local Cursor = {}
Cursor.__index = Cursor

-- wp_cursor_shape_device_v1's shapes (cursor-shape-v1.xml, version 1).
local SHAPES = {
	default = 1, context_menu = 2, help = 3, pointer = 4, progress = 5, wait = 6, cell = 7, crosshair = 8, text = 9,
	vertical_text = 10, alias = 11, copy = 12, move = 13, no_drop = 14, not_allowed = 15, grab = 16, grabbing = 17,
	e_resize = 18, n_resize = 19, ne_resize = 20, nw_resize = 21, s_resize = 22, se_resize = 23, sw_resize = 24,
	w_resize = 25, ew_resize = 26, ns_resize = 27, nesw_resize = 28, nwse_resize = 29, col_resize = 30, row_resize = 31,
	all_scroll = 32, zoom_in = 33, zoom_out = 34,
}

-- Sets the window's wl_pointer, or nil for none.
function Cursor:set_pointer(pointer)
	local conn, manager = self.conn, self.manager
	if self.shape_device then
		conn:destroy(self.shape_device, 0)
		self.shape_device = nil
	end
	self.pointer, self.serial = pointer, nil
	if pointer and manager then
		local device = conn:new_id()
		conn:send(manager, 1, u32(device) .. u32(pointer)) -- get_pointer
		self.shape_device = device
	end
end

-- The pointer entered the window; serial: from the event.
function Cursor:entered(serial)
	self.serial = serial
	self:apply()
end

-- scale: device pixels per logical pixel. The scale of a buffer is an integer,
-- so the image is loaded for the next higher one.
function Cursor:set_scale(scale)
	self.scale = math.ceil(scale)
	self:apply()
end

function Cursor:set(shape)
	--: is(shape, String)
	--: returns()
	if shape == self.shape and not self.hidden then return end
	self.shape, self.hidden = shape, false
	self:apply()
end

function Cursor:hide()
	if self.hidden then return end
	self.hidden = true
	self:apply()
end

-- A buffer with the theme's image for shape: { buffer, scale (of the buffer),
-- xhot, yhot (logical) }, or false.
function Cursor:themed(shape)
	local conn, scale = self.conn, self.scale
	local key = shape .. "@" .. scale
	if self.images[key] ~= nil then return self.images[key] end
	self.images[key] = false
	local image = self.opts.image(shape, scale)
	if not image then return false end
	local shared = self.opts.shared_memory(#image.pixels)
	if not shared then return false end
	if not shared:write(0, self.opts.memory.view(image.pixels), 0, #image.pixels) then
		shared:free()
		return false
	end
	local pool, buffer = conn:new_id(), conn:new_id()
	conn:send(self.opts.shm, 0, u32(pool) .. u32(#image.pixels), { shared.fd }) -- create_pool
	conn:send(pool, 0, u32(buffer) .. u32(0) .. u32(image.width) .. u32(image.height) .. u32(image.width * 4)
		.. u32(0)) -- create_buffer ARGB8888
	conn:destroy(pool, 1)
	shared:free()
	-- The size of a buffer has to be a multiple of its scale. Other images are
	-- shown at scale 1, larger than the theme's size.
	local fits = image.width % scale == 0 and image.height % scale == 0
	local bs = fits and scale or 1
	self.images[key] = { buffer = buffer, scale = bs, xhot = math.floor(image.xhot / bs),
		yhot = math.floor(image.yhot / bs) }
	return self.images[key]
end

function Cursor:apply()
	local conn, pointer, serial = self.conn, self.pointer, self.serial
	if not (pointer and serial) then return end
	if self.hidden then
		conn:send(pointer, 0, u32(serial) .. u32(0) .. u32(0) .. u32(0)) -- set_cursor without a surface
	elseif self.shape_device then
		conn:send(self.shape_device, 1, u32(serial) .. u32(SHAPES[self.shape] or SHAPES.default)) -- set_shape
	else
		local c = self:themed(self.shape)
		if not c then return end
		local surface = self.surface
		if not surface then
			surface = conn:new_id()
			conn:send(self.opts.compositor, 0, u32(surface)) -- create_surface
			self.surface = surface
		end
		conn:send(surface, 1, u32(c.buffer) .. u32(0) .. u32(0)) -- attach
		if self.opts.compositor_version >= 3 then conn:send(surface, 8, u32(c.scale)) end -- set_buffer_scale
		conn:send(surface, 2, u32(0) .. u32(0) .. u32(0x7fffffff) .. u32(0x7fffffff)) -- damage
		conn:send(surface, 6) -- commit
		conn:send(pointer, 0, u32(serial) .. u32(surface) .. u32(c.xhot) .. u32(c.yhot)) -- set_cursor
	end
end

return function(conn, opts)
	--: is(conn, Connection)
	--: is(opts, Options)
	local global = conn:global("wp_cursor_shape_manager_v1")
	return setmetatable({ conn = conn, opts = opts, manager = global and (conn:bind(global, 1)), pointer = nil, serial = nil,
		shape_device = nil, surface = nil, shape = "default", hidden = false, scale = 1, images = {} }, Cursor)
end
