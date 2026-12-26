-- A surface of the compositor that shows pictures, the window's or a popup's:
-- its size, its scale and its frames.
--
--   surface(shared, w, h, scale, translucent) -> surface; w, h: logical pixels;
--     scale: until the compositor says one; translucent: what is behind shows
--     where the picture isn't opaque, which it isn't at all at first
--     shared, what all surfaces of a connection have in common: { conn
--       (wayland.connection), compositor, compositor_version, shm (bound globals),
--       fractional, viewporter (theirs, or nil if either is missing), outputs (by
--       id), memory (bind.memory), shared_memory(size) (as wayland.buffers takes it),
--       glyphs (text.glyphs), card (linux.card, or nil), dmabuf (wayland.dmabuf, or nil) }
--   surface.id: its wl_surface; w, h: device pixels; logical_w, logical_h; scale
--   surface.shown_w, shown_h: the logical size of the frame presented last, or
--     nil before the first
--   surface.last_on: the output that it came to last, also if it's gone by now; nil if it never was on one
--   surface:adopt(handler): handler(what) is told "scale", "resize", "frame"
--     when ready() may have become true, and "showing" and "shown" right before
--     and after a new picture is committed; "moved" when it came to a screen or left one, as with a change of workspace
--   surface:resize(w, h), surface:resized(), surface:update_scale()
--   surface:ready(), surface:show(list, changed): as the window's
--   surface:commit(), surface:close()
--   surface:has_more(): whether go_on() has something to do now. It makes, for a few ms, what takes the processor
--     longer, and shows the last list again once all is there
local buffers = require("wayland.buffers")
local cards = require("linux.card")
local connection = require("wayland.connection")
local descriptors = require("linux.descriptors")
local dmabufs = require("wayland.dmabuf")
local images = require("text.glyphs")
local lists = require("draw.list")
local memory = require("bind.memory")
local region = require("draw.region")
local wire = require("wayland.wire")

local floor, ceil, max = math.floor, math.ceil, math.max
local u32, read_u32, read_i32 = wire.u32, wire.read_u32, wire.read_i32

--: extends(connection.Connection, buffers.Connection)

--: Output = { global = wire.Global, id = Number, version = Number, scale = Number, name = Optional(String), extent = Optional({ w = Number, h = Number }) }
--: Shared = { conn = connection.Connection, compositor = Number, compositor_version = Number, shm = Number, fractional = Optional(Number), viewporter = Optional(Number), outputs = Map(Number, Output), memory = memory.Memory, shared_memory = Function({ Number }, { Optional(descriptors.SharedMemory), Optional(String) }), glyphs = images.M, card = Optional(cards.Card), dmabuf = Optional(dmabufs.Dmabuf) }

-- Who hears of its frames. starved: whether ready() was false for want of a
-- buffer.
--: Frames = { handler = Function({ String }, {}), starved = Boolean }

local Surface = {}
Surface.__index = Surface

local function nobody() end
--: is_function(nobody, { String }, {})

function Surface:adopt(handler)
	--: is(handler, Function({ String }, {}))
	self.frames.handler = handler
end

-- Size and scale --------------------------------------------------------------

function Surface:event(opcode, m)
	if opcode == 0 then
		local id = read_u32(m, 0)
		self.entered[id], self.last_on = true, self.shared.outputs[id]
		self.frames.handler("moved")
	elseif opcode == 1 then
		self.entered[read_u32(m, 0)] = nil
		self.frames.handler("moved")
	elseif opcode == 2 then
		self.preferred_scale = read_i32(m, 0)
	end
	self:update_scale()
end

-- The integer scale: the compositor's preference, or before wl_surface
-- version 6 the highest of the outputs the surface is on.
function Surface:update_scale()
	if self.viewport then return end
	local scale = self.preferred_scale
	if not scale then
		scale = 1
		for id, output in pairs(self.shared.outputs) do
			if self.entered[id] then scale = max(scale, output.scale) end
		end
	end
	self:set_scale(scale)
end

function Surface:set_scale(scale)
	if scale == self.scale or scale <= 0 then return end
	self.scale = scale
	self.frames.handler("scale")
	self:resized()
end

function Surface:resize(w, h)
	if w == self.logical_w and h == self.logical_h then return end
	self.logical_w, self.logical_h = w, h
	self:resized()
end

function Surface:resized()
	-- fractional-scale-v1 rounds halves up.
	self.w, self.h = max(1, floor(self.logical_w * self.scale + 0.5)), max(1, floor(self.logical_h * self.scale + 0.5))
	self.frames.handler("resize")
end

-- Frames ------------------------------------------------------------------------

function Surface:ready()
	if self.callback or self.is_drawing or self.shared.conn.dead then return false end
	local available = self.pool:available(self.w, self.h)
	self.frames.starved = not available
	return available
end

