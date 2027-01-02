-- Encodes GIF with image.gif_writer. Runs in a sandboxed process, which
-- image.process_image_encoder starts. The pixels arrive as red,
-- green, blue, alpha.
local sandbox_child = require("sandboxed_process.child")
local memories = require("bind.memory")
local encoder_process = require("image.encoder_process")
local gif_writer = require("image.gif_writer")

--: GifEncoderLibraries = {}
--: GifEncoderPlatform = sandbox_child.ModulePlatform(GifEncoderLibraries)

return function(sys)
	--: is(sys, GifEncoderPlatform)
	--: returns(sandbox_child.PrepareRequestHandler)
	local memory = sys.memory

	local function encode(encoding_input)
		--: is(encoding_input, encoder_process.EncodingProcessInput)
		--: returns(memories.Bytes)
		local requested_image = encoding_input.requested_image
		local writer = gif_writer.create_gif_writer(memory, requested_image, encoding_input.encoded_frame_count > 1)
		local pixels = memory.Bytes(requested_image.width * requested_image.height * 4)
		for _ = 1, encoding_input.encoded_frame_count do
			local duration_ms = encoding_input.read_next_frame(pixels)
			writer.add_gif_frame(pixels, duration_ms)
		end
		return writer.finish_gif_file()
	end

	return function()
		return encoder_process.create_encoding_request_handler(sys.memory, sys.input_file, sys.shared_memory, "gif", encode)
	end
end
