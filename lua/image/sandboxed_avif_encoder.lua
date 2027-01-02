-- Encodes AVIF with libavif and libaom (lua/built_from_source/image_encoder_build.lua builds them). Runs in a sandboxed process, which
-- image.process_image_encoder starts. The pixels arrive as red, green, blue, alpha.
local sandbox_child = require("sandboxed_process.child")
local memories = require("bind.memory")
local c_avif = require("c.avif")
local encoder_process = require("image.encoder_process")

--: AvifEncoderLibraries = { avif = c_avif.Library }
--: AvifEncoderPlatform = sandbox_child.ModulePlatform(AvifEncoderLibraries)

return function(sys)
	--: is(sys, AvifEncoderPlatform)
	--: returns(sandbox_child.PrepareRequestHandler)
	local avif, memory = sys.libraries.avif, sys.memory

	local function require_avif_success(result)
		--: is(result, Number)
		--: returns()
		if result == avif.AVIF_RESULT_OUT_OF_MEMORY then error("there isn't enough memory", 0) end
		if result ~= avif.AVIF_RESULT_OK then error("the encoder refused it", 0) end
	end

	local function encode(encoding_input)
		--: is(encoding_input, encoder_process.EncodingProcessInput)
		--: returns(memories.Bytes)
		local requested_image = encoding_input.requested_image
		local width, height, quality, icc_profile = requested_image.width, requested_image.height, requested_image.quality, requested_image.icc_profile
		local encoder = avif.avifEncoderCreate()
		if not encoder then error("there isn't enough memory", 0) end
		avif.avifEncoder_set_maxThreads(encoder, 1)
		-- libavif brings it to what libaom has, 0 to 9.
		avif.avifEncoder_set_speed(encoder, 10 - requested_image.effort)
		-- libavif's 100 makes AV1 lossless, which is much larger and still not exact, as the colors are converted. That is for 101, with
		-- colors that aren't.
		local libavif_quality = quality > 100 and avif.AVIF_QUALITY_LOSSLESS or math.min(quality, 99)
		avif.avifEncoder_set_quality(encoder, libavif_quality)
		avif.avifEncoder_set_qualityAlpha(encoder, libavif_quality)
		avif.avifEncoder_set_autoTiling(encoder, true)
		avif.avifEncoder_set_timescale(encoder, 1000)
		avif.avifEncoder_set_repetitionCount(encoder, requested_image.loop_count > 0 and requested_image.loop_count - 1 or avif.AVIF_REPETITION_COUNT_INFINITE)
		-- An animation says when it was made, and 0 would be now. The same pictures make the same file this way.
		avif.avifEncoder_set_creationTime(encoder, 1)
		avif.avifEncoder_set_modificationTime(encoder, 1)

		local pixels = memory.Bytes(width * height * 4)
		local rgb = avif.new.avifRGBImage(1)
		local is_still = encoding_input.encoded_frame_count == 1
		for frame_number = 1, encoding_input.encoded_frame_count do
			local duration_ms = encoding_input.read_next_frame(pixels)
			-- Colors aren't halved: edges of text and drawings stay sharp, and exact needs it.
			local image = avif.avifImageCreate(width, height, 8, avif.AVIF_PIXEL_FORMAT_YUV444)
			if not image then error("there isn't enough memory", 0) end
			avif.avifImage_set_yuvRange(image, avif.AVIF_RANGE_FULL)
			-- A profile says what the colors are; without one they're sRGB.
			avif.avifImage_set_colorPrimaries(image, icc_profile and avif.AVIF_COLOR_PRIMARIES_UNSPECIFIED or avif.AVIF_COLOR_PRIMARIES_BT709)
			avif.avifImage_set_transferCharacteristics(image, icc_profile and avif.AVIF_TRANSFER_CHARACTERISTICS_UNSPECIFIED or avif.AVIF_TRANSFER_CHARACTERISTICS_SRGB)
			-- Identity stores red, green and blue as they are, which is the only way that loses nothing.
			avif.avifImage_set_matrixCoefficients(image, quality > 100 and avif.AVIF_MATRIX_COEFFICIENTS_IDENTITY or avif.AVIF_MATRIX_COEFFICIENTS_BT601)
			rgb:set_height(0, height)
			rgb:set_depth(0, 8)
			rgb:set_format(0, avif.AVIF_RGB_FORMAT_RGBA)
			rgb:set_pixels(0, pixels)
			rgb:set_rowBytes(0, 4 * width)
			require_avif_success(avif.avifImageRGBToYUV(image, rgb))
			-- Only the first picture's count.
			if frame_number == 1 then
				if icc_profile then require_avif_success(avif.avifImageSetProfileICC(image, memory.view(icc_profile))) end
				-- This also turns the picture as the orientation in it says (irot, imir), which is all that programs look at in an AVIF.
				local exif_bytes, xmp_packet = requested_image.exif_bytes, requested_image.xmp_packet
				if exif_bytes then require_avif_success(avif.avifImageSetMetadataExif(image, memory.view(exif_bytes))) end
				if xmp_packet then require_avif_success(avif.avifImageSetMetadataXMP(image, memory.view(xmp_packet))) end
			end
			if is_still then
				require_avif_success(avif.avifEncoderAddImage_AVIF_ADD_IMAGE_FLAG_SINGLE(encoder, image, 1))
			else
				-- libavif can't write it: the claims about avifEncoderAddImage say why.
				if avif.avifImage_transformFlags(image) ~= 0 then error("an animation can't have an orientation in its Exif data", 0) end
				require_avif_success(avif.avifEncoderAddImage_AVIF_ADD_IMAGE_FLAG_NONE(encoder, image, duration_ms))
			end
			avif.avifImageDestroy(image)
		end
		local output = avif.new.avifRWData(1)
		local _, error_number = avif.avifEncoderFinish(encoder, output)
		require_avif_success(error_number or avif.AVIF_RESULT_OK)
		local view = output:get_data(0)
		if not view then error("the encoder refused it", 0) end
		local file_bytes = memory.Bytes(view:size())
		file_bytes:write_string(0, view:text(0, view:size()))
		return file_bytes
	end

	return function()
		return encoder_process.create_encoding_request_handler(sys.memory, sys.input_file, sys.shared_memory, "avif", encode)
	end
end
