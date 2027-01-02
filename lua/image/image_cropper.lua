-- Creates a file from a part of an image. A JPEG stays a JPEG, of which only the blocks that need it are encoded again. Any other image
-- becomes a PNG with the bit depth and the color profile of the original, unless another format is requested. docs/metadata.md, "Format and pixels of an edited image",
-- explains the design.
local colors = require("image.colors")
local cropping = require("image.metadata.cropping")
local image_orientation = require("image.orientation")
local icc_profile = require("image.metadata.icc")
local in_png = require("image.metadata.in_png")
local jpeg_reencoding = require("image.jpeg_reencoding")
local jpeg_crop = require("image.jpeg_crop")
local jpeg_writer = require("image.jpeg_writer")
local memories = require("bind.memory")
local image_reader = require("image.image_reader")
local png_chunks = require("draw.png_chunk")
local png_row_encoders = require("draw.png_row_encoder")
local image_metadata = require("image.metadata.image_metadata")
local resized_image = require("image.resized_image")
local resizing = require("image.resizing")
local tiff_structure = require("image.metadata.tiff")
local image_encoder = require("image.image_encoder")

local M = {}

local ceil, floor, max, min = math.ceil, math.floor, math.max, math.min

-- MAX_BAND_PIXELS: How many pixels are read at once. MAX_SLICE_MS: How long encoding runs before other code can run.
local MAX_BAND_PIXELS, MAX_SLICE_MS = 2 ^ 21, 4
-- TIFF 6.0, section 16.
local PHOTOMETRIC_TAG, CMYK_PHOTOMETRIC = 262, 5
-- A JPEG segment has at most 65533 bytes of data. The identifier of an ICC profile takes 14 of them.
local MAX_ICC_SEGMENT_BYTES = 65519
-- The number from 1 to 100 that scales the standard quantization tables.
local JPEG_QUALITY_BY_PRESET = { closest = 97, smaller = 75, smallest = 50 } --: is(JPEG_QUALITY_BY_PRESET, Map(String, Number))
-- Qualities of image.image_encoder are from 0 to 100, and 101 is lossless. default_quality: If no quality is requested.
--: AdditionalFormat = { format_label = String, quality_by_preset = Map(String, Number), default_quality = Number, can_be_animated = Boolean, supports_alpha = Boolean, can_store_metadata = Boolean }
local ADDITIONAL_FORMATS = {
	webp = { format_label = "WebP", quality_by_preset = { closest = 95, smaller = 60, smallest = 40, exact = 101 }, default_quality = 80, can_be_animated = true, supports_alpha = true, can_store_metadata = true },
	avif = { format_label = "AVIF", quality_by_preset = { closest = 85, smaller = 45, smallest = 30 }, default_quality = 60, can_be_animated = false, supports_alpha = true, can_store_metadata = true },
	gif = { format_label = "GIF", quality_by_preset = {}, default_quality = 100, can_be_animated = true, supports_alpha = true, can_store_metadata = false },
} --: is(ADDITIONAL_FORMATS, Map(String, AdditionalFormat))
-- From 0, the fastest, to 10, the smallest file.
local ENCODING_EFFORT = 5

-- get_jpeg_quality(): Returns the quality from 1 to 100 for a JPEG that is encoded again as a whole, or nil to use the quality of the
-- original.
-- image_encoder: Encodes the additional formats. nil if there are none.
--: ImageCropperOptions = { memory = memories.Memory, metadata_reader = image_metadata.MetadataReader, now_ms = Function({}, { Number }), schedule = Function({ Function({}, {}), Number }, {}), get_jpeg_quality = Function({}, { Optional(Number) }), image_encoder = Optional(image_encoder.ImageEncoder) }
--: is_data_type(ImageCropperOptions)
-- quality_preset: "closest", "smaller", "smallest" or, only for WebP, "exact".
-- max_file_bytes: If the file would be larger than this, use the highest quality with which it isn't. Fails if there is none. If set, the
-- other fields don't choose the quality.
-- format_quality: The number that encoders of the format usually take: 1 to 100 for JPEG, 0 to 100 for WebP and AVIF. Used instead of
-- quality_preset if both are set. PNG ignores all of them. GIF only supports max_file_bytes.
--: CropQuality = { quality_preset = Optional(String), max_file_bytes = Optional(Number), format_quality = Optional(Number) }
-- source_image: The opened image of source_bytes. It has to stay open until the callback is called.
-- crop_rectangle: In pixels of the image as displayed.
-- part_dimensions: The size of the result, or nil to keep the size of the part. If the size changes, no blocks of a JPEG are copied, and
-- the overlay is resized together with the image.
-- output_format: "png", "jpeg" or one that list_additional_formats() returns. nil: A JPEG stays a JPEG, and any other image becomes a PNG.
-- In a JPEG, transparent areas become white. WebP and GIF keep all frames of an animation, and other formats only the first one.
-- quality: nil: Copy the blocks of a JPEG where possible, and use the default quality for other formats.
-- should_remove_hidden_data: Leave out all metadata, and all pixels that aren't visible.
-- render_overlay: Drawn over the image, or nil.
--: CropRequest = { part_dimensions = Optional(resizing.WantedDimensions), source_image = image_reader.OpenImage, source_bytes = String, crop_rectangle = image_orientation.ImageRectangle, output_format = Optional(String), quality = Optional(CropQuality), should_remove_hidden_data = Boolean, uses_fast_png_compression = Optional(Boolean), render_overlay = Optional(image_reader.RenderOverlay) }
--: is_data_type(CropRequest)
-- parsed_jpeg: nil if the file isn't a JPEG whose blocks can be copied, or if the part is resized.
-- resized_part: Encoded instead of the source image if the size changes. The crop_rectangle of the request then covers all of it. Otherwise
-- nil.
--: CropJob = { crop_request = CropRequest, encoded_format = String, parsed_jpeg = Optional(jpeg_crop.ParsedJpeg), resized_part = Optional(resized_image.ResizedPart) }
-- format: "png", "jpeg" or one of the additional formats. data_loss_message: What the new file lacks, for the user, or nil.
--: CroppedImageFile = { bytes = String, format = String, data_loss_message = Optional(String) }
--: CroppedImageCallback = Function({ Optional(CroppedImageFile), Optional(String) }, {})
-- parse_croppable_jpeg(bytes): Returns nil if this isn't a JPEG whose blocks can be copied.
-- get_lossless_crop_grid(source_image, parsed_jpeg): Returns where an area can start and end horizontally and vertically so that blocks are
-- copied, and nothing outside of the area gets into the file. The edges of the image are always possible as well.
-- list_additional_formats(): Returns which of "webp", "avif" and "gif" can be written now.
-- crop_image(request, callback): Calls callback(file) or callback(nil, error_message). Doesn't block.
local ImageCropper = {} --: is_interface(ImageCropper)
function ImageCropper.parse_croppable_jpeg(bytes)
	--: is(bytes, String)
	--: returns(Optional(jpeg_crop.ParsedJpeg))
