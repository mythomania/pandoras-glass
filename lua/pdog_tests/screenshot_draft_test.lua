-- What a screenshot is written as: BMP (draw.bmp_encoder) and QOI (draw.qoi_encoder, draw.qoi_decoder), which the image reader has to read with the
-- same pixels, PNG with fast compression (draw.png_row_encoder), and the draft file that holds it (image.screenshot_draft_storage).
local bmp_encoder = require("draw.bmp_encoder")
local pictures = require("image.image_reader")
local png_row_encoders = require("draw.png_row_encoder")
local qoi_decoder = require("draw.qoi_decoder")
local qoi_encoder = require("draw.qoi_encoder")
local screenshot_draft_storages = require("image.screenshot_draft_storage")
local streams = require("net.streams")
local support = ...
local eq, memory = support.eq, support.memory
local T = {}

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
		assert_same_pixels(decode(bmp_encoder.encode_binary_alpha_image_as_bmp(memory, image)), image)
		assert_same_pixels(decode(qoi_encoder.encode_binary_alpha_image_as_qoi(memory, image)), image)
		local decoded_here, has_transparent_pixels = qoi_decoder.decode_qoi_file(memory, qoi_encoder.encode_binary_alpha_image_as_qoi(memory, image))
		assert_same_pixels(assert(decoded_here), image)
		eq(has_transparent_pixels, has_gaps)
		assert_same_pixels(bmp_encoder.decode_bmp_written_by_bmp_encoder(memory, bmp_encoder.encode_binary_alpha_image_as_bmp(memory, image)), image)
	end
end

function T.png_with_fast_compression_keeps_the_pixels()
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
		assert_same_pixels(decode(encoder.finish_file()), image)
	end
end

-- A storage on a file system in a table. has_encoder_process: one that is connected, and receives what the test hands it.
local function storage_in_memory(has_encoder_process)
	local files, set_placeholder_reader_call_count = {}, 0
	local encoder_process = { sent_bytes = "", handlers = nil }
	local storage = screenshot_draft_storages.create_screenshot_draft_storage({ screenshot_pixel_memory = memory, generate_placeholder_random_bytes = function(count) return ("r"):rep(count) end,
		screenshot_event_loop = { now_ms = function() return 0 end, schedule = function(run, at) if at and not has_encoder_process then run() end end },
		start_screenshot_encoder_process = function()
			if not has_encoder_process then return nil, "none here" end
			return {}
		end,
		encode_screenshot_as_bmp = bmp_encoder.encode_binary_alpha_image_as_bmp, encode_screenshot_as_qoi = qoi_encoder.encode_binary_alpha_image_as_qoi,
		encode_screenshot_as_png = function(image) return "PNG of " .. image.width .. " by " .. image.height end, decode_screenshot_qoi = qoi_decoder.decode_qoi_file,
		read_draft_file = function(path) return files[path] end,
		replace_draft_file = function(path, bytes)
			files[path] = bytes
			return true
		end,
		set_placeholder_reader = function() set_placeholder_reader_call_count = set_placeholder_reader_call_count + 1 end, report_draft_write_failure = fail,
		create_encoder_stream_link = function(_, handlers)
			encoder_process.handlers = handlers
			return { send = function(_, bytes) encoder_process.sent_bytes = encoder_process.sent_bytes .. bytes end, close = function() end }
		end })
	return storage, files, encoder_process, function() return set_placeholder_reader_call_count end
end

local function prepare(storage, image)
	local prepared
	storage.prepare_screenshot_draft(image, function(draft) prepared = draft end)
	return prepared
end

function T.without_an_encoder_process_the_draft_is_complete_from_the_start()
	local image = screenshot_like(16, 8, false)
	local storage, files = storage_in_memory(false)
	local draft = assert(prepare(storage, image))
	eq(draft.draft_content, qoi_encoder.encode_binary_alpha_image_as_qoi(memory, image))
	files.draft = draft.draft_content
	eq(storage.convert_screenshot_draft_to_png("draft"), nil)
	eq(files.draft, "PNG of 16 by 8")
end

-- The window opens before the encoder process has written the file.
function T.a_draft_that_is_not_stored_yet_is_shown_and_handed_out_from_the_captured_pixels()
	local image = screenshot_like(64, 40, false)
	local storage, files, encoder_process, set_placeholder_reader_call_count = storage_in_memory(true)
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
	eq(storage.convert_screenshot_draft_to_png("draft"), nil)
	eq(files.draft, "PNG of 64 by 40")
end

return T
