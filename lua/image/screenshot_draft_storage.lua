-- Shows a new screenshot before it's encoded (docs/capture.md). Its draft file first holds a placeholder: the header of a QOI
-- file, and random bytes that tell it apart from every other file. An image that is opened from these bytes is read from the
-- captured pixels, as a BMP file, and the pixels themselves are drawn until its tiles are loaded. Meanwhile a worker process
-- encodes the pixels as QOI, which then takes the place of the placeholder. The draft on disk is broken only if the program is
-- killed before that.
local memories = require("bind.memory")
local pictures = require("image.image_reader")
--: local large_images = require("image.large_image")
local pixel_images = require("draw.pixel_image")
local results = require("results")
local sources = require("video.media_source")
local streams = require("net.streams")

-- A worker process that doesn't answer for this long is given up.
local WORKER_TIMEOUT_MS = 30000
local PLACEHOLDER_RANDOM_BYTE_COUNT = 16

local M = {}

-- start_qoi_encoding_worker: starts a process that gets the bytes of a BMP file, and answers with the length of a QOI file in 4
-- bytes, least significant first, and that file. encode_screenshot_as_qoi: used in this process if that fails.
-- report_draft_write_failure: gets why a draft file couldn't be written.
--: ScreenshotDraftStorageDependencies = {
--:   screenshot_pixel_memory = memories.Memory, screenshot_event_loop = results.EventLoop, generate_placeholder_random_bytes = Function({ Number }, { String }),
--:   start_qoi_encoding_worker = Function({}, { Optional(streams.Stream), Optional(String) }),
--:   encode_screenshot_as_bmp = Function({ memories.Memory, pixel_images.PixelImage }, { String }),
--:   encode_screenshot_as_qoi = Function({ memories.Memory, pixel_images.PixelImage }, { String }),
--:   read_draft_file = Function({ String }, { Optional(String) }), replace_draft_file = Function({ String, String }, { Boolean, Optional(String) }),
--:   set_placeholder_reader = Function({ large_images.ImageSource, large_images.PlaceholderReader }, {}),
--:   report_draft_write_failure = Function({ String }, {}),
--:   create_worker_stream_link = Function({ streams.Stream, streams.LinkHandlers }, { streams.Link }),
--: }
--: is_data_type(ScreenshotDraftStorageDependencies)
-- draft_placeholder_bytes: what the draft file has to hold at first.
-- store_screenshot_draft_at(path): call exactly once, with the path of the draft file once it's written, or nil if it couldn't be
-- created. Until then, is_storing_screenshot() is true.
--: PreparedScreenshotDraft = { draft_placeholder_bytes = String, store_screenshot_draft_at = Function({ Optional(String) }, {}) }
-- wrap_image_opener_for_screenshot_placeholders(open_image): an image opener that also opens the placeholders.
-- is_storing_screenshot(): the program mustn't end yet.
--: ScreenshotDraftStorage = {
--:   prepare_screenshot_draft = Function({ pixel_images.PixelImage }, { PreparedScreenshotDraft }),
--:   wrap_image_opener_for_screenshot_placeholders = Function({ Function({ sources.MediaSource, pictures.ImageOpenedCallback }, { pictures.Request }) }, { Function({ sources.MediaSource, pictures.ImageOpenedCallback }, { pictures.Request }) }), is_storing_screenshot = Function({}, { Boolean }),
--: }

local function encode_u32_big_endian(value)
	--: is(value, Number)
	--: returns(String)
	return string.char(math.floor(value / 2 ^ 24) % 256, math.floor(value / 65536) % 256, math.floor(value / 256) % 256, value % 256)
end