end
function ImageCropper.get_lossless_crop_grid(source_image, parsed_jpeg)
	--: is(source_image, image_reader.OpenImage); is(parsed_jpeg, jpeg_crop.ParsedJpeg)
	--: returns(image_orientation.BlockGridAxis, image_orientation.BlockGridAxis)
end
function ImageCropper.is_jpeg(bytes)
	--: is(bytes, String)
	--: returns(Boolean)
end
function ImageCropper.list_additional_formats()
	--: returns(List(String))
end
function ImageCropper.crop_image(crop_request, callback)
	--: is(crop_request, CropRequest); is(callback, CroppedImageCallback)
	--: returns()
end

-- blend_alpha(under_alpha, alpha): Returns the resulting alpha, and the weight of the upper color in the result. For colors that aren't
-- premultiplied.
local function blend_alpha(under_alpha, alpha)
	--: is(under_alpha, Number); is(alpha, Number)
	--: returns(Number, Number)
	local blended_alpha = alpha + under_alpha * (1 - alpha)
	return blended_alpha, blended_alpha > 0 and alpha / blended_alpha or 0
end
-- blend_pixel(overlay_argb, r, g, b, image_alpha, max_channel_value): Returns the red, green, blue and alpha of the image with the overlay
-- on top.
--: BlendPixel = Function({ Number, Number, Number, Number, Number, Number }, { Number, Number, Number, Number })
local function create_pixel_blender(color_conversion)
	--: is(color_conversion, Optional(colors.ColorConversion))
	--: returns(BlendPixel)
	local converted_colors = {} --: is(converted_colors, Map(Number, List(Number)))
	-- Converts a color of the overlay from sRGB to the color space of the image.
	local function get_converted_color(r, g, b)
		--: is(r, Number); is(g, Number); is(b, Number)
		--: returns(List(Number))
		local packed_rgb = r * 65536 + g * 256 + b
		local converted = converted_colors[packed_rgb]
		if not converted then
			if color_conversion then converted = { colors.profile_rgb_from_srgb(color_conversion, packed_rgb) } else converted = { r / 255, g / 255, b / 255 } end
			converted_colors[packed_rgb] = converted
		end
		return converted
	end
	-- overlay_argb: Premultiplied, and not fully transparent. The other channels are from 0 to max_channel_value.
	return function(overlay_argb, r, g, b, image_alpha, max_channel_value)
		local alpha = floor(overlay_argb / 2 ^ 24)
		local blended_alpha, overlay_weight = blend_alpha(image_alpha / max_channel_value, alpha / 255)
		local overlay_color = get_converted_color(min(255, floor(floor(overlay_argb / 65536) % 256 * 255 / alpha + 0.5)), min(255, floor(floor(overlay_argb / 256) % 256 * 255 / alpha + 0.5)), min(255, floor(overlay_argb % 256 * 255 / alpha + 0.5)))
		return r + ((overlay_color[1] or 0) * max_channel_value - r) * overlay_weight, g + ((overlay_color[2] or 0) * max_channel_value - g) * overlay_weight, b + ((overlay_color[3] or 0) * max_channel_value - b) * overlay_weight, blended_alpha * max_channel_value
	end
end

local function is_jpeg(bytes)
	--: is(bytes, String)
	--: returns(Boolean)
	return bytes:sub(1, 3) == "\255\216\255"
end

-- The caller may close the image between two reads.
local function read_part(job, read_options, callback)
	--: is(job, CropJob); is(read_options, image_reader.ImageReadOptions); is(callback, image_reader.ImageReadCallback)
	--: returns()
	local source_image, resized_part = job.crop_request.source_image, job.resized_part
	if source_image.is_closed then return callback(nil, "the image is closed") end
	if resized_part then return resized_part.read_resized(read_options, callback) end
	source_image:read(read_options, callback)
end

