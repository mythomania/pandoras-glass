-- Renders with GraphicsMagick (docs/making.md), which is usually built with 8 bits per channel. That is too little for linear light, whose
-- 22 darkest sRGB levels would become 0 or 1, so it only supports steps that mix in sRGB.
local gm = require("commands.made.gm")
local pixel_buffer = require("media.pixel_buffer")
local memories = require("bind.memory")
local edge_padding = require("media.edge_padding")
local rendering = require("media.rendering")
local results = require("results")
local media_tool_sandbox = require("media.media_tool_sandbox")

local ceil, floor, max, min = math.ceil, math.floor, math.max, math.min

--: Arguments = List(gm.OfGmConvert)
--: GmCommand = { inputs = List(media_tool_sandbox.ToolInput), get_arguments = Function({ List(String) }, { Arguments }), read_output = Function({ String }, { Optional(pixel_buffer.RgbaImage) }) }

local command = gm.convert
-- GraphicsMagick's -blur samples the Gaussian at the center of each pixel, which is too steep below 1 px: the error is 2.5 / 255 at 0.5 px.
-- Large blurs lose what is beyond the kernel: 2.5 / 255 at 15 px.
local MAX_BLUR_DEVIATION_PX = 10

-- tool_sandbox: with the program gm.
return function(tool_sandbox, memory)
	--: is(tool_sandbox, media_tool_sandbox.ToolSandbox)
	--: is(memory, memories.Memory)
	--: returns(rendering.StepRenderer)

	-- Writes the premultiplied colors, and the opacity as a grayscale image, because -blur would otherwise mix in colors of transparent
	-- pixels.
	local function create_inputs(image)
		--: is(image, pixel_buffer.RgbaImage)
		--: returns(List(media_tool_sandbox.ToolInput))
		local pixel_count, values = image.bounds.width_px * image.bounds.height_px, image.rgba_values
		local colors, opacities = memory.Bytes(max(1, pixel_count * 3)), memory.Bytes(max(1, pixel_count * 3))
		for i = 0, pixel_count - 1 do
			local opacity = values:get(i * 4 + 3)
			for channel = 0, 2 do
				colors:set(i * 3 + channel, floor(values:get(i * 4 + channel) * opacity / 65535 / 257 + 0.5))
				opacities:set(i * 3 + channel, floor(opacity / 257 + 0.5))
			end
		end
		return { { file_extension = "rgb", content = colors:text(0, pixel_count * 3) }, { file_extension = "rgb", content = opacities:text(0, pixel_count * 3) } }
	end
	local function create_input_arguments(input_names, bounds)
		--: is(input_names, List(String))
		--: is(bounds, pixel_buffer.ImageBounds)
		--: returns(Arguments)
		return { command.size(("%dx%d"):format(bounds.width_px, bounds.height_px)), command.depth("8"), command.raw("rgb:" .. (input_names[1] or "")), command.raw("rgb:" .. (input_names[2] or "")) }
	end
	-- The output has both images one after the other.
	local function create_output_reader(bounds)
		--: is(bounds, pixel_buffer.ImageBounds)
		--: returns(Function({ String }, { Optional(pixel_buffer.RgbaImage) }))
		return function(output)
			--: is(output, String)
			local pixel_count = bounds.width_px * bounds.height_px
			if #output ~= pixel_count * 6 then return nil end
			local bytes, image = memory.view(output), pixel_buffer.create_image(memory, bounds)
			for i = 0, pixel_count - 1 do
				local opacity = bytes:get(pixel_count * 3 + i * 3)
				for channel = 0, 2 do image.rgba_values:set(i * 4 + channel, opacity > 0 and min(65535, floor(bytes:get(i * 3 + channel) / opacity * 65535 + 0.5)) or 0) end
				image.rgba_values:set(i * 4 + 3, opacity * 257)
			end
			return image
		end
	end

	local function find_unsupported_reason(step)
		--: is(step, rendering.RenderingStep)
		--: returns(Optional(String))
		if step.discriminator == "text" then return "GraphicsMagick knows neither kerning nor ligatures" end
		if step.discriminator ~= "blurred" and step.discriminator ~= "resized" then return "GraphicsMagick can only blur and resize as precisely as it's meant" end
		if step.mixing_space == "linear" then return "GraphicsMagick's 8 bits are too few to mix light" end
		if step.discriminator == "resized" and step.kernel ~= "triangle" then return "GraphicsMagick cuts off what lanczos3 has beyond black and white between its two passes" end
		if step.discriminator == "blurred" and (step.standard_deviation_px > MAX_BLUR_DEVIATION_PX or step.standard_deviation_px < 1) then return ("GraphicsMagick is too far off below 1 and above %d px"):format(MAX_BLUR_DEVIATION_PX) end
		return nil
	end

	local function create_command(step)
		--: is(step, rendering.RenderingStep)
		--: returns(GmCommand)
		local bounds = step.bounds
		if step.discriminator == "blurred" then
			local standard_deviation = step.standard_deviation_px
			-- -blur needs an image that is larger than its kernel.
			local margin = max(2, ceil(4 * standard_deviation))
			local padded_bounds, image_bounds = pixel_buffer.expand_bounds(bounds, margin), step.image.bounds
			local padded = pixel_buffer.remap_image(memory, step.image, padded_bounds, function(x, y) return max(0, min(image_bounds.width_px - 1, x - margin)), max(0, min(image_bounds.height_px - 1, y - margin)) end)
			return { inputs = create_inputs(padded), read_output = create_output_reader(bounds), get_arguments = function(input_names)
				local call_arguments = create_input_arguments(input_names, padded_bounds)
				call_arguments[#call_arguments + 1] = command.blur(("%dx%.6f"):format(margin, standard_deviation))
				call_arguments[#call_arguments + 1] = command.crop(("%dx%d+%d+%d"):format(bounds.width_px, bounds.height_px, margin, margin))
				return call_arguments
			end }
		elseif step.discriminator == "resized" then
			local padded, crop_x, crop_y, padded_width, padded_height = edge_padding.pad_resize_input(memory, step)
			return { inputs = create_inputs(padded), read_output = create_output_reader(bounds), get_arguments = function(input_names)
				local call_arguments = create_input_arguments(input_names, padded.bounds)
				for _, call_argument in ipairs({ command.filter("Triangle"), command.resize(("%dx%d!"):format(padded_width, padded_height)), command.crop(("%dx%d+%d+%d"):format(bounds.width_px, bounds.height_px, crop_x, crop_y)) }) do call_arguments[#call_arguments + 1] = call_argument end
				return call_arguments
			end }
		else error("GraphicsMagick doesn't paint this", 0) end
	end

	-- Both passes and the input are rounded to 8 bits: 3 times half a step, plus the error of the opacity.
	return { name = "GraphicsMagick", max_error = 2 / 255, find_unsupported_reason = find_unsupported_reason, render_step = function(step, callback)
		local unsupported_reason = find_unsupported_reason(step)
		if unsupported_reason then return results.deliver_later(tool_sandbox.event_loop, callback, results.failed(unsupported_reason)) end
		local gm_command = create_command(step)
		return media_tool_sandbox.run_in_temporary_folder(tool_sandbox, gm_command.inputs, function(session)
			local call_arguments = gm_command.get_arguments(session.input_names)
			call_arguments[#call_arguments + 1] = command.depth("8")
			call_arguments[#call_arguments + 1] = command.raw("rgb:-")
			session.run_tool(command.call(call_arguments), nil, function(output)
				local image = gm_command.read_output(output)
				session.finish(image and results.success(image) or results.failed("GraphicsMagick made something of another size"))
			end)
		end, callback)
	end }
end
