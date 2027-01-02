-- What a screenshot is written as: BMP (draw.bmp_encoder) and QOI (draw.qoi_encoder, draw.qoi_decoder), which the image reader has to read with the
-- same pixels, PNG with fast compression (draw.png_row_encoder), and the draft file that holds it (image.screenshot_draft_storage).
local bmp_encoder = require("draw.bmp_encoder")
local image_halving = require("draw.image_halving")
local pictures = require("image.image_reader")
local png_row_encoders = require("draw.png_row_encoder")
local qoi_decoder = require("draw.qoi_decoder")
local qoi_encoder = require("draw.qoi_encoder")
local results = require("results")
local screenshot_draft_storages = require("image.screenshot_draft_storage")
local streams = require("net.streams")
local support = ...
local eq, memory = support.eq, support.memory
local T = {}

local function never_pause() end

local function fail(message) error(message, 0) end
local sockets = support.connections(fail)
local reader = pictures.create_image_reader({ files = support.files, memory = memory, root = support.root, event_loop = sockets, now_ms = support.now_ms, start_process = (support.locked(sockets, fail)) })

-- Runs of equal pixels, small and large steps between them, and repeated colors. With transparent ones if asked for.
local function screenshot_like(width, height, has_gaps)
	local pixels, state = memory.UInt32s(width * height), 1
	for i = 0, width * height - 1 do
		state = (state * 75 + 74) % 65537
		local kind = math.floor(i / 37) % 5
		local value = kind == 0 and 0x303030 or kind == 1 and 0x303030 + state % 3 * 0x010101 or kind == 2 and state % 40 * 0x040506 or kind == 3 and state * 251 % 0x1000000 or 0xeeeeee
		pixels:set(i, has_gaps and math.floor(i / 53) % 4 == 0 and 0 or 0xff000000 + value)
	end
	return { pixels = pixels, width = width, height = height }
end

local function decode(bytes)
	local decoded, why
	reader.open_image({ bytes = bytes }, function(picture, trouble)
		if not picture then why = trouble or "not opened" return end
		picture:read({}, function(image, read_trouble)
			decoded, why = image, read_trouble
			picture:close()
		end)
	end)
	local give_up = support.now_ms() + 30000
	while not decoded and not why and support.now_ms() < give_up do sockets.wait_for_events(100) end
	return assert(decoded, why)
end

local function assert_same_pixels(found, wanted)
	eq(found.width, wanted.width) eq(found.height, wanted.height)
	for i = 0, wanted.width * wanted.height - 1 do eq(found.pixels:get(i), wanted.pixels:get(i)) end
end

function T.bmp_and_qoi_keep_the_pixels()
	for _, has_gaps in ipairs({ false, true }) do
		local image = screenshot_like(211, 97, has_gaps)
		assert_same_pixels(decode(bmp_encoder.encode_binary_alpha_image_as_bmp(memory, image, never_pause)), image)
		assert_same_pixels(decode(qoi_encoder.encode_binary_alpha_image_as_qoi(memory, image, never_pause)), image)
		local decoded_here, has_transparent_pixels = qoi_decoder.decode_qoi_file(memory, qoi_encoder.encode_binary_alpha_image_as_qoi(memory, image, never_pause), never_pause)
		assert_same_pixels(assert(decoded_here), image)
		eq(has_transparent_pixels, has_gaps)
		assert_same_pixels(bmp_encoder.decode_bmp_written_by_bmp_encoder(memory, bmp_encoder.encode_binary_alpha_image_as_bmp(memory, image, never_pause)), image)
	end
end

-- Compressing a large screenshot takes more than a second, which mustn't be in one piece.
function T.png_with_fast_compression_keeps_the_pixels_and_pauses_while_it_is_compressed()
	local pause_count = 0
	for _, has_alpha in ipairs({ false, true }) do
		local image = screenshot_like(211, 97, has_alpha)
		local encoder = png_row_encoders(memory).create_row_encoder({ width = image.width, height = image.height, output_bits_per_channel = 8, is_gray = false, has_alpha = has_alpha, chunks = {}, is_fast_compression = true })
		local first_row = 0
		for _, row_count in ipairs({ 1, 50, 46 }) do
			encoder.encode_rows(function(y, channels)
				for x = 0, image.width - 1 do
					local pixel = image.pixels:get((first_row + y) * image.width + x)
					channels:set(x * 4, math.floor(pixel / 65536) % 256)
					channels:set(x * 4 + 1, math.floor(pixel / 256) % 256)
					channels:set(x * 4 + 2, pixel % 256)
					channels:set(x * 4 + 3, math.floor(pixel / 2 ^ 24))
				end
			end, row_count, function() end)
			first_row = first_row + row_count
		end
		assert_same_pixels(decode(encoder.finish_file(function() pause_count = pause_count + 1 end)), image)
		assert(pause_count > 2, pause_count)
	end
