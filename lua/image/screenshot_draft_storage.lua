-- Keeps a new screenshot (docs/capture.md). An encoder process gets its pixels before its window opens, writes the draft file as
-- QOI, and goes on to do so if the app is killed. Until then the file holds a placeholder: the header of a QOI file, and random
-- bytes that tell it apart from every other file. What the app shows and hands out meanwhile comes from the pixels it has.
--
-- From the app to the encoder process: the placeholder, the pixels as a BMP file, then the length of the draft file's path in 4
-- bytes, least significant first, and the path. The process answers with one byte once it has the pixels, then the length of the
-- QOI file and that file, and only if the draft file can't be written, the length of the reason and the reason.
local memories = require("bind.memory")
local pictures = require("image.image_reader")
--: local large_images = require("image.large_image")
local pixel_images = require("draw.pixel_image")
local results = require("results")
local sources = require("video.media_source")
local streams = require("net.streams")

-- An encoder process that hasn't got the pixels after this long is given up.
local ENCODER_PROCESS_TIMEOUT_MS = 10000
local PLACEHOLDER_RANDOM_BYTE_COUNT = 16

local M = {}

local function encode_u32_big_endian(value)
	--: is(value, Number)
	--: returns(String)
	return string.char(math.floor(value / 2 ^ 24) % 256, math.floor(value / 65536) % 256, math.floor(value / 256) % 256, value % 256)
end

local function encode_u32_little_endian(value)
	--: is(value, Number)
	--: returns(String)
	return string.char(value % 256, math.floor(value / 256) % 256, math.floor(value / 65536) % 256, math.floor(value / 2 ^ 24) % 256)
end

-- start_screenshot_encoder_process: starts the process described above. The encode_ functions are used in this process.
--: ScreenshotDraftStorageDependencies = {
--:   screenshot_pixel_memory = memories.Memory, screenshot_event_loop = results.EventLoop, generate_placeholder_random_bytes = Function({ Number }, { String }),
--:   start_screenshot_encoder_process = Function({}, { Optional(streams.Stream), Optional(String) }),
--:   encode_screenshot_as_bmp = Function({ memories.Memory, pixel_images.PixelImage }, { String }),
--:   encode_screenshot_as_qoi = Function({ memories.Memory, pixel_images.PixelImage }, { String }),
--:   encode_screenshot_as_png = Function({ pixel_images.PixelImage, Boolean }, { String }),
--:   decode_screenshot_qoi = Function({ memories.Memory, String }, { Optional(pixel_images.PixelImage), Boolean, Optional(String) }),
--:   read_draft_file = Function({ String }, { Optional(String) }), replace_draft_file = Function({ String, String }, { Boolean, Optional(String) }),
--:   set_placeholder_reader = Function({ large_images.ImageSource, large_images.PlaceholderReader }, {}),
--:   report_draft_write_failure = Function({ String }, {}),
--:   create_encoder_stream_link = Function({ streams.Stream, streams.LinkHandlers }, { streams.Link }),
--: }
--: is_data_type(ScreenshotDraftStorageDependencies)
-- draft_content: what the draft file has to hold at first.
-- store_screenshot_draft_at(path): call exactly once, with the path of the draft file once it's written, or nil if it couldn't be
-- created.
--: PreparedScreenshotDraft = { draft_content = String, store_screenshot_draft_at = Function({ Optional(String) }, {}) }
-- prepare_screenshot_draft(image, on_prepared): on_prepared is called once, never before this returns.
-- wrap_image_opener_for_screenshot_placeholders(open_image): an image opener that also opens the placeholders.
-- find_unencoded_screenshot_bmp(bytes): if bytes are a placeholder, the screenshot as a BMP file.
-- convert_screenshot_draft_to_png(path): before a draft file is given away. Does nothing if the file isn't a screenshot that
-- is stored as QOI or not stored yet. Returns why it can't be done.
--: ScreenshotDraftStorage = {
--:   prepare_screenshot_draft = Function({ pixel_images.PixelImage, Function({ PreparedScreenshotDraft }, {}) }, {}),
--:   wrap_image_opener_for_screenshot_placeholders = Function({ Function({ sources.MediaSource, pictures.ImageOpenedCallback }, { pictures.Request }) }, { Function({ sources.MediaSource, pictures.ImageOpenedCallback }, { pictures.Request }) }),
--:   find_unencoded_screenshot_bmp = Function({ String }, { Optional(String) }),
--:   convert_screenshot_draft_to_png = Function({ String }, { Optional(String) }),
--: }

