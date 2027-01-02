-- A picture of all screens as a PNG file (docs/capture.md).
--
--   capture(sys) -> function(told): told(bytes, nil, what is to be said about it or nil), or told(nil, why). nil where the screens can't be captured
local abilities = require("computer.platform_interface")

return function(sys)
	--: is(sys, abilities.Computer)
	local capturing = sys.create_screen_capturer
	return capturing and function(told)
		capturing().capture({ capture_source = "screens", includes_pointer = false }, function(taken, why)
			if not taken then return told(nil, why) end
			local image, is_resampled = require("screens.combined_screenshot").combine_screen_images(sys.memory, taken.screen_images)
			if not image then return told(nil, "there is no screen") end
			told(require("draw.png_encoder")(sys.memory).encode_image(image, {}), nil, is_resampled and "The screens have different scales: those with a lower scale were upscaled." or nil)
		end)
	end or nil
end
