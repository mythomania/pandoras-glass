-- Analyzes images with ImageMagick 7.
local media_analysis = require("media.media_analysis")
local pixel_buffer = require("media.pixel_buffer")
local magick = require("commands.made.magick")
local memories = require("bind.memory")
local results = require("results")
local media_tool_sandbox = require("media.media_tool_sandbox")

--: Arguments = List(magick.OfMagick)

local command = magick.itself

-- tool_sandbox: with the program magick.
return function(tool_sandbox, memory)
	--: is(tool_sandbox, media_tool_sandbox.ToolSandbox)
	--: is(memory, memories.Memory)
	--: returns(media_analysis.ImageAnalyzer)
	local function create_size_argument(image)
		--: is(image, pixel_buffer.RgbaImage)
		--: returns(magick.OfMagick)
		return command.size(("%dx%d"):format(image.bounds.width_px, image.bounds.height_px))
	end

	local function find_content_bounds(search, callback)
		--: is(search, media_analysis.BorderSearch)
		--: is(callback, results.ResultCallback(media_analysis.BorderSearchResult))
		--: returns(results.Operation)
		local image = search.image
		local rgba_values, requested_color, no_content = image.rgba_values, search.border_color, { content_bounds = nil }
		--: is(no_content, media_analysis.BorderSearchResult)
		if image.bounds.width_px * image.bounds.height_px == 0 then return results.deliver_later(tool_sandbox.event_loop, callback, results.success(no_content)) end
		local border_color = requested_color or { red = rgba_values:get(0) / 65535, green = rgba_values:get(1) / 65535, blue = rgba_values:get(2) / 65535, opacity = rgba_values:get(3) / 65535 }
		return media_tool_sandbox.run_in_temporary_folder(tool_sandbox, { { file_extension = "rgba", content = pixel_buffer.rgba16_bytes_from_image(image) } }, function(session)
			local channel_differences = {} --: is(channel_differences, List(String))
			for channel_letter, dissimilarity in pairs({ r = border_color.red, g = border_color.green, b = border_color.blue }) do channel_differences[#channel_differences + 1] = ("abs(u.%s*u.a-%.12g)"):format(channel_letter, dissimilarity * border_color.opacity) end
			local is_content = ("max(max(%s,%s),max(%s,abs(u.a-%.12g)))>%.12g"):format(channel_differences[1] or "0", channel_differences[2] or "0", channel_differences[3] or "0", border_color.opacity, search.tolerance)
			-- Creates a mask that is white where the color differs, adds a black border, and finds the bounds of what isn't black.
			session.run_tool(command.call({ create_size_argument(image), command.depth("16"), command.endian("LSB"), command.raw("rgba:" .. (session.input_names[1] or "")), command.fx(("channel(%s,%s,%s,0,1)"):format(is_content, is_content, is_content)), command.alpha("off"), command.bordercolor("black"),
				command.border("1"), command.format("%@"), command.raw("info:-") }), nil, function(output)
				local width_text, height_text, left_text, top_text = output:match("^(%d+)x(%d+)%+(%-?%d+)%+(%-?%d+)")
				local width_px, height_px, left_px, top_px = tonumber(width_text or ""), tonumber(height_text or ""), tonumber(left_text or ""), tonumber(top_text or "")
				if not width_px or not height_px or not left_px or not top_px then return session.finish(results.failed("ImageMagick can't be understood")) end
				if width_px == 0 or height_px == 0 then return session.finish(results.success(no_content)) end
				local result = { content_bounds = { left_px = image.bounds.left_px + left_px - 1, top_px = image.bounds.top_px + top_px - 1, width_px = width_px, height_px = height_px } } --: is(result, media_analysis.BorderSearchResult)
				session.finish(results.success(result))
			end)
		end, callback)
	end

	-- Creates one of the four channels as a grayscale image of doubles.
	local function create_gray_input(image, channel)
		--: is(image, pixel_buffer.RgbaImage)
		--: is(channel, Number)
		--: returns(media_tool_sandbox.ToolInput)
		local pixel_count = image.bounds.width_px * image.bounds.height_px
		local values = memory.Doubles(math.max(1, pixel_count))
		pixel_buffer.copy_premultiplied_channel(image, channel, values)
		return { file_extension = "gray", content = values:bytes():text(0, pixel_count * 8) }
	end

	local function measure_similarity(pair, callback)
		--: is(pair, media_analysis.ImagePair)
		--: is(callback, results.ResultCallback(Number))
		--: returns(results.Operation)
		local first_image, second_image = pair.first_image, pair.second_image
		if first_image.bounds.width_px ~= second_image.bounds.width_px or first_image.bounds.height_px ~= second_image.bounds.height_px then return results.deliver_later(tool_sandbox.event_loop, callback, results.failed("these images have different sizes")) end
		if first_image.bounds.width_px * first_image.bounds.height_px == 0 then return results.deliver_later(tool_sandbox.event_loop, callback, results.success(1)) end
		local inputs = {} --: is(inputs, List(media_tool_sandbox.ToolInput))
		for channel = 0, 3 do inputs[channel * 2 + 1], inputs[channel * 2 + 2] = create_gray_input(first_image, channel), create_gray_input(second_image, channel) end
		return media_tool_sandbox.run_in_temporary_folder(tool_sandbox, inputs, function(session)
			-- The definition of ImageMagick's SSIM has changed between versions, but DSSIM has always been (1 - SSIM) / 2.
			local call_arguments = { create_size_argument(first_image), command.depth("64"), command.define("quantum:format=floating-point"), command.endian("LSB"), command.define("compare:ssim-radius=5"), command.define("compare:ssim-sigma=1.5") } --: is(call_arguments, Arguments)
			for channel = 0, 3 do
				for _, call_argument in ipairs({ command.raw("("), command.raw("gray:" .. (session.input_names[channel * 2 + 1] or "")), command.raw("gray:" .. (session.input_names[channel * 2 + 2] or "")), command.raw("-metric"), command.raw("DSSIM"), command.compare(), command.raw(")") }) do call_arguments[#call_arguments + 1] = call_argument end
			end
			for _, call_argument in ipairs({ command.format("%[distortion]\n"), command.raw("info:-") }) do call_arguments[#call_arguments + 1] = call_argument end
			session.run_tool(command.call(call_arguments), nil, function(output)
				local lowest_similarity, channel_count = 1, 0
				for line in output:gmatch("[^\n]+") do
					local dissimilarity = tonumber(line)
					if dissimilarity then lowest_similarity, channel_count = math.min(lowest_similarity, 1 - 2 * dissimilarity), channel_count + 1 end
				end
				session.finish(channel_count == 4 and results.success(lowest_similarity) or results.failed("ImageMagick can't be understood"))
			end)
		end, callback)
	end

	return { name = "ImageMagick", max_error = 1e-5, find_content_bounds = find_content_bounds, measure_similarity = measure_similarity }
end
