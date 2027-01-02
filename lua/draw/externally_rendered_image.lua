-- An image that something other than the painters renders, frame after frame, such as the GPU process for 3D models. Painters always paint
-- its latest complete frame. That can be only on the graphics card. A painter that needs its pixels in memory gets those of an
-- earlier frame, and the renderer is asked to render a frame with pixels.
local change_tracking = require("object_store.change_tracking")
local pixel_images = require("draw.pixel_image")
local shared_gpu_images = require("draw.shared_gpu_image")

-- Has at least one of both. shared_gpu_image: with a reference that whoever gets the frame has to remove.
--: ExternallyRenderedFrame = {
--:   pixel_image = Optional(pixel_images.PixelImage), shared_gpu_image = Optional(shared_gpu_images.SharedGpuImage),
--: }

-- change_log: Its only key is "frame".
-- latest_frame: nil before the first one.
-- latest_pixel_image: Of the latest frame that had one.
-- needs_pixel_image: Whether the next frame has to have a pixel_image.
local ExternallyRenderedImage = {}
ExternallyRenderedImage.__index = ExternallyRenderedImage

local M = {}

-- request_frame_with_pixels: Called while something is painted, so it must not render immediately.
function M.create_externally_rendered_image(request_frame_with_pixels)
	--: is(request_frame_with_pixels, Function({}, {}))
	--: returns(ExternallyRenderedImage)
	-- The first frame needs pixels, so that there are always some to paint.
	local self = setmetatable({ request_frame_with_pixels = request_frame_with_pixels, change_log = change_tracking.create_change_log(), latest_frame = nil,
		latest_pixel_image = nil, needs_pixel_image = true }, ExternallyRenderedImage)
	--: is(self.latest_frame, Optional(ExternallyRenderedFrame)); is(self.latest_pixel_image, Optional(pixel_images.PixelImage))
	return self
end

-- Takes over the reference to the frame's shared_gpu_image.
function ExternallyRenderedImage:set_latest_frame(frame)
	--: is(frame, Optional(ExternallyRenderedFrame))
	--: returns()
	local previous_frame = self.latest_frame
	self.latest_frame = frame
	if frame and frame.pixel_image then self.latest_pixel_image, self.needs_pixel_image = frame.pixel_image, false end
	if previous_frame and previous_frame.shared_gpu_image then previous_frame.shared_gpu_image:remove_reference() end
	self.change_log:record_change("frame")
end

-- Returns the pixels of the latest frame if they are in memory, otherwise those of an earlier one. nil: There was no frame yet.
function ExternallyRenderedImage:find_pixel_image()
	--: returns(Optional(pixel_images.PixelImage))
	local latest_frame = self.latest_frame
	if latest_frame and not latest_frame.pixel_image and not self.needs_pixel_image then
		self.needs_pixel_image = true
		self.request_frame_with_pixels()
	end
	return self.latest_pixel_image
end

return M
