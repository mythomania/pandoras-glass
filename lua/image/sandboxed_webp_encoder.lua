-- Encodes WebP with libwebp (lua/built_from_source/image_encoder_build.lua builds it). Runs in a sandboxed process, which
-- image.process_image_encoder starts. The pixels arrive as blue, green, red, alpha, which is how libwebp holds them.
--
-- One frame is encoded by itself, not with the animation encoder: that one can write an animation of one frame.
local sandbox_child = require("sandboxed_process.child")
local memories = require("bind.memory")
local c_webp = require("c.webp")
local encoder_process = require("image.encoder_process")

--: WebpEncoderLibraries = { webp = c_webp.Library }
--: WebpEncoderPlatform = sandbox_child.ModulePlatform(WebpEncoderLibraries)

-- The longest that one frame of a WebP animation can be shown.
local MAX_FRAME_DURATION_MS = 0xFFFFFF
local FAILED_MESSAGE = "the encoder refused it"

return function(sys)
	--: is(sys, WebpEncoderPlatform)
	--: returns(sandbox_child.PrepareRequestHandler)
	local webp, memory = sys.libraries.webp, sys.memory

	local function require_webp_success(has_succeeded)
		--: is(has_succeeded, Boolean)
		--: returns()
		if not has_succeeded then error(FAILED_MESSAGE, 0) end
	end

	local function encode(encoding_input)
		--: is(encoding_input, encoder_process.EncodingProcessInput)
		--: returns(memories.Bytes)
		local requested_image = encoding_input.requested_image
		local width, height = requested_image.width, requested_image.height
		local config = webp.new.WebPConfig(1)
		require_webp_success(webp.WebPConfigInitInternal(config, webp.WEBP_PRESET_DEFAULT, 75, webp.WEBP_ENCODER_ABI_VERSION) ~= nil)
		config:set_method(0, math.floor((requested_image.effort * 6 + 5) / 10))
		if requested_image.quality > 100 then
			-- In lossless mode, the quality is how hard it tries.
			config:set_lossless(0, 1)
			config:set_exact(0, 1)
			config:set_quality(0, requested_image.effort * 10)
		else
			config:set_quality(0, requested_image.quality)
		end
		local pixels = memory.UInt32s(width * height)
		-- It starts as zeros, which is what WebPPictureInit gives but for the writer, which WebPEncode and the animation encoder are given.
		local picture = webp.new.WebPPicture(1)
		picture:set_use_argb(0, true)
		picture:set_width(0, width)
		picture:set_height(0, height)
		picture:set_argb(0, pixels)
		picture:set_argb_stride(0, width)

		local function file_bytes_from_webp_data(webp_data)
			--: is(webp_data, c_webp.WebPData)
			--: returns(memories.Bytes)
			local view = webp_data:get_bytes(0)
			if not view then error(FAILED_MESSAGE, 0) end
			local file_bytes = memory.Bytes(view:size())
			file_bytes:write_string(0, view:text(0, view:size()))
			return file_bytes
		end
		-- set_chunk(fourcc, webp_data): The muxer's or the animation encoder's.
		local function set_metadata_chunks(set_chunk)
			--: is(set_chunk, Function({ memories.View, c_webp.WebPData }, { Boolean }))
			--: returns()
			local function set_metadata_chunk(fourcc, metadata)
				--: is(fourcc, String); is(metadata, Optional(String))
				--: returns()
				if not metadata then return end
				local webp_data = webp.new.WebPData(1)
				webp_data:set_bytes(0, memory.view(metadata))
				require_webp_success(set_chunk(memory.view(fourcc), webp_data))
			end
			set_metadata_chunk("ICCP", requested_image.icc_profile)
			set_metadata_chunk("EXIF", requested_image.exif_bytes)
			set_metadata_chunk("XMP ", requested_image.xmp_packet)
		end

		if encoding_input.encoded_frame_count == 1 then
			encoding_input.read_next_frame(pixels:bytes())
			local memory_writer = webp.new.WebPMemoryWriter(1)
			require_webp_success(webp.WebPEncode(config, picture, memory_writer) ~= nil)
			local encoded_image = webp.new.WebPData(1)
			encoded_image:set_bytes(0, memory_writer:get_mem(0))
			if not (requested_image.icc_profile or requested_image.exif_bytes or requested_image.xmp_packet) then
				return file_bytes_from_webp_data(encoded_image)
			end
			local mux = webp.WebPMuxCreateInternal(encoded_image, 1, webp.WEBP_MUX_ABI_VERSION)
			if not mux then error(FAILED_MESSAGE, 0) end
			set_metadata_chunks(function(fourcc, webp_data) return webp.WebPMuxSetChunk(mux, fourcc, webp_data, 1) == webp.WEBP_MUX_OK end)
			local muxed_image = webp.new.WebPData(1)
			require_webp_success(webp.WebPMuxAssemble(mux, muxed_image) ~= nil)
			return file_bytes_from_webp_data(muxed_image)
		end

		local encoder_options = webp.new.WebPAnimEncoderOptions(1)
		require_webp_success(webp.WebPAnimEncoderOptionsInitInternal(encoder_options, webp.WEBP_MUX_ABI_VERSION) ~= nil)
		encoder_options:set_anim_params_loop_count(0, requested_image.loop_count)
		local encoder = webp.WebPAnimEncoderNewInternal(width, height, encoder_options, webp.WEBP_MUX_ABI_VERSION)
		if not encoder then error("there isn't enough memory", 0) end
		set_metadata_chunks(function(fourcc, webp_data) return webp.WebPAnimEncoderSetChunk(encoder, fourcc, webp_data, 1) == webp.WEBP_MUX_OK end)
		local start_ms = 0
		for _ = 1, encoding_input.encoded_frame_count do
			local duration_ms = math.min(encoding_input.read_next_frame(pixels:bytes()), MAX_FRAME_DURATION_MS)
			if duration_ms > 2 ^ 31 - 1 - start_ms then error("the animation is too long", 0) end
			require_webp_success(webp.WebPAnimEncoderAdd(encoder, picture, start_ms, config) ~= nil)
			start_ms = start_ms + duration_ms
		end
		-- Without a frame: when the last one ends.
		require_webp_success(webp.WebPAnimEncoderAdd(encoder, nil, start_ms, config) ~= nil)
		local assembled_animation = webp.new.WebPData(1)
		require_webp_success(webp.WebPAnimEncoderAssemble(encoder, assembled_animation) ~= nil)
		return file_bytes_from_webp_data(assembled_animation)
	end

	return function()
		return encoder_process.create_encoding_request_handler(sys.memory, sys.input_file, sys.shared_memory, "webp", encode)
	end
end
