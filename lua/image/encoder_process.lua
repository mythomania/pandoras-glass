-- The side of image.process_image_encoder that runs in the sandboxed process.
--
-- The input file contains the ICC profile, EXIF and XMP, and then for each frame its duration (milliseconds, 32 bits, little-endian) and
-- its pixels, 4 bytes each.
--
-- There is one request. Its numbers: width, height, quality, effort, loop count, frame count, bytes of the ICC profile, bytes of the EXIF.
-- Its text: the bytes of the XMP. The response is the size of the encoded file, which is in the shared memory.
local sandbox_child = require("sandboxed_process.child")
local memories = require("bind.memory")
--: local image_encoder = require("image.image_encoder")

local M = {}

-- requested_image: As the parent was asked for it, but its EXIF is left out if it doesn't start with a TIFF header: the image is more
--   important. read_next_frame(pixels): Fills pixels with the next frame's, and returns its duration in milliseconds.
--: EncodingProcessInput = { requested_image = image_encoder.ImageEncodingRequest, encoded_frame_count = Number, read_next_frame = Function({ memories.Bytes }, { Number }) }
--: is_data_type(EncodingProcessInput)

local function has_tiff_header(bytes)
	--: is(bytes, memories.Bytes)
	--: returns(Boolean)
	if bytes:size() < 8 then return false end
	local start = bytes:text(0, 4)
	return start == "II*\0" or start == "MM\0*"
end

-- encode(encoding_input): Returns the encoded file, or raises an error whose message is for the user.
function M.create_encoding_request_handler(memory, input_file, shared_memory, format_name, encode)
	--: is(memory, memories.Memory); is(input_file, Optional(sandbox_child.InputFile)); is(shared_memory, sandbox_child.SharedMemoryWriter)
	--: is(format_name, String); is(encode, Function({ EncodingProcessInput }, { memories.Bytes }))
	--: returns(sandbox_child.RequestHandler)
	return function(numbers, xmp_byte_count_text)
		local file_offset = 0
		local function read_into(destination)
			--: is(destination, memories.Bytes)
			--: returns()
			local read_count, byte_count = 0, destination:size()
			while input_file and read_count < byte_count do
				local count = input_file.read(file_offset + read_count, destination:subarray(read_count, byte_count - read_count))
				if not count or count < 1 then break end
				read_count = read_count + count
			end
			if read_count < byte_count then error("the picture wasn't handed over whole", 0) end
			file_offset = file_offset + byte_count
		end
		local function read_metadata(byte_count)
			--: is(byte_count, Number)
			--: returns(Optional(memories.Bytes))
			if byte_count == 0 then return nil end
			local bytes = memory.Bytes(byte_count)
			read_into(bytes)
			return bytes
		end
		local function read_text(byte_count)
			--: is(byte_count, Number)
			--: returns(Optional(String))
			local bytes = read_metadata(byte_count)
			return bytes and bytes:text(0, byte_count)
		end
		local icc_profile = read_text(numbers[7] or 0)
		local exif_bytes = read_metadata(numbers[8] or 0)
		local xmp_packet = read_text(tonumber(xmp_byte_count_text) or 0)
		local duration_bytes = memory.Bytes(4)
		local encoding_input = { requested_image = { format = format_name, width = numbers[1] or 0, height = numbers[2] or 0, quality = numbers[3] or 0, effort = numbers[4] or 0, loop_count = numbers[5] or 0,
				icc_profile = icc_profile, exif_bytes = exif_bytes and has_tiff_header(exif_bytes) and exif_bytes:text(0, exif_bytes:size()) or nil, xmp_packet = xmp_packet },
			encoded_frame_count = numbers[6] or 0, read_next_frame = function(pixels)
				read_into(duration_bytes)
				read_into(pixels)
				return duration_bytes:get(0) + duration_bytes:get(1) * 256 + duration_bytes:get(2) * 65536 + duration_bytes:get(3) * 2 ^ 24
			end } --: is(encoding_input, EncodingProcessInput)
		local file_bytes = encode(encoding_input)
		if not shared_memory.write(0, file_bytes) then error("the file is larger than what can be handed back", 0) end
		return { file_bytes:size() }, ""
	end
end

return M