function M.create_screenshot_draft_storage(dependencies)
	--: is(dependencies, ScreenshotDraftStorageDependencies)
	--: returns(ScreenshotDraftStorage)
	local event_loop = dependencies.screenshot_event_loop
	--: UnencodedScreenshot = { bmp_bytes = String, captured_screen_image = pictures.Image }
	--: StoredScreenshot = { qoi_bytes = String, bmp_bytes = String, captured_screen_image = pictures.Image }
	--: extends(StoredScreenshot, UnencodedScreenshot)
	local screenshot_by_placeholder_bytes = {} --: is(screenshot_by_placeholder_bytes, Map(String, UnencodedScreenshot))
	local unstored_screenshot_count = 0
	-- The window that shows a screenshot opens it again once its draft file has changed, and then draws the pixels too, so that it
	-- doesn't go blank until the tiles are loaded. Kept for the last screenshot only, until it was opened once.
	local last_stored_screenshot = nil --: is(last_stored_screenshot, Optional(StoredScreenshot))

	-- Calls on_encoded once with the QOI file, from the worker process or, if that fails, from here. Never before it returns.
	local function encode_as_qoi(image, bmp_bytes, on_encoded)
		--: is(image, pixel_images.PixelImage); is(bmp_bytes, String); is(on_encoded, Function({ String }, {}))
		--: returns()
		local is_encoding_finished, worker_link = false, nil --: is(worker_link, Optional(streams.Link))
		local give_up_on_worker = function() end
		local function finish_encoding(qoi_bytes)
			--: is(qoi_bytes, Optional(String))
			--: returns()
			if is_encoding_finished then return end
			is_encoding_finished = true
			event_loop.schedule(give_up_on_worker, nil)
			local open_link = worker_link
			if open_link then open_link:close() end
			on_encoded(qoi_bytes or dependencies.encode_screenshot_as_qoi(dependencies.screenshot_pixel_memory, image))
		end
		give_up_on_worker = function() finish_encoding(nil) end
		local stream = dependencies.start_qoi_encoding_worker()
		if not stream then
			event_loop.schedule(give_up_on_worker, event_loop.now_ms())
			return
		end
		event_loop.schedule(give_up_on_worker, event_loop.now_ms() + WORKER_TIMEOUT_MS)
		local received_parts, received_byte_count, answer_byte_count = {}, 0, nil
		--: is(received_parts, List(String)); is(answer_byte_count, Optional(Number))
		local new_link = dependencies.create_worker_stream_link(stream, { on_data = function(data)
			received_parts[#received_parts + 1] = data
			received_byte_count = received_byte_count + #data
			if not answer_byte_count and received_byte_count >= 4 then
				local first, second, third, fourth = table.concat(received_parts):byte(1, 4)
				answer_byte_count = 4 + (first or 0) + (second or 0) * 256 + (third or 0) * 65536 + (fourth or 0) * 2 ^ 24
			end
			if answer_byte_count and received_byte_count >= answer_byte_count then finish_encoding(table.concat(received_parts):sub(5, answer_byte_count)) end
		end, on_ended = function() finish_encoding(nil) end, on_bytes_sent = nil })
		worker_link = new_link
		new_link:send(bmp_bytes)
	end

	local function prepare_screenshot_draft(image)
		--: is(image, pixel_images.PixelImage)
		--: returns(PreparedScreenshotDraft)
		local placeholder_bytes = "qoif" .. encode_u32_big_endian(image.width) .. encode_u32_big_endian(image.height) .. "\3\0" .. dependencies.generate_placeholder_random_bytes(PLACEHOLDER_RANDOM_BYTE_COUNT)
		local bmp_bytes = dependencies.encode_screenshot_as_bmp(dependencies.screenshot_pixel_memory, image)
		local captured_screen_image = { rgba16_pixels = nil, pixels = image.pixels, width = image.width, height = image.height, frame_number = 0, frame_duration_seconds = nil, frame_durations_seconds = nil, full_width = image.width, full_height = image.height, image_info = nil } --: is(captured_screen_image, pictures.Image)
		screenshot_by_placeholder_bytes[placeholder_bytes] = { bmp_bytes = bmp_bytes, captured_screen_image = captured_screen_image }
		unstored_screenshot_count = unstored_screenshot_count + 1
		local encoded_bytes, draft_path, is_draft_path_known = nil, nil, false
		--: is(encoded_bytes, Optional(String)); is(draft_path, Optional(String))
		local function write_draft_when_ready()
			--: returns()
			local qoi_bytes, path = encoded_bytes, draft_path
			if not qoi_bytes or not is_draft_path_known then return end
			unstored_screenshot_count = unstored_screenshot_count - 1
			-- A draft that was saved elsewhere or deleted meanwhile mustn't come back.
			if not path or dependencies.read_draft_file(path) ~= placeholder_bytes then
				screenshot_by_placeholder_bytes[placeholder_bytes] = nil
				return
			end
			local is_written, why = dependencies.replace_draft_file(path, qoi_bytes)
			-- Kept otherwise, so that the draft can still be opened while the program runs.
			if not is_written then return dependencies.report_draft_write_failure(why or "it can't be written") end
			screenshot_by_placeholder_bytes[placeholder_bytes] = nil
			last_stored_screenshot = { qoi_bytes = qoi_bytes, bmp_bytes = bmp_bytes, captured_screen_image = captured_screen_image }
		end
		encode_as_qoi(image, bmp_bytes, function(qoi_bytes)
			encoded_bytes = qoi_bytes
			write_draft_when_ready()
		end)
		return { draft_placeholder_bytes = placeholder_bytes, store_screenshot_draft_at = function(path)
			draft_path, is_draft_path_known = path, true
			write_draft_when_ready()
		end }
	end

	return { prepare_screenshot_draft = prepare_screenshot_draft, wrap_image_opener_for_screenshot_placeholders = function(open_image)
		return function(media_source, on_image_opened)
			local screenshot = media_source.bytes and screenshot_by_placeholder_bytes[media_source.bytes]
			local last_stored = last_stored_screenshot
			local captured_screen_image = screenshot and screenshot.captured_screen_image
			if last_stored and media_source.bytes == last_stored.qoi_bytes then
				captured_screen_image, last_stored_screenshot = last_stored.captured_screen_image, nil
			end
			if not captured_screen_image then return open_image(media_source, on_image_opened) end
			local pixels_to_draw = captured_screen_image
			return open_image(screenshot and { bytes = screenshot.bmp_bytes } or media_source, function(opened, why)
				if opened then dependencies.set_placeholder_reader(opened, function(give_placeholder) give_placeholder(pixels_to_draw) end) end
				on_image_opened(opened, why)
			end)
		end
	end, is_storing_screenshot = function() return unstored_screenshot_count > 0 end }
end

return M
