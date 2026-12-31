-- Writes images in the formats of the library that lua/built_from_source/image_encoder_build.lua builds (WebP, AVIF, GIF), in a locked process of its own (sandboxed_process.process), as the encoders are large
-- programs in C and take long: image.sandboxed_image_encoder is what runs there. docs/converting.md, section 7.
--
--   writing.new({ files, memory, root, start, library }) -> a Writing. start: of sandboxed_process.process. library() -> the library as linux.lua takes it ("write=PATH"), or nil and what to tell
--     the person; it's asked each time, so nothing has to be restarted after it was built
--   Writing:
--     has(format) -> whether such a file can be made now: "webp", "avif", "gif". missing() -> what to tell the person if none can, or nil
--     begin(what) -> a Job, or nil and why. What: format; width, height; quality: 0 (smallest) to 100 (closest), 101: exact; effort: 0 (fast) to 10 (smallest file);
--       loops: how often an animation plays, 0: forever; icc, exif (as in a TIFF file), xmp: what goes with it, or nil
--   Job: add(pixels, duration_ms): one image, or the next frame of an animation: red, green, blue, alpha, a byte each, not multiplied by the alpha; nil and why if it can't be taken
--     finish(told) -> a Running: told(bytes), or told(nil, why). drop(): it isn't wanted any more
local memories = require("bind.memory")
local file_system = require("files.file_system")
local sandboxed_process = require("sandboxed_process.process")
local results = require("results")

local M = {}

-- What the library has (data/c/write/source/write.c).
local FORMATS = { webp = true, avif = true, gif = true } --: is(FORMATS, Set(String))
-- For how long it may calculate (ms): a large AVIF takes minutes. And until it has started.
local MAX_CPU_MS, MAX_START_CPU_MS = 1800000, 20000
-- The encoders need several times the picture.
local MAX_MEMORY_BYTES = 2 ^ 32
-- What is written to the file at once (bytes).
local WRITE_BLOCK_BYTES = 2 ^ 22
local MAX_SIDE_PX, MAX_FRAMES = 65535, 2 ^ 16

--: ImageEncoderOptions = { files = file_system.Files, memory = memories.Memory, root = String, start_process = Function({ sandboxed_process.SandboxedProcessOptions }, { Optional(sandboxed_process.SandboxedProcess), Optional(String) }), find_library = Function({}, { Optional(String), Optional(String) }) }
--: ImageEncodingRequest = { format = String, width = Number, height = Number, quality = Number, effort = Number, loop_count = Number, icc_profile = Optional(String), exif_bytes = Optional(String), xmp_packet = Optional(String) }
--: ImageEncodedCallback = Function({ Optional(String), Optional(String) }, {})
--: ImageEncoding = { add_frame = Function({ memories.Bytes, Number }, { Optional(Boolean), Optional(String) }), finish = Function({ ImageEncodedCallback }, { results.Operation }), discard = Function({}, {}) }
--: ImageEncoder = { can_write_format = Function({ String }, { Boolean }), find_unavailability_reason = Function({}, { Optional(String) }), begin_encoding = Function({ ImageEncodingRequest }, { Optional(ImageEncoding), Optional(String) }) }

local function uint32_bytes_from_number(n)
	--: is(n, Number)
	--: returns(String)
	return string.char(n % 256, math.floor(n / 256) % 256, math.floor(n / 65536) % 256, math.floor(n / 2 ^ 24) % 256)
end

function M.create_image_encoder(o)
	--: is(o, ImageEncoderOptions)
	--: returns(ImageEncoder)
	local function begin_encoding(encoding_request)
		--: is(encoding_request, ImageEncodingRequest)
		--: returns(Optional(ImageEncoding), Optional(String))
		local library_argument, unavailability_reason = o.find_library()
		if not library_argument then return nil, unavailability_reason end
		if not FORMATS[encoding_request.format] then return nil, "this format can't be written" end
		local w, h = encoding_request.width, encoding_request.height
		if w < 1 or h < 1 or w > MAX_SIDE_PX or h > MAX_SIDE_PX or w % 1 > 0 or h % 1 > 0 then return nil, "an image of this size can't be written" end
		local icc, exif, xmp = encoding_request.icc_profile or "", encoding_request.exif_bytes or "", encoding_request.xmp_packet or ""
		-- What the process reads: these three, and then each picture after how long it's seen (ms, 4 bytes, the lowest first).
		local file, error_message = o.files.in_memory("picture to write", icc .. exif .. xmp)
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
			local ok, write_error = file:write(o.memory.view(uint32_bytes_from_number(math.max(0, math.min(2 ^ 31 - 1, math.floor(duration_ms + 0.5))))))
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
			-- What comes back is rarely larger than what went in, and exact ones can be for noise.
			local process_options = { module_folder_path = o.root .. "/lua/", module_name = "image/sandboxed_image_encoder", libraries = { library_argument }, input_file = file, readable_file_paths = {},
				limits = { max_memory_bytes = MAX_MEMORY_BYTES, max_shared_memory_bytes = math.min(2 ^ 31, w * h * 4 * frame_count * 2 + 2 ^ 20) }, max_start_cpu_ms = MAX_START_CPU_MS } --: is(process_options, sandboxed_process.SandboxedProcessOptions)
			local new, trouble = o.start_process(process_options)
			if not new then
				fail(trouble)
				return operation
			end
			process = new
			new:send_request({ w, h, encoding_request.quality, encoding_request.effort, encoding_request.loop_count, frame_count, #icc, #exif }, encoding_request.format .. " " .. #xmp, MAX_CPU_MS, function(answer, later)
				if is_over then return end
				local size = answer and answer.numbers[1] or 0
				if not answer or size < 1 or size > 2 ^ 31 then return fail(later or "the image can't be written") end
				local into = o.memory.Bytes(size)
				if not new:read_from_shared_memory(0, into) then return fail("the image can't be written") end
				local bytes = into:text(0, size)
				discard()
				callback(bytes)
			end)
			return operation
		end
		local job = { add_frame = add_frame, finish = finish, discard = discard } --: is(job, ImageEncoding)
		return job
	end
	local out = { can_write_format = function(format) return FORMATS[format] == true and o.find_library() ~= nil end, find_unavailability_reason = function()
		local _, error_message = o.find_library()
		return error_message
	end, begin_encoding = begin_encoding } --: is(out, ImageEncoder)
	return out
end

return M
