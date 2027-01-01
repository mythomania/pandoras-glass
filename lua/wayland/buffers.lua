-- Draws the frames of a surface (wayland.frame_renderer), on the graphics card if one is
-- available, otherwise on the CPU. There are a few buffers for the compositor. The CPU draws directly into
-- them, in shared memory. The card draws into a picture of its own, which is copied to them; they are in shared memory too, or stay on
-- the card if the compositor uses the same one (wayland.dmabuf). Each buffer keeps track of what
-- changed since it was last drawn, and only that is drawn or copied before it's shown.
--
--   buffers(conn, shm, new, shared_memory, glyphs, card, dmabuf, translucent, on_release) -> a Pictures
--     conn: wayland.connection; shm: its wl_shm; new: bind.memory
--     shared_memory(size): as in linux.descriptors
--     glyphs: text.glyphs. card: linux.gpu_process, or nil to only use the CPU
--     dmabuf: wayland.dmabuf, or nil if the compositor doesn't support it
--     translucent: whether the content can have transparent parts
--     on_release(): called when the compositor releases a buffer
local libc = require("c.libc")
local cards = require("linux.gpu_process")
local descriptors = require("linux.descriptors")
local dmabufs = require("wayland.dmabuf")
local partial_redraw = require("draw.partial_redraw")
local images = require("text.glyphs")
local lists = require("draw.display_list")
local memory = require("bind.memory")
local on_card = require("draw.gpu_painter")
local pictures = require("wayland.frame_renderer")
local raster = require("draw.raster")
local region = require("draw.region")
local scaled = require("draw.resampled_image")
local wire = require("wayland.wire_format")

local u32 = wire.u32

--: local Descriptor = libc.Descriptor
--: local SharedMemory = descriptors.SharedMemory
--: Connection = { new_id = Method({ Optional(Function({ Number, String }, {})), Optional(Map(Number, Boolean)) }, { Number }), adopt = Method({ Number, Function({ Number }, {}) }, {}), send = Method({ Number, Number, String, Optional(List(Descriptor)) }, {}), destroy = Method({ Number, Number }, {}) }
-- The picture on the card. writer: identifies the card's process that has it
--: OnCard = { card = cards.GpuProcess, writer = on_card.GpuPainter, id = Number, w = Number, h = Number }
-- Either memory or place (on the card) is set. id: nil until the card has created it
-- stale: what changed since it was last drawn. px: its pixels, if it's in shared memory.
--: Buffer = { id = Optional(Number), w = Number, h = Number, memory = Optional(SharedMemory), px = Optional(memory.UInt32s), place = Optional({ card = cards.GpuProcess, writer = on_card.GpuPainter, id = Number }), busy = Boolean, stale = List(region.PixelBounds) }

local Pool = {}
Pool.__index = Pool

-- One that is shown, one that the compositor may still read, and one to write.
local MAX_BUFFERS = 3
local SLICE = 4

function Pool:available(w, h)
	if #self.list < MAX_BUFFERS then return true end
	for _, b in ipairs(self.list) do
		if not b.busy or b.w ~= w or b.h ~= h then return true end
	end
	return false
end

-- The protocol allows destroying a buffer that the compositor still reads,
-- unless its memory is written again.
function Pool:drop(b)
	--: is(b, Buffer)
	--: returns()
	local id, own, place = b.id, b.memory, b.place
	if id then self.conn:destroy(id, 0) end
	if own then own:free() end
	if place then
		if place.card:get_painter() == place.writer then place.card:release_image(place.id) end
		place.card:release_image_id(place.id)
	end
end

