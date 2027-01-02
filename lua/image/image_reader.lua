-- Reads images from files: JPEG, PNG, WebP, AVIF, GIF, TIFF, BMP and whatever else FFmpeg supports. Decodes them in sandboxed processes
-- (image.sandboxed_image_decoder). If one of these dies or takes too long, reading fails. docs/media.md explains the design.
--
-- Nothing here blocks. Callbacks are called from the event loop, never before the function that starts the work has returned.
-- At most four images are decoded at the same time. The others wait in the order in which they were requested.
local colors = require("image.colors")
local files = require("files.file_system")
local display_conversion = require("image.display_conversion")
local image_orientation = require("image.orientation")
local memories = require("bind.memory")
local sandboxed_process = require("sandboxed_process.process")
local pixel_images = require("draw.pixel_image")
local event_loop = require("event_loop")
local video_libraries = require("video.ffmpeg_libraries")
local open_media_source = require("video.media_source")

local floor, max, min = math.floor, math.max, math.min

local M = {}

-- CPU time of all threads together.
local MAX_START_CPU_MS, MAX_REQUEST_CPU_MS = 20000, 120000
-- The largest images need 4 bytes for each pixel in one allocation. The file needs some memory as well.
local DECODER_LIMITS = { max_memory_bytes = 2 ^ 32, max_shared_memory_bytes = 2 ^ 27 }
--: is(DECODER_LIMITS, sandboxed_process.SandboxLimits)
-- Beyond MAX_ACTIVE_PROCESSES, an idle process is stopped before another one starts. Processes of animations are kept, up to MAX_PROCESSES
-- in total, because a new one would have to decode everything from the first frame again.
local MAX_ACTIVE_PROCESSES, MAX_PROCESSES = 4, 12
-- MAX_BAND_PIXELS: How many pixels are requested from a process at once.
local MAX_BAND_PIXELS, MAX_IMAGE_PIXELS = 2 ^ 22, 2 ^ 28
-- MAX_SLICE_MS: How long converting pixels runs before other code can run. PIXELS_PER_TIME_CHECK: After how many pixels it looks at the
-- clock.
local MAX_SLICE_MS, PIXELS_PER_TIME_CHECK = 4, 65536
local MAX_INFO_BYTES = 2 ^ 25
-- With this limit, a tile of image.mipmap_tiles always covers whole pixels.
local MIN_VECTOR_MIPMAP_LEVEL = -9

-- start_process(options): Starts a sandboxed process. Returns nil and the error message if this fails.
-- libraries: The minimal library reads all images. The full one is only needed for the first frame of a film. nil: Use the
-- library named "ffmpeg".
-- vector_image_renderer: Draws files without pixels, such as SVG. nil if these aren't supported.
-- embedded_image_extractor: Extracts the image from files of other formats that contain one, such as Krita files. nil if these aren't
-- supported.
--: ImageReaderOptions = { files = files.FileSystem, memory = memories.Memory, root = String, event_loop = event_loop.WaitableEventLoop, start_process = Function({ sandboxed_process.SandboxedProcessOptions }, { Optional(sandboxed_process.SandboxedProcess), Optional(String) }), now_ms = Function({}, { Number }), libraries = Optional(video_libraries.FfmpegLibraries), vector_image_renderer = Optional(VectorImageRenderer), embedded_image_extractor = Optional(EmbeddedImageExtractor) }
--: is_data_type(ImageReaderOptions)
-- display_warning: What of the file isn't shown, or nil. width, height: The size of the image in the file, if the extracted one is only a
-- smaller version.
--: ExtractedImageInfo = { display_warning = Optional(String), width = Optional(Number), height = Optional(Number) }
-- can_extract_from(first_bytes): Returns whether a file that starts with these bytes contains an image.
-- extract_image(file, max_output_size, callback): Calls callback(image_bytes, nil, info) or callback(nil, error_message).
--   max_output_size: The size that is needed, if the image is only read once. A smaller version of the image is then enough. Otherwise nil.
local EmbeddedImageExtractor = {} --: is_interface(EmbeddedImageExtractor)
function EmbeddedImageExtractor.can_extract_from(first_file_bytes)
	--: is(first_file_bytes, String)
	--: returns(Boolean)