end

-- A storage on a file system in a table. has_encoder_process: one that is connected, and receives what the test hands it.
local function storage_in_memory(has_encoder_process)
	local files, set_placeholder_reader_call_count, write_failures, previews = {}, 0, {}, {}
	local encoder_process = { sent_bytes = "", handlers = nil }
	local storage = screenshot_draft_storages.create_screenshot_draft_storage({ screenshot_pixel_memory = memory, generate_placeholder_random_bytes = function(count) return ("r"):rep(count) end,
		screenshot_event_loop = { now_ms = function() return 0 end, schedule = function() end },
		start_screenshot_encoder_process = function()
			if not has_encoder_process then return nil, "none here" end
			return {}
		end,
		create_half_size_screenshot = image_halving.create_half_size_image, encode_screenshot_as_bmp = bmp_encoder.encode_binary_alpha_image_as_bmp, encode_screenshot_as_qoi = qoi_encoder.encode_binary_alpha_image_as_qoi,
		encode_screenshot_as_png = function(image, has_transparent_pixels) return (has_transparent_pixels and "transparent" or "opaque") .. " PNG of " .. image.width .. " by " .. image.height end, decode_screenshot_qoi = qoi_decoder.decode_qoi_file,
		read_draft_file = function(path) return files[path] end,
		replace_draft_file = function(path, bytes)
			files[path] = bytes
			return true
		end,
		set_placeholder_reader = function(_, read_placeholder)
			set_placeholder_reader_call_count = set_placeholder_reader_call_count + 1
			read_placeholder(function(preview) previews[#previews + 1] = preview end)
		end, report_draft_write_failure = function(why) write_failures[#write_failures + 1] = why end,
		compute_bytes_in_slices = function(compute_bytes, on_bytes_computed)
			local has_succeeded, computed = pcall(compute_bytes, never_pause)
			on_bytes_computed(has_succeeded and results.success(computed) or results.failed(computed))
			return { cancel = function() end }
		end,
		create_encoder_stream_link = function(_, handlers)
			encoder_process.handlers = handlers
			return { send = function(_, bytes) encoder_process.sent_bytes = encoder_process.sent_bytes .. bytes end, close = function() end }
		end })
	return storage, files, encoder_process, function() return set_placeholder_reader_call_count end, write_failures, previews
end

local function png_of(storage, path)
	local png_bytes
	storage.create_png_of_screenshot_draft(path, function(created, why) png_bytes = created or why end)
	return png_bytes
end

local function encode_message(bytes)
	local size = #bytes
	return string.char(size % 256, math.floor(size / 256) % 256, math.floor(size / 65536) % 256, 0) .. bytes
end

function T.without_an_encoder_process_the_draft_is_complete_from_the_start()
	for _, has_gaps in ipairs({ false, true }) do
		local image = screenshot_like(64, 8, has_gaps)
		local storage, files = storage_in_memory(false)
		local draft
		storage.prepare_screenshot_draft(image, function(prepared) draft = prepared end)
		eq(draft.draft_content, qoi_encoder.encode_binary_alpha_image_as_qoi(memory, image, never_pause))
		files.draft = draft.draft_content
		local stored_count = 0
		storage.wait_until_screenshot_draft_is_stored("draft", function(why)
			eq(why, nil)
			stored_count = stored_count + 1
		end)
		eq(stored_count, 1)
		eq(png_of(storage, "draft"), (has_gaps and "transparent" or "opaque") .. " PNG of 64 by 8")
		eq(files.draft, draft.draft_content)
	end
end

-- The window opens before the encoder process has written the file.
function T.a_draft_that_is_not_stored_yet_is_shown_and_handed_out_from_the_captured_pixels()
	for _, has_gaps in ipairs({ false, true }) do
		local image = screenshot_like(64, 40, has_gaps)
		local storage, files, encoder_process, set_placeholder_reader_call_count, write_failures = storage_in_memory(true)
		local draft
		storage.prepare_screenshot_draft(image, function(prepared) draft = prepared end)
		eq(draft, nil)
		encoder_process.handlers.on_data("+")
		files.draft = draft.draft_content
		eq(encoder_process.sent_bytes:sub(1, #draft.draft_content), draft.draft_content)
		draft.store_screenshot_draft_at("draft")
		eq(encoder_process.sent_bytes:sub(-9), "\5\0\0\0draft")
		assert_same_pixels(decode(storage.find_unencoded_screenshot_bmp(draft.draft_content)), image)
		local opened_bytes
		storage.wrap_image_opener_for_screenshot_placeholders(function(source, on_image_opened)
			opened_bytes = source.bytes
			on_image_opened({}, nil)
			return { cancel = function() end }
		end)({ bytes = draft.draft_content }, function() end)
		assert_same_pixels(decode(opened_bytes), image)
		eq(set_placeholder_reader_call_count(), 1)
		eq(png_of(storage, "draft"), (has_gaps and "transparent" or "opaque") .. " PNG of 64 by 40")
		local stored_count = 0
		storage.wait_until_screenshot_draft_is_stored("draft", function() stored_count = stored_count + 1 end)
		eq(stored_count, 0)
		local qoi_bytes = qoi_encoder.encode_binary_alpha_image_as_qoi(memory, image, never_pause)
		files.draft = qoi_bytes
		encoder_process.handlers.on_data(encode_message(qoi_bytes))
		encoder_process.handlers.on_ended()
		eq(stored_count, 1)
		eq(#write_failures, 0)
	end
end

-- A window scales the preview in one piece, which takes a quarter of a second for 3840 by 2160 pixels.
function T.the_preview_of_a_large_screenshot_is_smaller()
	for _, case in ipairs({ { 1920, 1080, 1920, 1080 }, { 2561, 1441, 1281, 721 } }) do
		local pixels = memory.UInt32s(case[1] * case[2])
		for i = 0, case[1] * case[2] - 1 do pixels:set(i, 0xff336699) end
		local storage, _, _, _, _, previews = storage_in_memory(false)
		local draft
		storage.prepare_screenshot_draft({ pixels = pixels, width = case[1], height = case[2] }, function(prepared) draft = prepared end)
		storage.wrap_image_opener_for_screenshot_placeholders(function(_, on_image_opened) on_image_opened({}, nil) end)({ bytes = draft.draft_content }, function() end)
		eq(previews[1].width, case[3]) eq(previews[1].height, case[4])
		eq(previews[1].full_width, case[1]) eq(previews[1].full_height, case[2])
		eq(previews[1].pixels:get(case[3] * case[4] - 1), 0xff336699)
	end
end

function T.the_app_stores_a_draft_whose_encoder_process_was_killed()
	for _, is_killed_before_the_path_is_known in ipairs({ false, true }) do
		local image = screenshot_like(64, 40, false)
		local storage, files, encoder_process = storage_in_memory(true)
		local draft
		storage.prepare_screenshot_draft(image, function(prepared) draft = prepared end)
		encoder_process.handlers.on_data("+")
		files.draft = draft.draft_content
		local stored_count = 0
		storage.wait_until_screenshot_draft_is_stored("draft", function(why)
			eq(why, nil)
			stored_count = stored_count + 1
		end)
		if is_killed_before_the_path_is_known then encoder_process.handlers.on_ended() end
		eq(stored_count, 0)
		draft.store_screenshot_draft_at("draft")
		if not is_killed_before_the_path_is_known then encoder_process.handlers.on_ended() end
		eq(files.draft, qoi_encoder.encode_binary_alpha_image_as_qoi(memory, image, never_pause))
		eq(stored_count, 1)
	end
end

function T.a_draft_that_cannot_be_written_says_why_to_whoever_waits_for_it()
	local image = screenshot_like(16, 8, false)
	local storage, files, encoder_process, _, write_failures = storage_in_memory(true)
	local draft, failure
	storage.prepare_screenshot_draft(image, function(prepared) draft = prepared end)
	encoder_process.handlers.on_data("+")
	files.draft = draft.draft_content
	draft.store_screenshot_draft_at("draft")
	storage.wait_until_screenshot_draft_is_stored("draft", function(why) failure = why end)
	encoder_process.handlers.on_data(encode_message("QOI file") .. encode_message("disk full"))
	encoder_process.handlers.on_ended()
	eq(failure, "disk full")
	eq(write_failures[1], "disk full")
end

return T
