-- Renders with ImageMagick 7 (docs/making.md). With HDRI, which most builds have, it calculates with floats.
local formula_compositing = require("media.formula_compositing")
local formulas = require("media.formulas")
local formula_text = require("media.formula_text")
local pixel_buffer = require("media.pixel_buffer")
local kernels = require("media.kernels")
local magick = require("commands.made.magick")
local memories = require("bind.memory")
local edge_padding = require("media.edge_padding")
local rendering = require("media.rendering")
local images = require("media.images")
local results = require("results")
local media_tool_sandbox = require("media.media_tool_sandbox")

local floor = math.floor

--: Arguments = List(magick.OfMagick)
--: MagickCommand = { inputs = List(media_tool_sandbox.ToolInput), get_arguments = Function({ List(String) }, { Arguments }) }

local command = magick.itself

local function format_number(value)
	--: is(value, Number)
	--: returns(String)
	return value < 0 and ("(%.17g)"):format(value) or ("%.17g"):format(value)
end
local CHANNEL_NAMES = { red = "r", green = "g", blue = "b", opacity = "a" } --: is(CHANNEL_NAMES, Map(String, String))

local function append_all(arguments, added_arguments)
	--: is(arguments, Arguments)
	--: is(added_arguments, Arguments)
	--: returns(Arguments)
	for _, argument in ipairs(added_arguments) do arguments[#arguments + 1] = argument end
	return arguments
end

-- ImageMagick's formulas count pixels from 0, relative to the bounds.
local function create_syntax(step)
	--: is(step, rendering.CalculationStep)
	--: returns(formula_text.FormulaSyntax)
	return { format_number = format_number, format_channel_value = function(input_number, channel) return ("u[%d].%s"):format(input_number - 1, CHANNEL_NAMES[channel] or "r") end,
		x_px = ("((i+%s)/%s)"):format(format_number(step.bounds.left_px + 0.5), format_number(step.scale)), y_px = ("((j+%s)/%s)"):format(format_number(step.bounds.top_px + 0.5), format_number(step.scale)),
		format_minimum = function(left, right) return ("min(%s,%s)"):format(left, right) end, format_maximum = function(left, right) return ("max(%s,%s)"):format(left, right) end, format_power = function(left, right) return ("pow(%s,%s)"):format(left, right) end,
		format_sine = function(left) return ("sin(%s)"):format(left) end, format_if_less = function(left, right, value_if_less, value_otherwise) return ("((%s<%s)?%s:%s)"):format(left, right, value_if_less, value_otherwise) end }
end

-- tool_sandbox: with the program magick.
return function(tool_sandbox, memory)
	--: is(tool_sandbox, media_tool_sandbox.ToolSandbox)
	--: is(memory, memories.Memory)
	--: returns(rendering.StepRenderer)
	local function create_input(image)
		--: is(image, pixel_buffer.RgbaImage)
		--: returns(media_tool_sandbox.ToolInput)
		return { file_extension = "rgba", content = pixel_buffer.rgba16_bytes_from_image(image) }
	end
	-- Reads what create_input wrote, in the mixing space.
	local function create_input_arguments(input_names, bounds, mixing_space)
		--: is(input_names, List(String))
		--: is(bounds, pixel_buffer.ImageBounds)
		--: is(mixing_space, images.MixingSpace)
		--: returns(Arguments)
		local arguments = { command.size(("%dx%d"):format(bounds.width_px, bounds.height_px)), command.depth("16"), command.endian("LSB") } --: is(arguments, Arguments)
		for _, input_name in ipairs(input_names) do arguments[#arguments + 1] = command.raw("rgba:" .. input_name) end
		-- This setting affects all images that were read before, so it's added once.
		arguments[#arguments + 1] = command.set("colorspace", "sRGB")
		if mixing_space == "linear" then arguments[#arguments + 1] = command.colorspace("RGB") end
		return arguments
	end
	local function create_transparent_image_arguments(bounds)
		--: is(bounds, pixel_buffer.ImageBounds)
		--: returns(Arguments)
		return { command.size(("%dx%d"):format(bounds.width_px, bounds.height_px)), command.raw("xc:none"), command.alpha("set") }
	end

	local function create_calculation_command(step)
		--: is(step, rendering.CalculationStep)
		--: returns(MagickCommand)
		local inputs, syntax = {}, create_syntax(step)
		--: is(inputs, List(media_tool_sandbox.ToolInput))
		for i, image in ipairs(step.images) do inputs[i] = create_input(image) end
		return { inputs = inputs, get_arguments = function(input_names)
			local input_arguments = #input_names > 0 and create_input_arguments(input_names, step.bounds, step.mixing_space) or append_all(create_transparent_image_arguments(step.bounds), { command.set("colorspace", step.mixing_space == "linear" and "RGB" or "sRGB") })
			return append_all(input_arguments, { command.fx(("channel(%s,%s,%s,0,%s)"):format(formula_text.format_formula(step.red, syntax), formula_text.format_formula(step.green, syntax), formula_text.format_formula(step.blue, syntax), formula_text.format_formula(step.opacity, syntax))) })
		end }
	end

	local function create_command(step)
		--: is(step, rendering.RenderingStep)
		--: returns(MagickCommand)
		local bounds = step.bounds
		if step.discriminator == "calculated" then return create_calculation_command(step)
		elseif step.discriminator == "mixed" then return create_calculation_command(formula_compositing.calculation_from_mix(step))
		elseif step.discriminator == "overlaid" then return create_calculation_command(formula_compositing.calculation_from_overlay(step))
		elseif step.discriminator == "blurred" then
			-- ImageMagick's own -blur has an error of up to 1.3 / 255 for small deviations.
			local weights, radius = kernels.create_integrated_gaussian(step.standard_deviation_px)
			local weight_texts = {} --: is(weight_texts, List(String))
			for i = -radius, radius do weight_texts[#weight_texts + 1] = ("%.12f"):format(weights[i] or 0) end
			local weights_text = table.concat(weight_texts, ",")
			return { inputs = { create_input(step.image) }, get_arguments = function(input_names)
				return append_all(create_input_arguments(input_names, step.image.bounds, step.mixing_space), { command.virtual_pixel("edge"), command.morphology("Convolve", ("%dx1:%s"):format(#weight_texts, weights_text)), command.morphology("Convolve", ("1x%d:%s"):format(#weight_texts, weights_text)) })
			end }
		elseif step.discriminator == "resized" then
			local padded, crop_x, crop_y, padded_width, padded_height = edge_padding.pad_resize_input(memory, step)
			return { inputs = { create_input(padded) }, get_arguments = function(input_names)
				return append_all(create_input_arguments(input_names, padded.bounds, step.mixing_space), { command.filter(step.kernel == "triangle" and "Triangle" or "Lanczos"), command.resize(("%dx%d!"):format(padded_width, padded_height)),
					command.crop(("%dx%d+%d+%d"):format(bounds.width_px, bounds.height_px, crop_x, crop_y)), command.raw("+repage") })
			end }
		elseif step.discriminator == "transformed" then
			local image_bounds = step.image.bounds
			local center_x, center_y = step.center_x_px - image_bounds.left_px, step.center_y_px - image_bounds.top_px
			return { inputs = { create_input(step.image) }, get_arguments = function(input_names)
				return append_all(create_input_arguments(input_names, image_bounds, step.mixing_space), { command.virtual_pixel("transparent"), command.interpolate("bilinear"), command.filter("point"),
					command.set("option:distort:viewport", ("%dx%d%+d%+d"):format(bounds.width_px, bounds.height_px, bounds.left_px - image_bounds.left_px, bounds.top_px - image_bounds.top_px)),
					command.distort("SRT", ("%.12g,%.12g 1 %.12g %.12g,%.12g"):format(center_x, center_y, step.degrees_clockwise, center_x + step.x_offset_px, center_y + step.y_offset_px)), command.raw("+repage") })
			end }
		elseif step.discriminator == "noise" then
			local no_inputs = {} --: is(no_inputs, List(media_tool_sandbox.ToolInput))
			return { inputs = no_inputs, get_arguments = function()
				-- With several threads, the order of the random numbers varies. All channels are calculated separately, so the others are
				-- copied from the first.
				return append_all({ command.limit("thread", "1"), command.seed(("%d"):format(step.seed)) }, append_all(create_transparent_image_arguments(bounds), { command.fx(("channel(%s+%s*sqrt(-2*ln(max(rand(),1e-12)))*cos(2*pi*rand()),0,0,0,1)"):format(format_number(step.mean), format_number(step.standard_deviation))),
					command.channel("GB"), command.fx("u.r"), command.raw("+channel") }))
			end }
		elseif step.discriminator == "text" then
			return { inputs = { { file_extension = "font", content = step.font.content } }, get_arguments = function(input_names)
				local escaped_text = step.text:gsub("[\\%%]", "%0%0"):gsub("^@", "\\@")
				local color, supersampling_factor = step.color, rendering.get_supersampling_factor(bounds)
				local enlarged_bounds = { left_px = 0, top_px = 0, width_px = bounds.width_px * supersampling_factor, height_px = bounds.height_px * supersampling_factor } --: is(enlarged_bounds, pixel_buffer.ImageBounds)
				return append_all(create_transparent_image_arguments(enlarged_bounds), { command.density("72"), command.font(input_names[1] or ""), command.pointsize(format_number(step.size_px * supersampling_factor)), command.define("type:hinting=off"), command.fill(("srgba(%.6f%%,%.6f%%,%.6f%%,%.8f)"):format(color.red * 100, color.green * 100, color.blue * 100, color.opacity)),
					command.annotate(("%+.6f%+.6f"):format((step.left_px - bounds.left_px) * supersampling_factor, (step.baseline_px - bounds.top_px) * supersampling_factor), escaped_text), command.scale(("%dx%d!"):format(bounds.width_px, bounds.height_px)) })
			end }
		else
			return { inputs = { { file_extension = "svg", content = step.content } }, get_arguments = function(input_names)
				-- ImageMagick keeps the aspect ratio of an SVG. So a stretched one is rendered larger, and averaged.
				local supersampling_factor = rendering.get_supersampling_factor(bounds)
				return { command.background("none"), command.size(("%dx%d"):format(bounds.width_px * supersampling_factor, bounds.height_px * supersampling_factor)), command.raw("svg:" .. (input_names[1] or "")), command.scale(("%dx%d!"):format(bounds.width_px, bounds.height_px)), command.alpha("set") }
			end }
		end
	end

	return { name = "ImageMagick", max_error = 2 / 65535, find_unsupported_reason = function() return nil end, render_step = function(step, callback)
		local magick_command = create_command(step)
		return media_tool_sandbox.run_in_temporary_folder(tool_sandbox, magick_command.inputs, function(session)
			local call_arguments = magick_command.get_arguments(session.input_names)
			session.run_tool(command.call(append_all(call_arguments, { command.colorspace("sRGB"), command.depth("16"), command.endian("LSB"), command.raw("rgba:-") })), nil, function(output)
				local image = pixel_buffer.image_from_rgba16_bytes(memory, step.bounds, output)
				session.finish(image and results.success(image) or results.failed("ImageMagick made something of another size"))
			end)
		end, callback)
	end }
end
