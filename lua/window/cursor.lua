-- The pointer's shape over the window: the compositor's own images
-- (cursor-shape-v1) where it has the protocol, else the cursor theme's on a
-- surface of ours.
--
--   cursor(conn, opts) -> cursor; conn: window.connection; opts:
--     compositor, compositor_version, shm: the bound globals
--     image(shape, scale) -> an image of window.cursor_theme, or nil
--     shared_memory(size), copy(dst, src, bytes): as window.buffers takes them
local wire = require("window.wire")

local u32 = wire.u32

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

-- The window has the wl_pointer pointer from now on, or none (nil).
function Cursor:set_pointer(pointer)
	if self.shape_device then
		self.conn:destroy(self.shape_device, 0)
		self.shape_device = nil
	end
	self.pointer, self.serial = pointer, nil
	if pointer and self.manager then
		self.shape_device = self.conn:new_id()
		self.conn:send(self.manager, 1, u32(self.shape_device) .. u32(pointer)) -- get_pointer
	end
end

-- The pointer entered the window; serial: the event's.
function Cursor:entered(serial)
	self.serial = serial
	self:apply()
end

-- scale: device pixels per logical pixel. A buffer's scale is an integer,
-- so the image is made for the next one up.
function Cursor:set_scale(scale)
	self.scale = math.ceil(scale)
	self:apply()
end

function Cursor:set(shape)
	if shape == self.shape and not self.hidden then return end
	self.shape, self.hidden = shape, false
	self:apply()
end

function Cursor:hide()
	if self.hidden then return end
	self.hidden = true
	self:apply()
end

-- The theme's image for shape in a buffer: { buffer, scale (the buffer's),
-- xhot, yhot (logical) }, or false.
function Cursor:themed(shape)
	local conn, scale = self.conn, self.scale
	local key = shape .. "@" .. scale
	if self.images[key] ~= nil then return self.images[key] end
	self.images[key] = false
	local image = self.opts.image(shape, scale)
	local memory = image and self.opts.shared_memory(#image.pixels)
	if not memory then return false end
	self.opts.copy(memory.px, image.pixels, #image.pixels)
	local pool, buffer = conn:new_id(), conn:new_id()
	conn:send(self.opts.shm, 0, u32(pool) .. u32(#image.pixels), { memory.fd }) -- create_pool
	conn:send(pool, 0, u32(buffer) .. u32(0) .. u32(image.width) .. u32(image.height) .. u32(image.width * 4)
		.. u32(0)) -- create_buffer ARGB8888
	conn:destroy(pool, 1)
	memory.free()
	-- A buffer's size must be a multiple of its scale; an image whose isn't
	-- shows at scale 1, larger than the theme's size.
	local fits = image.width % scale == 0 and image.height % scale == 0
	local bs = fits and scale or 1
	self.images[key] = { buffer = buffer, scale = bs, xhot = math.floor(image.xhot / bs),
		yhot = math.floor(image.yhot / bs) }
	return self.images[key]
end

function Cursor:apply()
	if not (self.pointer and self.serial) then return end
	local conn = self.conn
	if self.hidden then
		conn:send(self.pointer, 0, u32(self.serial) .. u32(0) .. u32(0) .. u32(0)) -- set_cursor without a surface
	elseif self.shape_device then
		conn:send(self.shape_device, 1, u32(self.serial) .. u32(SHAPES[self.shape] or SHAPES.default)) -- set_shape
	else
		local c = self:themed(self.shape)
		if not c then return end
		if not self.surface then
			self.surface = conn:new_id()
			conn:send(self.opts.compositor, 0, u32(self.surface)) -- create_surface
		end
		local surface = self.surface
		conn:send(surface, 1, u32(c.buffer) .. u32(0) .. u32(0)) -- attach
		if self.opts.compositor_version >= 3 then conn:send(surface, 8, u32(c.scale)) end -- set_buffer_scale
		conn:send(surface, 2, u32(0) .. u32(0) .. u32(0x7fffffff) .. u32(0x7fffffff)) -- damage
		conn:send(surface, 6) -- commit
		conn:send(self.pointer, 0, u32(self.serial) .. u32(surface) .. u32(c.xhot) .. u32(c.yhot)) -- set_cursor
	end
end

return function(conn, opts)
	local self = setmetatable({ conn = conn, opts = opts, shape = "default", hidden = false, scale = 1, images = {} },
		Cursor)
	local manager = conn:global("wp_cursor_shape_manager_v1")
	if manager then self.manager = conn:bind(manager, 1) end
	return self
end
