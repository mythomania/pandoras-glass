-- Renders with the program FFmpeg (docs/making.md), with 16 bits per channel. Doesn't support SVG, because most builds don't. Doesn't use
-- FFmpeg's gblur, overlay and rotate filters, whose definitions differ: gblur is off by up to 19/255.
local formula_compositing = require("media.formula_compositing")
local ffmpeg = require("commands.made.ffmpeg")
local formulas = require("media.formulas")
local formula_text = require("media.formula_text")
local pixel_buffer = require("media.pixel_buffer")
local kernels = require("media.kernels")
local memories = require("bind.memory")
local edge_padding = require("media.edge_padding")
local rendering = require("media.rendering")
local images = require("media.images")
local results = require("results")
local media_tool_sandbox = require("media.media_tool_sandbox")

local ceil, max, min = math.ceil, math.max, math.min

--: Arguments = List(ffmpeg.OfFfmpeg)
--: FfmpegRenderingCommand = { inputs = List(media_tool_sandbox.ToolInput), input_bounds = List(pixel_buffer.ImageBounds), get_filter_graph = Function({ List(String) }, { String }) }

local command = ffmpeg.itself
-- The filter `convolution` has at most 49 weights in a row. It calculates with 32 bits, so with 16-bit colors, the sum of the weights has
-- to fit into 15 bits.
local MAX_CONVOLUTION_RADIUS, WEIGHT_SUM = 24, 2 ^ 14
-- Larger blurs would take hundreds of passes.
local MAX_BLUR_DEVIATION_PX = 50
-- The transparent border around an image that is transformed, so that nothing is extended beyond its edges.
local PADDING_PX = 2
-- In dark colors, one step of 16-bit linear light is 13 steps of sRGB, and the scaler only has half the precision: 26 / 65535 is 0.1 / 255.
-- The errors of two such steps can add up.
local MAX_ERROR = 0.2 / 255

local function format_number(value)
	--: is(value, Number)
	--: returns(String)
	return value < 0 and ("(%.17g)"):format(value) or ("%.17g"):format(value)
end

local CHANNEL_NAMES = { red = "r", green = "g", blue = "b", opacity = "alpha" } --: is(CHANNEL_NAMES, Map(String, String))
local function linear_expression_from_srgb(expression)
	--: is(expression, String)
	--: returns(String)
	return ("if(lte(%s,0.04045),%s/12.92,pow((%s+0.055)/1.055,2.4))"):format(expression, expression, expression)
end
-- Formats an expression as the rounded integer that geq needs.
local function format_stored_value(expression, mixing_space)
	--: is(expression, String)
	--: is(mixing_space, images.MixingSpace)
	--: returns(String)
	if mixing_space == "sRGB" then return ("clip(%s,0,1)*65535+0.5"):format(expression) end
	return ("st(0,clip(%s,0,1))*0+if(lte(ld(0),0.0031308),ld(0)*12.92,1.055*pow(ld(0),1/2.4)-0.055)*65535+0.5"):format(expression)
end
local function create_geq_filter(get_expression)
	--: is(get_expression, Function({ formulas.ColorChannel }, { String }))
	--: returns(String)
	-- Without the explicit format, FFmpeg may choose one without alpha, and blend with black.
	return ("geq=r='%s':g='%s':b='%s':a='%s',format=gbrap16le"):format(get_expression("red"), get_expression("green"), get_expression("blue"), get_expression("opacity"))
end

-- Creates a filter to premultiplied colors with 16 bits. has_headroom: whether to scale them to the range from 1/4 to 3/4, because a scaler
-- would clip its intermediate values.
local function create_premultiplying_filter(mixing_space, has_headroom)
	--: is(mixing_space, images.MixingSpace)
	--: is(has_headroom, Boolean)
	--: returns(String)
	return create_geq_filter(function(channel)
		local expression = ("%s(X,Y)/65535"):format(CHANNEL_NAMES[channel] or "")
		if channel ~= "opacity" then expression = (mixing_space == "linear" and linear_expression_from_srgb(expression) or expression) .. "*alpha(X,Y)/65535" end
		return has_headroom and ("(%s*0.5+0.25)*65535+0.5"):format(expression) or ("(%s)*65535+0.5"):format(expression)
	end)