-- A buffer on the card. The compositor only gets it once it contains the first picture.
function Pool:add_on_card(dmabuf, card, writer, w, h)
	--: is(dmabuf, dmabufs.Dmabuf); is(card, cards.GpuProcess); is(writer, on_card.GpuPainter)
	--: is(w, Number); is(h, Number)
	--: returns(Buffer)
	local id = card:allocate_image_id()
	local b = { id = nil, w = w, h = h, memory = nil, px = nil, place = { card = card, writer = writer, id = id }, busy = false, stale = { { 0, 0, w, h } } }
	--: is(b, Buffer)
	card:export_image(id, w, h, dmabuf.modifiers, function(export)
		if not export then return end
		-- It may have been dropped meanwhile.
		local is_here = false
		for _, other in ipairs(self.list) do is_here = is_here or other == b end
		if not is_here then return dmabuf.close_fd(export.fd) end
		b.id = dmabuf:buffer(export, w, h, self.translucent, function()
			b.busy = false
			self.on_release()
		end)
	end)
	self.list[#self.list + 1] = b
	return b
end

function Pool:add(w, h)
	local shared, err = self.shared_memory(w * h * 4)
	if not shared then error(err or "", 0) end
	local px = shared:map_pixels()
	if not px then error("cannot map shared memory", 0) end
	local conn = self.conn
	local pool, id = conn:new_id(), conn:new_id()
	local b = { id = id, w = w, h = h, memory = shared, px = px, place = nil, busy = false, stale = { { 0, 0, w, h } } }
	--: is(b, Buffer)
	conn:adopt(id, function(opcode)
		if opcode == 0 then
			b.busy = false
			self.on_release()
		end
	end)
	conn:send(self.shm, 0, u32(pool) .. u32(shared.size), { shared.fd }) -- create_pool
	conn:send(pool, 0, u32(id) .. u32(0) .. u32(w) .. u32(h) .. u32(w * 4) .. u32(self.translucent and 0 or 1)) -- create_buffer ARGB8888, XRGB8888
	conn:destroy(pool, 1)
	self.list[#self.list + 1] = b
	return b
end

-- A buffer of w x h pixels for the next frame, or nil while the compositor uses all of them. writer: of the card that it stays on, or nil
function Pool:take(w, h, writer)
	--: is(writer, Optional(on_card.GpuPainter))
	--: returns(Optional(Buffer))
	local fitting = {}
	for _, b in ipairs(self.list) do
		local place = b.place
		if b.w == w and b.h == h and (place and place.writer or nil) == writer then
			fitting[#fitting + 1] = b
		else
			self:drop(b)
		end
	end
	self.list = fitting
	local pick = nil
	for _, b in ipairs(self.list) do
		if not b.busy and (not pick or #b.stale < #pick.stale) then pick = b end
	end
	if pick or #self.list == MAX_BUFFERS then return pick end
	local card, dmabuf = self.card, self.dmabuf
	if writer and card and dmabuf then return self:add_on_card(dmabuf, card, writer, w, h) end
	return self:add(w, h)
end

-- Draws on the CPU.
function Pool:draw_here(b, list, changed, scale)
	--: is(b, Buffer)
	--: is(list, lists.DisplayList)
	--: is(changed, List(region.PixelBounds))
	--: returns()
	local surface, w, h, px = self.surface, b.w, b.h, b.px
	if not px then error("the processor can't draw into this buffer", 0) end
	if not surface or surface.width ~= w or surface.height ~= h then
		surface = raster.wrap_pixels(self.new, px, w, h)
		self.surface = surface
	end
	surface.pixels = px
	for _, other in ipairs(self.list) do region.add_rects(other.stale, changed) end
	if self.takes_time then self:forget_later(b.stale, w, h) end
	surface.deferred_render_tasks = self.takes_time and self.later or nil
	partial_redraw.redraw_rectangles(surface, list, b.stale, scale, self.glyphs, self.translucent)
	b.stale = {}
end

function Pool:draw_on_card(card, writer, b, list, changed, scale, done)
	--: is(card, cards.GpuProcess)
	--: is(writer, on_card.GpuPainter)
	--: is(b, Buffer)
	--: is(list, lists.DisplayList)
	--: is(changed, List(region.PixelBounds))
	--: is(done, pictures.Done)
	--: returns()
	local w, h, rects, on = b.w, b.h, changed, self.on
	if not on or on.writer ~= writer or on.w ~= w or on.h ~= h then
		self:leave_card()
		on = { card = card, writer = writer, id = card:allocate_image_id(), w = w, h = h }
		--: is(on, OnCard)
		self.on, self.surface, self.later, self.fresh = on, nil, {}, {}
		writer:create_image(on.id, w, h)
		rects = region.clip_to_size({ { 0, 0, w, h } }, w, h)
	end
	if self.takes_time then self:forget_later(rects, w, h) end
	for _, r in ipairs(rects) do list:draw_with_painter(writer:begin_drawing(on.id, w, r[1], r[2], r[3], r[4], self.takes_time and self.later or nil), 0, 0, scale, self.glyphs) end
	for _, other in ipairs(self.list) do region.add_rects(other.stale, rects) end
	local own, place = b.memory, b.place
	for _, r in ipairs(b.stale) do
		if place then writer:copy_pixels(on.id, place.id, r[1], r[2], r[3] - r[1], r[4] - r[2]) else writer:read_pixels(on.id, 0, r[2], w, r[4] - r[2], r[2] * w * 4) end
	end
	b.stale = {}
	card:submit_commands(own and own.fd, function(is_done)
		if self.is_closed then return end
		if not is_done then
			self:leave_card()
			local all = region.clip_to_size({ { 0, 0, w, h } }, w, h)
			if place then
				-- It was lost with the card. The others are removed when the next one is needed.
				local left = {}
				--: is(left, List(Buffer))
				for _, other in ipairs(self.list) do
					if other ~= b then left[#left + 1] = other end
				end
				self:drop(b)
				self.list = left
				b = self:add(w, h)
				b.busy = true
			end
			region.add_rects(b.stale, all)
			self:draw_here(b, list, all, scale)
			rects = all
		end
		local id = b.id
		if not id then error("the card made no buffer", 0) end
		done(id, rects)
	end)
	-- In an order of its own: this one is answered, and its picture handed over, before the card begins with that.
	if writer:prepare_next_video_frame() then card:submit_commands(nil, function() end) end
end

-- Parts that are drawn again request their slow work again if they still need it.
function Pool:forget_later(rects, w, h)
	--: is(rects, List(region.PixelBounds))
	--: is(w, Number); is(h, Number)
	--: returns()
	local left = {}
	--: is(left, List(scaled.DeferredRenderTask))
	for _, one in ipairs(self.later) do
		local is_in = false
		for _, r in ipairs(rects) do
			is_in = is_in or math.max(0, one.x0) >= r[1] and math.max(0, one.y0) >= r[2] and math.min(w, one.x1) <= r[3] and math.min(h, one.y1) <= r[4]
		end
		if not is_in then left[#left + 1] = one end
	end
	self.later = left
end

function Pool:begin_later() self.takes_time = true end
function Pool:has_later() return #self.later > 0 end

function Pool:go_on(now_ms)
	--: is(now_ms, Function({}, { Number }))
	--: returns()
	local stop = now_ms() + SLICE
	while now_ms() < stop do
		local one = table.remove(self.later, 1)
		if not one then return end
		one.run()
		self.fresh[#self.fresh + 1] = { one.x0, one.y0, one.x1, one.y1 }
	end
end

function Pool:is_made() return #self.later == 0 and #self.fresh > 0 end

function Pool:leave_card()
	local on = self.on
	if not on then return end
	self.on = nil
	on.writer:release_image(on.id)
	on.card:release_image_id(on.id)
end

function Pool:draw(list, changed, w, h, scale, done)
	--: is(list, lists.DisplayList)
	--: is(changed, List(region.PixelBounds))
	--: is(done, pictures.Done)
	--: returns()
	local card, dmabuf = self.card, self.dmabuf
	if card and dmabuf then dmabuf:prepare(card) elseif card then card:set_compositor_gpu(nil, nil) end
	local writer = card and card:get_painter()
	local stays = card and dmabuf and writer and dmabuf:works(card, w, h)
	local b = self:take(w, h, stays and writer or nil)
	if not b then error("the compositor has all buffers", 0) end
	b.busy = true
	local all = {}
	--: is(all, List(region.PixelBounds))
	for _, r in ipairs(changed) do all[#all + 1] = r end
	if #self.later == 0 then
		for _, r in ipairs(self.fresh) do all[#all + 1] = r end
		self.fresh = {}
	end
	local rects = region.clip_to_size(all, w, h)
	if card and writer then return self:draw_on_card(card, writer, b, list, rects, scale, done) end
	self:leave_card()
	self:draw_here(b, list, rects, scale)
	local id = b.id
	if id then done(id, rects) end
end

function Pool:close()
	for _, b in ipairs(self.list) do self:drop(b) end
	self.list, self.is_closed = {}, true
	local on = self.on
	self:leave_card()
	-- Release it on the card now, instead of when something else is drawn.
	if on and on.card:get_painter() == on.writer then on.card:submit_commands(nil, function() end) end
end
--: extends(Pool, pictures.Pictures)

return function(conn, shm, new, shared_memory, glyphs, card, dmabuf, translucent, on_release)
	--: is(card, Optional(cards.GpuProcess))
	--: is(dmabuf, Optional(dmabufs.Dmabuf))
	--: is(conn, Connection)
	--: is(on_release, Function({}, {}))
	--: is(new, memory.Memory)
	--: is(glyphs, images.GlyphImages)
	--: is(translucent, Boolean)
	--: is(shared_memory, Function({ Number }, { Optional(SharedMemory), Optional(String) }))
	local pool = setmetatable({ conn = conn, shm = shm, new = new, shared_memory = shared_memory, glyphs = glyphs, card = card, dmabuf = dmabuf, translucent = translucent, on_release = on_release,
		list = {}, surface = nil, on = nil, is_closed = false, takes_time = false, later = {}, fresh = {} }, Pool)
	--: is(pool.later, List(scaled.DeferredRenderTask))
	--: is(pool.fresh, List(region.PixelBounds))
	return pool
end
