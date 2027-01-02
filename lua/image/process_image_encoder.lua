-- An ImageEncoder (image.image_encoder) of one format that encodes in a sandboxed process of its own, as encoding takes long. The process
-- runs a module that uses image.encoder_process.
local memories = require("bind.memory")
--: local file_system = require("files.file_system")
local image_encoder = require("image.image_encoder")
local sandboxed_process = require("sandboxed_process.process")
local results = require("results")

local M = {}

-- Time limits for encoding and for starting the process. A large AVIF takes minutes.
local MAX_CPU_MS, MAX_START_CPU_MS = 1800000, 20000
-- The encoders need several times the size of the image.
local MAX_MEMORY_BYTES = 2 ^ 32
local WRITE_BLOCK_BYTES = 2 ^ 22
local MAX_FRAMES = 2 ^ 16

-- written_format_name: The one format that it writes.
-- encoder_module_name: The module that the process runs.
-- find_encoder_libraries(): Returns the libraries that the process needs, in the form that linux.lua loads ("NAME=PATH"), or nil and a
--   message for the user. Called each time, so a newly built library works without a restart.
-- module_allows_jit: For a module that uses no library: sandboxed_process.process.
-- sends_blue_first: The process gets each pixel as blue, green, red, alpha instead of red, green, blue, alpha.
-- max_encodable_side_px, max_encodable_pixel_count, max_encodable_quality: What the format and its encoder can write.
--: ProcessEncodedFormat = { written_format_name = String, encoder_module_name = String, find_encoder_libraries = Function({}, { Optional(List(String)), Optional(String) }), module_allows_jit = Boolean, sends_blue_first = Boolean, max_encodable_side_px = Number, max_encodable_pixel_count = Number, max_encodable_quality = Number }
--: is_data_type(ProcessEncodedFormat)

local function uint32_bytes_from_number(n)
	--: is(n, Number)
	--: returns(String)
	return string.char(n % 256, math.floor(n / 256) % 256, math.floor(n / 65536) % 256, math.floor(n / 2 ^ 24) % 256)
end

