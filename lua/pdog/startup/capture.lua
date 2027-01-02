-- A picture of all screens as a PNG file (docs/capture.md).
--
--   capture(create_screen_capturer, memory_allocator) -> function(told): told(bytes, nil, what is to be said about it or nil), or told(nil, why).
--   nil where the screens can't be captured, which is where create_screen_capturer is nil
local memories = require("bind.memory")
local screen_captures = require("screens.screen_capture")

return function(create_screen_capturer, memory_allocator)
	--: is(create_screen_capturer, Optional(Function({}, { screen_captures.ScreenCapturer }))); is(memory_allocator, memories.Memory)
	return create_screen_capturer and function(told)
		create_screen_capturer().capture({ capture_source = "screens", includes_pointer = false }, function(taken, why)
			if not taken then return told(nil, why) end
			local image, is_resampled = require("screens.combined_screenshot").combine_screen_images(memory_allocator, taken.screen_images)
			if not image then return told(nil, "there is no screen") end
			told(require("draw.png_encoder")(memory_allocator).encode_image(image, {}), nil, is_resampled and "The screens have different scales: those with a lower scale were upscaled." or nil)
		end)
	end or nil
end
