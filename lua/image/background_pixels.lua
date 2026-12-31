-- The pixels of a picture that fills something as ui.object_fit says: all of it at once, unlike image.large_image, as it's repeated or cut into parts.
--
--   filled.new(picture, wanted) -> filled; picture: a image.image Picture, which its owner closes, or anything that is read like one
--     memory. part: of the picture; nil: all of it. over(area): the pixels of what is drawn over it, premultiplied; nil: nothing. mode: of ui.object_fit. is_named_nine: its outermost pixels are marks (image.nine_patch)
--     timers: for an animation; nil: only its first picture is shown
--   filled.image(): nil until it's there. width, height: how large it is at its own size, which can be more than the pixels of the image. insets: what the marks say, or nil
--   filled.changes: "" when there is another image. filled.why: why there is none. filled.stop(): nobody wants to see it any more
local changes = require("object_store.change_tracking")
local memories = require("bind.memory")
local nine_patch = require("image.nine_patch")
local gradients_and_images = require("draw.gradients_and_images")
local image_reader = require("image.image")
local timers = require("ui.timer")

local M = {}

local floor, max, min, sqrt = math.floor, math.max, math.min, math.sqrt

-- The most pixels that it has. A larger one is read smaller: it's seen as a whole, on a screen that has fewer.
local MAX_PIXELS = 2 ^ 24
-- As in image.large_image, in ms.
local MIN_FRAME_DURATION_MS, REPLACED_FRAME_DURATION_MS = 10, 100

--: BackgroundImageSource = { width = Number, height = Number, frame_count = Number, read = Method({ image_reader.ImageReadOptions, image_reader.ImageReadCallback }, { image_reader.Request }) }
--: extends(image_reader.OpenImage, BackgroundImageSource)
--: extends(image_reader.Image, gradients_and_images.Image)
--: RenderOverlay = Function({ image_reader.ImageRectangle }, { memories.UInt32s })
--: BackgroundImageOptions = { memory = memories.Memory, crop_rectangle = Optional(image_reader.ImageRectangle), render_overlay = Optional(RenderOverlay), object_fit = String, is_nine_patch_file = Boolean, animation_timers = Optional(timers.Timers) }
--: BackgroundImage = { changes = changes.Changes, get_image = Function({}, { Optional(gradients_and_images.Image) }), width = Number, height = Number, nine_patch_insets = Optional(List(Number)), error_message = Optional(String), release = Function({}, {}) }

-- Premultiplied, one over the other.
local function blend_pixel(bottom_argb, top_argb)
	--: is(bottom_argb, Number); is(top_argb, Number)
	--: returns(Number)
	local transparency, blended_argb = 255 - floor(top_argb / 2 ^ 24), 0
	for k = 0, 3 do blended_argb = blended_argb + min(255, floor(top_argb / 256 ^ k) % 256 + floor((floor(bottom_argb / 256 ^ k) % 256 * transparency + 127) / 255)) * 256 ^ k end
	return blended_argb
end

local function remove_nine_patch_marks(memory, image)
	--: is(memory, memories.Memory); is(image, gradients_and_images.Image)
	--: returns(gradients_and_images.Image)
	local w, h = image.w - 2, image.h - 2
	local px = memory.UInt32s(w * h)
	for y = 0, h - 1 do for x = 0, w - 1 do px:set(y * w + x, image.px:get((y + 1) * image.w + x + 1)) end end
	return { px = px, w = w, h = h }
end

local function create_mirrored_tile(memory, image)
	--: is(memory, memories.Memory); is(image, gradients_and_images.Image)
	--: returns(gradients_and_images.Image)
	local w, h = image.w * 2, image.h * 2
	local px = memory.UInt32s(w * h)
	for y = 0, image.h - 1 do
		for x = 0, image.w - 1 do
			local argb = image.px:get(y * image.w + x)
			px:set(y * w + x, argb) px:set(y * w + w - 1 - x, argb)
			px:set((h - 1 - y) * w + x, argb) px:set((h - 1 - y) * w + w - 1 - x, argb)
		end
	end
	return { px = px, w = w, h = h }
end

function M.create_background_image(source_image, background_options)
	--: is(source_image, BackgroundImageSource); is(background_options, BackgroundImageOptions)
	--: returns(BackgroundImage)
	local crop_rectangle, memory, render_overlay, is_mirrored = background_options.crop_rectangle or { x = 0, y = 0, width = source_image.width, height = source_image.height }, background_options.memory, background_options.render_overlay, background_options.object_fit == "mirrored_tile"
	--: is(crop_rectangle, image_reader.ImageRectangle)
	local image, frame_number, is_released, read_request, timer, frame_ends_at_ms = nil, 0, false, nil, nil, nil
	--: is(image, Optional(gradients_and_images.Image)); is(frame_number, Number); is(is_released, Boolean); is(read_request, Optional(image_reader.Request)); is(timer, Optional(timers.Timer)); is(frame_ends_at_ms, Optional(Number))
	local max_pixels = is_mirrored and MAX_PIXELS / 4 or MAX_PIXELS
	-- Marks are single pixels, and what is drawn over it has one for each of the picture.
	local scale = (background_options.is_nine_patch_file or render_overlay) and 1 or min(1, sqrt(max_pixels / (crop_rectangle.width * crop_rectangle.height)))
	local background_image = { changes = changes.new(), get_image = function() return nil end, width = crop_rectangle.width, height = crop_rectangle.height, nine_patch_insets = nil, error_message = nil, release = function() end } --: is(background_image, BackgroundImage)
	local schedule_next_frame = nil --: is(schedule_next_frame, Optional(Function({}, {})))
	background_image.get_image = function()
		background_image.changes:read("")
		-- An animation only goes on while somebody draws it.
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
			local displayed_image = read_image --: is(displayed_image, gradients_and_images.Image)
			if render_overlay then
				local overlay_pixels, px = render_overlay(crop_rectangle), memory.UInt32s(read_image.w * read_image.h)
				for i = 0, read_image.w * read_image.h - 1 do
					local overlay_argb = overlay_pixels:get(i)
					px:set(i, overlay_argb < 2 ^ 24 and read_image.px:get(i) or blend_pixel(read_image.px:get(i), overlay_argb))
				end
				displayed_image = { px = px, w = read_image.w, h = read_image.h }
			end
			if background_options.is_nine_patch_file then
				local marked_image = displayed_image
				local nine_patch_insets = nine_patch.find_stretch_insets(function(x, y) return marked_image.px:get(y * marked_image.w + x) == 0xff000000 end, marked_image.w, marked_image.h)
				if nine_patch_insets then
					displayed_image = remove_nine_patch_marks(memory, marked_image)
					background_image.nine_patch_insets, background_image.width, background_image.height = nine_patch_insets, crop_rectangle.width - 2, crop_rectangle.height - 2
				end
			end
			if is_mirrored then displayed_image = create_mirrored_tile(memory, displayed_image) end
			image = displayed_image
			local animation_timers, frame_duration_ms = background_options.animation_timers, (read_image.frame_duration_seconds or 0) * 1000
			if animation_timers and source_image.frame_count > 1 then schedule_next_frame = function()
				-- What comes late doesn't delay all after it, unless it wasn't seen meanwhile.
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

return M
