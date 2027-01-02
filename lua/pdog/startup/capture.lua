-- A picture of all screens as the content of a draft file (docs/capture.md).
--
--   capture(sys, screenshot_draft_storage) -> function(told, is_png_needed): told(bytes, nil, what is to be said about it or nil,
--   store_screenshot_draft_at or nil), or told(nil, why). nil where the screens can't be captured
--     is_png_needed: the file is given to another program, which gets a PNG. Otherwise bytes is what the draft file holds at first, and
--     store_screenshot_draft_at (image.screenshot_draft_storage) has to be called once the file is written, or couldn't be.
local abilities = require("computer.platform_interface")
--: local screenshot_draft_storages = require("image.screenshot_draft_storage")

return function(sys, screenshot_draft_storage)
	--: is(sys, abilities.Computer); is(screenshot_draft_storage, screenshot_draft_storages.ScreenshotDraftStorage)
	local capturing = sys.create_screen_capturer
	return capturing and function(told, is_png_needed)
		capturing().capture({ capture_source = "screens", includes_pointer = false }, function(taken, why)
			if not taken then return told(nil, why) end
			local image, is_resampled = require("screens.combined_screenshot").combine_screen_images(sys.memory, taken.screen_images)
			if not image then return told(nil, "there is no screen") end
			local said = is_resampled and "The screens have different scales: those with a lower scale were upscaled." or nil
			if is_png_needed then return told(require("draw.png_encoder")(sys.memory).encode_image(image, {}), nil, said) end
			screenshot_draft_storage.prepare_screenshot_draft(image, function(draft)
				told(draft.draft_content, nil, said, draft.store_screenshot_draft_at)
			end)
		end)
	end or nil
end
