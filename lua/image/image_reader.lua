-- Pictures from files: JPEG, PNG, WebP, AVIF, GIF, TIFF, BMP and what else FFmpeg reads. It does so in locked processes
-- (sandboxed_process.process, image.sandboxed_image_decoder), and if one of those dies or takes too long, that's an error here. docs/media.md has the reasons.
--
--   pictures(opts) -> { open, read }; opts: { files, memory, socket, root, start, now_ms, libraries }: as video.video has them. The small FFmpeg reads
--     all pictures. The full one is only for the first picture of a film, which can be had here, too. drawings: what draws files without pixels, or nil: a Drawings, whose module of a locked process
--     answers the same questions as image.sandboxed_image_decoder. containers: what takes the image out of a file that holds one in another format, or nil: a image.flattened_reading
--   open(from, done): from: { path } or { bytes }. done(picture, why) gets the Picture, or nil and why. Whoever has one closes it: it
--     has an open file, and it can have a process that keeps the picture decoded
--     open(from, done, known): with what is known of it from an earlier time, a Known, done has it at once, and it's only decoded when something is read. If it turns out to be another one,
--     reading fails. format, lengths, profile and problem are there after the first time that something was read
--   read(from, options, done): opens it, reads it once and closes it. For many pictures at once, such as a list. options: as Picture:read's
--
-- Nothing here waits. `done` is called while the program waits for something else; and what asks gives back a request,
-- whose cancel() makes that nobody hears of it any more. At most four processes work at a time, and the others wait their turn, in the
-- order in which they were asked for.
--
--   Picture:
--     width, height: as it's meant to be seen, which can be turned from how it's stored
--     format: as FFmpeg calls it, such as "mjpeg", "png" and "av1"
--     count: how many pictures it has, one after the other; lengths: how long each is seen (seconds), or nil if there's only one
--     finest: 0, or below that if it has no pixels: it can be read 2^-finest times as large as it is, and is as sharp then. image.mipmap_tiles
--     enlarged: how many times as large as its file says width and height are, 1 unless `from` had `enlarged` and it has no pixels. `finest` is 0 then
--     has_alpha: whether it can have transparent pixels
--     profile: the ICC profile, a String, or nil
--     bits: per color, as it's stored, 32 for numbers with a point; is_gray: it has no other colors
--     numbers: its colors by the numbers of ITU-T H.273, "primaries curve", if they aren't sRGB and no profile says what they are; or nil
--     problem: that a part of it may be broken, of the first one if there are several, or why its colors aren't exact, or what of the file isn't shown; or nil
--     shows_preview: it's only a small preview of the image, as its file holds no other; `problem` says so
--     is_packed: it's the image inside a file of another format (opts.containers), so the file itself isn't one that the reader of `format` takes
--     read(options, done): done(image, why). options, all optional:
--       number: which of its pictures, from 0
--       part: { x, y, width, height }: only this part of it
--       size: { width, height } of the image; or fit: { width, height }: as large as it fits in there, but not larger than the part is, if it has pixels
--       is_mean: true: where it gets smaller, each pixel is the mean of those that it covers, and nothing beside the part is needed for it
--       is_stored: true for the colors as they are in the file, whatever they mean, and not multiplied by the alpha: for a program that
--         changes the picture. An image like that isn't one to draw
--       is_deep: true: as is_stored, but with 16 bits per color, in `deep` of the image: red, green, blue and alpha of each pixel. Its `px` is empty. The size can't be a different one
--     close(): what was asked for and isn't there yet never comes
--   Image: { px, w, h }, as draw.list's image takes them; and { number, length, lengths }; and { width, height }: the picture's; and of: a Known, for the next time that it's opened
--
-- An image has the colors of sRGB with 8 bits. More bits in the file are rounded, unless `is_deep` is asked for.
local colors = require("image.colors")
local files = require("files.file_system")
local display_conversion = require("image.display_conversion")
local image_orientation = require("image.orientation")
local memories = require("bind.memory")
local sandboxed_process = require("sandboxed_process.process")
local raster = require("draw.raster")
local event_loop = require("event_loop")
local video_libraries = require("video.libraries")
local open_media_source = require("video.video_source")

local floor, max, min = math.floor, math.max, math.min

local M = {}

-- For how long a process may calculate until it's ready, and for one question (ms, all threads together).
local MAX_START_CPU_MS, MAX_REQUEST_CPU_MS = 20000, 120000
-- What a process may have: addresses, and shared memory. The largest pictures need 4 bytes for each pixel in one piece, and some for the file.
local DECODER_LIMITS = { max_memory_bytes = 2 ^ 32, max_shared_memory_bytes = 2 ^ 27 }
--: is(DECODER_LIMITS, sandboxed_process.SandboxLimits)
-- How many processes work at a time. Beyond that, one that has nothing to do is ended for another one. Only those of animations stay, up to MOST_MOVING in all, since a new one would
-- have to decode everything from the first picture again.
local MAX_ACTIVE_PROCESSES, MAX_PROCESSES = 4, 12
-- The most pixels that a process gives at once, and that an image has.
local MAX_BAND_PIXELS, MAX_IMAGE_PIXELS = 2 ^ 22, 2 ^ 28
-- For how long this side calculates until the program can do something else (ms), and after how many pixels it looks.
local MAX_SLICE_MS, PIXELS_PER_TIME_CHECK = 4, 65536
local MAX_INFO_BYTES = 2 ^ 25
-- Of a drawing. With it, a tile of image.mipmap_tiles is made of whole pixels.
local MIN_VECTOR_MIPMAP_LEVEL = -9