function M.create_process_image_encoder(files, memory, root, start_process, encoded_format)
	--: is(files, file_system.FileSystem); is(memory, memories.Memory); is(root, String)
	--: is(start_process, Function({ sandboxed_process.SandboxedProcessOptions }, { Optional(sandboxed_process.SandboxedProcess), Optional(String) }))
	--: is(encoded_format, ProcessEncodedFormat)
	--: returns(image_encoder.ImageEncoder)
	local function begin_encoding(encoding_request)
		--: is(encoding_request, image_encoder.ImageEncodingRequest)
		--: returns(Optional(image_encoder.ImageEncoding), Optional(String))
		local libraries, unavailability_reason = encoded_format.find_encoder_libraries()
		if not libraries then return nil, unavailability_reason end
		local w, h = encoding_request.width, encoding_request.height
		if w < 1 or h < 1 or w > encoded_format.max_encodable_side_px or h > encoded_format.max_encodable_side_px or w % 1 > 0 or h % 1 > 0 or w * h > encoded_format.max_encodable_pixel_count then return nil, "an image of this size can't be written" end
		local quality, effort, loop_count = encoding_request.quality, encoding_request.effort, encoding_request.loop_count
		if quality % 1 ~= 0 or quality < 0 or quality > encoded_format.max_encodable_quality or effort % 1 ~= 0 or effort < 0 or effort > 10 or loop_count % 1 ~= 0 or loop_count < 0 or loop_count > 65535 then return nil, "these settings can't be written in this format" end
		local icc, exif, xmp = encoding_request.icc_profile or "", encoding_request.exif_bytes or "", encoding_request.xmp_packet or ""
		-- The input of the process: These three, then for each frame its duration (ms, 32 bits, little-endian) and its pixels.
		local file, error_message = files.create_memory_file("picture to write", icc .. exif .. xmp)
		if not file then return nil, error_message end
		local frame_count, is_over, process = 0, false, nil --: is(process, Optional(sandboxed_process.SandboxedProcess))
		local function discard()
			--: returns()
			if is_over then return end
			is_over = true
			if process then process:close() end
			file:close()
		end
		local function write_pixels(pixels)
			--: is(pixels, memories.Bytes)
			--: returns(Optional(Boolean), Optional(String))
			local offset, reordered = 0, encoded_format.sends_blue_first and memory.Bytes(math.min(WRITE_BLOCK_BYTES, pixels:size())) or nil
			while offset < pixels:size() do
				local byte_count = math.min(WRITE_BLOCK_BYTES, pixels:size() - offset)
				local block = nil --: is(block, Optional(memories.Bytes))
				if reordered then
					reordered:copy(0, pixels, offset, byte_count)
					for i = 0, byte_count - 4, 4 do
						local red = reordered:get(i)
						reordered:set(i, reordered:get(i + 2))
						reordered:set(i + 2, red)
					end
					block = reordered:subarray(0, byte_count)
				end
				local ok, write_error = file:write(block or pixels:view(offset, byte_count))
				if not ok then return nil, write_error end
				offset = offset + byte_count
			end
			return true
		end
		local function add_frame(pixels, duration_ms)
			--: is(pixels, memories.Bytes); is(duration_ms, Number)
			--: returns(Optional(Boolean), Optional(String))
			if is_over or process then return nil, "it's over" end
			if pixels:size() ~= w * h * 4 or frame_count >= MAX_FRAMES then return nil, "an image of another size, or too many" end
			local ok, write_error = file:write(memory.view(uint32_bytes_from_number(math.max(0, math.min(2 ^ 31 - 1, math.floor(duration_ms + 0.5))))))
			if ok then ok, write_error = write_pixels(pixels) end
			if not ok then
				discard()
				return nil, write_error or "it can't be written"
			end
			frame_count = frame_count + 1
			return true
		end
		local function finish(callback)
			--: is(callback, image_encoder.ImageEncodedCallback)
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
			local process_options = { module_folder_path = root .. "/lua/", module_name = encoded_format.encoder_module_name, libraries = libraries, input_file = file, readable_file_paths = {},
				limits = { max_memory_bytes = MAX_MEMORY_BYTES, max_shared_memory_bytes = math.min(2 ^ 31, w * h * 4 * frame_count * 2 + 2 ^ 20), allows_jit = encoded_format.module_allows_jit }, max_start_cpu_ms = MAX_START_CPU_MS } --: is(process_options, sandboxed_process.SandboxedProcessOptions)
			local new_process, start_error = start_process(process_options)
			if not new_process then
				fail(start_error)
				return operation
			end
			process = new_process
			new_process:send_request({ w, h, quality, effort, loop_count, frame_count, #icc, #exif }, tostring(#xmp), MAX_CPU_MS, function(answer, later)
				if is_over then return end
				local size = answer and answer.numbers[1] or 0
				if not answer or size < 1 or size > 2 ^ 31 then return fail(later or "the image can't be written") end
				local into = memory.Bytes(size)
				if not new_process:read_from_shared_memory(0, into) then return fail("the image can't be written") end
				local bytes = into:text(0, size)
				discard()
				callback(bytes)
			end)
			return operation
		end
		local job = { add_frame = add_frame, finish = finish, discard = discard } --: is(job, image_encoder.ImageEncoding)
		return job
	end
	local function find_unavailability_reason(format)
		if format ~= encoded_format.written_format_name then return "this format can't be written" end
		local libraries, error_message = encoded_format.find_encoder_libraries()
		if libraries then return nil end
		return error_message
	end
	local format_encoder = { can_write_format = function(format) return find_unavailability_reason(format) == nil end,
		find_unavailability_reason = find_unavailability_reason, begin_encoding = begin_encoding } --: is(format_encoder, image_encoder.ImageEncoder)
	return format_encoder
end

return M
