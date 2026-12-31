-- Encodes images with the libraries behind data/c/write/source/write.c. Runs in a sandboxed process, which image.image_encoder starts.
--
-- The input file contains the ICC profile, EXIF and XMP, and then for each frame its duration (milliseconds, 32 bits, little-endian) and
-- its pixels: red, green, blue and alpha, one byte each.
--
-- There is one request. Its numbers: width, height, quality, effort, loop count, frame count, bytes of the ICC profile, bytes of EXIF. Its
-- text: "FORMAT XMP_BYTE_COUNT". The response is the size of the encoded file, which is in the shared memory.
local sandbox_child = require("sandboxed_process.child")
local memories = require("bind.memory")
local c_write = require("c.write")

--: Libraries = { write = c_write.Library }
--: System = sandbox_child.ModulePlatform(Libraries)

-- By the error codes of write.c.
local ERROR_MESSAGES = { [-1] = "this build can't write such a file", [-2] = "the picture is too large for this format, or a number is out of range", [-3] = "there isn't enough memory", [-4] = "the encoder refused it" }
--: is(ERROR_MESSAGES, Map(Number, String))

return function(sys)
	--: is(sys, System)
	--: returns(sandbox_child.PrepareRequestHandler)
	local encoder, memory, input_file = sys.libraries.write, sys.memory, sys.input_file

	return function()
		local function check_result(result, error_code)
			--: is(result, Optional(Number)); is(error_code, Optional(Number))
			--: returns(Number)
			if not result then error(ERROR_MESSAGES[error_code or 0] or "the picture can't be written", 0) end
			return result
		end
		local file_offset = 0
		local function read_bytes(byte_count)
			--: is(byte_count, Number)
			--: returns(memories.Bytes)
			local buffer = memory.Bytes(byte_count)
			local read_count = 0
			while input_file and read_count < byte_count do
				local count = input_file.read(file_offset + read_count, buffer:subarray(read_count, byte_count - read_count))
				if not count or count < 1 then break end
				read_count = read_count + count
			end
			if read_count < byte_count then error("the picture wasn't handed over whole", 0) end
			file_offset = file_offset + byte_count
			return buffer
		end
		return function(arguments, format_and_xmp_size)
			--: is(arguments, List(Number)); is(format_and_xmp_size, String)
			local w, h, frame_count, profile_byte_count, exif_byte_count = arguments[1] or 0, arguments[2] or 0, arguments[6] or 0, arguments[7] or 0, arguments[8] or 0
			local format, xmp_size_text = format_and_xmp_size:match("^(%a+) (%d+)$")
			-- Returns whether the encoder accepted the EXIF. After a failure, encoding has to start again.
			local function begin_file(should_write_exif)
				--: is(should_write_exif, Boolean)
				--: returns(Boolean)
				file_offset = 0
				check_result(encoder.write_begin(format or "", w, h, arguments[3] or 0, arguments[4] or 0, arguments[5] or 0))
				if profile_byte_count > 0 then check_result(encoder.write_profile(read_bytes(profile_byte_count):view(0, profile_byte_count))) end
				if exif_byte_count == 0 then return true end
				local exif_bytes = read_bytes(exif_byte_count)
				return not should_write_exif or encoder.write_exif(exif_bytes:view(0, exif_byte_count)) ~= nil
			end
			-- Leave out EXIF that the encoder can't read, because the image is more important.
			if not begin_file(true) then begin_file(false) end
			local xmp_byte_count = tonumber(xmp_size_text) or 0
			if xmp_byte_count > 0 then check_result(encoder.write_xmp(read_bytes(xmp_byte_count):view(0, xmp_byte_count))) end
			for _ = 1, frame_count do
				local duration_bytes = read_bytes(4)
				local pixels = read_bytes(w * h * 4)
				check_result(encoder.write_frame(pixels:view(0, w * h * 4), duration_bytes:get(0) + duration_bytes:get(1) * 256 + duration_bytes:get(2) * 65536 + duration_bytes:get(3) * 2 ^ 24))
			end
			local file_byte_count = check_result(encoder.write_end())
			local file_bytes = memory.Bytes(file_byte_count)
			check_result(encoder.write_take(file_bytes))
			if not sys.shared_memory.write(0, file_bytes) then error("the file is larger than what can be handed back", 0) end
			return { file_byte_count }, ""
		end
	end
end