--: ImageReaderOptions = { files = files.Files, memory = memories.Memory, root = String, event_loop = event_loop.WaitableEventLoop, start_process = Function({ sandboxed_process.SandboxedProcessOptions }, { Optional(sandboxed_process.SandboxedProcess), Optional(String) }), now_ms = Function({}, { Number }), libraries = Optional(video_libraries.Libraries), vector_image_renderer = Optional(VectorImageRenderer), embedded_image_extractor = Optional(EmbeddedImageExtractor) }
-- begins: whether a file that begins with these bytes holds an image. take(file, fit, done): done(bytes, why, taken): the file of that image. fit: of a Picture that is read once: a small one is enough for this
--: ExtractedImageInfo = { display_warning = Optional(String), width = Optional(Number), height = Optional(Number) }
--: EmbeddedImageExtractor = { can_extract_from = Function({ String }, { Boolean }), extract_image = Function({ files.File, Optional(ImageSize), Function({ Optional(String), Optional(String), Optional(ExtractedImageInfo) }, {}) }, {}) }
-- begins: whether a file that begins with these bytes is one. prepare: its process has said what it lacks: puts it together with the file, for another process. read: for pictures in it, or nil if it is itself
-- in another one, as that could go on without end
--: ReadEmbeddedImage = Function({ String, ImageSize, Function({ Optional(Image) }, {}) }, {})
--: VectorImageRenderer = { module_name = String, process_limits = sandboxed_process.SandboxLimits, max_request_cpu_ms = Number, matches_first_bytes = Function({ String }, { Boolean }), prepare_file = Function({ String, String, Optional(ReadEmbeddedImage), Function({ String }, {}) }, {}) }
--: ImageSize = { width = Number, height = Number }
--: local Limits = sandboxed_process.SandboxLimits
-- render_overlay(area): Returns the pixels to draw over this area of an image, in pixels as displayed. Premultiplied 0xAARRGGBB in sRGB, one for each pixel
-- of the image.
--: RenderOverlay = Function({ image_orientation.ImageRectangle }, { memories.UInt32s })
--: ImageReadOptions = { frame_number = Optional(Number), crop_rectangle = Optional(image_orientation.ImageRectangle), output_size = Optional(ImageSize), max_output_size = Optional(ImageSize), should_keep_stored_colors = Optional(Boolean), should_average_pixels = Optional(Boolean), should_read_16_bit_channels = Optional(Boolean) }
--: ImageInfo = { width = Number, height = Number, frame_count = Number, has_alpha = Boolean, finest_mipmap_level = Optional(Number) }
--: Image = { rgba16_pixels = Optional(memories.UInt16s), px = memories.UInt32s, w = Number, h = Number, frame_number = Number, frame_duration_seconds = Optional(Number), frame_durations_seconds = Optional(List(Number)), full_width = Number, full_height = Number, image_info = Optional(ImageInfo) }
--: extends(Image, raster.Image)

-- Of whoever asked for something. ends: what cancelling does besides, or nil.
local Request = {}
Request.__index = Request

local function create_request()
	--: returns(Request)
	return setmetatable({ is_canceled = false, on_cancel = nil }, Request)
end
function Request:cancel()
	--: returns()
	if self.is_canceled then return end
	self.is_canceled = true
	local on_cancel = self.on_cancel
	if on_cancel then on_cancel() end
end

local OpenImage = {}
OpenImage.__index = OpenImage

--: ImageReadCallback = Function({ Optional(Image), Optional(String) }, {})
-- run: does it, with a process that knows the picture, and calls the function when it's done, whatever came of it. failed: gets why
-- it couldn't begin.
--: ImageReadJob = { request = Request, max_output_size = Optional(ImageSize), run_job = Function({ sandboxed_process.SandboxedProcess, Function({}, {}) }, {}), on_start_failed = Function({ Optional(String) }, {}) }
-- All pictures of a program. waiting: those that have jobs, in the order of these. working: how many processes there are.
--: ImageReaderPool = { options = ImageReaderOptions, waiting_images = List(OpenImage), images_with_process = List(OpenImage) }

local start_waiting_jobs

-- Processes -----------------------------------------------------------------

local function remove_image(images, image)
	--: is(images, List(OpenImage))
	--: is(image, OpenImage)
	--: returns()
	for i = #images, 1, -1 do
		if images[i] == image then table.remove(images, i) end
	end
end

local function stop_process(self)
	--: is(self, OpenImage)
	--: returns()
	local process = self.process
	self.process = nil
	remove_image(self.pool.images_with_process, self)
	if process then process:close() end
end

