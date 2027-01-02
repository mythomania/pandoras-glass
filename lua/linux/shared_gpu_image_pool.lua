-- The images that one GPU process writes frames into and another one paints them from, so that frames stay on the graphics card. They are
-- created once and reused. Nobody waits for them: while there is none, the frame has to be read back.
--: local card_drawer = require("model_3d.card_drawer")
local gpu_image_sharing = require("linux.gpu_image_sharing")
local shared_gpu_images = require("draw.shared_gpu_image")

local M = {}

-- One that is displayed, one that the commands for the previous frame of a window may still read, and one to write.
local MAX_IMAGES = 3

-- is_available_to_both_processes: Whether the image has been exported and imported. is_release_requested: It's released as soon as nothing uses it.
--: PooledImage = { pooled_gpu_image = shared_gpu_images.SharedGpuImage, is_available_to_both_processes = Boolean, is_release_requested = Boolean }
-- The processes that have the images.
--: ProcessPair = { exporting_process_number = Number, importing_process_number = Number }

-- process_pair: nil while they can't share images.
-- has_failed: Whether creating an image has failed with this process_pair.
-- width, height: Of the last frame.
local SharedGpuImagePool = {}
SharedGpuImagePool.__index = SharedGpuImagePool

-- Returns nil if they can't share images now.
function SharedGpuImagePool:find_process_pair()
	--: returns(Optional(ProcessPair))
	local exporting_process, importing_process = self.exporter.find_running_process(), self.importer.find_running_process()
	if not exporting_process or not importing_process then return nil end
	for _, exporting_device in ipairs(exporting_process.device_numbers) do
		for _, importing_device in ipairs(importing_process.device_numbers) do
			if exporting_device[1] == importing_device[1] and exporting_device[2] == importing_device[2] then
				return { exporting_process_number = exporting_process.gpu_process_run_number, importing_process_number = importing_process.gpu_process_run_number }
			end
		end
	end
	return nil
end

function SharedGpuImagePool:release_exported_image(process_pair, shared_gpu_image)
	--: is(process_pair, ProcessPair); is(shared_gpu_image, shared_gpu_images.SharedGpuImage)
	--: returns()
	local running_process = self.exporter.find_running_process()
	if running_process and running_process.gpu_process_run_number == process_pair.exporting_process_number then self.exporter.release_exported_image(shared_gpu_image.writing_process_image_id) end
end

function SharedGpuImagePool:release_image(process_pair, shared_gpu_image)
	--: is(process_pair, ProcessPair); is(shared_gpu_image, shared_gpu_images.SharedGpuImage)
	--: returns()
	self:release_exported_image(process_pair, shared_gpu_image)
	local running_process = self.importer.find_running_process()
	if running_process and running_process.gpu_process_run_number == process_pair.importing_process_number then self.importer.release_imported_image(shared_gpu_image) end
end

-- The images that are still used are released later.
function SharedGpuImagePool:remove_images()
	--: returns()
	local process_pair, pooled_images = self.process_pair, self.pooled_images
	self.pooled_images = {}
	if not process_pair then return end
	for _, pooled_image in ipairs(pooled_images) do
		pooled_image.is_release_requested = true
		-- One that isn't ready is released when the processes have answered.
		if pooled_image.is_available_to_both_processes and pooled_image.pooled_gpu_image.reference_count == 0 then self:release_image(process_pair, pooled_image.pooled_gpu_image) end
	end
end

function SharedGpuImagePool:create_image(process_pair, width, height)
	--: is(process_pair, ProcessPair); is(width, Number); is(height, Number)
	--: returns()
	local exporter, importer, image_id, pooled_image = self.exporter, self.importer, self.exporter.allocate_exported_image_id(), nil --: is(pooled_image, Optional(PooledImage))
	local shared_gpu_image = shared_gpu_images.create_shared_gpu_image(width, height, image_id, function()
		if pooled_image and pooled_image.is_release_requested then self:release_image(process_pair, pooled_image.pooled_gpu_image) end
	end)
	local new_image = { pooled_gpu_image = shared_gpu_image, is_available_to_both_processes = false, is_release_requested = false } --: is(new_image, PooledImage)
	pooled_image = new_image
	self.pooled_images[#self.pooled_images + 1] = new_image
	local function record_failure()
		if self.process_pair == process_pair then self.has_failed = true end
	end
	exporter.export_image(image_id, width, height, importer.list_importable_format_modifiers(), function(exported_image)
		if not exported_image then return record_failure() end
		importer.import_image(shared_gpu_image, exported_image, function(has_succeeded)
			if not has_succeeded then
				self:release_exported_image(process_pair, shared_gpu_image)
				return record_failure()
			end
			new_image.is_available_to_both_processes = true
			if new_image.is_release_requested then self:release_image(process_pair, shared_gpu_image) end
		end)
	end)
end

function SharedGpuImagePool:take_unused_image(width, height)
	--: is(width, Number); is(height, Number)
	--: returns(Optional(shared_gpu_images.SharedGpuImage))
	local process_pair, known_pair = self:find_process_pair(), self.process_pair
	if not process_pair or not known_pair or process_pair.exporting_process_number ~= known_pair.exporting_process_number
		or process_pair.importing_process_number ~= known_pair.importing_process_number then
		self:remove_images()
		self.process_pair, self.has_failed = process_pair, false
	end
	if width ~= self.width or height ~= self.height then
		-- While a window is resized, each frame has another size. Images are only created for one that stays.
		self:remove_images()
		self.width, self.height = width, height
		return nil
	end
	local current_pair = self.process_pair
	if not current_pair or self.has_failed then return nil end
	for _, pooled_image in ipairs(self.pooled_images) do
		if pooled_image.is_available_to_both_processes and pooled_image.pooled_gpu_image.reference_count == 0 then
			pooled_image.pooled_gpu_image:add_reference()
			return pooled_image.pooled_gpu_image
		end
	end
	while #self.pooled_images < MAX_IMAGES do self:create_image(current_pair, width, height) end
	return nil
end

function M.create_shared_gpu_image_pool(exporter, importer)
	--: is(exporter, gpu_image_sharing.GpuImageExporter); is(importer, gpu_image_sharing.GpuImageImporter)
	--: returns(card_drawer.SharedGpuImagePool)
	local pool = setmetatable({ exporter = exporter, importer = importer, process_pair = nil, has_failed = false, pooled_images = {}, width = 0, height = 0 }, SharedGpuImagePool)
	--: is(pool.process_pair, Optional(ProcessPair)); is(pool.pooled_images, List(PooledImage))
	return { take_unused_image = function(width_px, height_px) return pool:take_unused_image(width_px, height_px) end, release_images = function()
		pool:remove_images()
		pool.process_pair, pool.width, pool.height = nil, 0, 0
	end }
end

return M
