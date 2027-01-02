-- Prepares the pixels of an image that fills an element (ui.object_fit). Unlike image.large_image, this reads the whole image, because it
-- may be repeated or cut into parts.
local image_orientation = require("image.orientation")
local changes = require("object_store.change_tracking")
local memories = require("bind.memory")
local nine_patch = require("image.nine_patch")
local pixel_images = require("draw.pixel_image")
local image_reader = require("image.image_reader")
local timers = require("ui.timer")

local M = {}

local floor, max, min, sqrt = math.floor, math.max, math.min, math.sqrt

-- Larger images are reduced to this size, because they are seen as a whole on a screen that has fewer pixels.
local MAX_PIXELS = 2 ^ 24
-- The same as in image.large_image.
local MIN_FRAME_DURATION_MS, REPLACED_FRAME_DURATION_MS = 10, 100

--: BackgroundImageSource = { width = Number, height = Number, frame_count = Number, read = Method({ image_reader.ImageReadOptions, image_reader.ImageReadCallback }, { image_reader.Request }) }
--: extends(image_reader.OpenImage, BackgroundImageSource)
--: extends(image_reader.Image, pixel_images.PixelImage)
-- crop_rectangle: nil for the whole image.
-- render_overlay: Draws over the image, or nil.
-- object_fit: A mode of ui.object_fit.
-- is_nine_patch_file: The outermost pixels are marks (image.nine_patch).
-- animation_timers: nil shows only the first frame.
--: BackgroundImageOptions = { memory = memories.Memory, crop_rectangle = Optional(image_orientation.ImageRectangle), render_overlay = Optional(image_reader.RenderOverlay), object_fit = String, is_nine_patch_file = Boolean, animation_timers = Optional(timers.TimerQueue) }
--: is_data_type(BackgroundImageOptions)
-- changes: Records "" for a new image or an error.
-- get_image(): Returns nil until the image is loaded.
-- width, height: The natural size, which can be larger than the pixels of the image.
-- nine_patch_insets: From the marks, or nil.
local BackgroundImage = {} --: is_interface(BackgroundImage)
BackgroundImage.changes = {} --: is_interface_field(BackgroundImage.changes, changes.ChangeLog)
function BackgroundImage.get_image()
	--: returns(Optional(pixel_images.PixelImage))
end
BackgroundImage.width = {} --: is_interface_field(BackgroundImage.width, Number)
BackgroundImage.height = {} --: is_interface_field(BackgroundImage.height, Number)
BackgroundImage.nine_patch_insets = {} --: is_interface_field(BackgroundImage.nine_patch_insets, Optional(List(Number)))
BackgroundImage.error_message = {} --: is_interface_field(BackgroundImage.error_message, Optional(String))
function BackgroundImage.release()
	--: returns()
end

-- Blends premultiplied colors.
local function blend_pixel(bottom_argb, top_argb)
	--: is(bottom_argb, Number); is(top_argb, Number)
	--: returns(Number)
	local transparency, blended_argb = 255 - floor(top_argb / 2 ^ 24), 0
	for k = 0, 3 do blended_argb = blended_argb + min(255, floor(top_argb / 256 ^ k) % 256 + floor((floor(bottom_argb / 256 ^ k) % 256 * transparency + 127) / 255)) * 256 ^ k end
	return blended_argb
end

local function remove_nine_patch_marks(memory, image)
	--: is(memory, memories.Memory); is(image, pixel_images.PixelImage)
	--: returns(pixel_images.PixelImage)
	local w, h = image.width - 2, image.height - 2
	local px = memory.UInt32s(w * h)
	for y = 0, h - 1 do for x = 0, w - 1 do px:set(y * w + x, image.pixels:get((y + 1) * image.width + x + 1)) end end
	return { pixels = px, width = w, height = h }
end

local function create_mirrored_tile(memory, image)
	--: is(memory, memories.Memory); is(image, pixel_images.PixelImage)
	--: returns(pixel_images.PixelImage)
	local w, h = image.width * 2, image.height * 2
	local px = memory.UInt32s(w * h)
	for y = 0, image.height - 1 do
		for x = 0, image.width - 1 do
			local argb = image.pixels:get(y * image.width + x)
			px:set(y * w + x, argb) px:set(y * w + w - 1 - x, argb)
			px:set((h - 1 - y) * w + x, argb) px:set((h - 1 - y) * w + w - 1 - x, argb)
		end
	end
	return { pixels = px, width = w, height = h }
end

