-- Writes images as WebP, AVIF and GIF with the library that lua/built_from_source/image_encoder_build.lua builds (docs/converting.md,
-- "Image, audio and video encoders"). The encoders are large C programs and take long, so they run in a sandboxed process of their own
-- (image.sandboxed_image_encoder).
local memories = require("bind.memory")
local file_system = require("files.file_system")
local sandboxed_process = require("sandboxed_process.process")
local results = require("results")

local M = {}

-- The formats that data/c/write/source/write.c supports.
local FORMATS = { webp = true, avif = true, gif = true } --: is(FORMATS, Set(String))
-- Time limits for encoding and for starting the process. A large AVIF takes minutes.
local MAX_CPU_MS, MAX_START_CPU_MS = 1800000, 20000
-- The encoders need several times the size of the image.
local MAX_MEMORY_BYTES = 2 ^ 32
local WRITE_BLOCK_BYTES = 2 ^ 22
local MAX_SIDE_PX, MAX_FRAMES = 65535, 2 ^ 16

-- find_library(): Returns the library in the form that linux.lua loads ("write=PATH"), or nil and a message for the user. Called each time,
-- so a newly built library works without a restart.
--: ImageEncoderOptions = { files = file_system.FileSystem, memory = memories.Memory, root = String, start_process = Function({ sandboxed_process.SandboxedProcessOptions }, { Optional(sandboxed_process.SandboxedProcess), Optional(String) }), find_library = Function({}, { Optional(String), Optional(String) }) }
--: is_data_type(ImageEncoderOptions)
-- format: "webp", "avif" or "gif".
-- quality: 0 (smallest file) to 100 (closest to the original), or 101 for lossless.
-- effort: 0 (fast) to 10 (smallest file).
-- loop_count: How often an animation plays. 0: Forever.
-- icc_profile, exif_bytes, xmp_packet: Metadata to embed, or nil. The EXIF starts with the TIFF header.
--: ImageEncodingRequest = { format = String, width = Number, height = Number, quality = Number, effort = Number, loop_count = Number, icc_profile = Optional(String), exif_bytes = Optional(String), xmp_packet = Optional(String) }
-- Called with the bytes of the file, or with nil and the error message.
--: ImageEncodedCallback = Function({ Optional(String), Optional(String) }, {})
-- add_frame(pixels, duration_ms): Adds an image, or the next frame of an animation. The pixels are RGBA with one byte per channel, not
-- premultiplied. Returns nil and the error message if it fails.
-- finish(callback): Encodes the file.
-- discard(): Cancels the encoding and frees its resources.
--: ImageEncoding = { add_frame = Function({ memories.Bytes, Number }, { Optional(Boolean), Optional(String) }), finish = Function({ ImageEncodedCallback }, { results.Operation }), discard = Function({}, {}) }
-- can_write_format(format): Returns whether files of this format can be written now.
-- find_unavailability_reason(): Returns a message for the user if no format can be written now, or nil.
-- begin_encoding(encoding_request): Returns an ImageEncoding, or nil and the error message.
--: ImageEncoder = { can_write_format = Function({ String }, { Boolean }), find_unavailability_reason = Function({}, { Optional(String) }), begin_encoding = Function({ ImageEncodingRequest }, { Optional(ImageEncoding), Optional(String) }) }

local function uint32_bytes_from_number(n)
	--: is(n, Number)
	--: returns(String)
	return string.char(n % 256, math.floor(n / 256) % 256, math.floor(n / 65536) % 256, math.floor(n / 2 ^ 24) % 256)
end