function M.create_image_cropper(options)
	--: is(options, ImageCropperOptions)
	--: returns(ImageCropper)
	local jpeg_cropper, jpeg_reencoder, writer, png_row_encoder = jpeg_crop.create_jpeg_cropper(options.memory), jpeg_reencoding.create_jpeg_reencoder(options.memory), jpeg_writer.create_jpeg_writer(options.memory), png_row_encoders(options.memory)
	-- run_in_slices(run_task, callback): Runs run_task(pause) in slices, each of which ends at a call of pause().
	local function run_in_slices(run_task, callback)
		--: is(run_task, Function({ Function({}, {}) }, {})); is(callback, Function({ Optional(String) }, {}))
		--: returns()
		local run_next_step = create_step_function(run_task)
		local function run_slice()
			local slice_end_ms, is_over = options.now_ms() + MAX_SLICE_MS, false
			local ok, error_message = pcall(function()
				repeat is_over = run_next_step() until is_over or options.now_ms() >= slice_end_ms
			end)
			if not ok then return callback(error_message) end
			if is_over then callback(nil) else options.schedule(run_slice, 0) end
		end
		run_slice()
	end

	local function get_lossless_crop_grid(source_image, parsed_jpeg)
		--: is(source_image, image_reader.OpenImage); is(parsed_jpeg, jpeg_crop.ParsedJpeg)
		--: returns(image_orientation.BlockGridAxis, image_orientation.BlockGridAxis)
		return image_orientation.get_displayed_block_grid(source_image.exif_orientation, parsed_jpeg.width, parsed_jpeg.height, parsed_jpeg.mcu_width, parsed_jpeg.mcu_height)
	end
	-- Reads the part in bands of rows, and calls handle_band(image, pause) for each.
	local function read_bands(job, rectangle, has_16_bit_channels, handle_band, callback)
		--: is(job, CropJob); is(rectangle, image_orientation.ImageRectangle); is(has_16_bit_channels, Boolean); is(handle_band, Function({ image_reader.Image, Function({}, {}) }, {})); is(callback, Function({ Optional(String) }, {}))
		--: returns()
		local band_height = max(1, floor(MAX_BAND_PIXELS / rectangle.width))
		local function read_band(y)
			--: is(y, Number)
			--: returns()
			if y >= rectangle.height then return callback(nil) end
			local height = min(band_height, rectangle.height - y)
			local band_rectangle = { x = rectangle.x, y = rectangle.y + y, width = rectangle.width, height = height } --: is(band_rectangle, image_orientation.ImageRectangle)
			local read_options = { crop_rectangle = band_rectangle, output_size = { width = rectangle.width, height = height }, should_keep_stored_colors = true, should_read_16_bit_channels = has_16_bit_channels } --: is(read_options, image_reader.ImageReadOptions)
			read_part(job, read_options, function(image, error_message)
				if not image then return callback(error_message or "the image can't be read") end
				run_in_slices(function(pause) handle_band(image, pause) end, function(band_error)
					if band_error then callback(band_error) else read_band(y + height) end
				end)
			end)
		end
		read_band(0)
	end

	local function is_cmyk(job)
		--: is(job, CropJob)
		--: returns(Boolean)
		local source_bytes = job.crop_request.source_bytes
		local jpeg_header = job.parsed_jpeg or jpeg_cropper.parse_jpeg_header(source_bytes)
		if jpeg_header then return #jpeg_header.components == 4 end
		local has_tag, photometric = pcall(function()
			local tiff = tiff_structure.parse_tiff(source_bytes, true)
			local tag = tiff_structure.find_tag(tiff, "Image", PHOTOMETRIC_TAG)
			return tag and tiff_structure.read_numbers(tiff, tag)[1] or 0
		end)
		if not has_tag then photometric = nil end
		return photometric == CMYK_PHOTOMETRIC
	end
	-- Returns the PNG chunks that define the colors, messages about what is lost, and whether the PNG can be grayscale.
	local function get_png_color_chunks(job)
		--: is(job, CropJob)
		--: returns(List(png_chunks.PngChunk), List(String), Boolean)
		local crop_request = job.crop_request
		local source_image, chunks, data_loss_messages = crop_request.source_image, {}, {} --: is(chunks, List(png_chunks.PngChunk)); is(data_loss_messages, List(String))
		if source_image.frame_count > 1 then data_loss_messages[1] = "Only the first frame of the animation is kept." end
		if is_cmyk(job) then data_loss_messages[#data_loss_messages + 1] = "CMYK colors are converted to RGB." end
		if source_image.bits_per_channel > 16 then data_loss_messages[#data_loss_messages + 1] = "Color depth is reduced to 16 bits per channel." end
		if crop_request.source_bytes:sub(1, 8) == in_png.SIGNATURE then return in_png.list_color_and_density_chunks(crop_request.source_bytes), data_loss_messages, source_image.is_grayscale end
		local icc_profile_bytes, cicp_color_codes = source_image.icc_profile_bytes, source_image.cicp_color_codes
		local color_space = icc_profile_bytes and icc_profile.get_color_space(icc_profile_bytes) or ""
		if icc_profile_bytes and (color_space == "RGB" or color_space == "GRAY") then chunks[1] = icc_profile.create_png_profile_chunk(icc_profile_bytes)
		elseif cicp_color_codes then
			-- PNG 11.3.2.6. The last two bytes say that the colors are RGB, and use the full range.
			local primaries, transfer_characteristics = cicp_color_codes:match("^(%d+) (%d+)$")
			chunks[1] = { chunk_type = "cICP", data = string.char((tonumber(primaries) or 1) % 256, (tonumber(transfer_characteristics) or 13) % 256, 0, 1) }
		end
		-- A grayscale profile is only valid for a grayscale PNG, and an RGB profile only for one with colors.
		return chunks, data_loss_messages, color_space == "GRAY" or source_image.is_grayscale and color_space ~= "RGB"
	end

	local function get_overlay_color_warning(source_image)
		--: is(source_image, image_reader.OpenImage)
		--: returns(Optional(String))
		if not source_image.cicp_color_codes or source_image.cicp_color_codes == "1 13" or source_image.icc_profile_bytes then return nil end
		return "Drawn colors can look different: the image's color space isn't sRGB."
	end

	local function create_png(job, source_metadata, callback)
		--: is(job, CropJob); is(source_metadata, Optional(image_metadata.ImageMetadata)); is(callback, CroppedImageCallback)
		--: returns()
		local crop_request = job.crop_request
		local source_image, rectangle = crop_request.source_image, crop_request.crop_rectangle
		local chunks, data_loss_messages, is_gray = get_png_color_chunks(job)
		local has_16_bit_channels, render_overlay = source_image.bits_per_channel > 8, crop_request.render_overlay
		local icc_profile_bytes = source_image.icc_profile_bytes
		local color_conversion = render_overlay and icc_profile_bytes and colors.create_color_conversion(icc_profile_bytes, options.memory) or nil
		if render_overlay then
			-- The overlay can have colors, and a grayscale profile isn't valid for an image with colors.
			if is_gray then
				local remaining_chunks = {} --: is(remaining_chunks, List(png_chunks.PngChunk))
				for _, chunk in ipairs(chunks) do if chunk.chunk_type == "pHYs" then remaining_chunks[#remaining_chunks + 1] = chunk end end
				if #remaining_chunks < #chunks then data_loss_messages[#data_loss_messages + 1] = "The grayscale color profile is removed." end
				chunks, is_gray, color_conversion = remaining_chunks, false, nil
			end
			data_loss_messages[#data_loss_messages + 1] = get_overlay_color_warning(source_image)
		end
		if source_metadata then
			local metadata_parts, data_loss_message = cropping.filter_for_cropped_image(source_metadata, rectangle.width, rectangle.height, nil)
			for _, chunk in ipairs(cropping.png_chunks_from_parts(metadata_parts)) do chunks[#chunks + 1] = chunk end
			if data_loss_message then data_loss_messages[#data_loss_messages + 1] = data_loss_message end
		end
		local function encode_rows(has_alpha)
			--: is(has_alpha, Boolean)
			--: returns()
			local row_encoder = png_row_encoder.create_row_encoder({
				width = rectangle.width, height = rectangle.height, output_bits_per_channel = has_16_bit_channels and 16 or 8, is_gray = is_gray, has_alpha = has_alpha, chunks = chunks,
				is_fast_compression = job.crop_request.uses_fast_png_compression == true,
			})
			local next_row, blend_pixel = 0, create_pixel_blender(color_conversion)
			read_bands(job, rectangle, has_16_bit_channels, function(image, pause)
				local rgba16_pixels, px, overlay_pixels = image.rgba16_pixels, image.pixels, render_overlay and render_overlay({ x = rectangle.x, y = rectangle.y + next_row, width = image.width, height = image.height }) or nil
				next_row = next_row + image.height
				local width = image.width
				local function read_row(y, channels)
					--: is(y, Number); is(channels, memories.Int32s)
					if rgba16_pixels then
						for i = 0, width * 4 - 1 do channels:set(i, rgba16_pixels:get(y * width * 4 + i)) end
						return
					end
					for x = 0, width - 1 do
						local argb = px:get(y * width + x)
						channels:set(x * 4, floor(argb / 65536) % 256)
						channels:set(x * 4 + 1, floor(argb / 256) % 256)
						channels:set(x * 4 + 2, argb % 256)
						channels:set(x * 4 + 3, floor(argb / 2 ^ 24))
					end
				end
				--: is(read_row, png_row_encoders.PixelRowReader)
				if not overlay_pixels then return row_encoder.encode_rows(read_row, image.height, pause) end
				local max_channel_value, band_overlay = rgba16_pixels and 65535 or 255, overlay_pixels --: is(band_overlay, memories.UInt32s)
				local function read_blended_row(y, channels)
					--: is(y, Number); is(channels, memories.Int32s)
					read_row(y, channels)
					for x = 0, width - 1 do
						local overlay_argb = band_overlay:get(y * width + x)
						if overlay_argb >= 2 ^ 24 then
							local offset = x * 4
							local r, g, b, a = blend_pixel(overlay_argb, channels:get(offset), channels:get(offset + 1), channels:get(offset + 2), has_alpha and channels:get(offset + 3) or max_channel_value, max_channel_value)
							channels:set(offset, floor(r + 0.5))
							channels:set(offset + 1, floor(g + 0.5))
							channels:set(offset + 2, floor(b + 0.5))
							channels:set(offset + 3, floor(a + 0.5))
						end
					end
				end
				--: is(read_blended_row, png_row_encoders.PixelRowReader)
				row_encoder.encode_rows(read_blended_row, image.height, pause)
			end, function(error_message)
				if error_message then return callback(nil, error_message) end
				local file_bytes = "" --: is(file_bytes, String)
				run_in_slices(function(pause) file_bytes = row_encoder.finish_file(pause) end, function(finishing_error_message)
					if finishing_error_message then return callback(nil, finishing_error_message) end
					callback({ bytes = file_bytes, format = "png", data_loss_message = #data_loss_messages > 0 and table.concat(data_loss_messages, "\n") or nil })
				end)
			end)
		end
		if not source_image.has_alpha then return encode_rows(false) end
		-- Many files support transparent pixels, but don't contain any.
		local is_opaque = true
		read_bands(job, rectangle, has_16_bit_channels, function(image, pause)
			local rgba16_pixels, px, max_channel_value = image.rgba16_pixels, image.pixels, has_16_bit_channels and 65535 or 255
			for i = 0, image.width * image.height - 1 do
				if (rgba16_pixels and rgba16_pixels:get(i * 4 + 3) or floor(px:get(i) / 2 ^ 24)) < max_channel_value then
					is_opaque = false
					return
				end
				if i % 65536 == 65535 then pause() end
			end
		end, function(error_message)
			if error_message then callback(nil, error_message) else encode_rows(not is_opaque) end
		end)
	end

	-- jpeg_quality: Encode everything with this quality. nil: Copy blocks where possible, and use the quality of the original for the rest.
	local function create_jpeg(job, source_metadata, callback, jpeg_quality)
		--: is(job, CropJob); is(source_metadata, Optional(image_metadata.ImageMetadata)); is(callback, CroppedImageCallback); is(jpeg_quality, Optional(Number))
		--: returns()
		local crop_request = job.crop_request
		local source_image, parsed_jpeg, render_overlay, exif_orientation = crop_request.source_image, job.parsed_jpeg, crop_request.render_overlay, job.resized_part and 1 or crop_request.source_image.exif_orientation
		local resized_part = job.resized_part
		local displayed_width, displayed_height = resized_part and resized_part.resize_plan.result_width or source_image.width, resized_part and resized_part.resize_plan.result_height or source_image.height
		local jpeg_header = parsed_jpeg or not resized_part and jpeg_cropper.parse_jpeg_header(crop_request.source_bytes) or nil
		local stored_width, stored_height = jpeg_header and jpeg_header.width or exif_orientation > 4 and displayed_height or displayed_width, jpeg_header and jpeg_header.height or exif_orientation > 4 and displayed_width or displayed_height
		local stored_rectangle, component_count = image_orientation.stored_from_displayed_rectangle(exif_orientation, stored_width, stored_height, crop_request.crop_rectangle), jpeg_header and #jpeg_header.components or source_image.is_grayscale and 1 or 3
		local icc_profile_bytes, data_loss_messages, metadata_segments = source_image.icc_profile_bytes, {}, "" --: is(data_loss_messages, List(String))
		local color_space = icc_profile_bytes and icc_profile.get_color_space(icc_profile_bytes) or ""
		-- The overlay can have colors, so a grayscale image becomes a JPEG with colors.
		local must_add_colors = render_overlay ~= nil and component_count == 1
		-- A JPEG has no transparent pixels.
		local has_alpha, has_transparent_pixel = source_image.has_alpha and not jpeg_header, false
		if render_overlay then data_loss_messages[1] = get_overlay_color_warning(source_image) end
		if not jpeg_header then
			if source_image.frame_count > 1 then data_loss_messages[#data_loss_messages + 1] = "Only the first frame of the animation is kept." end
			if source_image.bits_per_channel > 8 then data_loss_messages[#data_loss_messages + 1] = "Color depth is reduced to 8 bits per channel." end
			if source_image.cicp_color_codes and source_image.cicp_color_codes ~= "1 13" then data_loss_messages[#data_loss_messages + 1] = "Colors can look different: the color space isn't sRGB and has no profile to embed." end
		end
		if source_metadata then
			local metadata_parts, data_loss_message = cropping.filter_for_cropped_image(source_metadata, stored_rectangle.width, stored_rectangle.height, exif_orientation)
			metadata_segments = cropping.jpeg_segments_from_parts(metadata_parts)
			if data_loss_message then data_loss_messages[#data_loss_messages + 1] = data_loss_message end
		elseif exif_orientation ~= 1 then metadata_segments = cropping.jpeg_segments_from_parts({ cropping.create_orientation_part(exif_orientation) }) end
		local blend_pixel = create_pixel_blender(render_overlay and icc_profile_bytes and color_space ~= "GRAY" and colors.create_color_conversion(icc_profile_bytes, options.memory) or nil)

		-- Encodes the MCUs for which should_encode_mcu returns true, row by row. MCUs are counted from the top left of the area. Calls
		-- handle_mcu after each one.
		local function encode_mcus(jpeg_form, should_encode_mcu, get_destination, get_destination_offset, handle_mcu, encoded_callback)
			--: is(jpeg_form, jpeg_reencoding.JpegForm); is(should_encode_mcu, Function({ Number, Number, Boolean }, { Boolean })); is(get_destination, Function({}, { memories.Int16s })); is(get_destination_offset, Function({}, { Number })); is(handle_mcu, Function({ Number, Number }, {})); is(encoded_callback, Function({ Optional(String) }, {}))
			--: returns()
			local mcu_width, mcu_height, has_16_bit_channels = jpeg_form.mcu_width, jpeg_form.mcu_height, source_image.bits_per_channel > 8
			local mcu_columns, band_height = ceil(stored_rectangle.width / mcu_width), max(1, floor(MAX_BAND_PIXELS / stored_rectangle.width / mcu_height)) * mcu_height
			local function encode_band(top)
				--: is(top, Number)
				--: returns()
				if top >= stored_rectangle.height then return encoded_callback(nil) end
				local height = min(band_height, stored_rectangle.height - top)
				local displayed_rectangle = image_orientation.displayed_from_stored_rectangle(exif_orientation, stored_width, stored_height, { x = stored_rectangle.x, y = stored_rectangle.y + top, width = stored_rectangle.width, height = height })
				local band_rectangle = { x = displayed_rectangle.x, y = displayed_rectangle.y, width = displayed_rectangle.width, height = displayed_rectangle.height } --: is(band_rectangle, image_orientation.ImageRectangle)
				local first_offset, column_step, row_step = image_orientation.get_pixel_steps(exif_orientation, stored_rectangle.width, height)
				local overlay_pixels = render_overlay and render_overlay(band_rectangle)
				local mcu_indices = {} --: is(mcu_indices, List(Number))
				run_in_slices(function(pause)
					for y = 0, ceil(height / mcu_height) - 1 do
						for x = 0, mcu_columns - 1 do
							local has_overlay = false
							if overlay_pixels then
								for pixel_y = y * mcu_height, min(height, (y + 1) * mcu_height) - 1 do
									for pixel_x = x * mcu_width, min(stored_rectangle.width, (x + 1) * mcu_width) - 1 do has_overlay = has_overlay or overlay_pixels:get(first_offset + pixel_x * column_step + pixel_y * row_step) >= 2 ^ 24 end
								end
							end
							if should_encode_mcu(x, top / mcu_height + y, has_overlay) then mcu_indices[#mcu_indices + 1] = y * mcu_columns + x end
						end
						pause()
					end
				end, function(error_message)
					if error_message then return encoded_callback(error_message) end
					if #mcu_indices == 0 then return encode_band(top + height) end
					local read_options = { crop_rectangle = band_rectangle, output_size = { width = band_rectangle.width, height = band_rectangle.height }, should_keep_stored_colors = true, should_read_16_bit_channels = has_16_bit_channels } --: is(read_options, image_reader.ImageReadOptions)
					read_part(job, read_options, function(image, read_error)
						if not image then return encoded_callback(read_error or "the image can't be read") end
						local rgba16_pixels, px = image.rgba16_pixels, image.pixels
						local max_channel_value = rgba16_pixels and 65535 or 255
						local scale = jpeg_form.max_channel_value / max_channel_value
						local function get_pixel_channels(x, y)
							--: is(x, Number); is(y, Number)
							local offset = first_offset + x * column_step + y * row_step
							local argb = rgba16_pixels and 0 or px:get(offset)
							local r, g, b = floor(argb / 65536) % 256, floor(argb / 256) % 256, argb % 256
							if rgba16_pixels then r, g, b = rgba16_pixels:get(offset * 4), rgba16_pixels:get(offset * 4 + 1), rgba16_pixels:get(offset * 4 + 2) end
							if has_alpha then
								local alpha = rgba16_pixels and rgba16_pixels:get(offset * 4 + 3) or floor(argb / 2 ^ 24)
								if alpha < max_channel_value then
									-- Blend with white in the stored colors, as other programs do.
									local opacity = alpha / max_channel_value
									r, g, b, has_transparent_pixel = max_channel_value + (r - max_channel_value) * opacity, max_channel_value + (g - max_channel_value) * opacity, max_channel_value + (b - max_channel_value) * opacity, true
								end
							end
							local overlay_argb = overlay_pixels and overlay_pixels:get(offset) or 0
							if overlay_argb >= 2 ^ 24 then r, g, b = blend_pixel(overlay_argb, r, g, b, max_channel_value, max_channel_value) end
							return r * scale, g * scale, b * scale
						end
						--: is(get_pixel_channels, jpeg_reencoding.GetPixelChannels)
						run_in_slices(function(pause)
							for i, mcu_index in ipairs(mcu_indices) do
								local x = mcu_index % mcu_columns
								local y = (mcu_index - x) / mcu_columns
								jpeg_reencoder.write_mcu(jpeg_form, get_pixel_channels, x * mcu_width, y * mcu_height, stored_rectangle.width, height, get_destination(), get_destination_offset())
								handle_mcu(x, top / mcu_height + y)
								if i % 16 == 0 then pause() end
							end
						end, function(encode_error)
							if encode_error then encoded_callback(encode_error) else encode_band(top + height) end
						end)
					end)
				end)
			end
			encode_band(0)
		end

		local function report_jpeg(bytes)
			--: is(bytes, String)
			--: returns()
			if has_transparent_pixel then data_loss_messages[#data_loss_messages + 1] = "Transparent areas become white." end
			callback({ bytes = bytes, format = "jpeg", data_loss_message = #data_loss_messages > 0 and table.concat(data_loss_messages, "\n") or nil })
		end
		local function reencode_completely()
			local should_keep_profile = icc_profile_bytes ~= nil and (component_count == 1 and not must_add_colors or component_count == 3 and color_space ~= "GRAY")
			if component_count == 4 then data_loss_messages[#data_loss_messages + 1] = "CMYK colors are converted to RGB." elseif must_add_colors and icc_profile_bytes then data_loss_messages[#data_loss_messages + 1] = "The grayscale color profile is removed." end
			local jpeg_form = jpeg_reencoder.create_jpeg_form(jpeg_header, { is_gray = source_image.is_grayscale, has_added_colors = must_add_colors, quality = jpeg_quality or options.get_jpeg_quality() })
			local components, mcu_width, mcu_height, mcu_values, write_symbol, replay_symbols = jpeg_form.components, jpeg_form.mcu_width, jpeg_form.mcu_height, options.memory.Int16s(jpeg_form.values_per_mcu), writer.create_symbol_recorder()
			local write_block = writer.create_block_writer(write_symbol, jpeg_form.bits_per_channel)
			encode_mcus(jpeg_form, function() return true end, function() return mcu_values end, function() return 0 end, function(x, y)
				local value_offset = 0
				for i, component in ipairs(components) do
					local block_columns, block_rows = ceil(ceil(stored_rectangle.width * component.horizontal_factor * 8 / mcu_width) / 8), ceil(ceil(stored_rectangle.height * component.vertical_factor * 8 / mcu_height) / 8)
					for block_y = 0, component.vertical_factor - 1 do
						for block_x = 0, component.horizontal_factor - 1 do
							write_block(i, x * component.horizontal_factor + block_x < block_columns and y * component.vertical_factor + block_y < block_rows and mcu_values or nil, value_offset)
							value_offset = value_offset + 64
						end
					end
				end
			end, function(error_message)
				if error_message then return callback(nil, error_message) end
				local density_segment, color_segments = "", ""
				if jpeg_header then density_segment, color_segments = writer.copy_density_and_color_segments(jpeg_header, { includes_adobe_segment = jpeg_form.can_keep_adobe_segment, includes_icc_profile = should_keep_profile })
				elseif icc_profile_bytes and should_keep_profile then
					-- ICC.1:2010, B.4: Split into segments, each with its number and the total count.
					local segment_count = ceil(#icc_profile_bytes / MAX_ICC_SEGMENT_BYTES)
					if segment_count > 255 then data_loss_messages[#data_loss_messages + 1] = "The color profile is removed: it's too large for JPEG." else
						for i = 1, segment_count do
							local data = "ICC_PROFILE\0" .. string.char(i, segment_count) .. icc_profile_bytes:sub((i - 1) * MAX_ICC_SEGMENT_BYTES + 1, i * MAX_ICC_SEGMENT_BYTES)
							color_segments = color_segments .. "\255\226" .. string.char(floor((#data + 2) / 256), (#data + 2) % 256) .. data
						end
					end
				end
				local bytes = ""
				run_in_slices(function(pause)
					bytes = writer.write_jpeg({ width = stored_rectangle.width, height = stored_rectangle.height, bits_per_channel = jpeg_form.bits_per_channel, components = components, quantization_segments = jpeg_form.quantization_segments, density_segment = density_segment, metadata_segments = metadata_segments, color_segments = color_segments }, replay_symbols, pause)
				end, function(write_error)
					if write_error then callback(nil, write_error) else report_jpeg(bytes) end
				end)
			end)
		end
		if jpeg_quality or not parsed_jpeg or stored_rectangle.x % parsed_jpeg.mcu_width > 0 or stored_rectangle.y % parsed_jpeg.mcu_height > 0 then return reencode_completely() end
		local hidden_pixel_count = jpeg_cropper.count_hidden_pixels(parsed_jpeg, stored_rectangle)
		local should_clear_hidden_pixels = hidden_pixel_count > 0 and crop_request.should_remove_hidden_data
		if (render_overlay or should_clear_hidden_pixels) and (must_add_colors or component_count ~= 1 and component_count ~= 3) then return reencode_completely() end

		-- Copies all MCUs that aren't encoded again.
		local function copy_with_replaced_mcus(jpeg_form, should_encode_mcu)
			--: is(jpeg_form, Optional(jpeg_reencoding.JpegForm)); is(should_encode_mcu, Function({ Number, Number, Boolean }, { Boolean }))
			--: returns()
			local values_per_mcu, mcu_capacity = jpeg_form and jpeg_form.values_per_mcu or 64, 1
			local mcu_values, mcu_indices, mcu_columns = options.memory.Int16s(values_per_mcu), {}, ceil(stored_rectangle.width / parsed_jpeg.mcu_width) --: is(mcu_indices, List(Number))
			local function copy_blocks(error_message)
				--: is(error_message, Optional(String))
				--: returns()
				if error_message then return callback(nil, error_message) end
				local bytes = ""
				run_in_slices(function(pause)
					bytes = jpeg_cropper.crop_jpeg(parsed_jpeg, stored_rectangle, metadata_segments, pause, { mcu_indices = mcu_indices, mcu_values = mcu_values, values_per_mcu = values_per_mcu })
				end, function(copy_error)
					-- The blocks of a damaged file can't be copied, but FFmpeg decodes as much of it as possible.
					if copy_error then return reencode_completely() end
					if hidden_pixel_count > 0 and not crop_request.should_remove_hidden_data then data_loss_messages[#data_loss_messages + 1] = ("Up to %d px outside the crop remain in the file."):format(hidden_pixel_count) end
					report_jpeg(bytes)
				end)
			end
			if not jpeg_form then return copy_blocks(nil) end
			encode_mcus(jpeg_form, should_encode_mcu, function() return mcu_values end, function() return #mcu_indices * values_per_mcu end, function(x, y)
				mcu_indices[#mcu_indices + 1] = y * mcu_columns + x
				if #mcu_indices == mcu_capacity then
					local larger_values = options.memory.Int16s(mcu_capacity * 2 * values_per_mcu)
					larger_values:copy(0, mcu_values, 0, mcu_capacity * values_per_mcu)
					mcu_values, mcu_capacity = larger_values, mcu_capacity * 2
				end
			end, copy_blocks)
		end
		if not render_overlay and not should_clear_hidden_pixels then return copy_with_replaced_mcus(nil, function() return false end) end
		local last_mcu_column, last_mcu_row = ceil(stored_rectangle.width / parsed_jpeg.mcu_width) - 1, ceil(stored_rectangle.height / parsed_jpeg.mcu_height) - 1
		-- Encode blocks that also contain pixels outside of the area from the visible pixels only.
		copy_with_replaced_mcus(jpeg_reencoder.create_jpeg_form(parsed_jpeg, { is_gray = source_image.is_grayscale, has_added_colors = false, quality = nil }), function(x, y, has_overlay) return has_overlay or should_clear_hidden_pixels and (x == last_mcu_column or y == last_mcu_row) end)
	end

	-- encoder_quality: nil: The default quality of the format.
	local function create_additional_format(job, source_metadata, callback, encoder_quality)
		--: is(job, CropJob); is(source_metadata, Optional(image_metadata.ImageMetadata)); is(callback, CroppedImageCallback); is(encoder_quality, Optional(Number))
		--: returns()
		local crop_request = job.crop_request
		local source_image, rectangle, render_overlay, encoder, format = crop_request.source_image, crop_request.crop_rectangle, crop_request.render_overlay, options.image_encoder, job.encoded_format
		local additional_format = ADDITIONAL_FORMATS[format]
		if not encoder or not additional_format then return callback(nil, "this format can't be written here") end
		local data_loss_messages, icc_profile_bytes, exif_bytes, xmp_packet = {}, source_image.icc_profile_bytes, nil, nil --: is(data_loss_messages, List(String)); is(exif_bytes, Optional(String)); is(xmp_packet, Optional(String))
		local frame_count = additional_format.can_be_animated and source_image.frame_count or 1
		if source_image.frame_count > frame_count then data_loss_messages[#data_loss_messages + 1] = "Only the first frame of the animation is kept." end
		if is_cmyk(job) then data_loss_messages[#data_loss_messages + 1] = "CMYK colors are converted to RGB." end
		if source_image.bits_per_channel > 8 then data_loss_messages[#data_loss_messages + 1] = "Color depth is reduced to 8 bits per channel." end
		if format == "gif" then data_loss_messages[#data_loss_messages + 1] = "GIF frames have at most 256 colors and no partial transparency." end
		if source_image.cicp_color_codes and source_image.cicp_color_codes ~= "1 13" then data_loss_messages[#data_loss_messages + 1] = "Colors can look different: the color space isn't sRGB and has no profile to embed." end
		if icc_profile_bytes and not additional_format.can_store_metadata then
			data_loss_messages[#data_loss_messages + 1] = "Colors can look different: " .. additional_format.format_label .. " can't store the color profile."
			icc_profile_bytes = nil
		elseif icc_profile_bytes and icc_profile.get_color_space(icc_profile_bytes) == "GRAY" then
			-- The pixels are written as RGB.
			data_loss_messages[#data_loss_messages + 1] = "The grayscale color profile is removed."
			icc_profile_bytes = nil
		end
		if render_overlay then data_loss_messages[#data_loss_messages + 1] = get_overlay_color_warning(source_image) end
		if source_metadata then
			local metadata_parts, data_loss_message = cropping.filter_for_cropped_image(source_metadata, rectangle.width, rectangle.height, nil)
			local has_removed_metadata = false
			for _, metadata_part in ipairs(metadata_parts) do
				if metadata_part.block_type == "exif" and additional_format.can_store_metadata then exif_bytes = metadata_part.bytes elseif metadata_part.block_type == "xmp" and additional_format.can_store_metadata then xmp_packet = metadata_part.bytes else has_removed_metadata = true end
			end
			if data_loss_message then data_loss_messages[#data_loss_messages + 1] = data_loss_message end
			if has_removed_metadata then data_loss_messages[#data_loss_messages + 1] = additional_format.can_store_metadata and "Comments and IPTC data are removed: " .. additional_format.format_label .. " can't store them." or "Metadata is removed: " .. additional_format.format_label .. " can't store it." end
		end
		local encoding, error_message = encoder.begin_encoding({ format = format, width = rectangle.width, height = rectangle.height, quality = encoder_quality or additional_format.default_quality, effort = ENCODING_EFFORT, loop_count = 0, icc_profile = icc_profile_bytes, exif_bytes = exif_bytes, xmp_packet = xmp_packet })
		if not encoding then return callback(nil, error_message) end
		local blend_pixel, frame_durations_seconds = create_pixel_blender(render_overlay and icc_profile_bytes and colors.create_color_conversion(icc_profile_bytes, options.memory) or nil), source_image.frame_durations_seconds
		local rgba_bytes, band_height = options.memory.Bytes(rectangle.width * rectangle.height * 4), max(1, floor(MAX_BAND_PIXELS / rectangle.width))
		local function fail_encoding(encoding_error)
			--: is(encoding_error, Optional(String))
			--: returns()
			encoding.discard()
			callback(nil, encoding_error or "the image can't be read")
		end
		local function encode_frame(frame_number)
			--: is(frame_number, Number)
			--: returns()
			if frame_number == frame_count then
				encoding.finish(function(bytes, finish_error)
					if not bytes then return callback(nil, finish_error) end
					callback({ bytes = bytes, format = format, data_loss_message = #data_loss_messages > 0 and table.concat(data_loss_messages, "\n") or nil })
				end)
				return
			end
			local function encode_band(y)
				--: is(y, Number)
				--: returns()
				if y >= rectangle.height then
					local is_added, frame_error = encoding.add_frame(rgba_bytes, (frame_durations_seconds and frame_durations_seconds[frame_number + 1] or 0) * 1000)
					if not is_added then return fail_encoding(frame_error) end
					return encode_frame(frame_number + 1)
				end
				local height = min(band_height, rectangle.height - y)
				local band_rectangle = { x = rectangle.x, y = rectangle.y + y, width = rectangle.width, height = height } --: is(band_rectangle, image_orientation.ImageRectangle)
				local read_options = { frame_number = frame_number, crop_rectangle = band_rectangle, output_size = { width = rectangle.width, height = height }, should_keep_stored_colors = true } --: is(read_options, image_reader.ImageReadOptions)
				read_part(job, read_options, function(band_image, read_error)
					if not band_image then return fail_encoding(read_error) end
					local px, overlay_pixels, offset = band_image.pixels, render_overlay and render_overlay(band_rectangle) or nil, y * rectangle.width * 4
					run_in_slices(function(pause)
						for i = 0, band_image.width * band_image.height - 1 do
							local argb = px:get(i)
							local r, g, b, a = floor(argb / 65536) % 256, floor(argb / 256) % 256, argb % 256, floor(argb / 2 ^ 24)
							local overlay_argb = overlay_pixels and overlay_pixels:get(i) or 0
							if overlay_argb >= 2 ^ 24 then
								r, g, b, a = blend_pixel(overlay_argb, r, g, b, source_image.has_alpha and a or 255, 255)
								r, g, b, a = floor(r + 0.5), floor(g + 0.5), floor(b + 0.5), floor(a + 0.5)
							end
							rgba_bytes:set(offset + i * 4, r)
							rgba_bytes:set(offset + i * 4 + 1, g)
							rgba_bytes:set(offset + i * 4 + 2, b)
							rgba_bytes:set(offset + i * 4 + 3, source_image.has_alpha and a or 255)
							if i % 65536 == 65535 then pause() end
						end
					end, function(band_error)
						if band_error then fail_encoding(band_error) else encode_band(y + height) end
					end)
				end)
			end
			encode_band(0)
		end
		encode_frame(0)
	end

	-- Finds the highest quality with which the file isn't larger than max_file_bytes. Tries the default first, and then does a binary
	-- search, which takes 7 more attempts.
	--   encode_with_quality(quality, callback): Higher numbers are better. nil: The default.
	local function fit_file_size(encode_with_quality, min_quality, max_quality, format_label, max_file_bytes, callback)
		--: is(encode_with_quality, Function({ Optional(Number), CroppedImageCallback }, {})); is(min_quality, Number); is(max_quality, Number); is(format_label, String); is(max_file_bytes, Number); is(callback, CroppedImageCallback)
		--: returns()
		local best_file, smallest_byte_count = nil, nil --: is(best_file, Optional(CroppedImageFile)); is(smallest_byte_count, Optional(Number))
		local function try_middle_quality()
			--: returns()
			if min_quality > max_quality then
				if best_file then return callback(best_file) end
				return callback(nil, ("no %s is that small: the smallest is %d bytes"):format(format_label, smallest_byte_count or 0))
			end
			local middle_quality = floor((min_quality + max_quality) / 2)
			encode_with_quality(middle_quality, function(cropped_file, error_message)
				if not cropped_file then return callback(nil, error_message) end
				if #cropped_file.bytes <= max_file_bytes then best_file, min_quality = cropped_file, middle_quality + 1 else
					max_quality = middle_quality - 1
					smallest_byte_count = min(smallest_byte_count or #cropped_file.bytes, #cropped_file.bytes)
				end
				try_middle_quality()
			end)
		end
		encode_with_quality(nil, function(cropped_file, error_message)
			if not cropped_file then return callback(nil, error_message) end
			if #cropped_file.bytes <= max_file_bytes then callback(cropped_file) else try_middle_quality() end
		end)
	end

	-- Returns the job with the resized image if its size changes, and the callback to use. Returns nil, the callback and an error message
	-- if this isn't possible.
	local function create_resized_job(job, callback)
		--: is(job, CropJob); is(callback, CroppedImageCallback)
		--: returns(Optional(CropJob), CroppedImageCallback, Optional(String))
		local crop_request = job.crop_request
		local part_dimensions, rectangle, source_image, render_overlay = crop_request.part_dimensions, crop_request.crop_rectangle, crop_request.source_image, crop_request.render_overlay
		if not part_dimensions then return job, callback, nil end
		local resize_plan, error_message = resizing.create_resize_plan(part_dimensions, rectangle.width, rectangle.height)
		if not resize_plan then return nil, callback, error_message end
		if not resizing.changes_dimensions(resize_plan, rectangle.width, rectangle.height) then return job, callback, nil end
		local resizing_dependencies = { pixel_memory = options.memory, run_in_slices = run_in_slices } --: is(resizing_dependencies, resized_image.ResizingDependencies)
		local render_resized_overlay = nil --: is(render_resized_overlay, Optional(image_reader.RenderOverlay))
		if render_overlay then render_resized_overlay = resized_image.resize_overlay(resizing_dependencies, render_overlay, rectangle, resize_plan) end
		local resized_request = { part_dimensions = nil, source_image = source_image, source_bytes = crop_request.source_bytes, uses_fast_png_compression = crop_request.uses_fast_png_compression, crop_rectangle = { x = 0, y = 0, width = resize_plan.result_width, height = resize_plan.result_height }, output_format = job.encoded_format,
			quality = crop_request.quality, should_remove_hidden_data = crop_request.should_remove_hidden_data, render_overlay = render_resized_overlay } --: is(resized_request, CropRequest)
		local resized_job = { crop_request = resized_request, encoded_format = job.encoded_format, parsed_jpeg = nil, resized_part = resized_image.create_resized_image(resizing_dependencies, source_image, rectangle, resize_plan) } --: is(resized_job, CropJob)
		-- Add the message here, because encoding only gets the resized pixels.
		if job.encoded_format ~= "jpeg" or not is_cmyk(job) then return resized_job, callback, nil end
		return resized_job, function(cropped_file, crop_error)
			if cropped_file then cropped_file.data_loss_message = "CMYK colors are converted to RGB." .. (cropped_file.data_loss_message and "\n" .. cropped_file.data_loss_message or "") end
			callback(cropped_file, crop_error)
		end, nil
	end

	local function crop_image(crop_request, callback)
		--: is(crop_request, CropRequest); is(callback, CroppedImageCallback)
		--: returns()
		local encoded_format = crop_request.output_format or is_jpeg(crop_request.source_bytes) and "jpeg" or "png"
		if encoded_format ~= "png" and encoded_format ~= "jpeg" and not ADDITIONAL_FORMATS[encoded_format] then return callback(nil, "this format can't be written here") end
		local requested_preset, requested_format = crop_request.quality and crop_request.quality.quality_preset, ADDITIONAL_FORMATS[encoded_format]
		local quality_by_preset = requested_format and requested_format.quality_by_preset or JPEG_QUALITY_BY_PRESET
		if requested_preset and encoded_format ~= "png" and not quality_by_preset[requested_preset] then return callback(nil, "this format can't be written with this quality") end
		local unresized_job = { crop_request = crop_request, encoded_format = encoded_format, parsed_jpeg = jpeg_cropper.parse_croppable_jpeg(crop_request.source_bytes), resized_part = nil } --: is(unresized_job, CropJob)
		local resized_job, job_callback, resize_error = create_resized_job(unresized_job, callback)
		if not resized_job then return callback(nil, resize_error) end
		local job = resized_job
		local function create_file(source_metadata)
			--: is(source_metadata, Optional(image_metadata.ImageMetadata))
			--: returns()
			local crop_quality, additional_format = crop_request.quality, ADDITIONAL_FORMATS[job.encoded_format]
			local max_file_bytes, quality_preset = crop_quality and crop_quality.max_file_bytes, crop_quality and crop_quality.quality_preset or ""
			local format_quality = crop_quality and crop_quality.format_quality
			if format_quality then format_quality = max(additional_format and 0 or 1, min(100, floor(format_quality + 0.5))) end
			if additional_format then
				if max_file_bytes then return fit_file_size(function(encoder_quality, file_callback) create_additional_format(job, source_metadata, file_callback, encoder_quality) end, 0, 100, additional_format.format_label, max_file_bytes, job_callback) end
				return create_additional_format(job, source_metadata, job_callback, next(additional_format.quality_by_preset) and format_quality or additional_format.quality_by_preset[quality_preset])
			end
			if job.encoded_format == "png" then return create_png(job, source_metadata, job_callback) end
			if max_file_bytes then fit_file_size(function(jpeg_quality, file_callback) create_jpeg(job, source_metadata, file_callback, jpeg_quality) end, 1, 100, "JPEG", max_file_bytes, job_callback) else create_jpeg(job, source_metadata, job_callback, format_quality or JPEG_QUALITY_BY_PRESET[quality_preset]) end
		end
		if crop_request.should_remove_hidden_data then create_file(nil) else options.metadata_reader.read_metadata(crop_request.source_bytes, create_file) end
	end
	local function list_additional_formats()
		--: returns(List(String))
		local format_names, encoder = {}, options.image_encoder --: is(format_names, List(String))
		for _, format_name in ipairs({ "webp", "avif", "gif" }) do if encoder and encoder.can_write_format(format_name) then format_names[#format_names + 1] = format_name end end
		return format_names
	end
	return { parse_croppable_jpeg = jpeg_cropper.parse_croppable_jpeg, get_lossless_crop_grid = get_lossless_crop_grid, is_jpeg = is_jpeg, list_additional_formats = list_additional_formats, crop_image = crop_image }
end

M.ImageCropper = ImageCropper

return M