-- create_background_image(source_image, options): Starts to read the image. The caller closes the source image.
function M.create_background_image(source_image, background_options)
	--: is(source_image, BackgroundImageSource); is(background_options, BackgroundImageOptions)
	--: returns(BackgroundImage)
	local crop_rectangle, memory, render_overlay, is_mirrored = background_options.crop_rectangle or { x = 0, y = 0, width = source_image.width, height = source_image.height }, background_options.memory, background_options.render_overlay, background_options.object_fit == "mirrored_tile"
	--: is(crop_rectangle, image_orientation.ImageRectangle)
	local image, frame_number, is_released, read_request, timer, frame_ends_at_ms = nil, 0, false, nil, nil, nil
	--: is(image, Optional(pixel_images.PixelImage)); is(frame_number, Number); is(is_released, Boolean); is(read_request, Optional(image_reader.Request)); is(timer, Optional(timers.Timer)); is(frame_ends_at_ms, Optional(Number))
	local max_pixels = is_mirrored and MAX_PIXELS / 4 or MAX_PIXELS
	-- Nine-patch marks are single pixels, and an overlay has one pixel per image pixel, so neither can be reduced.
	local scale = (background_options.is_nine_patch_file or render_overlay) and 1 or min(1, sqrt(max_pixels / (crop_rectangle.width * crop_rectangle.height)))
	local background_image = { changes = changes.create_change_log(), get_image = function() return nil end, width = crop_rectangle.width, height = crop_rectangle.height, nine_patch_insets = nil, error_message = nil, release = function() end } --: is(background_image, BackgroundImage)
	local schedule_next_frame = nil --: is(schedule_next_frame, Optional(Function({}, {})))
	background_image.get_image = function()
		background_image.changes:record_read("")
		-- An animation only continues while it's being drawn.
		local schedule_frame = schedule_next_frame
		schedule_next_frame = nil
		if schedule_frame and not is_released then schedule_frame() end
		return image
	end
	background_image.release = function()
		if is_released then return end
		is_released = true
		local pending_request, pending_timer, animation_timers = read_request, timer, background_options.animation_timers
		if pending_request then pending_request:cancel() end
		if pending_timer and animation_timers then animation_timers:cancel_timer(pending_timer) end
	end
	local function read_frame()
		local read_options = { frame_number = frame_number, crop_rectangle = crop_rectangle, output_size = { width = max(1, floor(crop_rectangle.width * scale + 0.5)), height = max(1, floor(crop_rectangle.height * scale + 0.5)) }, should_average_pixels = true } --: is(read_options, image_reader.ImageReadOptions)
		read_request = source_image:read(read_options, function(read_image, error_message)
			read_request = nil
			if is_released then return end
			if not read_image then
				background_image.error_message = error_message
				return background_image.changes:record_change("")
			end
			local displayed_image = read_image --: is(displayed_image, pixel_images.PixelImage)
			if render_overlay then
				local overlay_pixels, px = render_overlay(crop_rectangle), memory.UInt32s(read_image.width * read_image.height)
				for i = 0, read_image.width * read_image.height - 1 do
					local overlay_argb = overlay_pixels:get(i)
					px:set(i, overlay_argb < 2 ^ 24 and read_image.pixels:get(i) or blend_pixel(read_image.pixels:get(i), overlay_argb))
				end
				displayed_image = { pixels = px, width = read_image.width, height = read_image.height }
			end
			if background_options.is_nine_patch_file then
				local marked_image = displayed_image
				local nine_patch_insets = nine_patch.find_stretch_insets(function(x, y) return marked_image.pixels:get(y * marked_image.width + x) == 0xff000000 end, marked_image.width, marked_image.height)
				if nine_patch_insets then
					displayed_image = remove_nine_patch_marks(memory, marked_image)
					background_image.nine_patch_insets, background_image.width, background_image.height = nine_patch_insets, crop_rectangle.width - 2, crop_rectangle.height - 2
				end
			end
			if is_mirrored then displayed_image = create_mirrored_tile(memory, displayed_image) end
			image = displayed_image
			local animation_timers, frame_duration_ms = background_options.animation_timers, (read_image.frame_duration_seconds or 0) * 1000
			if animation_timers and source_image.frame_count > 1 then schedule_next_frame = function()
				-- A late frame doesn't delay the following ones, unless the image wasn't visible in the meantime.
				local next_frame_at_ms = max(animation_timers.last_run_at_ms, (frame_ends_at_ms or animation_timers.last_run_at_ms) + (frame_duration_ms <= MIN_FRAME_DURATION_MS and REPLACED_FRAME_DURATION_MS or frame_duration_ms))
				frame_ends_at_ms = next_frame_at_ms
				timer = animation_timers:schedule_at(next_frame_at_ms, function()
					timer, frame_number = nil, (frame_number + 1) % source_image.frame_count
					read_frame()
				end)
			end end
			background_image.changes:record_change("")
		end)
	end
	read_frame()
	return background_image
end

M.BackgroundImage = BackgroundImage

return M
