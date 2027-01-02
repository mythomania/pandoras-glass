-- Draws the frames of a surface into wl_buffers, on the graphics card if one is available, otherwise on the CPU.
--
-- The CPU draws directly into the buffers, which are in shared memory. The card draws into an image of its own, whose changes are copied to
-- the buffers. These are in shared memory, too, or stay on the card if the compositor uses the same one (wayland.dmabuf). Each buffer keeps
-- track of what changed since it was last drawn, and only that is drawn or copied before it's shown.
local connections = require("wayland.connection")
local cards = require("linux.gpu_process")
local descriptors = require("linux.descriptors")
local display_lists = require("draw.display_list")
local dmabufs = require("wayland.dmabuf")
local frame_renderer = require("wayland.frame_renderer")
local glyph_images = require("text.glyphs")
--: local vector_operation_interface = require("vector_operations.vector_operation_interface")
--: local premultiplied_source_over_blending = require("draw.premultiplied_source_over_blending")
local gpu_painter = require("draw.gpu_painter")
local memory = require("bind.memory")
local partial_redraw = require("draw.partial_redraw")
local raster = require("draw.raster")
local region = require("draw.region")
local resampled_image = require("draw.resampled_image")
local wire = require("wayland.wire_format")

local u32 = wire.u32

--: local SharedMemory = descriptors.SharedMemory
-- painter: Identifies the card's process that has the image. After a restart of the process, the card has another painter.
--: GpuImage = { card = cards.GpuProcess, painter = gpu_painter.GpuPainter, id = Number, width = Number, height = Number }
-- Has either shared_memory and pixels, or gpu_image.
-- id: nil until the card has created the buffer.
-- is_in_use: Whether the compositor may still read it.
-- stale_rects: What changed since it was last drawn.
--: SurfaceBuffer = {
--:   id = Optional(Number), width = Number, height = Number, shared_memory = Optional(SharedMemory), pixels = Optional(memory.UInt32s),
--:   gpu_image = Optional({ card = cards.GpuProcess, painter = gpu_painter.GpuPainter, id = Number }), is_in_use = Boolean,
--:   stale_rects = List(region.PixelBounds),
--: }
-- card: nil: Only use the CPU.
-- dmabuf: nil: The compositor doesn't support it.
-- is_translucent: Whether the content can have transparent parts.
-- on_release: Called when the compositor releases a buffer.
--: BufferPoolOptions = {
--:   connection = connections.Connection, shm_id = Number, memory = memory.Memory,
--:   create_shared_memory = Function({ Number }, { Optional(SharedMemory), Optional(String) }), glyph_images = glyph_images.GlyphImages,
--:   card = Optional(cards.GpuProcess), dmabuf = Optional(dmabufs.Dmabuf), is_translucent = Boolean, on_release = Function({}, {}),
--:   blend_premultiplied_pixels_source_over = vector_operation_interface.PixelRowOperationFunction,
--: }
--: extends(BufferPoolOptions, premultiplied_source_over_blending.PremultipliedSourceOverBlendingHolder)
--: is_data_type(BufferPoolOptions)

local BufferPool = {}
BufferPool.__index = BufferPool

-- One that is shown, one that the compositor may still read, and one to write.
local MAX_BUFFERS = 3
local DEFERRED_WORK_SLICE_MS = 4

function BufferPool:has_free_buffer(width, height)
	--: is(width, Number); is(height, Number)
	--: returns(Boolean)
	if #self.buffers < MAX_BUFFERS then return true end
	for _, buffer in ipairs(self.buffers) do
		if not buffer.is_in_use or buffer.width ~= width or buffer.height ~= height then return true end
	end
	return false
end

-- The protocol allows destroying a buffer that the compositor still reads, unless its memory is written again.
function BufferPool:destroy_buffer(buffer)
	--: is(buffer, SurfaceBuffer)
	--: returns()
	local id, shared_memory, gpu_image = buffer.id, buffer.shared_memory, buffer.gpu_image
	if id then self.options.connection:destroy(id, 0) end
	if shared_memory then shared_memory:free() end
	if gpu_image then
		if gpu_image.card:get_painter() == gpu_image.painter then gpu_image.card:release_image(gpu_image.id) end
		gpu_image.card:release_image_id(gpu_image.id)
	end
end