end
function EmbeddedImageExtractor.extract_image(image_container_file, max_output_size, on_image_extracted)
	--: is(image_container_file, files.OpenFile)
	--: is(max_output_size, Optional(ImageSize))
	--: is(on_image_extracted, Function({ Optional(String), Optional(String), Optional(ExtractedImageInfo) }, {}))
	--: returns()
end
-- read_embedded_image(bytes, max_output_size, callback): Reads an image that is inside a vector image. Calls callback(nil) if this fails.
--: ReadEmbeddedImage = Function({ String, ImageSize, Function({ Optional(Image) }, {}) }, {})
-- module_name: The module that runs in the sandboxed process. It handles the same requests as image.sandboxed_image_decoder.
-- matches_first_bytes(first_bytes): Returns whether a file that starts with these bytes is a vector image.
-- prepare_file(file_bytes, needed_files, read_embedded_image, callback): Calls callback(bytes) with the file for a new process, which also
-- contains what the first one said that it needs: outlines for texts, and the pixels of images.
--   read_embedded_image: nil if the vector image is itself inside another one, because this could go on forever.
local VectorImageRenderer = {} --: is_interface(VectorImageRenderer)
VectorImageRenderer.module_name = {} --: is_interface_field(VectorImageRenderer.module_name, String)
VectorImageRenderer.process_limits = {} --: is_interface_field(VectorImageRenderer.process_limits, sandboxed_process.SandboxLimits)
VectorImageRenderer.max_request_cpu_ms = {} --: is_interface_field(VectorImageRenderer.max_request_cpu_ms, Number)
function VectorImageRenderer.matches_first_bytes(first_file_bytes)
	--: is(first_file_bytes, String)
	--: returns(Boolean)
end
function VectorImageRenderer.prepare_file(vector_file_bytes, needed_files, read_embedded_image, on_file_prepared)
	--: is(vector_file_bytes, String)
	--: is(needed_files, String)
	--: is(read_embedded_image, Optional(ReadEmbeddedImage))
	--: is(on_file_prepared, Function({ String }, {}))
	--: returns()
end
--: ImageSize = { width = Number, height = Number }
--: local Limits = sandboxed_process.SandboxLimits
-- render_overlay(area): Returns the pixels to draw over this area of an image, in pixels as displayed. Premultiplied 0xAARRGGBB in sRGB,
-- one for each pixel of the image.
--: RenderOverlay = Function({ image_orientation.ImageRectangle }, { memories.UInt32s })
-- frame_number: From 0. nil: The first frame.
-- crop_rectangle: The part to read, in pixels of the image as displayed. nil: The whole image.
-- output_size: The exact size of the result. max_output_size: The result keeps its proportions and fits into this size. It's never larger
-- than the part, unless the image has no pixels. Ignored if output_size is set. If neither is set, the result has the size of the part.
-- should_keep_stored_colors: Return the colors as they are in the file, not converted to sRGB and not premultiplied. This is for changing
-- an image. Such pixels can't be drawn.
-- should_average_pixels: If the image is reduced, each pixel is the mean of the pixels that it covers, so nothing outside of the part
-- affects the result.
-- should_read_16_bit_channels: Return `rgba16_pixels` instead of `px`, also in the stored colors. The size can't be changed then.
--: ImageReadOptions = { frame_number = Optional(Number), crop_rectangle = Optional(image_orientation.ImageRectangle), output_size = Optional(ImageSize), max_output_size = Optional(ImageSize), should_keep_stored_colors = Optional(Boolean), should_average_pixels = Optional(Boolean), should_read_16_bit_channels = Optional(Boolean) }
-- What is known about an image from an earlier read. finest_mipmap_level: As in OpenImage. nil means 0.
--: ImageInfo = { width = Number, height = Number, frame_count = Number, has_alpha = Boolean, finest_mipmap_level = Optional(Number) }
-- px: Premultiplied 0xAARRGGBB in sRGB. Channels with more bits are rounded to 8. Empty if 16 bits per channel were requested.
-- rgba16_pixels: Red, green, blue and alpha of each pixel, or nil if they weren't requested.
-- frame_durations_seconds: For how long each frame is shown, or nil if there is only one.
-- full_width, full_height: The size of the whole image in the file.
-- image_info: To open the same image again faster. nil if the pixels come from a smaller version of the image.
--: Image = { rgba16_pixels = Optional(memories.UInt16s), pixels = memories.UInt32s, width = Number, height = Number, frame_number = Number, frame_duration_seconds = Optional(Number), frame_durations_seconds = Optional(List(Number)), full_width = Number, full_height = Number, image_info = Optional(ImageInfo) }
--: extends(Image, pixel_images.PixelImage)

