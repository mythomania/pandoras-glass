-- Describes mixing and overlaying images as a calculation, for renderers that can calculate pixels but have no operation of their own with
-- the same result.
local formulas = require("media.formulas")
local pixel_buffer = require("media.pixel_buffer")
local rendering = require("media.rendering")
local images = require("media.images")

local M = {}

--: local Formula = formulas.Formula
--: local RgbaImage = pixel_buffer.RgbaImage
--: FormulaCompositingOptions = { bounds = pixel_buffer.ImageBounds, mixing_space = images.MixingSpace }

local function create_channel_value(input_number, channel)
	--: is(input_number, Number); is(channel, formulas.ColorChannel)
	--: returns(Formula)
	return { discriminator = "channel", input_number = input_number, channel = channel }
end
local function create_sum(operands)
	--: is(operands, List(Formula))
	--: returns(Formula)
	return { discriminator = "sum", operands = operands }
end
local function create_product(operands)
	--: is(operands, List(Formula))
	--: returns(Formula)
	return { discriminator = "product", operands = operands }
end
local function create_complement(formula)
	--: is(formula, Formula)
	--: returns(Formula)
	return { discriminator = "difference", minuend = 1, subtrahend = formula }
end
local function limit_to_1(formula)
	--: is(formula, Formula)
	--: returns(Formula)
	return { discriminator = "minimum", operands = { formula, 1 } }
end

-- calculate_premultiplied: creates the formula for a premultiplied channel, or for the opacity.
local function create_calculation(step, input_images, calculate_premultiplied)
	--: is(step, FormulaCompositingOptions)
	--: is(input_images, List(RgbaImage))
	--: is(calculate_premultiplied, Function({ Optional(formulas.ColorChannel) }, { Formula }))
	--: returns(rendering.CalculationStep)
	local opacity = limit_to_1(calculate_premultiplied(nil))
	local function calculate_channel(channel)
		--: is(channel, formulas.ColorChannel)
		--: returns(Formula)
		return { discriminator = "quotient", dividend = limit_to_1(calculate_premultiplied(channel)), divisor = opacity }
	end
	return { discriminator = "calculated", bounds = step.bounds, images = input_images, scale = 1, red = calculate_channel("red"), green = calculate_channel("green"), blue = calculate_channel("blue"), opacity = opacity, mixing_space = step.mixing_space }
end

function M.calculation_from_mix(step)
	--: is(step, rendering.ImageMixStep)
	--: returns(rendering.CalculationStep)
	local mask, input_images, share = step.mask, { step.from, step.to }, step.share
	--: is(input_images, List(RgbaImage))
	--: is(share, Formula)
	if mask then
		input_images[3] = mask
		local function get_srgb_value(channel)
			--: is(channel, formulas.ColorChannel)
			--: returns(Formula)
			local value = create_channel_value(3, channel)
			if step.mixing_space == "sRGB" then return value end
			-- The mask is defined in sRGB, whatever the mixing space of the images is.
			return { discriminator = "if less", left = value, right = 0.0031308, value_if_less = create_product({ value, 12.92 }), value_otherwise = create_sum({ create_product({ 1.055, { discriminator = "power", base = value, exponent = 1 / 2.4 } }), -0.055 }) }
		end
		share = create_product({ share, create_channel_value(3, "opacity"), create_sum({ create_product({ 0.2126, get_srgb_value("red") }), create_product({ 0.7152, get_srgb_value("green") }), create_product({ 0.0722, get_srgb_value("blue") }) }) })
	end
	return create_calculation({ bounds = step.bounds, mixing_space = step.mixing_space }, input_images, function(channel)
		local from, to = create_channel_value(1, "opacity"), create_channel_value(2, "opacity")
		if channel then from, to = create_product({ from, create_channel_value(1, channel) }), create_product({ to, create_channel_value(2, channel) }) end
		return create_sum({ create_product({ from, create_complement(share) }), create_product({ to, share }) })
	end)
end

function M.calculation_from_overlay(step)
	--: is(step, rendering.OverlayStep)
	--: returns(rendering.CalculationStep)
	local blend_mode = step.blend_mode
	return create_calculation({ bounds = step.bounds, mixing_space = step.mixing_space }, { step.below, step.above }, function(channel)
		local opacity_below, opacity_above = create_channel_value(1, "opacity"), create_channel_value(2, "opacity")
		local below, above = opacity_below, opacity_above
		if channel then below, above = create_product({ below, create_channel_value(1, channel) }), create_product({ above, create_channel_value(2, channel) }) end
		if blend_mode == "normal" then return create_sum({ above, create_product({ below, create_complement(opacity_above) }) })
		elseif blend_mode == "add" then return create_sum({ above, below })
		elseif blend_mode == "screen" or not channel then return { discriminator = "difference", minuend = create_sum({ above, below }), subtrahend = create_product({ above, below }) }
		else return create_sum({ create_product({ above, below }), create_product({ above, create_complement(opacity_below) }), create_product({ below, create_complement(opacity_above) }) }) end
	end)
end

return M