function M.create_screenshot_draft_storage(dependencies)
	--: is(dependencies, ScreenshotDraftStorageDependencies)
	--: returns(ScreenshotDraftStorage)
	local event_loop, memory = dependencies.screenshot_event_loop, dependencies.screenshot_pixel_memory
	--: CapturedScreenshot = { bmp_bytes = String, captured_screen_image = pictures.Image, qoi_bytes = Optional(String) }
	-- Kept for the screenshots that may not be stored yet, and the last one: a window opens its draft again once the file changed.
	local screenshot_by_placeholder_bytes = {} --: is(screenshot_by_placeholder_bytes, Map(String, CapturedScreenshot))

	local function find_screenshot_with_qoi_bytes(bytes)
		--: is(bytes, String)
		--: returns(Optional(CapturedScreenshot))
		for _, screenshot in pairs(screenshot_by_placeholder_bytes) do
			if screenshot.qoi_bytes == bytes then return screenshot end
		end
		return nil
	end

	local function prepare_screenshot_draft(image, on_prepared)
		--: is(image, pixel_images.PixelImage); is(on_prepared, Function({ PreparedScreenshotDraft }, {}))
		--: returns()
		local placeholder_bytes = "qoif" .. encode_u32_big_endian(image.width) .. encode_u32_big_endian(image.height) .. "\3\0" .. dependencies.generate_placeholder_random_bytes(PLACEHOLDER_RANDOM_BYTE_COUNT)
		local bmp_bytes = dependencies.encode_screenshot_as_bmp(memory, image)
		local captured_screen_image = { rgba16_pixels = nil, pixels = image.pixels, width = image.width, height = image.height, frame_number = 0, frame_duration_seconds = nil, frame_durations_seconds = nil, full_width = image.width, full_height = image.height, image_info = nil } --: is(captured_screen_image, pictures.Image)
		local screenshot = { bmp_bytes = bmp_bytes, captured_screen_image = captured_screen_image, qoi_bytes = nil } --: is(screenshot, CapturedScreenshot)
		for earlier_placeholder_bytes, earlier in pairs(screenshot_by_placeholder_bytes) do
			if earlier.qoi_bytes then screenshot_by_placeholder_bytes[earlier_placeholder_bytes] = nil end
		end
		screenshot_by_placeholder_bytes[placeholder_bytes] = screenshot

		local encoder_link = nil --: is(encoder_link, Optional(streams.Link))
		local is_prepared = false
		local give_up_on_encoder_process = function() end
		-- Without an encoder process, the file is complete from the start.
		local function prepare_without_encoder_process()
			--: returns()
			local qoi_bytes = dependencies.encode_screenshot_as_qoi(memory, image)
			screenshot.qoi_bytes = qoi_bytes
			on_prepared({ draft_content = qoi_bytes, store_screenshot_draft_at = function() end })
		end
		give_up_on_encoder_process = function()
			if is_prepared then return end
			is_prepared = true
			event_loop.schedule(give_up_on_encoder_process, nil)
			local open_link = encoder_link
			if open_link then open_link:close() end
			prepare_without_encoder_process()
		end
		local stream = dependencies.start_screenshot_encoder_process()
		if not stream then
			event_loop.schedule(give_up_on_encoder_process, event_loop.now_ms())
			return
		end
		event_loop.schedule(give_up_on_encoder_process, event_loop.now_ms() + ENCODER_PROCESS_TIMEOUT_MS)
		local received_parts, received_byte_count, has_acknowledgement, has_qoi_bytes = {}, 0, false, false
		--: is(received_parts, List(String))
		local function read_message(received, offset)
			--: is(received, String); is(offset, Number)
			--: returns(Optional(String))
			if #received < offset + 4 then return nil end
			local first, second, third, fourth = received:byte(offset + 1, offset + 4)
			local size = (first or 0) + (second or 0) * 256 + (third or 0) * 65536 + (fourth or 0) * 2 ^ 24
			if #received < offset + 4 + size then return nil end
			return received:sub(offset + 5, offset + 4 + size)
		end
		local new_link = dependencies.create_encoder_stream_link(stream, { on_data = function(data)
			received_parts[#received_parts + 1] = data
			received_byte_count = received_byte_count + #data
			if not has_acknowledgement then
				has_acknowledgement, is_prepared = true, true
				event_loop.schedule(give_up_on_encoder_process, nil)
				on_prepared({ draft_content = placeholder_bytes, store_screenshot_draft_at = function(path)
					local open_link = encoder_link
					if not open_link then return end
					if not path then
						open_link:close()
						return
					end
					open_link:send(encode_u32_little_endian(#path) .. path)
				end })
			end
			if not has_qoi_bytes then
				local qoi_bytes = read_message(table.concat(received_parts), 1)
				if qoi_bytes then
					screenshot.qoi_bytes, has_qoi_bytes = qoi_bytes, true
				end
			end
		end, on_ended = function()
			if not has_acknowledgement then return give_up_on_encoder_process() end
			local received, qoi_bytes = table.concat(received_parts), screenshot.qoi_bytes
			local failure = qoi_bytes and read_message(received, 5 + #qoi_bytes)
			if failure then dependencies.report_draft_write_failure(failure) end
		end, on_bytes_sent = nil })
		encoder_link = new_link
		new_link:send(placeholder_bytes .. bmp_bytes)
	end

	local function convert_screenshot_draft_to_png(path)
		--: is(path, String)
		--: returns(Optional(String))
		local content = dependencies.read_draft_file(path)
		if not content or content:sub(1, 4) ~= "qoif" then return nil end
		local screenshot = screenshot_by_placeholder_bytes[content]
		local png_bytes
		if screenshot then
			local captured = screenshot.captured_screen_image
			local image = { pixels = captured.pixels, width = captured.width, height = captured.height } --: is(image, pixel_images.PixelImage)
			png_bytes = dependencies.encode_screenshot_as_png(image, screenshot.bmp_bytes:byte(29) == 32)
		else
			local image, has_transparent_pixels, why = dependencies.decode_screenshot_qoi(memory, content)
			if not image then return why end
			png_bytes = dependencies.encode_screenshot_as_png(image, has_transparent_pixels)
		end
		local is_written, why = dependencies.replace_draft_file(path, png_bytes)
		if not is_written then return why or "it can't be written" end
		return nil
	end

	return { prepare_screenshot_draft = prepare_screenshot_draft, convert_screenshot_draft_to_png = convert_screenshot_draft_to_png,
		find_unencoded_screenshot_bmp = function(bytes)
			local screenshot = screenshot_by_placeholder_bytes[bytes]
			return screenshot and screenshot.bmp_bytes
		end,
		wrap_image_opener_for_screenshot_placeholders = function(open_image)
			return function(media_source, on_image_opened)
				local bytes = media_source.bytes
				local unencoded = bytes and screenshot_by_placeholder_bytes[bytes]
				local screenshot = unencoded or bytes and find_screenshot_with_qoi_bytes(bytes)
				if not screenshot then return open_image(media_source, on_image_opened) end
				return open_image(unencoded and { bytes = unencoded.bmp_bytes } or media_source, function(opened, why)
					if opened then dependencies.set_placeholder_reader(opened, function(give_placeholder) give_placeholder(screenshot.captured_screen_image) end) end
					on_image_opened(opened, why)
				end)
			end
		end }
end

return M
