-- What lays pictures over each other or mixes them, as a "calculated" step: for painters that can calculate, but have nothing of their own that means the same.
--
--   by_formula.mixed(step), by_formula.laid(step) -> a CalculatedStep
local formulas = require("media.formulas")
local images = require("media.pixel_buffer")
local painting = require("media.rendering")
local pictures = require("media.images")

local M = {}

--: local Formula = formulas.Formula
--: local Image = images.Image
--: Common = { frame = images.Frame, mixing = pictures.Mixing }

local function color_of(picture, channel)
	--: is(picture, Number); is(channel, formulas.Channel)
	--: returns(Formula)
	return { discriminator = "color of", picture = picture, channel = channel }
end
local function sum(list)
	--: is(list, List(Formula))
	--: returns(Formula)
	return { discriminator = "sum", of = list }
end
local function product(list)
	--: is(list, List(Formula))
	--: returns(Formula)
	return { discriminator = "product", of = list }
end
local function without(formula)
	--: is(formula, Formula)
	--: returns(Formula)
	return { discriminator = "difference", a = 1, b = formula }
end
local function at_most_1(formula)
	--: is(formula, Formula)
	--: returns(Formula)
	return { discriminator = "least", of = { formula, 1 } }
end

-- of: the number of a channel, times opacity; opacity itself has only itself.
local function all_channels(step, list, of)
	--: is(step, Common)
	--: is(list, List(Image))
	--: is(of, Function({ Optional(formulas.Channel) }, { Formula }))
	--: returns(painting.CalculatedStep)
	local opacity = at_most_1(of(nil))
	local function one(channel)
		--: is(channel, formulas.Channel)
		--: returns(Formula)
		return { discriminator = "quotient", a = at_most_1(of(channel)), b = opacity }
	end
	return { discriminator = "calculated", frame = step.frame, images = list, px_per_unit = 1, red = one("red"), green = one("green"), blue = one("blue"), opacity = opacity, mixing = step.mixing }
end

function M.mixed(step)
	--: is(step, painting.MixedStep)
	--: returns(painting.CalculatedStep)
	local mask, all, share = step.mask, { step.from, step.to }, step.share
	--: is(all, List(Image))
	--: is(share, Formula)
	if mask then
		all[3] = mask
		local function stored(channel)
			--: is(channel, formulas.Channel)
			--: returns(Formula)
			local value = color_of(3, channel)
			if step.mixing == "sRGB" then return value end
			-- The mask is meant in numbers of sRGB, whatever the pictures are mixed in.
			return { discriminator = "if less", a = value, b = 0.0031308, then_ = product({ value, 12.92 }), otherwise = sum({ product({ 1.055, { discriminator = "power", base = value, exponent = 1 / 2.4 } }), -0.055 }) }
		end
		share = product({ share, color_of(3, "opacity"), sum({ product({ 0.2126, stored("red") }), product({ 0.7152, stored("green") }), product({ 0.0722, stored("blue") }) }) })
	end
	return all_channels({ frame = step.frame, mixing = step.mixing }, all, function(channel)
		local a, b = color_of(1, "opacity"), color_of(2, "opacity")
		if channel then a, b = product({ a, color_of(1, channel) }), product({ b, color_of(2, channel) }) end
		return sum({ product({ a, without(share) }), product({ b, share }) })
	end)
end

function M.laid(step)
	--: is(step, painting.LaidStep)
	--: returns(painting.CalculatedStep)
	local blend = step.blend
	return all_channels({ frame = step.frame, mixing = step.mixing }, { step.below, step.above }, function(channel)
		local opacity_below, opacity_above = color_of(1, "opacity"), color_of(2, "opacity")
		local below, above = opacity_below, opacity_above
		if channel then below, above = product({ below, color_of(1, channel) }), product({ above, color_of(2, channel) }) end
		if blend == "normal" then return sum({ above, product({ below, without(opacity_above) }) })
		elseif blend == "add" then return sum({ above, below })
		elseif blend == "screen" or not channel then return { discriminator = "difference", a = sum({ above, below }), b = product({ above, below }) }
		else return sum({ product({ above, below }), product({ above, without(opacity_below) }), product({ below, without(opacity_above) }) }) end
	end)
end

return M
