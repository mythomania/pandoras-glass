-- What a screenshot is written as: BMP (draw.bmp_encoder) and QOI (draw.qoi_encoder), which the image reader has to read with the
-- same pixels, PNG with fast compression (draw.png_row_encoder), and the draft file that holds it (image.screenshot_draft_storage).
local bmp_encoder = require("draw.bmp_encoder")
local pictures = require("image.image_reader")
local png_row_encoders = require("draw.png_row_encoder")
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

-- A storage without a worker process, on a file system in a table.
local function storage_in_memory()
	local files, scheduled, set_placeholder_reader_call_count = {}, {}, 0
	local storage = screenshot_draft_storages.create_screenshot_draft_storage({ screenshot_pixel_memory = memory, generate_placeholder_random_bytes = function(count) return ("r"):rep(count) end,
		screenshot_event_loop = { now_ms = function() return 0 end, schedule = function(run, at) scheduled[run] = at end },
		start_qoi_encoding_worker = function() return nil, "none here" end,
		encode_screenshot_as_bmp = bmp_encoder.encode_binary_alpha_image_as_bmp, encode_screenshot_as_qoi = qoi_encoder.encode_binary_alpha_image_as_qoi,
		read_draft_file = function(path) return files[path] end,
		replace_draft_file = function(path, bytes)
			files[path] = bytes
			return true
		end,
		set_placeholder_reader = function() set_placeholder_reader_call_count = set_placeholder_reader_call_count + 1 end, report_draft_write_failure = fail, create_worker_stream_link = streams.create_link })
	return storage, files, function()
		local due = {}
		for run in pairs(scheduled) do due[#due + 1] = run end
		scheduled = {}
		for _, run in ipairs(due) do run() end
	end, function() return set_placeholder_reader_call_count end
end

function T.the_draft_gets_the_qoi_file_unless_it_is_gone()
	local image = screenshot_like(16, 8, false)
	local qoi_bytes = qoi_encoder.encode_binary_alpha_image_as_qoi(memory, image)
	for _, is_deleted in ipairs({ false, true }) do
		local storage, files, run_scheduled = storage_in_memory()
		local draft = storage.prepare_screenshot_draft(image)
		files.draft = draft.draft_placeholder_bytes
		draft.store_screenshot_draft_at("draft")
		eq(storage.is_storing_screenshot(), true)
		if is_deleted then files.draft = nil end
		run_scheduled()
		eq(storage.is_storing_screenshot(), false)
		eq(files.draft, not is_deleted and qoi_bytes or nil)
	end
end

function T.the_placeholder_opens_as_the_captured_pixels()
	local image = screenshot_like(64, 40, false)
	local storage = storage_in_memory()
	local draft = storage.prepare_screenshot_draft(image)
	local opened_bytes
	storage.wrap_image_opener_for_screenshot_placeholders(function(source)
		opened_bytes = source.bytes
		return { cancel = function() end }
	end)({ bytes = draft.draft_placeholder_bytes }, function() end)
	assert_same_pixels(decode(opened_bytes), image)
end

-- The window opens the draft again once it has changed.
function T.the_stored_file_is_drawn_from_the_captured_pixels_once()
	local image = screenshot_like(64, 40, false)
	local storage, files, run_scheduled, set_placeholder_reader_call_count = storage_in_memory()
	local draft = storage.prepare_screenshot_draft(image)
	files.draft = draft.draft_placeholder_bytes
	draft.store_screenshot_draft_at("draft")
	run_scheduled()
	local open_through_storage = storage.wrap_image_opener_for_screenshot_placeholders(function(_, on_image_opened)
		reader.open_image({ bytes = files.draft }, on_image_opened)
		return { cancel = function() end }
	end)
	for _, wanted_call_count in ipairs({ 1, 1 }) do
		local is_opened = false
		open_through_storage({ bytes = files.draft }, function(picture)
			is_opened = true
			if picture then picture:close() end
		end)
		local give_up = support.now_ms() + 30000
		while not is_opened and support.now_ms() < give_up do sockets.wait_for_events(100) end
		eq(set_placeholder_reader_call_count(), wanted_call_count)
	end
end

return T