function M.create_image_encoder(options)
	--: is(options, ImageEncoderOptions)
	--: returns(ImageEncoder)
	local function begin_encoding(encoding_request)
		--: is(encoding_request, ImageEncodingRequest)
		--: returns(Optional(ImageEncoding), Optional(String))
		local library_argument, unavailability_reason = options.find_library()
		if not library_argument then return nil, unavailability_reason end
		if not FORMATS[encoding_request.format] then return nil, "this format can't be written" end
		local w, h = encoding_request.width, encoding_request.height
		if w < 1 or h < 1 or w > MAX_SIDE_PX or h > MAX_SIDE_PX or w % 1 > 0 or h % 1 > 0 then return nil, "an image of this size can't be written" end
		local icc, exif, xmp = encoding_request.icc_profile or "", encoding_request.exif_bytes or "", encoding_request.xmp_packet or ""
		-- The input of the process: These three, then for each frame its duration (ms, 32 bits, little-endian) and its pixels.
		local file, error_message = options.files.create_memory_file("picture to write", icc .. exif .. xmp)
		if not file then return nil, error_message end
		local frame_count, is_over, process = 0, false, nil --: is(process, Optional(sandboxed_process.SandboxedProcess))
		local function discard()
			--: returns()
			if is_over then return end
			is_over = true
			if process then process:close() end
			file:close()
		end
		local function add_frame(pixels, duration_ms)
			--: is(pixels, memories.Bytes); is(duration_ms, Number)
			--: returns(Optional(Boolean), Optional(String))
			if is_over or process then return nil, "it's over" end
			if pixels:size() ~= w * h * 4 or frame_count >= MAX_FRAMES then return nil, "an image of another size, or too many" end
			local ok, write_error = file:write(options.memory.view(uint32_bytes_from_number(math.max(0, math.min(2 ^ 31 - 1, math.floor(duration_ms + 0.5))))))
			local offset = 0
			while ok and offset < pixels:size() do
				local byte_count = math.min(WRITE_BLOCK_BYTES, pixels:size() - offset)
				ok, write_error = file:write(pixels:view(offset, byte_count))
				offset = offset + byte_count
			end
			if not ok then
				discard()
				return nil, write_error or "it can't be written"
			end
			frame_count = frame_count + 1
			return true
		end
		local function finish(callback)
			--: is(callback, ImageEncodedCallback)
			--: returns(results.Operation)
			local function fail(encoding_error)
				--: is(encoding_error, Optional(String))
				--: returns()
				discard()
				callback(nil, encoding_error or "the image can't be written")
			end
			local operation = { cancel = function()
				if not is_over then fail("it was stopped") end
			end } --: is(operation, results.Operation)
			if is_over or process or frame_count == 0 then
				fail("there is nothing to write")
				return operation
			end
			-- The encoded file is rarely larger than the pixels, but lossless files can be if the image is noise.
			local process_options = { module_folder_path = options.root .. "/lua/", module_name = "image/sandboxed_image_encoder", libraries = { library_argument }, input_file = file, readable_file_paths = {},
				limits = { max_memory_bytes = MAX_MEMORY_BYTES, max_shared_memory_bytes = math.min(2 ^ 31, w * h * 4 * frame_count * 2 + 2 ^ 20) }, max_start_cpu_ms = MAX_START_CPU_MS } --: is(process_options, sandboxed_process.SandboxedProcessOptions)
			local new_process, start_error = options.start_process(process_options)
			if not new_process then
				fail(start_error)
				return operation
			end
			process = new_process
			new_process:send_request({ w, h, encoding_request.quality, encoding_request.effort, encoding_request.loop_count, frame_count, #icc, #exif }, encoding_request.format .. " " .. #xmp, MAX_CPU_MS, function(answer, later)
				if is_over then return end
				local size = answer and answer.numbers[1] or 0
				if not answer or size < 1 or size > 2 ^ 31 then return fail(later or "the image can't be written") end
				local into = options.memory.Bytes(size)
				if not new_process:read_from_shared_memory(0, into) then return fail("the image can't be written") end
				local bytes = into:text(0, size)
				discard()
				callback(bytes)
			end)
			return operation
		end
		local job = { add_frame = add_frame, finish = finish, discard = discard } --: is(job, ImageEncoding)
		return job
	end
	local image_encoder = { can_write_format = function(format) return FORMATS[format] == true and options.find_library() ~= nil end, find_unavailability_reason = function()
		local _, error_message = options.find_library()
		return error_message
	end, begin_encoding = begin_encoding } --: is(image_encoder, ImageEncoder)
	return image_encoder
end

return M
