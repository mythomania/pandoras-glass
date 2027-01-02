-- Saves images with ImageMagick 7 or FFmpeg.
local ffmpeg = require("commands.made.ffmpeg")
local media_analysis = require("media.media_analysis")
local pixel_buffer = require("media.pixel_buffer")
local magick = require("commands.made.magick")
local memories = require("bind.memory")
local embedded_profiles = require("media.embedded_profiles")
local results = require("results")
local saving = require("media.saving")
local media_tool_sandbox = require("media.media_tool_sandbox")

local M = {}

--: local RgbaImage = pixel_buffer.RgbaImage
-- encode: the third argument is the quality in percent, or nil for lossless. list_supported_metadata: the names of the tags that it can
-- write in this format.
--: ToolImageEncoder = { name = String, formats = List(saving.ImageFormat), list_supported_metadata = Function({ saving.ImageFormat }, { Set(String) }), encode = Function({ RgbaImage, saving.ImageToSave, Optional(Number), results.ResultCallback(String) }, { results.Operation }),
--:   decode = Function({ String, saving.ImageFormat, RgbaImage, results.ResultCallback(RgbaImage) }, { results.Operation }) }

local JPEG = { name = "JPEG", file_extension = "jpg", bits_per_channel = 8, has_opacity = false, supports_lossless = false, supports_lossy = true } --: is(JPEG, saving.ImageFormat)
local PNG = { name = "PNG", file_extension = "png", bits_per_channel = 16, has_opacity = true, supports_lossless = true, supports_lossy = false } --: is(PNG, saving.ImageFormat)
local WEBP = { name = "WebP", file_extension = "webp", bits_per_channel = 8, has_opacity = true, supports_lossless = true, supports_lossy = true } --: is(WEBP, saving.ImageFormat)
local AVIF = { name = "AVIF", file_extension = "avif", bits_per_channel = 8, has_opacity = true, supports_lossless = false, supports_lossy = true } --: is(AVIF, saving.ImageFormat)
local TIFF = { name = "TIFF", file_extension = "tiff", bits_per_channel = 16, has_opacity = true, supports_lossless = true, supports_lossy = false } --: is(TIFF, saving.ImageFormat)

local function encode_pixels(memory, image, format)
	--: is(memory, memories.Memory); is(image, RgbaImage); is(format, saving.ImageFormat)
	--: returns(String)
	return format.bits_per_channel == 8 and pixel_buffer.rgba8_bytes_from_image(memory, image) or pixel_buffer.rgba16_bytes_from_image(image)
end

local function create_saver(event_loop, memory, image_analyzer, image_encoder)
	--: is(event_loop, results.EventLoop)
	--: is(memory, memories.Memory)
	--: is(image_analyzer, media_analysis.ImageAnalyzer)
	--: is(image_encoder, ToolImageEncoder)
	--: returns(saving.ImageSaver)
	return { name = image_encoder.name, formats = image_encoder.formats, save_image = function(image_to_save, callback)
		--: is(image_to_save, saving.ImageToSave)
		local image, format, quality, is_supported = image_to_save.image, image_to_save.format, image_to_save.quality, false
		for _, supported_format in ipairs(image_encoder.formats) do if supported_format.name == format.name then is_supported = true end end
		if not is_supported then return results.deliver_later(event_loop, callback, results.failed(image_encoder.name .. " doesn't write " .. format.name .. " here")) end
		if quality.discriminator == "lossless" and not format.supports_lossless then return results.deliver_later(event_loop, callback, results.failed(format.name .. " can't be exact")) end
		local icc_profile = image_to_save.icc_profile
		if icc_profile and not embedded_profiles.is_image_profile(icc_profile) then return results.deliver_later(event_loop, callback, results.failed("this is no ICC profile of a picture")) end
		if image.bounds.width_px < 1 or image.bounds.height_px < 1 then return results.deliver_later(event_loop, callback, results.failed("there's nothing to save")) end
		local losses = saving.list_image_losses(image_to_save, image_encoder.list_supported_metadata(format))
		local encoded_image = format.has_opacity and image or pixel_buffer.composite_on_black(memory, image)
		local function finish(result)
			--: is(result, results.Result(String))
			if result.discriminator ~= "done" then return callback(result) end
			callback(results.success_with_data_losses(result.value, losses))
		end
		--: is(finish, results.ResultCallback(String))
		if quality.discriminator == "lossless" then return image_encoder.encode(encoded_image, image_to_save, nil, finish) end
		if not format.supports_lossy then
			local max_bytes = quality.discriminator == "max size" and quality.max_bytes or math.huge
			return image_encoder.encode(encoded_image, image_to_save, nil, function(result)
				if result.discriminator == "done" and #result.value > max_bytes then return callback(results.failed(format.name .. " is always exact, and larger than this")) end
				finish(result)
			end)
		end
		local operation_sequence = results.create_operation_sequence()
		operation_sequence.set_current_operation(saving.search_encoder_quality(quality, function(quality_percent, on_encoded) return image_encoder.encode(encoded_image, image_to_save, quality_percent, on_encoded) end, function(content, on_measured)
			local operation_sequence = results.create_operation_sequence()
			operation_sequence.set_current_operation(image_encoder.decode(content, format, encoded_image, function(decoding_result)
				if decoding_result.discriminator ~= "done" then return on_measured(decoding_result) end
				if operation_sequence.is_canceled() then return on_measured({ discriminator = "stopped" }) end
				operation_sequence.set_current_operation(image_analyzer.measure_similarity({ first_image = encoded_image, second_image = decoding_result.value }, on_measured))
			end))
			return operation_sequence.operation
		end, function(result)
			-- Lossy WebP has fewer colors than pixels. If its best quality isn't similar enough, only lossless is.
			if result.discriminator ~= "failed" or quality.discriminator ~= "min similarity" or not format.supports_lossless or operation_sequence.is_canceled() then return finish(result) end
			operation_sequence.set_current_operation(image_encoder.encode(encoded_image, image_to_save, nil, finish))
		end))
		return operation_sequence.operation
	end }
