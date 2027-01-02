-- An image on the graphics card that one GPU process writes, and another one draws from. Neither of them knows whether the other one still
-- uses it, so the app counts that here: it may only be written while nothing displays it and no submitted commands read it.
local SharedGpuImage = {}
SharedGpuImage.__index = SharedGpuImage

local M = {}

-- writing_process_image_id: Its ID in the commands for the process that writes it.
-- on_reference_count_zero: Called when nothing uses it anymore. It can be used again afterward.
function M.create_shared_gpu_image(width, height, writing_process_image_id, on_reference_count_zero)
	--: is(width, Number); is(height, Number); is(writing_process_image_id, Number); is(on_reference_count_zero, Function({}, {}))
	--: returns(SharedGpuImage)
	return setmetatable({ width = width, height = height, writing_process_image_id = writing_process_image_id, reference_count = 0,
		on_reference_count_zero = on_reference_count_zero }, SharedGpuImage)
end

-- Each call needs one of remove_reference.
function SharedGpuImage:add_reference()
	--: returns()
	self.reference_count = self.reference_count + 1
end

function SharedGpuImage:remove_reference()
	--: returns()
	self.reference_count = self.reference_count - 1
	if self.reference_count == 0 then self.on_reference_count_zero() end
end

return M