-- What "about" of image.sandboxed_image_decoder wrote.
local function parse_image_info(self, info_text, icc_profile_bytes)
	--: is(self, OpenImage)
	--: is(info_text, String)
	--: is(icc_profile_bytes, Optional(String))
	--: returns()
	local fields = {}
	--: is(fields, List(String))
	for text in info_text:gmatch("(%Z*)%z") do fields[#fields + 1] = text end
	local stored_width, stored_height, exif_orientation = tonumber(fields[1]), tonumber(fields[2]), tonumber(fields[3])
	if not stored_width or not stored_height or not exif_orientation or not (stored_width >= 1 and stored_height >= 1 and stored_width <= 2 ^ 24 and stored_height <= 2 ^ 24 and stored_width % 1 == 0 and stored_height % 1 == 0 and stored_width * stored_height <= 2 ^ 32)
		or not (exif_orientation >= 1 and exif_orientation <= 8 and exif_orientation % 1 == 0) or #fields ~= 11 then
		error("the decoder returned invalid data", 0)
	end
	local frame_durations_seconds = {}
	--: is(frame_durations_seconds, List(Number))
	for duration_text in (fields[8] or ""):gmatch("%S+") do
		local seconds = tonumber(duration_text)
		frame_durations_seconds[#frame_durations_seconds + 1] = seconds and seconds >= 0 and seconds < 2 ^ 32 and seconds or 0
	end
	local expected_info = self.expected_image_info
	local width, height = exif_orientation > 4 and stored_height or stored_width, exif_orientation > 4 and stored_width or stored_height
	if expected_info and (expected_info.width ~= width or expected_info.height ~= height or expected_info.frame_count ~= max(1, #frame_durations_seconds) or expected_info.has_alpha ~= (fields[4] == "1")) then error("the file now contains a different image", 0) end
	self.stored_width, self.stored_height, self.exif_orientation = stored_width, stored_height, exif_orientation
	self.width, self.height = width, height
	self.has_alpha, self.has_separate_alpha, self.format = fields[4] == "1", fields[5] == "1", fields[6] or ""
	self.frame_count, self.frame_durations_seconds = max(1, #frame_durations_seconds), #frame_durations_seconds > 1 and frame_durations_seconds or nil
	self.display_warning, self.icc_profile_bytes = fields[7] ~= "" and fields[7] or nil, icc_profile_bytes
	self.bits_per_channel, self.is_grayscale, self.cicp_color_codes = tonumber(fields[9]) or 8, fields[10] == "1", not icc_profile_bytes and (fields[11] or ""):match("^%d+ %d+$") or nil
	self.color_conversion = nil
	if icc_profile_bytes then
		local color_conversion, error_message = colors.create_color_conversion(icc_profile_bytes, self.pool.options.memory)
		self.color_conversion = color_conversion
		if error_message then self.display_warning = self.display_warning or "its colors may be inaccurate: " .. error_message end
	end
end

-- Has the process say what is in the file, then goes on. done(why, lacks, wants): lacks: as "about" of image.sandboxed_image_decoder says it; wants: what `prepare` of Drawings gets, or nil.
local function request_image_info(self, process, max_output_size, callback)
	--: is(self, OpenImage)
	--: is(process, sandboxed_process.SandboxedProcess)
	--: is(max_output_size, Optional(ImageSize))
	--: is(callback, Function({ Optional(String), Number, Optional(String) }, {}))
	--: returns()
	local vector_image_renderer = self.is_drawn and self.pool.options.vector_image_renderer or nil
	local function clamp_to_integer(value) return min(2 ^ 30, max(1, floor(value))) end
	process:send_request({ max_output_size and clamp_to_integer(max_output_size.width) or 0, max_output_size and clamp_to_integer(max_output_size.height) or 0, self.is_small and 1 or 0 }, "read_info", self.step_ms, function(response, error_message)
		if not response then return callback(error_message or "it can't be read", 0) end
		local missing_library_code = response.numbers[3] or 0
		if missing_library_code > 0 then return callback("this file can't be read", missing_library_code) end
		local info_byte_count, profile_byte_count = response.numbers[1] or -1, response.numbers[2] or -1
		if info_byte_count < 0 or profile_byte_count < 0 or info_byte_count + profile_byte_count > MAX_INFO_BYTES then return callback("the decoder returned invalid data", 0) end
		local needed_files_byte_count, finest_mipmap_level = vector_image_renderer and response.numbers[4] or 0, vector_image_renderer and response.numbers[5] or 0
		if needed_files_byte_count < 0 or needed_files_byte_count > (vector_image_renderer and vector_image_renderer.process_limits.max_shared_memory_bytes or 0) or finest_mipmap_level < MIN_VECTOR_MIPMAP_LEVEL or finest_mipmap_level > 0 then return callback("the decoder returned invalid data", 0) end
		local shared_bytes = self.pool.options.memory.Bytes(info_byte_count + profile_byte_count + needed_files_byte_count)
		if not process:read_from_shared_memory(0, shared_bytes) then return callback("the decoder returned invalid data", 0) end
		local is_valid, parse_error = pcall(function()
			parse_image_info(self, shared_bytes:text(0, info_byte_count), profile_byte_count > 0 and shared_bytes:text(info_byte_count, profile_byte_count) or nil)
		end)
		local enlargement_factor = self.from.enlarged
		if is_valid and enlargement_factor and finest_mipmap_level < 0 then
			local enlarged_width, enlarged_height = floor(self.width * enlargement_factor + 0.5), floor(self.height * enlargement_factor + 0.5)
			if not (enlargement_factor >= 1 and enlarged_width <= 2 ^ 24 and enlarged_height <= 2 ^ 24 and enlarged_width * enlarged_height <= 2 ^ 40) then return callback("the image would be too large", 0) end
			self.enlargement_factor, finest_mipmap_level = enlargement_factor, 0
			local is_turned = self.exif_orientation > 4
			self.width, self.height, self.stored_width, self.stored_height = enlarged_width, enlarged_height, is_turned and enlarged_height or enlarged_width, is_turned and enlarged_width or enlarged_height
			self.finest_mipmap_level = finest_mipmap_level
			return process:send_request({ self.stored_width, self.stored_height }, "enlarge", self.step_ms, function(enlarge_response, enlarge_error)
				callback(not enlarge_response and (enlarge_error or "it can't be read") or nil, 0, enlarge_response and needed_files_byte_count > 0 and shared_bytes:text(info_byte_count + profile_byte_count, needed_files_byte_count) or nil)
			end)
		end
		self.finest_mipmap_level = finest_mipmap_level
		callback(not is_valid and (parse_error or "") or nil, 0, is_valid and needed_files_byte_count > 0 and shared_bytes:text(info_byte_count + profile_byte_count, needed_files_byte_count) or nil)
	end)
end

local function start_job(self)
	--: is(self, OpenImage)
	local pool = self.pool
	local job = table.remove(self.jobs, 1)
	if not job then return end
	self.is_busy, self.running = true, job.request
	local has_ended = false
	local function finish_job()
		if has_ended then return end
		has_ended = true
		self.is_busy, self.running, job.request.on_cancel = false, nil, nil
		if self.is_once then self:close() end
		pool.options.event_loop.schedule(function() start_waiting_jobs(pool) end, 0)
	end
	local function fail_job(error_message)
		--: is(error_message, Optional(String))
		--: returns()
		if has_ended then return end
		-- The next one gets a new one.
		stop_process(self)
		if not job.request.is_canceled then job.on_start_failed(error_message) end
		finish_job()
	end
	-- What nobody else wants needn't come to its end.
	if self.is_once then
		job.request.on_cancel = function()
			--: returns()
			stop_process(self)
			finish_job()
		end
	end
	local process = self.process
	if process and not process:find_exit_error_message() then return job.run_job(process, finish_job) end
	if process then stop_process(self) end
	local input_file, open_error = self.file, nil
	if not input_file then
		input_file, open_error = open_media_source(pool.options.files, self.from)
		if not input_file then return fail_job(open_error) end
		self.file = input_file
	end
	local job_file = input_file
	--: is(job_file, files.File)
	local vector_image_renderer, embedded_image_extractor = pool.options.vector_image_renderer, pool.options.embedded_image_extractor
	local first_bytes = (vector_image_renderer and not self.is_drawn or embedded_image_extractor and not self.is_extracted) and input_file:bytes(0, 4096)
	local first_text = first_bytes and first_bytes:text(0, first_bytes:size()) or ""
	if vector_image_renderer and not self.is_drawn and vector_image_renderer.matches_first_bytes(first_text) then self.is_drawn = true end
	local libraries = pool.options.libraries
	local minimal_library = libraries and libraries.minimal_library
	local function find_full_library()
		--: returns(Optional(String), Optional(String))
		if not libraries then return "ffmpeg" end
		return libraries.find_full_library()
	end
	local start_with_library
	-- With what the process of a drawing lacks. Meanwhile it has none, so that the pictures in it can be read.
	local function prepare_vector_image(needed_files)
		--: is(needed_files, String)
		--: returns()
		local file_bytes, renderer = job_file:bytes(0, job_file:size() or 0), vector_image_renderer
		if not file_bytes or not renderer then return fail_job("it can't be read") end
		stop_process(self)
		self.is_prepared = true
		renderer.prepare_file(file_bytes:text(0, file_bytes:size()), needed_files, not self.is_embedded and self.read_embedded_image or nil, function(bytes)
			if has_ended then return end
			if self.is_closed or job.request.is_canceled then return finish_job() end
			local prepared_file, error_message = pool.options.files.in_memory("film", bytes)
			if not prepared_file then return fail_job(error_message) end
			job_file:close()
			job_file, self.file = prepared_file, prepared_file
			start_with_library("")
		end)
	end
	function start_with_library(library)
		--: is(library, String)
		--: returns()
		self.library, self.is_small = library, library == minimal_library
		local renderer = self.is_drawn and vector_image_renderer or nil
		self.step_ms = renderer and renderer.max_request_cpu_ms or MAX_REQUEST_CPU_MS
		local process_options = renderer and { module_folder_path = pool.options.root .. "/lua/", module_name = renderer.module_name, libraries = {}, input_file = job_file, readable_file_paths = {}, limits = renderer.process_limits, max_start_cpu_ms = MAX_START_CPU_MS } or { module_folder_path = pool.options.root .. "/lua/", module_name = "image/sandboxed_image_decoder", libraries = { library }, input_file = job_file, readable_file_paths = {},
			limits = DECODER_LIMITS, max_start_cpu_ms = MAX_START_CPU_MS }
		--: is(process_options, sandboxed_process.SandboxedProcessOptions)
		local new_process, error_message = pool.options.start_process(process_options)
		if not new_process then return fail_job(error_message) end
		self.process = new_process
		pool.images_with_process[#pool.images_with_process + 1] = self
		request_image_info(self, new_process, job.max_output_size, function(info_error, missing_library_code, needed_files)
			--: is(info_error, Optional(String)); is(missing_library_code, Number); is(needed_files, Optional(String))
			if missing_library_code > 0 and not has_ended and not job.request.is_canceled then
				local full_library, library_error = find_full_library()
				if full_library then
					stop_process(self)
					return start_with_library(full_library)
				end
				-- What can be read but not decoded is a film.
				if missing_library_code == 2 then info_error = library_error end
			end
			if info_error then return fail_job(info_error) end
			self.display_warning = self.note or self.display_warning
			if needed_files and not self.is_prepared and not has_ended and not job.request.is_canceled then return prepare_vector_image(needed_files) end
			if job.request.is_canceled then return finish_job() end
			job.run_job(new_process, finish_job)
		end)
	end
	local function start_decoder()
		--: returns()
		if self.is_drawn then return start_with_library("") end
		local library, library_error = self.library or minimal_library, nil
		if not library then library, library_error = find_full_library() end
		if not library then return fail_job(library_error) end
		start_with_library(library)
	end
	if not embedded_image_extractor or self.is_extracted or not embedded_image_extractor.can_extract_from(first_text) then return start_decoder() end
	-- From here on the file is the image that was in it.
	embedded_image_extractor.extract_image(job_file, self.is_once and job.max_output_size or nil, function(bytes, error_message, extracted_info)
		--: is(extracted_info, Optional(ExtractedImageInfo))
		if has_ended then return end
		if self.is_closed or job.request.is_canceled then return finish_job() end
		local extracted_file, extraction_error = nil, error_message --: is(extracted_file, Optional(files.File))
		if bytes then extracted_file, extraction_error = pool.options.files.in_memory("film", bytes) end
		if not extracted_file then return fail_job(extraction_error) end
		job_file:close()
		job_file, self.file, self.is_extracted = extracted_file, extracted_file, true
		local width, height = extracted_info and extracted_info.width, extracted_info and extracted_info.height
		local full_size = width and height and { width = width, height = height } or nil --: is(full_size, Optional(ImageSize))
		self.note, self.full_size = extracted_info and extracted_info.display_warning, full_size
		self.shows_preview = self.note ~= nil
		start_decoder()
	end)
end

function start_waiting_jobs(pool)
	--: is(pool, ImageReaderPool)
	--: returns()
	local waiting_images = pool.waiting_images
	local i = 1
	while i <= #waiting_images do
		local waiting_image = waiting_images[i]
		if not waiting_image then return end
		local job = waiting_image.jobs[1]
		while job and job.request.is_canceled do
			table.remove(waiting_image.jobs, 1)
			job = waiting_image.jobs[1]
		end
		if not job or waiting_image.is_closed then
			table.remove(waiting_images, i)
		elseif waiting_image.is_busy then
			i = i + 1
		else
			local busy_count = 0
			for _, other_image in ipairs(pool.images_with_process) do if other_image.is_busy then busy_count = busy_count + 1 end end
			if busy_count >= MAX_ACTIVE_PROCESSES then return end
			if not waiting_image.process and #pool.images_with_process >= MAX_ACTIVE_PROCESSES then
				-- The one that has done nothing for longest.
				local idle_image, idle_animation = nil, nil --: is(idle_image, Optional(OpenImage)); is(idle_animation, Optional(OpenImage))
				for _, other_image in ipairs(pool.images_with_process) do
					if not other_image.is_busy then
						if other_image.frame_count > 1 then idle_animation = idle_animation or other_image else idle_image = idle_image or other_image end
					end
				end
				if not idle_image and #pool.images_with_process >= MAX_PROCESSES then idle_image = idle_animation end
				if idle_image then stop_process(idle_image) end
			end
			if waiting_image.process then
				remove_image(pool.images_with_process, waiting_image)
				pool.images_with_process[#pool.images_with_process + 1] = waiting_image
			end
			table.remove(waiting_images, i)
			if waiting_image.jobs[2] then waiting_images[#waiting_images + 1] = waiting_image end
			start_job(waiting_image)
		end
	end
end

local function add_job(self, job)
	--: is(self, OpenImage)
	--: is(job, ImageReadJob)
	--: returns()
	local pool = self.pool
	self.jobs[#self.jobs + 1] = job
	if #self.jobs == 1 then pool.waiting_images[#pool.waiting_images + 1] = self end
	-- Never before whoever asks has the request.
	pool.options.event_loop.schedule(function() start_waiting_jobs(pool) end, 0)
end

-- Reading -------------------------------------------------------------------

local function check_integer(value, minimum, maximum, value_label)
	--: is(minimum, Number)
	--: is(maximum, Number)
	--: is(value_label, String)
	--: is(value, Number)
	--: returns(Number)
	if not (value >= minimum and value <= maximum and value % 1 == 0) then error(value_label .. " can't be " .. value, 0) end
	return value
end

-- Which part of the picture is wanted and how large, as it's seen. Raises an error if that isn't in it.
local function get_requested_rectangle(self, options)
	--: is(self, OpenImage)
	--: is(options, ImageReadOptions)
	--: returns(image_orientation.ImageRectangle, Number, Number)
	check_integer(options.frame_number or 0, 0, self.frame_count - 1, "the number of a picture")
	local full_rectangle = { x = 0, y = 0, width = self.width, height = self.height }
	--: is(full_rectangle, image_orientation.ImageRectangle)
	local crop_rectangle = options.crop_rectangle or full_rectangle
	check_integer(crop_rectangle.x, 0, self.width - 1, "the left of a part") check_integer(crop_rectangle.y, 0, self.height - 1, "the top of a part")
	check_integer(crop_rectangle.width, 1, self.width - crop_rectangle.x, "the width of a part") check_integer(crop_rectangle.height, 1, self.height - crop_rectangle.y, "the height of a part")
	local output_width, output_height, max_output_size = crop_rectangle.width, crop_rectangle.height, options.max_output_size
	if options.output_size then
		output_width, output_height = options.output_size.width, options.output_size.height
	elseif max_output_size then
		local scale = min(2 ^ -self.finest_mipmap_level, max_output_size.width / output_width, max_output_size.height / output_height)
		if not (scale > 0) then error("a picture can't fit in " .. max_output_size.width .. "x" .. max_output_size.height, 0) end
		output_width, output_height = max(1, floor(output_width * scale + 0.5)), max(1, floor(output_height * scale + 0.5))
	end
	check_integer(output_width, 1, 2 ^ 24, "the width of an image") check_integer(output_height, 1, 2 ^ 24, "the height of an image")
	if output_width * output_height > MAX_IMAGE_PIXELS then error("an image can't have " .. output_width .. "x" .. output_height .. " pixels", 0) end
	return crop_rectangle, output_width, output_height
end

-- As get_rows and finish, for 16 bits per color: puts the rows into deep, turned. first: where the first pixel goes. done(nil), or done(why).
local function read_16_bit_rows(self, process, first_row, row_count, width, rgba16_pixels, first_offset, column_step, row_step, callback)
	--: is(self, OpenImage); is(process, sandboxed_process.SandboxedProcess); is(first_row, Number); is(row_count, Number); is(width, Number); is(rgba16_pixels, memories.UInt16s); is(first_offset, Number); is(column_step, Number); is(row_step, Number); is(callback, Function({ Optional(String) }, {}))
	--: returns()
	local memory = self.pool.options.memory
	process:send_request({ first_row, row_count, 0 }, "read_rows", self.step_ms, function(response, error_message)
		if not response then return callback(error_message or "the image can't be read") end
		local rgba16_rows = memory.UInt16s(width * row_count * 4)
		if not process:read_from_shared_memory(0, rgba16_rows:bytes()) then return callback("the image can't be read") end
		for y = 0, row_count - 1 do
			for x = 0, width - 1 do
				local offset, destination_offset = (y * width + x) * 4, (first_offset + y * row_step + x * column_step) * 4
				rgba16_pixels:set(destination_offset, rgba16_rows:get(offset)) rgba16_pixels:set(destination_offset + 1, rgba16_rows:get(offset + 1)) rgba16_pixels:set(destination_offset + 2, rgba16_rows:get(offset + 2)) rgba16_pixels:set(destination_offset + 3, rgba16_rows:get(offset + 3))
			end
		end
		if not self.has_separate_alpha then return callback(nil) end
		process:send_request({ first_row, row_count, 1 }, "read_rows", self.step_ms, function(alpha_response, alpha_error)
			local alpha_rows = memory.UInt16s(width * row_count)
			if not alpha_response then return callback(alpha_error or "the image can't be read") end
			if not process:read_from_shared_memory(0, alpha_rows:bytes()) then return callback("the image can't be read") end
			for y = 0, row_count - 1 do
				for x = 0, width - 1 do rgba16_pixels:set((first_offset + y * row_step + x * column_step) * 4 + 3, alpha_rows:get(y * width + x)) end
			end
			callback(nil)
		end)
	end)
end

-- Asks for some rows of the piece. done(pixels, alpha, why).
local function read_rows(self, process, first_row, row_count, width, callback)
	--: is(self, OpenImage)
	--: is(process, sandboxed_process.SandboxedProcess)
	--: is(first_row, Number)
	--: is(row_count, Number)
	--: is(width, Number)
	--: is(callback, Function({ Optional(memories.UInt32s), Optional(memories.Bytes), Optional(String) }, {}))
	--: returns()
	local memory = self.pool.options.memory
	process:send_request({ first_row, row_count, 0 }, "read_rows", self.step_ms, function(response, error_message)
		if not response then return callback(nil, nil, error_message) end
		local argb_rows = memory.UInt32s(width * row_count)
		if not process:read_from_shared_memory(0, argb_rows:bytes()) then return callback(nil, nil, "the image can't be read") end
		if not self.has_separate_alpha then return callback(argb_rows, nil, nil) end
		process:send_request({ first_row, row_count, 1 }, "read_rows", self.step_ms, function(alpha_response, alpha_error)
			local alpha_rows = memory.Bytes(width * row_count)
			if not alpha_response then return callback(nil, nil, alpha_error) end
			if not process:read_from_shared_memory(0, alpha_rows) then return callback(nil, nil, "the image can't be read") end
			callback(argb_rows, alpha_rows, nil)
		end)
	end)
end

local read_pixels
function read_pixels(self, process, options, request, callback)
	--: is(self, OpenImage)
	--: is(process, sandboxed_process.SandboxedProcess)
	--: is(options, ImageReadOptions)
	--: is(request, Request)
	--: is(callback, ImageReadCallback)
	--: returns()
	local reader_options = self.pool.options
	local memory, now_ms, schedule = reader_options.memory, reader_options.now_ms, reader_options.event_loop.schedule
	local crop_rectangle, output_width, output_height = get_requested_rectangle(self, options)
	local exif_orientation, color_conversion, has_16_bit_channels = self.exif_orientation, not options.should_keep_stored_colors and self.color_conversion or nil, options.should_read_16_bit_channels == true
	if has_16_bit_channels and (output_width ~= crop_rectangle.width or output_height ~= crop_rectangle.height) then error("an image with 16 bits per color can't have a different size", 0) end
	local rgba16_pixels = has_16_bit_channels and memory.UInt16s(output_width * output_height * 4) or nil
	-- From here on as it's stored: turned the other way.
	local stored_output_width, stored_output_height, stored_part_width, stored_part_height = output_width, output_height, crop_rectangle.width, crop_rectangle.height
	if exif_orientation > 4 then stored_output_width, stored_output_height, stored_part_width, stored_part_height = output_height, output_width, stored_part_height, stored_part_width end
	local stored_rectangle = image_orientation.stored_from_displayed_rectangle(exif_orientation, self.stored_width, self.stored_height, crop_rectangle)
	local first_offset, column_step, row_step = image_orientation.get_pixel_steps(exif_orientation, stored_output_width, stored_output_height)

	-- The mean of pixels that are transparent isn't what FFmpeg makes of them. But most pictures that could have some don't, above all GIFs. So FFmpeg makes it first, which is much
	-- faster, and only if a pixel comes out as partly transparent, it's made again here, from then on at once.
	local is_downscaled = not self.is_drawn and self.has_alpha and stored_output_width <= stored_part_width and stored_output_height <= stored_part_height and (stored_output_width < stored_part_width or stored_output_height < stored_part_height)
	local should_downscale_here = is_downscaled and (self.has_partly_transparent_pixels or self.has_separate_alpha or not options.should_average_pixels)
	local should_check_transparency = is_downscaled and not should_downscale_here
	local requested_width, requested_height = should_downscale_here and stored_part_width or stored_output_width, should_downscale_here and stored_part_height or stored_output_height
	local px = memory.UInt32s(has_16_bit_channels and 0 or output_width * output_height)
	local downscaler = should_downscale_here and display_conversion.create_image_reducer(memory, stored_part_width, stored_part_height, stored_output_width, stored_output_height) or nil
	local band_height = max(1, floor(MAX_BAND_PIXELS / requested_width))

	-- alpha_row: The alpha if it's stored separately, or nil. offset: Where the first pixel goes.
	local function write_row(argb_row, alpha_row, count, offset)
		--: is(argb_row, memories.UInt32s); is(alpha_row, Optional(memories.Bytes)); is(count, Number); is(offset, Number)
		--: returns()
		if options.should_keep_stored_colors then return display_conversion.write_stored_row(argb_row, alpha_row, count, px, offset, column_step) end
		display_conversion.write_displayed_row(argb_row, alpha_row, count, color_conversion, px, offset, column_step)
	end
	local function report_image()
		local frame_number, frame_durations_seconds, full_size = options.frame_number or 0, self.frame_durations_seconds, self.full_size
		callback({ rgba16_pixels = rgba16_pixels, px = px, w = output_width, h = output_height, frame_number = frame_number, frame_duration_seconds = frame_durations_seconds and frame_durations_seconds[frame_number + 1] or nil, frame_durations_seconds = frame_durations_seconds, full_width = full_size and full_size.width or self.width, full_height = full_size and full_size.height or self.height,
			image_info = not full_size and { width = self.width, height = self.height, frame_count = self.frame_count, has_alpha = self.has_alpha, finest_mipmap_level = self.finest_mipmap_level } or nil })
	end
	-- Goes through count rows, a few at a time.
	local function process_rows(row_count, process_row, width, rows_callback)
		--: is(row_count, Number)
		--: is(process_row, Function({ Number }, {}))
		--: is(width, Number)
		--: is(rows_callback, Function({}, {}))
		--: returns()
		local next_row, rows_per_time_check = 0, max(1, floor(PIXELS_PER_TIME_CHECK / width))
		local function run_slice()
			if request.is_canceled then return rows_callback() end
			local slice_end_ms = now_ms() + MAX_SLICE_MS
			while next_row < row_count do
				process_row(next_row)
				next_row = next_row + 1
				if next_row % rows_per_time_check == 0 and now_ms() >= slice_end_ms and next_row < row_count then return schedule(run_slice, 0) end
			end
			rows_callback()
		end
		run_slice()
	end
	local function read_band(first_row)
		--: is(first_row, Number)
		--: returns()
		if request.is_canceled then return callback(nil) end
		if first_row >= requested_height then
			if not downscaler then return report_image() end
			return process_rows(stored_output_height, function(y) write_row(downscaler.output_pixels:subarray(y * stored_output_width, stored_output_width), nil, stored_output_width, first_offset + y * row_step) end, stored_output_width, report_image)
		end
		local row_count = min(band_height, requested_height - first_row)
		if rgba16_pixels then
			return read_16_bit_rows(self, process, first_row, row_count, requested_width, rgba16_pixels, first_offset + first_row * row_step, column_step, row_step, function(error_message)
				if error_message then return callback(nil, error_message) end
				schedule(function() read_band(first_row + row_count) end, 0)
			end)
		end
		read_rows(self, process, first_row, row_count, requested_width, function(argb_rows, alpha_rows, error_message)
			if not argb_rows then return callback(nil, error_message) end
			if should_check_transparency and display_conversion.has_partial_transparency(argb_rows, row_count * requested_width) then
				self.has_partly_transparent_pixels = true
				return read_pixels(self, process, options, request, callback)
			end
			process_rows(row_count, function(y)
				local argb_row, alpha_row = argb_rows:subarray(y * requested_width, requested_width), alpha_rows and alpha_rows:subarray(y * requested_width, requested_width)
				if downscaler then
					downscaler:add_row(argb_row, alpha_row)
				else
					write_row(argb_row, alpha_row, requested_width, first_offset + (first_row + y) * row_step)
				end
			end, requested_width, function() read_band(first_row + row_count) end)
		end)
	end
	process:send_request({ options.frame_number or 0, stored_rectangle.x, stored_rectangle.y, stored_part_width, stored_part_height, requested_width, requested_height, ((options.should_keep_stored_colors or has_16_bit_channels) and 1 or 0) + (options.should_average_pixels and 2 or 0) + (has_16_bit_channels and 4 or 0) }, "select_part", self.step_ms,
		function(response, error_message)
			if not response then return callback(nil, error_message) end
			read_band(0)
		end)
end

local function add_read_job(self, options, callback)
	--: is(self, OpenImage)
	--: is(options, ImageReadOptions)
	--: is(callback, ImageReadCallback)
	--: returns(Request)
	local request = create_request()
	local crop_rectangle, output_size = options.crop_rectangle, options.output_size
	-- Only for a whole picture is it known now how small it may be decoded.
	local max_output_size = not crop_rectangle and (output_size or options.max_output_size) or nil
	add_job(self, { request = request, max_output_size = max_output_size or { width = 2 ^ 30, height = 2 ^ 30 }, on_start_failed = function(error_message) callback(nil, error_message) end, run_job = function(process, finish_job)
		--: is(process, sandboxed_process.SandboxedProcess)
		--: is(finish_job, Function({}, {}))
		local is_started, error_message = pcall(function()
			read_pixels(self, process, options, request, function(image, read_error)
				--: is(image, Optional(Image))
				--: is(read_error, Optional(String))
				finish_job()
				if not request.is_canceled then callback(image, read_error) end
			end)
		end)
		if is_started then return end
		finish_job()
		if not request.is_canceled then callback(nil, error_message) end
	end })
	return request
end

function OpenImage:read(options, callback)
	--: is(options, ImageReadOptions); is(callback, ImageReadCallback)
	--: returns(Request)
	if self.is_closed then error("the image is closed") end
	return add_read_job(self, options, callback)
end

function OpenImage:close()
	--: returns()
	if self.is_closed then return end
	self.is_closed, self.jobs = true, {}
	local running_request = self.running
	if running_request then running_request.is_canceled = true end
	stop_process(self)
	remove_image(self.pool.waiting_images, self)
	local file = self.file
	if file then file:close() end
	self.file = nil
	local pool = self.pool
	pool.options.event_loop.schedule(function() start_waiting_jobs(pool) end, 0)
end

-- Opening -------------------------------------------------------------------

--: ImageOpenedCallback = Function({ Optional(OpenImage), Optional(String) }, {})

local function create_open_image(pool, media_source, is_once, is_embedded)
	--: is(pool, ImageReaderPool)
	--: is(media_source, open_media_source.MediaSource)
	--: is(is_once, Boolean)
	--: is(is_embedded, Boolean)
	--: returns(OpenImage)
	-- running: whose job it does now, if is_busy.
	-- from: what it's opened from, when it's its turn; file: once it is. is_once: closed after its first job. stored_w, stored_h, way: how
	-- large it's stored, and how it's turned (image.display_conversion). alpha_apart: its alpha is another picture. change: of its colors
	-- (image.colors). is_drawn: it's one of opts.drawings, whose file is_prepared once it has what its process lacks. note: what opts.containers said isn't shown of its file. outer: the size of the image in its file, if this is a smaller one of it: then the size and what else is known of this one aren't the image's. is_inside: it's in another one. is_mixed: it has pixels that are partly transparent when it's made smaller.
	local jobs = {}
	--: is(jobs, List(ImageReadJob))
	local self = setmetatable({ pool = pool, from = media_source, library = nil, is_small = false, file = nil, is_once = is_once, process = nil, jobs = jobs, is_busy = false, running = nil, is_closed = false,
		width = 0, height = 0, stored_width = 0, stored_height = 0, exif_orientation = 1, format = "", frame_count = 1, frame_durations_seconds = nil, has_alpha = false, bits_per_channel = 8, is_grayscale = false, cicp_color_codes = nil,
		has_separate_alpha = false, finest_mipmap_level = 0, enlargement_factor = 1, is_drawn = false, is_prepared = false, is_embedded = is_embedded, read_embedded_image = nil, step_ms = MAX_REQUEST_CPU_MS, has_partly_transparent_pixels = false, icc_profile_bytes = nil, color_conversion = nil, display_warning = nil, expected_image_info = nil, is_extracted = false, shows_preview = false, note = nil, full_size = nil }, OpenImage)
	--: is(self.running, Optional(Request)); is(self.library, Optional(String)); is(self.file, Optional(files.File)); is(self.process, Optional(sandboxed_process.SandboxedProcess)); is(self.frame_durations_seconds, Optional(List(Number)))
	--: is(self.cicp_color_codes, Optional(String)); is(self.read_embedded_image, Optional(ReadEmbeddedImage)); is(self.note, Optional(String)); is(self.full_size, Optional(ImageSize))
	--: is(self.icc_profile_bytes, Optional(String)); is(self.color_conversion, Optional(colors.ColorConversion)); is(self.display_warning, Optional(String)); is(self.expected_image_info, Optional(ImageInfo))
	return self
end

-- open_image(media_source, callback, expected_image_info): Calls callback(image) or callback(nil, error_message). The caller closes the image, which keeps the
-- file open, and possibly a process with the decoded image. expected_image_info: What an earlier read reported, or nil. If set, the image is opened immediately,
-- and only decoded when it's read. The fields format, frame_durations_seconds, icc_profile_bytes and display_warning are only set after the first read. If the
-- file turns out to be another image, reading fails.
-- read_image(media_source, options, callback): Opens an image, reads it once and closes it. Faster if many images are read at a small size, such as for a list,
-- because they can be decoded smaller.
--: ImageReader = { open_image = Function({ open_media_source.MediaSource, ImageOpenedCallback, Optional(ImageInfo) }, { Request }), read_image = Function({ open_media_source.MediaSource, ImageReadOptions, ImageReadCallback }, { Request }) }

function M.create_image_reader(reader_options)
	--: is(reader_options, ImageReaderOptions)
	--: returns(ImageReader)
	local pool = { options = reader_options, waiting_images = {}, images_with_process = {} }
	--: is(pool, ImageReaderPool)
	local function read_embedded_image(bytes, max_output_size, callback)
		add_read_job(create_open_image(pool, { bytes = bytes }, true, true), { max_output_size = max_output_size, should_average_pixels = true }, function(image) callback(image) end)
	end
	--: is(read_embedded_image, ReadEmbeddedImage)
	local function open_image(media_source, callback, expected_image_info)
		--: is(media_source, open_media_source.MediaSource)
		--: is(callback, ImageOpenedCallback)
		--: is(expected_image_info, Optional(ImageInfo))
		--: returns(Request)
		local new_image, request = create_open_image(pool, media_source, false, false), create_request()
		new_image.read_embedded_image = read_embedded_image
		request.on_cancel = function() new_image:close() end
		if expected_image_info then
			new_image.expected_image_info, new_image.width, new_image.height, new_image.frame_count, new_image.has_alpha, new_image.finest_mipmap_level = expected_image_info, expected_image_info.width, expected_image_info.height, expected_image_info.frame_count, expected_image_info.has_alpha, expected_image_info.finest_mipmap_level or 0
			reader_options.event_loop.schedule(function() if not request.is_canceled then callback(new_image) end end, 0)
			return request
		end
		add_job(new_image, { request = request, max_output_size = nil, on_start_failed = function(error_message)
			new_image:close()
			callback(nil, error_message)
		end, run_job = function(_, finish)
			finish()
			callback(new_image)
		end })
		return request
	end
	local function read_image(media_source, options, callback)
		--: is(media_source, open_media_source.MediaSource)
		--: is(options, ImageReadOptions)
		--: is(callback, ImageReadCallback)
		--: returns(Request)
		local new_image = create_open_image(pool, media_source, true, false)
		new_image.read_embedded_image = read_embedded_image
		return add_read_job(new_image, options, callback)
	end
	return { open_image = open_image, read_image = read_image }
end

return M
