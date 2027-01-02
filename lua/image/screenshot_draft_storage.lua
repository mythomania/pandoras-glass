-- Keeps a new screenshot (docs/capture.md). An encoder process gets its pixels before its window opens, writes the draft file as
-- QOI, and goes on to do so if the app is killed. Until then the file holds a placeholder: the header of a QOI file, and random
-- bytes that tell it apart from every other file. What the app shows and hands out meanwhile comes from the pixels it has.
--
-- The app itself only encodes in short slices, as it goes on to react to the person meanwhile.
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
-- What a window shows of the screenshot until it has read its pixels is scaled in one piece, without reacting to anything
-- meanwhile. This is about 1920 by 1080.
local MAX_PREVIEW_PIXEL_COUNT = 2 ^ 21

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

-- start_screenshot_encoder_process: starts the process described above. The encode_ functions and decode_screenshot_qoi are used in
-- this process, and call their last parameter regularly, so that they can be paused there. encode_screenshot_as_png: its second
-- parameter is whether a pixel is transparent.
-- compute_bytes_in_slices(compute_bytes, on_bytes_computed): runs compute_bytes(pause) without blocking the event loop: it can be
-- interrupted whenever it calls pause(). on_bytes_computed is never called before this returns.
--: ScreenshotDraftStorageDependencies = {
--:   screenshot_pixel_memory = memories.Memory, screenshot_event_loop = results.EventLoop, generate_placeholder_random_bytes = Function({ Number }, { String }),
--:   start_screenshot_encoder_process = Function({}, { Optional(streams.Stream), Optional(String) }),
--:   encode_screenshot_as_bmp = Function({ memories.Memory, pixel_images.PixelImage, Function({}, {}) }, { String }),
--:   encode_screenshot_as_qoi = Function({ memories.Memory, pixel_images.PixelImage, Function({}, {}) }, { String }),
--:   encode_screenshot_as_png = Function({ pixel_images.PixelImage, Boolean, Function({}, {}) }, { String }),
--:   create_half_size_screenshot = Function({ memories.Memory, pixel_images.PixelImage, Function({}, {}) }, { pixel_images.PixelImage }),
--:   decode_screenshot_qoi = Function({ memories.Memory, String, Function({}, {}) }, { Optional(pixel_images.PixelImage), Boolean, Optional(String) }),
--:   read_draft_file = Function({ String }, { Optional(String) }), replace_draft_file = Function({ String, String }, { Boolean, Optional(String) }),
--:   set_placeholder_reader = Function({ large_images.ImageSource, large_images.PlaceholderReader }, {}),
--:   report_draft_write_failure = Function({ String }, {}),
--:   create_encoder_stream_link = Function({ streams.Stream, streams.LinkHandlers }, { streams.Link }),
--:   compute_bytes_in_slices = Function({ Function({ Function({}, {}) }, { String }), results.ResultCallback(String) }, { results.Operation }),
--: }
--: is_data_type(ScreenshotDraftStorageDependencies)
-- draft_content: what the draft file has to hold at first.
-- store_screenshot_draft_at(path): call exactly once, with the path of the draft file once it's written, or nil if it couldn't be
-- created.
--: PreparedScreenshotDraft = { draft_content = String, store_screenshot_draft_at = Function({ Optional(String) }, {}) }
-- prepare_screenshot_draft(image, on_prepared): on_prepared(the draft, ""), or on_prepared(nil, why), is called once, never before this
-- returns.
-- wrap_image_opener_for_screenshot_placeholders(open_image): an image opener that also opens the placeholders.
-- find_unencoded_screenshot_bmp(bytes): if bytes are a placeholder, the screenshot as a BMP file.
-- wait_until_screenshot_draft_is_stored(path, on_stored): on_stored(nil) once the file doesn't hold a placeholder, which can be at
-- once, or on_stored(why it can't be written). A draft file mustn't be moved before, as the process writes it where it was created.
-- create_png_of_screenshot_draft(path, on_png_created): on_png_created(the whole screenshot as a PNG file), or on_png_created(nil, why)
--: ScreenshotDraftStorage = {
--:   prepare_screenshot_draft = Function({ pixel_images.PixelImage, Function({ Optional(PreparedScreenshotDraft), String }, {}) }, {}),
--:   wrap_image_opener_for_screenshot_placeholders = Function({ Function({ sources.MediaSource, pictures.ImageOpenedCallback }, { pictures.Request }) }, { Function({ sources.MediaSource, pictures.ImageOpenedCallback }, { pictures.Request }) }),
--:   find_unencoded_screenshot_bmp = Function({ String }, { Optional(String) }),
--:   wait_until_screenshot_draft_is_stored = Function({ String, Function({ Optional(String) }, {}) }, {}),
--:   create_png_of_screenshot_draft = Function({ String, Function({ Optional(String), String }, {}) }, {}),
--: }

--: StoredScreenshotDraftAccess = {
--:   wait_until_screenshot_draft_is_stored = Function({ String, Function({ Optional(String) }, {}) }, {}),
--:   create_png_of_screenshot_draft = Function({ String, Function({ Optional(String), String }, {}) }, {}),
--: }
--: is_data_type(StoredScreenshotDraftAccess); extends(ScreenshotDraftStorage, StoredScreenshotDraftAccess)

function M.create_screenshot_draft_storage(dependencies)
	--: is(dependencies, ScreenshotDraftStorageDependencies)
	--: returns(ScreenshotDraftStorage)
	local event_loop, memory = dependencies.screenshot_event_loop, dependencies.screenshot_pixel_memory
	-- on_screenshot_stored: nil once the file is written, or can't be.
	--: CapturedScreenshot = { bmp_bytes = String, captured_screen_image = pixel_images.PixelImage, screenshot_preview_image = pictures.Image, qoi_bytes = Optional(String), on_screenshot_stored = Optional(List(Function({ Optional(String) }, {}))) }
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

	local function encode_as_qoi_in_slices(image, on_encoded)
		--: is(image, pixel_images.PixelImage); is(on_encoded, Function({ Optional(String), String }, {}))
		--: returns()
		dependencies.compute_bytes_in_slices(function(pause) return dependencies.encode_screenshot_as_qoi(memory, image, pause) end, function(encoded)
			if encoded.discriminator ~= "done" then return on_encoded(nil, results.error_message_from_result(encoded)) end
			on_encoded(encoded.value, "")
		end)
	end

	local function begin_preparing_draft(image, preview, bmp_bytes, on_prepared)
		--: is(image, pixel_images.PixelImage); is(preview, pixel_images.PixelImage); is(bmp_bytes, String); is(on_prepared, Function({ Optional(PreparedScreenshotDraft), String }, {}))
		--: returns()
		local placeholder_bytes = "qoif" .. encode_u32_big_endian(image.width) .. encode_u32_big_endian(image.height) .. "\3\0" .. dependencies.generate_placeholder_random_bytes(PLACEHOLDER_RANDOM_BYTE_COUNT)
		local screenshot_preview_image = { rgba16_pixels = nil, pixels = preview.pixels, width = preview.width, height = preview.height, frame_number = 0, frame_duration_seconds = nil, frame_durations_seconds = nil, full_width = image.width, full_height = image.height, image_info = nil } --: is(screenshot_preview_image, pictures.Image)
		local screenshot = { bmp_bytes = bmp_bytes, captured_screen_image = image, screenshot_preview_image = screenshot_preview_image, qoi_bytes = nil, on_screenshot_stored = {} } --: is(screenshot, CapturedScreenshot)
		for earlier_placeholder_bytes, earlier in pairs(screenshot_by_placeholder_bytes) do
			if earlier.qoi_bytes and not earlier.on_screenshot_stored then screenshot_by_placeholder_bytes[earlier_placeholder_bytes] = nil end
		end
		screenshot_by_placeholder_bytes[placeholder_bytes] = screenshot
		local function tell_stored(why)
			--: is(why, Optional(String))
			--: returns()
			local waiting = screenshot.on_screenshot_stored
			screenshot.on_screenshot_stored = nil
			for _, on_stored in ipairs(waiting or {}) do on_stored(why) end
		end

		local encoder_link, draft_path = nil, nil --: is(encoder_link, Optional(streams.Link)); is(draft_path, Optional(String))
		local is_prepared = false
		-- After the encoder process was killed.
		local function store_from_this_process(path)
			--: is(path, String)
			--: returns()
			encode_as_qoi_in_slices(image, function(qoi_bytes, why)
				if not qoi_bytes then
					dependencies.report_draft_write_failure(why)
					return tell_stored(why)
				end
				screenshot.qoi_bytes = qoi_bytes
				-- A draft that was saved elsewhere or deleted meanwhile is left alone.
				if dependencies.read_draft_file(path) ~= placeholder_bytes then return tell_stored(nil) end
				local is_written, write_failure = dependencies.replace_draft_file(path, qoi_bytes)
				if not is_written then dependencies.report_draft_write_failure(write_failure or "it can't be written") end
				tell_stored(not is_written and (write_failure or "it can't be written") or nil)
			end)
		end
		-- The window only opens once the draft file can be complete, as nothing would complete it if the app was killed.
		local function prepare_without_encoder_process()
			--: returns()
			if is_prepared then return end
			is_prepared = true
			event_loop.schedule(prepare_without_encoder_process, nil)
			local open_link = encoder_link
			encoder_link = nil
			if open_link then open_link:close() end
			encode_as_qoi_in_slices(image, function(qoi_bytes, why)
				if not qoi_bytes then return on_prepared(nil, why) end
				screenshot.qoi_bytes, screenshot.on_screenshot_stored = qoi_bytes, nil
				on_prepared({ draft_content = qoi_bytes, store_screenshot_draft_at = function() end }, "")
			end)
		end
		local stream = dependencies.start_screenshot_encoder_process()
		if not stream then return prepare_without_encoder_process() end
		event_loop.schedule(prepare_without_encoder_process, event_loop.now_ms() + ENCODER_PROCESS_TIMEOUT_MS)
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
		local is_ended = false
		local new_link = dependencies.create_encoder_stream_link(stream, { on_data = function(data)
			if is_prepared and not has_acknowledgement then return end
			received_parts[#received_parts + 1] = data
			received_byte_count = received_byte_count + #data
			if not has_acknowledgement then
				has_acknowledgement, is_prepared = true, true
				event_loop.schedule(prepare_without_encoder_process, nil)
				on_prepared({ draft_content = placeholder_bytes, store_screenshot_draft_at = function(path)
					draft_path = path
					local open_link = encoder_link
					if not path then
						if open_link then open_link:close() end
						return tell_stored(nil)
					end
					if is_ended or not open_link then return store_from_this_process(path) end
					open_link:send(encode_u32_little_endian(#path) .. path)
				end }, "")
			end
			if not has_qoi_bytes then
				local qoi_bytes = read_message(table.concat(received_parts), 1)
				if qoi_bytes then
					screenshot.qoi_bytes, has_qoi_bytes = qoi_bytes, true
				end
			end
		end, on_ended = function()
			is_ended = true
			if not has_acknowledgement then return prepare_without_encoder_process() end
			local received, qoi_bytes = table.concat(received_parts), screenshot.qoi_bytes
			if not qoi_bytes then
				-- It was killed. Before the path is known, store_screenshot_draft_at goes on from here.
				if draft_path then store_from_this_process(draft_path) end
				return
			end
			local failure = read_message(received, 5 + #qoi_bytes)
			if failure then dependencies.report_draft_write_failure(failure) end
			tell_stored(failure)
		end, on_bytes_sent = nil })
		encoder_link = new_link
		new_link:send(placeholder_bytes)
		new_link:send(bmp_bytes)
	end

	local function prepare_screenshot_draft(image, on_prepared)
		--: is(image, pixel_images.PixelImage); is(on_prepared, Function({ Optional(PreparedScreenshotDraft), String }, {}))
		--: returns()
		local preview = image
		dependencies.compute_bytes_in_slices(function(pause)
			while preview.width * preview.height > MAX_PREVIEW_PIXEL_COUNT do preview = dependencies.create_half_size_screenshot(memory, preview, pause) end
			return dependencies.encode_screenshot_as_bmp(memory, image, pause)
		end, function(encoded)
			if encoded.discriminator ~= "done" then return on_prepared(nil, results.error_message_from_result(encoded)) end
			begin_preparing_draft(image, preview, encoded.value, on_prepared)
		end)
	end

	local function create_png_of_screenshot_draft(path, on_png_created)
		--: is(path, String); is(on_png_created, Function({ Optional(String), String }, {}))
		--: returns()
		local content = dependencies.read_draft_file(path)
		if not content then return on_png_created(nil, "the screenshot can't be read") end
		local screenshot = screenshot_by_placeholder_bytes[content]
		dependencies.compute_bytes_in_slices(function(pause)
			if screenshot then
				-- Its BMP file has an alpha channel only if a pixel is transparent: the masks for that make its header longer.
				return dependencies.encode_screenshot_as_png(screenshot.captured_screen_image, screenshot.bmp_bytes:byte(15) == 108, pause)
			end
			local image, has_transparent_pixels, why = dependencies.decode_screenshot_qoi(memory, content, pause)
			if not image then error(why or "the screenshot can't be read", 0) end
			return dependencies.encode_screenshot_as_png(image, has_transparent_pixels, pause)
		end, function(encoded)
			if encoded.discriminator ~= "done" then return on_png_created(nil, results.error_message_from_result(encoded)) end
			on_png_created(encoded.value, "")
		end)
	end

	return { prepare_screenshot_draft = prepare_screenshot_draft, create_png_of_screenshot_draft = create_png_of_screenshot_draft,
		wait_until_screenshot_draft_is_stored = function(path, on_stored)
			local content = dependencies.read_draft_file(path)
			local screenshot = content and screenshot_by_placeholder_bytes[content]
			local waiting = screenshot and screenshot.on_screenshot_stored
			if waiting then
				waiting[#waiting + 1] = on_stored
				return
			end
			on_stored(screenshot and "the screenshot couldn't be written" or nil)
		end,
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
					if opened then dependencies.set_placeholder_reader(opened, function(give_placeholder) give_placeholder(screenshot.screenshot_preview_image) end) end
					on_image_opened(opened, why)
				end)
			end
		end }
end

return M
