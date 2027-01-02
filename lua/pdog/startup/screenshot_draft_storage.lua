-- The screenshot drafts of the app (image.screenshot_draft_storage), with the worker process that encodes them.
--
--   screenshot_draft_storage(sys, report_draft_write_failure) -> ScreenshotDraftStorage
local bmp_encoder = require("draw.bmp_encoder")
local large_images = require("image.large_image")
local qoi_encoder = require("draw.qoi_encoder")
local screenshot_draft_storages = require("image.screenshot_draft_storage")
local streams = require("net.streams")
local abilities = require("computer.platform_interface")

return function(sys, report_draft_write_failure)
	--: is(sys, abilities.Computer); is(report_draft_write_failure, Function({ String }, {}))
	--: returns(screenshot_draft_storages.ScreenshotDraftStorage)
	local start_worker_process = sys.start_computer_worker_process
	return screenshot_draft_storages.create_screenshot_draft_storage({
		screenshot_pixel_memory = sys.memory, screenshot_event_loop = { schedule = sys.schedule, now_ms = sys.now_ms }, generate_placeholder_random_bytes = sys.random_bytes,
		start_qoi_encoding_worker = function()
			if not start_worker_process then return nil, "there are no worker processes here" end
			return start_worker_process("start=pdog.startup.screenshot_qoi_encoding_worker", {})
		end,
		encode_screenshot_as_bmp = bmp_encoder.encode_binary_alpha_image_as_bmp, encode_screenshot_as_qoi = qoi_encoder.encode_binary_alpha_image_as_qoi,
		read_draft_file = function(path) return (sys.files.read_file(path)) end, replace_draft_file = function(path, bytes)
			local is_written, why = sys.files.replace_file(path, bytes)
			return is_written == true, why
		end,
		report_draft_write_failure = report_draft_write_failure, set_placeholder_reader = large_images.set_placeholder_reader,
		create_worker_stream_link = streams.create_link,
	})
end