end
local function create_unmultiplying_filter(mixing_space, has_headroom)
	--: is(mixing_space, images.MixingSpace)
	--: is(has_headroom, Boolean)
	--: returns(String)
	return create_geq_filter(function(channel)
		local function format_channel(channel_name)
			--: is(channel_name, String)
			--: returns(String)
			return has_headroom and ("(%s(X,Y)/65535-0.25)*2"):format(channel_name) or ("%s(X,Y)/65535"):format(channel_name)
		end
		if channel == "opacity" then return format_stored_value(format_channel("alpha"), "sRGB") end
		return format_stored_value(("(%s)/max(%s,1e-6)"):format(format_channel(CHANNEL_NAMES[channel] or ""), format_channel("alpha")), mixing_space)
	end)
end

local function create_convolution_filters(weights, radius)
	--: is(weights, kernels.KernelWeights)
	--: is(radius, Number)
	--: returns(String)
	local integer_weights, integer_sum = {}, 0
	--: is(integer_weights, List(String))
	for i = -radius, radius do
		local integer_weight = math.floor((weights[i] or 0) * WEIGHT_SUM + 0.5)
		integer_weights[#integer_weights + 1], integer_sum = ("%d"):format(integer_weight), integer_sum + integer_weight
	end
	local weights_text, filters = table.concat(integer_weights, " "), {}
	--: is(filters, List(String))
	for plane = 0, 3 do filters[#filters + 1] = ("%dm='%s':%drdiv=%.12g:%dmode=row"):format(plane, weights_text, plane, 1 / integer_sum, plane) end
	-- In FFmpeg 9.0.2, mode=column leaves the first columns of narrow kernels empty. So the image is transposed instead.
	local horizontal_filter = "convolution=" .. table.concat(filters, ":") .. ",transpose=dir=clock"
	return horizontal_filter .. "," .. horizontal_filter:gsub("clock$", "cclock")
end

-- Consecutive Gaussians are equivalent to one whose variance is the sum of theirs. Only the last one integrates over the width of a pixel.
local function create_blur_filters(standard_deviation)
	--: is(standard_deviation, Number)
	--: returns(String)
	local filters, remaining_variance, pass_deviation = {}, standard_deviation * standard_deviation, MAX_CONVOLUTION_RADIUS / 5
	--: is(filters, List(String))
	while remaining_variance > pass_deviation * pass_deviation do
		local weights, radius = kernels.create_sampled_gaussian(pass_deviation, MAX_CONVOLUTION_RADIUS)
		filters[#filters + 1], remaining_variance = create_convolution_filters(weights, radius), remaining_variance - pass_deviation * pass_deviation
		-- The weights of a narrow last pass would be dominated by rounding.
		if remaining_variance < 1 and remaining_variance > 0 then break end
	end
	if remaining_variance > 0 then
		local weights, radius = kernels.create_integrated_gaussian(math.sqrt(remaining_variance))
		filters[#filters + 1] = create_convolution_filters(weights, min(MAX_CONVOLUTION_RADIUS, radius))
	end
	return table.concat(filters, ",")
end

-- tool_sandbox: with the program ffmpeg.
return function(tool_sandbox, memory)
	--: is(tool_sandbox, media_tool_sandbox.ToolSandbox)
	--: is(memory, memories.Memory)
	--: returns(rendering.StepRenderer)
	local function create_input(image)
		--: is(image, pixel_buffer.RgbaImage)
		--: returns(media_tool_sandbox.ToolInput)
		return { file_extension = "rgba", content = pixel_buffer.rgba16_bytes_from_image(image) }
	end
	-- Creates the command that sends one image through the filters.
	local function create_filter_command(image, filters)
		--: is(image, pixel_buffer.RgbaImage)
		--: is(filters, List(String))
		--: returns(FfmpegRenderingCommand)
		local expression = "[0:v]format=gbrap16le," .. table.concat(filters, ",")
		return { inputs = { create_input(image) }, input_bounds = { image.bounds }, get_filter_graph = function() return expression end }
	end

	local function create_calculation_command(step)
		--: is(step, rendering.CalculationStep)
		--: returns(FfmpegRenderingCommand)
		local bounds, inputs, input_bounds = step.bounds, {}, {}
		--: is(inputs, List(media_tool_sandbox.ToolInput))
		--: is(input_bounds, List(pixel_buffer.ImageBounds))
		local input_images = step.images
		if #input_images == 0 then input_images = { pixel_buffer.create_image(memory, bounds) } end
		local input_labels = {} --: is(input_labels, List(String))
		for i, image in ipairs(input_images) do
			inputs[i], input_bounds[i] = create_input(image), bounds
			input_labels[i] = ("[%d:v]"):format(i - 1)
		end
		-- geq has only one input, so the images are placed next to each other.
		local syntax = { format_number = format_number, format_channel_value = function(input_number, channel)
			local expression = ("%s(X+%d,Y)/65535"):format(CHANNEL_NAMES[channel] or "", (input_number - 1) * bounds.width_px)
			return "(" .. (step.mixing_space == "linear" and channel ~= "opacity" and linear_expression_from_srgb(expression) or expression) .. ")"
		end, x_px = ("((X+%s)/%s)"):format(format_number(bounds.left_px + 0.5), format_number(step.scale)), y_px = ("((Y+%s)/%s)"):format(format_number(bounds.top_px + 0.5), format_number(step.scale)),
			format_minimum = function(left, right) return ("min(%s,%s)"):format(left, right) end, format_maximum = function(left, right) return ("max(%s,%s)"):format(left, right) end, format_power = function(left, right) return ("pow(%s,%s)"):format(left, right) end,
			format_sine = function(left) return ("sin(%s)"):format(left) end, format_if_less = function(left, right, value_if_less, value_otherwise) return ("if(lt(%s,%s),%s,%s)"):format(left, right, value_if_less, value_otherwise) end } --: is(syntax, formula_text.FormulaSyntax)
		local filter_graph = table.concat(input_labels) .. (#input_images > 1 and ("hstack=inputs=%d,"):format(#input_images) or "") .. "format=gbrap16le," .. create_geq_filter(function(channel)
			if channel == "opacity" then return format_stored_value(formula_text.format_formula(step.opacity, syntax), "sRGB") end
			return format_stored_value(formula_text.format_formula(channel == "red" and step.red or channel == "green" and step.green or step.blue, syntax), step.mixing_space)
		end) .. (",crop=%d:%d:0:0:exact=1"):format(bounds.width_px, bounds.height_px)
		return { inputs = inputs, input_bounds = input_bounds, get_filter_graph = function() return filter_graph end }
	end

	local function find_unsupported_reason(step)
		--: is(step, rendering.RenderingStep)
		--: returns(Optional(String))
		if step.discriminator == "SVG" then return "FFmpeg can only draw SVG if it was built with librsvg, and few are" end
		if step.discriminator == "blurred" and step.standard_deviation_px > MAX_BLUR_DEVIATION_PX then return ("FFmpeg would need hundreds of passes for more than %d px"):format(MAX_BLUR_DEVIATION_PX) end
		return nil
	end

	local function create_command(step)
		--: is(step, rendering.RenderingStep)
		--: returns(FfmpegRenderingCommand)
		local bounds = step.bounds
		if step.discriminator == "calculated" then return create_calculation_command(step)
		elseif step.discriminator == "mixed" then return create_calculation_command(formula_compositing.calculation_from_mix(step))
		elseif step.discriminator == "overlaid" then return create_calculation_command(formula_compositing.calculation_from_overlay(step))
		elseif step.discriminator == "blurred" then
			local margin = ceil(5 * step.standard_deviation_px) + 1
			return create_filter_command(step.image, { create_premultiplying_filter(step.mixing_space, false), ("pad=iw+%d:ih+%d:%d:%d"):format(2 * margin, 2 * margin, margin, margin), ("fillborders=%d:%d:%d:%d:mode=smear"):format(margin, margin, margin, margin), create_blur_filters(step.standard_deviation_px),
				("crop=%d:%d:%d:%d:exact=1"):format(bounds.width_px, bounds.height_px, margin, margin), create_unmultiplying_filter(step.mixing_space, false) })
		elseif step.discriminator == "resized" then
			-- FFmpeg's default scaler calculates with 15 bits, which isn't enough for linear light. zscale mirrors the image at its edges.
			local padded, crop_x, crop_y, padded_width, padded_height = edge_padding.pad_resize_input(memory, step)
			local scale_filter = ("zscale=%d:%d:filter=%s,crop=%d:%d:%d:%d:exact=1"):format(padded_width, padded_height, step.kernel == "triangle" and "bilinear" or "lanczos:param_a=3", bounds.width_px, bounds.height_px, crop_x, crop_y)
			-- zscale premultiplies colors by itself, so it gets each channel as a grayscale image. extractplanes always outputs them in
			-- this order, whatever order is requested.
			local plane_filters = {} --: is(plane_filters, List(String))
			for _, plane in ipairs({ "g", "b", "r", "a" }) do plane_filters[#plane_filters + 1] = ("[%s]%s[%s2]"):format(plane, scale_filter, plane) end
			return create_filter_command(padded, { create_premultiplying_filter(step.mixing_space, true), "extractplanes=r+g+b+a[r][g][b][a];" .. table.concat(plane_filters, ";") .. ";[g2][b2][r2][a2]mergeplanes=0x00102030:gbrap16le", create_unmultiplying_filter(step.mixing_space, true) })
		elseif step.discriminator == "transformed" then
			local image_bounds, cos, sin = step.image.bounds, math.cos(math.rad(step.degrees_clockwise)), math.sin(math.rad(step.degrees_clockwise))
			local x_from_center, y_from_center = bounds.left_px + 0.5 - step.x_offset_px - step.center_x_px, bounds.top_px + 0.5 - step.y_offset_px - step.center_y_px
			-- geq interpolates bilinearly, and counts from the center of the first pixel.
			local source_x = ("(X+%s)*%s+(Y+%s)*%s+%s"):format(format_number(x_from_center), format_number(cos), format_number(y_from_center), format_number(sin), format_number(step.center_x_px - image_bounds.left_px - 0.5 + PADDING_PX))
			local source_y = ("(Y+%s)*%s-(X+%s)*%s+%s"):format(format_number(y_from_center), format_number(cos), format_number(x_from_center), format_number(sin), format_number(step.center_y_px - image_bounds.top_px - 0.5 + PADDING_PX))
			return create_filter_command(step.image, { create_premultiplying_filter(step.mixing_space, false), ("pad=%d:%d:%d:%d:color=black@0"):format(max(image_bounds.width_px + 2 * PADDING_PX, bounds.width_px), max(image_bounds.height_px + 2 * PADDING_PX, bounds.height_px), PADDING_PX, PADDING_PX),
				create_geq_filter(function(channel) return ("%s(%s,%s)+0.5"):format(CHANNEL_NAMES[channel] or "", source_x, source_y) end), ("crop=%d:%d:0:0:exact=1"):format(bounds.width_px, bounds.height_px), create_unmultiplying_filter(step.mixing_space, false) })
		elseif step.discriminator == "noise" then
			-- The sequence of geq's random() depends on the thread, so the numbers are derived from the position instead, with the hash
			-- that is common in shaders.
			local function format_random(x_factor, y_factor, offset)
				--: is(x_factor, String); is(y_factor, String); is(offset, String)
				--: returns(String)
				return ("mod(abs(sin(X*%s+Y*%s+%s)*43758.5453123),1)"):format(x_factor, y_factor, offset)
			end
			local seed = step.seed % 9973
			local gray_expression = ("clip(%s+%s*sqrt(-2*log(max(%s,1e-12)))*cos(2*PI*%s),0,1)*65535+0.5"):format(format_number(step.mean), format_number(step.standard_deviation), format_random("12.9898", "78.233", format_number(seed * 0.6180339)), format_random("39.3468", "11.1353", format_number(seed * 0.7548777 + 1)))
			return create_filter_command(pixel_buffer.create_image(memory, bounds), { create_geq_filter(function(channel) return channel == "opacity" and "65535" or gray_expression end) })
		elseif step.discriminator == "text" then
			local color, supersampling_factor = step.color, rendering.get_supersampling_factor(bounds)
			local black_pixel = pixel_buffer.create_filled_image(memory, { left_px = 0, top_px = 0, width_px = 1, height_px = 1 }, { red = 0, green = 0, blue = 0, opacity = 1 })
			return { inputs = { create_input(black_pixel), { file_extension = "font", content = step.font.content }, { file_extension = "txt", content = step.text } }, input_bounds = { black_pixel.bounds }, get_filter_graph = function(input_names)
				return ("[0:v]pad=%d:%d,format=gbrap16le,drawtext=fontfile=%s:textfile=%s:expansion=none:fontsize=%s:fontcolor=white:y_align=baseline:x=%s:y=%s:ft_load_flags=no_hinting,scale=%d:%d:flags=area+accurate_rnd,format=gbrap16le,"):format(bounds.width_px * supersampling_factor, bounds.height_px * supersampling_factor, input_names[2] or "", input_names[3] or "", format_number(step.size_px * supersampling_factor), format_number((step.left_px - bounds.left_px) * supersampling_factor),
						format_number((step.baseline_px - bounds.top_px) * supersampling_factor), bounds.width_px, bounds.height_px)
					.. create_geq_filter(function(channel)
						if channel == "opacity" then return ("r(X,Y)*%s+0.5"):format(format_number(color.opacity)) end
						return ("%.0f"):format((channel == "red" and color.red or channel == "green" and color.green or color.blue) * 65535)
					end)
			end }
		else return create_filter_command(pixel_buffer.create_image(memory, bounds), { "null" }) end
	end

	return { name = "FFmpeg", max_error = MAX_ERROR, find_unsupported_reason = find_unsupported_reason, render_step = function(step, callback)
		local unsupported_reason = find_unsupported_reason(step)
		if unsupported_reason then return results.deliver_later(tool_sandbox.event_loop, callback, results.failed(unsupported_reason)) end
		local rendering_command = create_command(step)
		return media_tool_sandbox.run_in_temporary_folder(tool_sandbox, rendering_command.inputs, function(session)
			local call_arguments = { command.hide_banner(), command.loglevel("error") } --: is(call_arguments, Arguments)
			for i, image_bounds in ipairs(rendering_command.input_bounds) do
				for _, pass_deviation in ipairs({ command.f("rawvideo"), command.pix_fmt("rgba64le", nil), command.s(("%dx%d"):format(image_bounds.width_px, image_bounds.height_px), nil), command.i(session.input_names[i] or "") }) do call_arguments[#call_arguments + 1] = pass_deviation end
			end
			for _, pass_deviation in ipairs({ command.filter_complex(rendering_command.get_filter_graph(session.input_names)), command.frames("1", "v"), command.f("rawvideo"), command.pix_fmt("rgba64le", nil), command.raw("pipe:1") }) do call_arguments[#call_arguments + 1] = pass_deviation end
			session.run_tool(command.call(call_arguments), nil, function(output)
				local image = pixel_buffer.image_from_rgba16_bytes(memory, step.bounds, output)
				session.finish(image and results.success(image) or results.failed("FFmpeg made something of another size"))
			end)
		end, callback)
	end }
end