end

local function get_no_metadata()
	--: returns(Set(String))
	return {}
end

function M.with_imagemagick(tool_sandbox, memory, image_analyzer)
	--: is(tool_sandbox, media_tool_sandbox.ToolSandbox)
	--: is(memory, memories.Memory)
	--: is(image_analyzer, media_analysis.ImageAnalyzer)
	--: returns(saving.ImageSaver)
	local command = magick.itself
	--: Arguments = List(magick.OfMagick)
	-- The predefined keywords of section 11.3.3.2 of the PNG specification are capitalized.
	local PNG_KEYWORDS = { title = "Title", author = "Author", description = "Description", copyright = "Copyright", comment = "Comment" } --: is(PNG_KEYWORDS, Map(String, String))
	local image_encoder = { name = "ImageMagick", formats = { PNG, WEBP, JPEG, AVIF, TIFF }, list_supported_metadata = function(format)
		local supported_metadata = {} --: is(supported_metadata, Set(String))
		if format.name == "PNG" then for output_name in pairs(PNG_KEYWORDS) do supported_metadata[output_name] = true end elseif format.name == "JPEG" then supported_metadata.comment = true end
		supported_metadata["ICC profile"] = true
		if format.name ~= "TIFF" then supported_metadata["EXIF"] = true end
		return supported_metadata
	end, encode = function(image, image_to_save, quality_percent, callback)
		-- Converting to a color profile needs the full 16 bits.
		local icc_profile, exif, inputs, bits_per_channel = image_to_save.icc_profile, image_to_save.exif, {}, image_to_save.icc_profile and 16 or image_to_save.format.bits_per_channel
		--: is(inputs, List(media_tool_sandbox.ToolInput))
		inputs[1] = { file_extension = "rgba", content = bits_per_channel == 8 and pixel_buffer.rgba8_bytes_from_image(memory, image) or pixel_buffer.rgba16_bytes_from_image(image) }
		inputs[2] = { file_extension = "exif", content = "Exif\0\0" .. (exif or "") }
		inputs[3] = { file_extension = "icc", content = embedded_profiles.create_srgb_profile() }
		inputs[4] = { file_extension = "icc", content = icc_profile or "" }
		return media_tool_sandbox.run_in_temporary_folder(tool_sandbox, inputs, function(session)
			local format, output_name = image_to_save.format, session.create_file_name(image_to_save.format.file_extension)
			local call_arguments = { command.size(("%dx%d"):format(image.bounds.width_px, image.bounds.height_px)), command.depth(("%d"):format(bits_per_channel)), command.endian("LSB"), command.raw("rgba:" .. (session.input_names[1] or "")), command.set("colorspace", "sRGB") } --: is(call_arguments, Arguments)
			local function add_profile(profile_argument)
				--: is(profile_argument, String)
				--: returns()
				for _, call_argument in ipairs({ command.raw("-profile"), command.raw(profile_argument) }) do call_arguments[#call_arguments + 1] = call_argument end
			end
			if icc_profile then
				add_profile(session.input_names[3] or "")
				add_profile(session.input_names[4] or "")
				call_arguments[#call_arguments + 1] = command.depth(("%d"):format(format.bits_per_channel))
			end
			if exif then add_profile("app1:" .. (session.input_names[2] or "")) end
			for tag_name, value in pairs(image_to_save.metadata_tags) do
				local keyword = format.name == "PNG" and PNG_KEYWORDS[tag_name] or format.name == "JPEG" and tag_name == "comment" and "comment" or nil
				-- Escapes %, which starts a placeholder.
				if keyword then call_arguments[#call_arguments + 1] = command.set(keyword, (value:gsub("%%", "%%%%"))) end
			end
			if not format.has_opacity then call_arguments[#call_arguments + 1] = command.alpha("off") end

			if quality_percent then for _, call_argument in ipairs({ command.quality(("%d"):format(quality_percent)), command.sampling_factor("4:4:4") }) do call_arguments[#call_arguments + 1] = call_argument end
			elseif format.name == "WebP" then for _, call_argument in ipairs({ command.define("webp:lossless=true"), command.define("webp:exact=true") }) do call_arguments[#call_arguments + 1] = call_argument end end
			call_arguments[#call_arguments + 1] = command.raw(output_name)
			session.run_tool(command.call(call_arguments), nil, function() session.find_file(output_name, function(file) session.operation_sequence.set_current_operation(file.read(session.finish)) end) end)
		end, callback)
	end, decode = function(content, format, original_image, callback)
		return media_tool_sandbox.run_in_temporary_folder(tool_sandbox, { { file_extension = format.file_extension, content = content }, { file_extension = "icc", content = embedded_profiles.create_srgb_profile() } }, function(session)
			-- An image without a profile is only assigned this one.
			session.run_tool(command.call({ command.raw(session.input_names[1] or ""), command.raw("-profile"), command.raw(session.input_names[2] or ""), command.colorspace("sRGB"), command.depth("16"), command.endian("LSB"), command.raw("rgba:-") }), nil, function(output)
				local image = pixel_buffer.image_from_rgba16_bytes(memory, original_image.bounds, output)
				session.finish(image and results.success(image) or results.failed("ImageMagick saved another size"))
			end)
		end, callback)
	end } --: is(image_encoder, ToolImageEncoder)
	return create_saver(tool_sandbox.event_loop, memory, image_analyzer, image_encoder)
end

function M.with_ffmpeg(tool_sandbox, memory, image_analyzer)
	--: is(tool_sandbox, media_tool_sandbox.ToolSandbox)
	--: is(memory, memories.Memory)
	--: is(image_analyzer, media_analysis.ImageAnalyzer)
	--: returns(saving.ImageSaver)
	local command = ffmpeg.itself
	--: Options = List(ffmpeg.OfFfmpeg)
	local image_encoder = { name = "FFmpeg", formats = { PNG, WEBP, JPEG }, list_supported_metadata = get_no_metadata, encode = function(image, image_to_save, quality_percent, callback)
		return media_tool_sandbox.run_in_temporary_folder(tool_sandbox, { { file_extension = "rgba", content = encode_pixels(memory, image, image_to_save.format) } }, function(session)
			local format, output_name = image_to_save.format, session.create_file_name(image_to_save.format.file_extension)
			local call_arguments = { command.hide_banner(), command.loglevel("error"), command.f("rawvideo"), command.pix_fmt(format.bits_per_channel == 8 and "rgba" or "rgba64le", nil), command.s(("%dx%d"):format(image.bounds.width_px, image.bounds.height_px), nil), command.i(session.input_names[1] or "") } --: is(call_arguments, Options)
			local format_arguments = {} --: is(format_arguments, Options)
			if format.name == "PNG" then format_arguments = { command.c("png", "v"), command.pix_fmt("rgba64be", nil) }
			elseif format.name == "JPEG" then
				-- FFmpeg's quality scale goes from 1, the best, to 31. Full range and full color resolution, as JPEG files have them.
				format_arguments = { command.vf("scale=out_range=pc:out_color_matrix=bt601:flags=accurate_rnd+full_chroma_int"), command.c("mjpeg", "v"), command.pix_fmt("yuvj444p", nil), command.q(("%.3f"):format(1 + (100 - (quality_percent or 100)) * 30 / 99), "v") }
			else format_arguments = { command.c("libwebp", "v"), command.raw("-lossless"), command.raw(quality_percent and "0" or "1"), command.q(("%d"):format(quality_percent or 100), "v"), command.pix_fmt(quality_percent and "yuva420p" or "bgra", nil) } end
			for _, supported_format in ipairs(format_arguments) do call_arguments[#call_arguments + 1] = supported_format end
			for _, supported_format in ipairs({ command.frames("1", "v"), command.f("image2"), command.raw("-update"), command.raw("1"), command.raw(output_name) }) do call_arguments[#call_arguments + 1] = supported_format end
			session.run_tool(command.call(call_arguments), nil, function() session.find_file(output_name, function(file) session.operation_sequence.set_current_operation(file.read(session.finish)) end) end)
		end, callback)
	end, decode = function(content, format, original_image, callback)
		return media_tool_sandbox.run_in_temporary_folder(tool_sandbox, { { file_extension = format.file_extension, content = content } }, function(session)
			session.run_tool(command.call({ command.hide_banner(), command.loglevel("error"), command.i(session.input_names[1] or ""), command.frames("1", "v"), command.vf("scale=flags=accurate_rnd+full_chroma_int"), command.f("rawvideo"), command.pix_fmt("rgba64le", nil), command.raw("pipe:1") }), nil, function(output)
				local image = pixel_buffer.image_from_rgba16_bytes(memory, original_image.bounds, output)
				session.finish(image and results.success(image) or results.failed("FFmpeg saved another size"))
			end)
		end, callback)
	end } --: is(image_encoder, ToolImageEncoder)
	return create_saver(tool_sandbox.event_loop, memory, image_analyzer, image_encoder)
end

return M
