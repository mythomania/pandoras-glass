-- The screenshot drafts of the app (image.screenshot_draft_storage), with the process that encodes them.
--
--   screenshot_draft_storage(start_worker_process, memory_allocator, event_loop, generate_random_bytes, file_system,
--   report_draft_write_failure) -> ScreenshotDraftStorage. start_worker_process: nil where there are no worker processes
local bmp_encoder = require("draw.bmp_encoder")
local create_png_row_encoders = require("draw.png_row_encoder")
local image_halving = require("draw.image_halving")
local large_images = require("image.large_image")
local memories = require("bind.memory")
local pixel_images = require("draw.pixel_image")
local qoi_decoder = require("draw.qoi_decoder")
local qoi_encoder = require("draw.qoi_encoder")
local screenshot_draft_storages = require("image.screenshot_draft_storage")
local sliced_computation = require("media.sliced_computation")
local streams = require("net.streams")
local file_systems = require("files.file_system")
local results = require("results")
local worker_processes = require("worker_process")

return function(start_worker_process, memory_allocator, event_loop, generate_random_bytes, file_system, report_draft_write_failure)
	--: is(start_worker_process, Optional(worker_processes.StartWorkerProcess)); is(memory_allocator, memories.Memory)
	--: is(event_loop, results.EventLoop); is(generate_random_bytes, Function({ Number }, { String }))
	--: is(file_system, file_systems.FileSystem); is(report_draft_write_failure, Function({ String }, {}))
	--: returns(screenshot_draft_storages.ScreenshotDraftStorage)
	local png_row_encoders = create_png_row_encoders(memory_allocator)
	local function encode_screenshot_as_png(image, has_transparent_pixels, pause)
		--: is(image, pixel_images.PixelImage); is(has_transparent_pixels, Boolean); is(pause, Function({}, {}))
		--: returns(String)
		local row_encoder = png_row_encoders.create_row_encoder({ width = image.width, height = image.height, output_bits_per_channel = 8, is_gray = false, has_alpha = has_transparent_pixels, chunks = {}, is_fast_compression = true })
		local pixels, width = image.pixels, image.width
		row_encoder.encode_rows(function(y, row)
			--: is(y, Number); is(row, memories.Int32s)
			--: returns()
			for x = 0, width - 1 do
				local pixel = pixels:get(y * width + x)
				row:set(x * 4, math.floor(pixel / 65536) % 256)
				row:set(x * 4 + 1, math.floor(pixel / 256) % 256)
				row:set(x * 4 + 2, pixel % 256)
				row:set(x * 4 + 3, math.floor(pixel / 2 ^ 24) % 256)
			end
		end, image.height, pause)
		return row_encoder.finish_file(pause)
	end
	return screenshot_draft_storages.create_screenshot_draft_storage({
		screenshot_pixel_memory = memory_allocator, screenshot_event_loop = event_loop, generate_placeholder_random_bytes = generate_random_bytes,
		start_screenshot_encoder_process = function()
			if not start_worker_process then return nil, "there are no worker processes here" end
			return start_worker_process("start=pdog.startup.screenshot_qoi_encoding_worker", {})
		end,
		encode_screenshot_as_bmp = bmp_encoder.encode_binary_alpha_image_as_bmp, encode_screenshot_as_qoi = qoi_encoder.encode_binary_alpha_image_as_qoi,
		encode_screenshot_as_png = encode_screenshot_as_png, create_half_size_screenshot = image_halving.create_half_size_image, decode_screenshot_qoi = qoi_decoder.decode_qoi_file,
		read_draft_file = function(path) return (file_system.read_file(path)) end, replace_draft_file = function(path, bytes)
			local is_written, why = file_system.replace_file(path, bytes)
			return is_written == true, why
		end,
		report_draft_write_failure = report_draft_write_failure, set_placeholder_reader = large_images.set_placeholder_reader,
		create_encoder_stream_link = streams.create_link,
		compute_bytes_in_slices = function(compute_bytes, on_bytes_computed) return sliced_computation.run_in_slices(event_loop, compute_bytes, on_bytes_computed) end,
	})
end
