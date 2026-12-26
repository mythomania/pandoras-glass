-- What lays pictures over each other or mixes them, as a "calculated" step: for painters that can calculate, but have nothing of their own that means the same.
--
--   by_formula.mixed(step), by_formula.laid(step) -> a CalculatedStep
local formulas = require("media.formulas")
local images = require("media.images")
local painting = require("media.painting")
local pictures = require("media.pictures")

local M = {}

--: local Formula = formulas.Formula
--: local Image = images.Image
--: Common = { frame = images.Frame, mixing = pictures.Mixing }

local function color_of(picture, channel) return { is = "color of", picture = picture, channel = channel } end
--: is_function(color_of, { Number, formulas.Channel }, { Formula })
local function sum(list) return { is = "sum", of = list } end
--: is_function(sum, { List(Formula) }, { Formula })
local function product(list) return { is = "product", of = list } end
--: is_function(product, { List(Formula) }, { Formula })
local function without(formula) return { is = "difference", a = 1, b = formula } end
--: is_function(without, { Formula }, { Formula })
local function at_most_1(formula) return { is = "least", of = { formula, 1 } } end
--: is_function(at_most_1, { Formula }, { Formula })

-- of: the number of a channel, times opacity; opacity itself has only itself.
local function all_channels(step, list, of)
	--: is(step, Common)
	--: is(list, List(Image))
	--: is(of, Function({ Optional(formulas.Channel) }, { Formula }))
	local opacity = at_most_1(of(nil))
	local function one(channel) return { is = "quotient", a = at_most_1(of(channel)), b = opacity } end
	--: is_function(one, { formulas.Channel }, { Formula })
	return { is = "calculated", frame = step.frame, images = list, px_per_unit = 1, red = one("red"), green = one("green"), blue = one("blue"), opacity = opacity, mixing = step.mixing }
end
--: is_function(all_channels, { Common, List(Image), Function({ Optional(formulas.Channel) }, { Formula }) }, { painting.CalculatedStep })

function M.mixed(step)
	--: is(step, painting.MixedStep)
	local mask, all, share = step.mask, { step.from, step.to }, step.share
	--: is(all, List(Image))
	--: is(share, Formula)
	if mask then
		all[3] = mask
		local function stored(channel)
			--: is(channel, formulas.Channel)
			local value = color_of(3, channel)
			if step.mixing == "sRGB" then return value end
			-- The mask is meant in numbers of sRGB, whatever the pictures are mixed in.
			return { is = "if less", a = value, b = 0.0031308, then_ = product({ value, 12.92 }), otherwise = sum({ product({ 1.055, { is = "power", base = value, exponent = 1 / 2.4 } }), -0.055 }) }
		end
		--: is_function(stored, { formulas.Channel }, { Formula })
		share = product({ share, color_of(3, "opacity"), sum({ product({ 0.2126, stored("red") }), product({ 0.7152, stored("green") }), product({ 0.0722, stored("blue") }) }) })
	end
	return all_channels({ frame = step.frame, mixing = step.mixing }, all, function(channel)
		local a, b = color_of(1, "opacity"), color_of(2, "opacity")
		if channel then a, b = product({ a, color_of(1, channel) }), product({ b, color_of(2, channel) }) end
		return sum({ product({ a, without(share) }), product({ b, share }) })
	end)
end
--: is_function(M.mixed, { painting.MixedStep }, { painting.CalculatedStep })

function M.laid(step)
	--: is(step, painting.LaidStep)
	local blend = step.blend
	return all_channels({ frame = step.frame, mixing = step.mixing }, { step.below, step.above }, function(channel)
		local opacity_below, opacity_above = color_of(1, "opacity"), color_of(2, "opacity")
		local below, above = opacity_below, opacity_above
		if channel then below, above = product({ below, color_of(1, channel) }), product({ above, color_of(2, channel) }) end
		if blend == "normal" then return sum({ above, product({ below, without(opacity_above) }) })
		elseif blend == "add" then return sum({ above, below })
		elseif blend == "screen" or not channel then return { is = "difference", a = sum({ above, below }), b = product({ above, below }) }
		else return sum({ product({ above, below }), product({ above, without(opacity_below) }), product({ below, without(opacity_above) }) }) end
	end)
end
--: is_function(M.laid, { painting.LaidStep }, { painting.CalculatedStep })

return M