-- Adds a buffer on the card. The compositor only gets it when it contains the first image.
function BufferPool:add_gpu_buffer(dmabuf, card, painter, width, height)
	--: is(dmabuf, dmabufs.Dmabuf); is(card, cards.GpuProcess); is(painter, gpu_painter.GpuPainter); is(width, Number); is(height, Number)
	--: returns(SurfaceBuffer)
	local image_id = card:allocate_image_id()
	local buffer = { id = nil, width = width, height = height, shared_memory = nil, pixels = nil,
		gpu_image = { card = card, painter = painter, id = image_id }, is_in_use = false, stale_rects = { { 0, 0, width, height } } }
	--: is(buffer, SurfaceBuffer)
	card:export_image(image_id, width, height, dmabuf.modifiers, function(export)
		if not export then return end
		-- It may have been destroyed meanwhile.
		local is_in_pool = false
		for _, other in ipairs(self.buffers) do is_in_pool = is_in_pool or other == buffer end
		if not is_in_pool then return dmabuf.close_descriptor(export.fd) end
		buffer.id = dmabuf:create_buffer(export, width, height, self.options.is_translucent, function()
			buffer.is_in_use = false
			self.options.on_release()
		end)
	end)
	self.buffers[#self.buffers + 1] = buffer
	return buffer
end

function BufferPool:add_shared_memory_buffer(width, height)
	--: is(width, Number); is(height, Number)
	--: returns(SurfaceBuffer)
	local shared_memory, error_message = self.options.create_shared_memory(width * height * 4)
	if not shared_memory then error(error_message or "", 0) end
	local pixels = shared_memory:map_pixels()
	if not pixels then error("cannot map shared memory", 0) end
	local connection = self.options.connection
	local pool_id, id = connection:new_id(), connection:new_id()
	local buffer = { id = id, width = width, height = height, shared_memory = shared_memory, pixels = pixels, gpu_image = nil,
		is_in_use = false, stale_rects = { { 0, 0, width, height } } }
	--: is(buffer, SurfaceBuffer)
	connection:set_event_handler(id, function(opcode)
		if opcode == 0 then -- release
			buffer.is_in_use = false
			self.options.on_release()
		end
	end)
	connection:send(self.options.shm_id, 0, u32(pool_id) .. u32(shared_memory.size), { shared_memory.fd }) -- create_pool
	connection:send(pool_id, 0, u32(id) .. u32(0) .. u32(width) .. u32(height) .. u32(width * 4)
		.. u32(self.options.is_translucent and 0 or 1)) -- create_buffer ARGB8888, XRGB8888
	connection:destroy(pool_id, 1)
	self.buffers[#self.buffers + 1] = buffer
	return buffer
end

-- Returns a buffer for the next frame, or nil while the compositor uses all of them. Destroys buffers that don't fit.
-- painter: The one of the card that the buffer stays on. nil: The buffer is in shared memory.
function BufferPool:take_free_buffer(width, height, painter)
	--: is(width, Number); is(height, Number); is(painter, Optional(gpu_painter.GpuPainter))
	--: returns(Optional(SurfaceBuffer))
	local fitting = {} --: is(fitting, List(SurfaceBuffer))
	for _, buffer in ipairs(self.buffers) do
		local gpu_image = buffer.gpu_image
		if buffer.width == width and buffer.height == height and (gpu_image and gpu_image.painter or nil) == painter then
			fitting[#fitting + 1] = buffer
		else
			self:destroy_buffer(buffer)
		end
	end
	self.buffers = fitting
	local best = nil --: is(best, Optional(SurfaceBuffer))
	for _, buffer in ipairs(self.buffers) do
		if not buffer.is_in_use and (not best or #buffer.stale_rects < #best.stale_rects) then best = buffer end
	end
	if best or #self.buffers == MAX_BUFFERS then return best end
	local card, dmabuf = self.options.card, self.options.dmabuf
	if painter and card and dmabuf then return self:add_gpu_buffer(dmabuf, card, painter, width, height) end
	return self:add_shared_memory_buffer(width, height)
end

function BufferPool:draw_on_cpu(buffer, display_list, changed_rects, scale)
	--: is(buffer, SurfaceBuffer); is(display_list, display_lists.DisplayList); is(changed_rects, List(region.PixelBounds)); is(scale, Number)
	--: returns()
	local raster_surface, width, height, pixels = self.raster_surface, buffer.width, buffer.height, buffer.pixels
	if not pixels then error("the processor can't draw into this buffer", 0) end
	if not raster_surface or raster_surface.width ~= width or raster_surface.height ~= height then
		raster_surface = raster.wrap_pixels(self.options.memory, pixels, width, height, self.options.blend_premultiplied_pixels_source_over)
		self.raster_surface = raster_surface
	end
	raster_surface.pixels = pixels
	for _, other in ipairs(self.buffers) do region.add_rects(other.stale_rects, changed_rects) end
	if self.is_deferring then self:drop_deferred_tasks_within(buffer.stale_rects, width, height) end
	raster_surface.deferred_render_tasks = self.is_deferring and self.deferred_tasks or nil
	partial_redraw.redraw_rectangles(raster_surface, display_list, buffer.stale_rects, scale, self.options.glyph_images,
		self.options.is_translucent)
	buffer.stale_rects = {}
end

function BufferPool:draw_on_gpu(card, painter, buffer, display_list, changed_rects, scale, on_drawn)
	--: is(card, cards.GpuProcess); is(painter, gpu_painter.GpuPainter); is(buffer, SurfaceBuffer); is(display_list, display_lists.DisplayList)
	--: is(changed_rects, List(region.PixelBounds)); is(scale, Number); is(on_drawn, frame_renderer.FrameDrawnCallback)
	--: returns()
	local width, height, rects, canvas = buffer.width, buffer.height, changed_rects, self.gpu_canvas
	if not canvas or canvas.painter ~= painter or canvas.width ~= width or canvas.height ~= height then
		self:release_gpu_canvas()
		canvas = { card = card, painter = painter, id = card:allocate_image_id(), width = width, height = height } --: is(canvas, GpuImage)
		self.gpu_canvas, self.raster_surface, self.deferred_tasks, self.finished_deferred_rects = canvas, nil, {}, {}
		painter:create_image(canvas.id, width, height)
		rects = region.clip_to_size({ { 0, 0, width, height } }, width, height)
	end
	if self.is_deferring then self:drop_deferred_tasks_within(rects, width, height) end
	for _, rect in ipairs(rects) do
		local rect_painter = painter:begin_drawing(canvas.id, width, rect[1], rect[2], rect[3], rect[4],
			self.is_deferring and self.deferred_tasks or nil)
		display_list:draw_with_painter(rect_painter, 0, 0, scale, self.options.glyph_images)
	end
	for _, other in ipairs(self.buffers) do region.add_rects(other.stale_rects, rects) end
	local shared_memory, gpu_image = buffer.shared_memory, buffer.gpu_image
	for _, rect in ipairs(buffer.stale_rects) do
		if gpu_image then
			painter:copy_pixels(canvas.id, gpu_image.id, rect[1], rect[2], rect[3] - rect[1], rect[4] - rect[2])
		else
			painter:read_pixels(canvas.id, 0, rect[2], width, rect[4] - rect[2], rect[2] * width * 4)
		end
	end
	buffer.stale_rects = {}
	card:submit_commands(shared_memory and shared_memory.fd, function(is_done)
		if self.is_closed then return end
		if not is_done then
			self:release_gpu_canvas()
			local whole = region.clip_to_size({ { 0, 0, width, height } }, width, height)
			if gpu_image then
				-- The buffer was lost with the card. The others are destroyed when the next one is needed.
				local others = {} --: is(others, List(SurfaceBuffer))
				for _, other in ipairs(self.buffers) do
					if other ~= buffer then others[#others + 1] = other end
				end
				self:destroy_buffer(buffer)
				self.buffers = others
				buffer = self:add_shared_memory_buffer(width, height)
				buffer.is_in_use = true
			end
			region.add_rects(buffer.stale_rects, whole)
			self:draw_on_cpu(buffer, display_list, whole, scale)
			rects = whole
		end
		local id = buffer.id
		if not id then error("the card made no buffer", 0) end
		on_drawn(id, rects)
	end)
	-- Submit this separately, so that the card answers the frame and hands it over before it begins with the next video frame.
	if painter:prepare_next_video_frame() then card:submit_commands(nil, function() end) end
end

-- Call this before the parts are drawn again. Drawing them adds the tasks that they still need.
function BufferPool:drop_deferred_tasks_within(rects, width, height)
	--: is(rects, List(region.PixelBounds)); is(width, Number); is(height, Number)
	--: returns()
	local remaining = {} --: is(remaining, List(resampled_image.DeferredRenderTask))
	for _, task in ipairs(self.deferred_tasks) do
		local is_within = false
		for _, rect in ipairs(rects) do
			is_within = is_within or math.max(0, task.x0) >= rect[1] and math.max(0, task.y0) >= rect[2]
				and math.min(width, task.x1) <= rect[3] and math.min(height, task.y1) <= rect[4]
		end
		if not is_within then remaining[#remaining + 1] = task end
	end
	self.deferred_tasks = remaining
end

function BufferPool:enable_deferred_rendering()
	--: returns()
	self.is_deferring = true
end

function BufferPool:has_deferred_work()
	--: returns(Boolean)
	return #self.deferred_tasks > 0
end

function BufferPool:run_deferred_work(now_ms)
	--: is(now_ms, Function({}, { Number }))
	--: returns()
	local end_ms = now_ms() + DEFERRED_WORK_SLICE_MS
	while now_ms() < end_ms do
		local task = table.remove(self.deferred_tasks, 1)
		if not task then return end
		task.run()
		self.finished_deferred_rects[#self.finished_deferred_rects + 1] = { task.x0, task.y0, task.x1, task.y1 }
	end
end

function BufferPool:has_finished_deferred_work()
	--: returns(Boolean)
	return #self.deferred_tasks == 0 and #self.finished_deferred_rects > 0
end

function BufferPool:release_gpu_canvas()
	--: returns()
	local canvas = self.gpu_canvas
	if not canvas then return end
	self.gpu_canvas = nil
	canvas.painter:release_image(canvas.id)
	canvas.card:release_image_id(canvas.id)
end

function BufferPool:draw(display_list, changed_rects, width, height, scale, on_drawn)
	--: is(display_list, display_lists.DisplayList); is(changed_rects, List(region.PixelBounds)); is(width, Number); is(height, Number)
	--: is(scale, Number); is(on_drawn, frame_renderer.FrameDrawnCallback)
	--: returns()
	local card, dmabuf = self.options.card, self.options.dmabuf
	if card and dmabuf then dmabuf:prepare(card) elseif card then card:set_compositor_gpu(nil, nil) end
	local painter = card and card:get_painter()
	local stays_on_card = card and dmabuf and painter and dmabuf:can_share_images(card, width, height)
	local buffer = self:take_free_buffer(width, height, stays_on_card and painter or nil)
	if not buffer then error("the compositor has all buffers", 0) end
	buffer.is_in_use = true
	local all_rects = {} --: is(all_rects, List(region.PixelBounds))
	for _, rect in ipairs(changed_rects) do all_rects[#all_rects + 1] = rect end
	if #self.deferred_tasks == 0 then
		for _, rect in ipairs(self.finished_deferred_rects) do all_rects[#all_rects + 1] = rect end
		self.finished_deferred_rects = {}
	end
	local rects = region.clip_to_size(all_rects, width, height)
	if card and painter then return self:draw_on_gpu(card, painter, buffer, display_list, rects, scale, on_drawn) end
	self:release_gpu_canvas()
	self:draw_on_cpu(buffer, display_list, rects, scale)
	local id = buffer.id
	if id then on_drawn(id, rects) end
end

function BufferPool:close()
	--: returns()
	for _, buffer in ipairs(self.buffers) do self:destroy_buffer(buffer) end
	self.buffers, self.is_closed = {}, true
	local canvas = self.gpu_canvas
	self:release_gpu_canvas()
	-- Release it on the card now, instead of when something else is drawn.
	if canvas and canvas.card:get_painter() == canvas.painter then canvas.card:submit_commands(nil, function() end) end
end
--: extends(BufferPool, frame_renderer.FrameRenderer)

return function(options)
	--: is(options, BufferPoolOptions)
	--: returns(BufferPool)
	-- gpu_canvas: The image that the card draws into.
	local self = setmetatable({ options = options, buffers = {}, raster_surface = nil, gpu_canvas = nil, is_closed = false, is_deferring = false,
		deferred_tasks = {}, finished_deferred_rects = {} }, BufferPool)
	--: is(self.buffers, List(SurfaceBuffer)); is(self.raster_surface, Optional(raster.Surface)); is(self.gpu_canvas, Optional(GpuImage))
	--: is(self.deferred_tasks, List(resampled_image.DeferredRenderTask)); is(self.finished_deferred_rects, List(region.PixelBounds))
	return self
end