function Surface:show(list, changed)
	--: is(list, lists.DisplayList)
	--: is(changed, List(region.Rect))
	if self.shared.conn.dead then return end
	if self.callback or self.is_drawing then error("a frame can only be shown when ready() is true", 0) end
	local w, h, scale = self.logical_w, self.logical_h, self.scale
	self.is_drawing, self.last = true, list
	self.pool:draw(list, changed, self.w, self.h, scale, function(buffer, rects)
		self.is_drawing = false
		self.frames.handler("showing")
		self:present(buffer, rects, w, h, scale)
		self.frames.handler("shown")
	end)
end

-- w, h, scale: of the surface when it was drawn.
function Surface:present(buffer, rects, w, h, scale)
	--: is(rects, List(region.Rect))
	local conn, id, version = self.shared.conn, self.id, self.shared.compositor_version
	local viewport = self.viewport
	if viewport then
		if self.shown_w ~= w or self.shown_h ~= h then
			conn:send(viewport, 2, u32(w) .. u32(h)) -- set_destination
		end
	elseif version >= 3 and self.buffer_scale ~= scale then
		conn:send(id, 8, u32(scale)) -- set_buffer_scale
		self.buffer_scale = scale
	end
	self.shown_w, self.shown_h = w, h
	conn:send(id, 1, u32(buffer) .. u32(0) .. u32(0)) -- attach
	for _, r in ipairs(rects) do
		if version >= 4 then
			conn:send(id, 9, u32(r[1]) .. u32(r[2]) .. u32(r[3] - r[1]) .. u32(r[4] - r[2])) -- damage_buffer
		else
			local x0, y0 = floor(r[1] / scale), floor(r[2] / scale)
			conn:send(id, 2, u32(x0) .. u32(y0) .. u32(ceil(r[3] / scale) - x0) .. u32(ceil(r[4] / scale) - y0)) -- damage
		end
	end
	local callback = conn:new_id()
	conn:adopt(callback, function()
		conn:forget(callback)
		self.callback = nil
		self.frames.handler("frame")
	end)
	conn:send(id, 3, u32(callback)) -- frame
	self.callback = callback
	self:commit()
end

function Surface:has_more()
	return self.pool:has_later() or self.last ~= nil and self.pool:is_made() and self:ready()
end
function Surface:go_on(now_ms)
	--: is(now_ms, Function({}, { Number }))
	self.pool:go_on(now_ms)
	local last = self.last
	if last and self.pool:is_made() and self:ready() then self:show(last, {}) end
end

function Surface:commit() self.shared.conn:send(self.id, 6) end

-- The object that gives it its role has to be destroyed before.
function Surface:close()
	local conn = self.shared.conn
	self.frames.handler = nobody
	if self.fractional_scale then conn:destroy(self.fractional_scale, 0) end
	if self.viewport then conn:destroy(self.viewport, 0) end
	self.pool:close()
	conn:destroy(self.id, 0)
end

return function(shared, w, h, scale, translucent)
	--: is(shared, Shared)
	--: is(translucent, Boolean)
	local conn = shared.conn
	local id = conn:new_id()
	conn:send(shared.compositor, 0, u32(id)) -- create_surface
	-- With fractional-scale-v1 the compositor names the exact scale: the buffer
	-- is the size that gives, and a viewport shows it at the logical size.
	-- Without it a buffer's scale is an integer.
	local fractional_scale, viewport = nil, nil
	local fractional, viewporter = shared.fractional, shared.viewporter
	if fractional and viewporter then
		fractional_scale = conn:new_id()
		conn:send(fractional, 1, u32(fractional_scale) .. u32(id)) -- get_fractional_scale
		viewport = conn:new_id()
		conn:send(viewporter, 1, u32(viewport) .. u32(id)) -- get_viewport
	end
	local frames = { handler = nobody, starved = false }
	--: is(frames, Frames)
	local pool = buffers(conn, shared.shm, shared.memory, shared.shared_memory, shared.glyphs, shared.card, shared.dmabuf, translucent, function()
		if frames.starved then
			frames.starved = false
			frames.handler("frame")
		end
	end)
	-- entered: the ids of the outputs it is on; is_drawing: whether a picture is being made; callback: of the frame that isn't shown yet;
	-- buffer_scale: what the compositor was told last.
	local self = setmetatable({ shared = shared, id = id, fractional_scale = fractional_scale, viewport = viewport,
		frames = frames, pool = pool, w = w, h = h, logical_w = w, logical_h = h, scale = scale, preferred_scale = nil, entered = {}, last_on = nil,
		is_drawing = false, last = nil, callback = nil, shown_w = nil, shown_h = nil, buffer_scale = nil }, Surface)
	--: is(self.last, Optional(lists.DisplayList))
	conn:adopt(id, function(opcode, m) self:event(opcode, m) end)
	if fractional_scale then
		conn:adopt(fractional_scale, function(opcode, m)
			if opcode == 0 then self:set_scale(read_u32(m, 0) / 120) end
		end)
	end
	return self
end