-- cancel(): The callback isn't called anymore. on_cancel: What else has to be done, or nil.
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
-- run_job(process, finish_job): Gets a process that has opened the image. Has to call finish_job(), also if it fails.
-- on_start_failed(error_message): Called instead of run_job if no process can open the image.
--: ImageReadJob = { request = Request, max_output_size = Optional(ImageSize), run_job = Function({ sandboxed_process.SandboxedProcess, Function({}, {}) }, {}), on_start_failed = Function({ Optional(String) }, {}) }
-- waiting_images: Images with jobs, in the order of the jobs.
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

-- Parses the texts that the request "read_info" of image.sandboxed_image_decoder returns. Checks all of them, because a broken file can
-- have taken over the process.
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

-- request_image_info(self, process, max_output_size, callback): Reads what the file contains. Calls callback(error_message,
-- missing_library_code, needed_files).
--   missing_library_code: 0, or what the minimal FFmpeg can't do, as image.sandboxed_image_decoder defines it.
--   needed_files: What VectorImageRenderer.prepare_file needs to know, or nil if nothing is missing.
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
		local enlargement_factor = self.media_source.vector_image_scale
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
		-- The next job starts a new process.
		stop_process(self)
		if not job.request.is_canceled then job.on_start_failed(error_message) end
		finish_job()
	end
	-- Nobody else needs the image, so stop decoding immediately.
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
		input_file, open_error = open_media_source(pool.options.files, self.media_source)
		if not input_file then return fail_job(open_error) end
		self.file = input_file
	end
	local job_file = input_file
	--: is(job_file, files.OpenFile)
	local vector_image_renderer, embedded_image_extractor = pool.options.vector_image_renderer, pool.options.embedded_image_extractor
	local first_bytes = (vector_image_renderer and not self.is_drawn or embedded_image_extractor and not self.is_extracted) and input_file:read_at(0, 4096)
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
	-- Stops the process before it reads the images inside the vector image, because they need processes as well.
	local function prepare_vector_image(needed_files)
		--: is(needed_files, String)
		--: returns()
		local file_bytes, renderer = job_file:read_at(0, job_file:size() or 0), vector_image_renderer
		if not file_bytes or not renderer then return fail_job("it can't be read") end
		stop_process(self)
		self.is_prepared = true
		renderer.prepare_file(file_bytes:text(0, file_bytes:size()), needed_files, not self.is_embedded and self.read_embedded_image or nil, function(bytes)
			if has_ended then return end
			if self.is_closed or job.request.is_canceled then return finish_job() end
			local prepared_file, error_message = pool.options.files.create_memory_file("film", bytes)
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
				-- A file that the minimal library can open but not decode is a film.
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
	-- From here on, `job_file` is the extracted image.
	embedded_image_extractor.extract_image(job_file, self.is_once and job.max_output_size or nil, function(bytes, error_message, extracted_info)
		--: is(extracted_info, Optional(ExtractedImageInfo))
		if has_ended then return end
		if self.is_closed or job.request.is_canceled then return finish_job() end
		local extracted_file, extraction_error = nil, error_message --: is(extracted_file, Optional(files.OpenFile))
		if bytes then extracted_file, extraction_error = pool.options.files.create_memory_file("film", bytes) end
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
				-- Stop the process that has been idle for longest.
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
	-- Start later, so that the caller has the request before the callback is called.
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

-- get_requested_rectangle(self, options): Returns the part to read as displayed, and the width and height of the result. Raises an error if
-- the frame or the part doesn't exist.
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

-- read_16_bit_rows(...): Writes the rows to rgba16_pixels, rotated as displayed. The first pixel goes to first_offset. Calls callback(nil)
-- or callback(error_message).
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

-- read_rows(...): Reads rows of the selected part. Calls callback(argb_rows, alpha_rows), or callback(nil, nil, error_message). alpha_rows:
-- nil if the pixels include the alpha.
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
	-- Everything named `stored_…` is in the orientation in which the image is stored.
	local stored_output_width, stored_output_height, stored_part_width, stored_part_height = output_width, output_height, crop_rectangle.width, crop_rectangle.height
	if exif_orientation > 4 then stored_output_width, stored_output_height, stored_part_width, stored_part_height = output_height, output_width, stored_part_height, stored_part_width end
	local stored_rectangle = image_orientation.stored_from_displayed_rectangle(exif_orientation, self.stored_width, self.stored_height, crop_rectangle)
	local first_offset, column_step, row_step = image_orientation.get_pixel_steps(exif_orientation, stored_output_width, stored_output_height)

	-- FFmpeg doesn't compute the correct mean of partly transparent pixels. But most images that can have such pixels don't, above all
	-- GIFs. So let FFmpeg do it first, which is much faster. If the result has partly transparent pixels, reduce the image here, and
	-- remember this for the next read.
	local is_downscaled = not self.is_drawn and self.has_alpha and stored_output_width <= stored_part_width and stored_output_height <= stored_part_height and (stored_output_width < stored_part_width or stored_output_height < stored_part_height)
	local should_downscale_here = is_downscaled and (self.has_partly_transparent_pixels or self.has_separate_alpha or not options.should_average_pixels)
	local should_check_transparency = is_downscaled and not should_downscale_here
	local requested_width, requested_height = should_downscale_here and stored_part_width or stored_output_width, should_downscale_here and stored_part_height or stored_output_height
	local px = memory.UInt32s(has_16_bit_channels and 0 or output_width * output_height)
	local downscaler = should_downscale_here and display_conversion.create_image_reducer(memory, stored_part_width, stored_part_height, stored_output_width, stored_output_height) or nil
	local band_height = max(1, floor(MAX_BAND_PIXELS / requested_width))

	-- alpha_row: The alpha if it's stored separately, or nil. offset: Where the first pixel goes in px.
	local function write_row(argb_row, alpha_row, count, offset)
		--: is(argb_row, memories.UInt32s); is(alpha_row, Optional(memories.Bytes)); is(count, Number); is(offset, Number)
		--: returns()
		if options.should_keep_stored_colors then return display_conversion.write_stored_row(argb_row, alpha_row, count, px, offset, column_step) end
		display_conversion.write_displayed_row(argb_row, alpha_row, count, color_conversion, px, offset, column_step)
	end
	local function report_image()
		local frame_number, frame_durations_seconds, full_size = options.frame_number or 0, self.frame_durations_seconds, self.full_size
		callback({ rgba16_pixels = rgba16_pixels, pixels = px, width = output_width, height = output_height, frame_number = frame_number, frame_duration_seconds = frame_durations_seconds and frame_durations_seconds[frame_number + 1] or nil, frame_durations_seconds = frame_durations_seconds, full_width = full_size and full_size.width or self.width, full_height = full_size and full_size.height or self.height,
			image_info = not full_size and { width = self.width, height = self.height, frame_count = self.frame_count, has_alpha = self.has_alpha, finest_mipmap_level = self.finest_mipmap_level } or nil })
	end
	-- Calls process_row(row) for each row, in slices.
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
	-- An image can only be decoded at a smaller size if all of it is read.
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

-- The one who gets an image has to close it. It keeps the file open, and possibly a process with the decoded image.
--: ImageOpenedCallback = Function({ Optional(OpenImage), Optional(String) }, {})

local function create_open_image(pool, media_source, is_once, is_embedded)
	--: is(pool, ImageReaderPool)
	--: is(media_source, open_media_source.MediaSource)
	--: is(is_once, Boolean)
	--: is(is_embedded, Boolean)
	--: returns(OpenImage)
	-- The fields for other files:
	--   width, height: As displayed, so for some orientations swapped compared to stored_width and stored_height.
	--   format: The name of the codec in FFmpeg, such as "mjpeg", "png" or "av1".
	--   frame_durations_seconds: nil if there is only one frame.
	--   finest_mipmap_level: 0, or negative for an image without pixels, which can be read up to 2 ^ -finest_mipmap_level times as large
	--   and stays sharp.
	--   enlargement_factor: 1, unless `media_source.enlarged` was set for an image without pixels. width and height are then multiplied by
	--   it, and finest_mipmap_level is 0.
	--   bits_per_channel: As stored. 32 for floating-point numbers.
	--   cicp_color_codes: "PRIMARIES TRANSFER" as in ITU-T H.273, if the colors aren't sRGB and there is no ICC profile. Otherwise nil.
	--   display_warning: For the user: that a part may be damaged, that the colors may be inaccurate, or what isn't shown. Otherwise nil.
	--   shows_preview: The file only contains a small preview of the image. display_warning says so.
	--   is_extracted: The image was inside a file of another format, so the file itself doesn't have the format `format`.
	-- The other fields:
	--   running: The request of the current job, if is_busy. is_once: Close the image after its first job.
	--   has_separate_alpha: The alpha is stored as an image of its own.
	--   is_drawn: vector_image_renderer draws it. is_prepared: The file contains everything that the renderer needs.
	--   is_embedded: The image is inside a vector image. note: The display_warning of the extractor.
	--   full_size: The size of the image in the file, if the extracted one is only a smaller version. Otherwise nil.
	--   has_partly_transparent_pixels: Known after such pixels were found in the reduced image.
	local jobs = {}
	--: is(jobs, List(ImageReadJob))
	local self = setmetatable({ pool = pool, media_source = media_source, library = nil, is_small = false, file = nil, is_once = is_once, process = nil, jobs = jobs, is_busy = false, running = nil, is_closed = false,
		width = 0, height = 0, stored_width = 0, stored_height = 0, exif_orientation = 1, format = "", frame_count = 1, frame_durations_seconds = nil, has_alpha = false, bits_per_channel = 8, is_grayscale = false, cicp_color_codes = nil,
		has_separate_alpha = false, finest_mipmap_level = 0, enlargement_factor = 1, is_drawn = false, is_prepared = false, is_embedded = is_embedded, read_embedded_image = nil, step_ms = MAX_REQUEST_CPU_MS, has_partly_transparent_pixels = false, icc_profile_bytes = nil, color_conversion = nil, display_warning = nil, expected_image_info = nil, is_extracted = false, shows_preview = false, note = nil, full_size = nil }, OpenImage)
	--: is(self.running, Optional(Request)); is(self.library, Optional(String)); is(self.file, Optional(files.OpenFile)); is(self.process, Optional(sandboxed_process.SandboxedProcess)); is(self.frame_durations_seconds, Optional(List(Number)))
	--: is(self.cicp_color_codes, Optional(String)); is(self.read_embedded_image, Optional(ReadEmbeddedImage)); is(self.note, Optional(String)); is(self.full_size, Optional(ImageSize))
	--: is(self.icc_profile_bytes, Optional(String)); is(self.color_conversion, Optional(colors.ColorConversion)); is(self.display_warning, Optional(String)); is(self.expected_image_info, Optional(ImageInfo))
	return self
end

-- open_image(media_source, callback, expected_image_info): Calls callback(image) or callback(nil, error_message).
--   expected_image_info: What an earlier read returned, or nil. If set, the image is opened immediately, and only decoded when it's read.
--   The fields format, frame_durations_seconds, icc_profile_bytes and display_warning are then only set after the first read. If the file
--   turns out to be another image, reading fails.
-- read_image(media_source, options, callback): Opens an image, reads it once and closes it. Use this for many images at a small size, such
-- as in a list, because an image can be decoded at a smaller size then.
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

M.EmbeddedImageExtractor, M.VectorImageRenderer = EmbeddedImageExtractor, VectorImageRenderer

return M
