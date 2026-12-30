-- What is calculated for each pixel, as a value: it can be saved and changed, and each painter writes it in its own language.
--
--   Formula: a Value (media.animated_values), or by `discriminator`:
--     "color of": picture: which of the pictures, from 1. channel. From 0 to 1, not multiplied by the opacity, as light or as sRGB: the operation says which
--     "x px", "y px": the middle of the pixel, in px of the picture that is calculated. "seconds": when it is
--     "sum", "product", "least", "greatest": of a list. The sum of nothing is 0, the product of nothing 1; the others need one
--     "difference": a - b. "quotient": a / b, or 0 if b is 0. "power": of a number below 0 it's 0
--     "sine": of radians. "if less": if a < b, then_, and otherwise otherwise
--   Whatever is calculated in between can be any number. Only what comes out is cut off at 0 and 1.
--
--   formulas.at(formula, seconds) -> the same without time
--   formulas.compiled(formula) -> f(x_px, y_px, colors) -> the number. The formula has no time in it. colors: { red, green, blue, opacity } of each picture, one
--     after the other
--   formulas.parts_of(formula) -> the formulas directly in it, in their order
--   formulas.problem_of(formula, pictures) -> why it can't be calculated with so many pictures, or nil
local values = require("media.animated_values")

local M = {}

--: Channel = OneOf("red", "green", "blue", "opacity")
--: ColorOf = { discriminator = "color of", picture = Number, channel = Channel }
--: Across = { discriminator = "x px" }
--: Down = { discriminator = "y px" }
--: Seconds = { discriminator = "seconds" }
--: Sum = { discriminator = "sum", of = List(Formula) }
--: Product = { discriminator = "product", of = List(Formula) }
--: Least = { discriminator = "least", of = List(Formula) }
--: Greatest = { discriminator = "greatest", of = List(Formula) }
--: Difference = { discriminator = "difference", a = Formula, b = Formula }
--: Quotient = { discriminator = "quotient", a = Formula, b = Formula }
--: Power = { discriminator = "power", base = Formula, exponent = Formula }
--: Sine = { discriminator = "sine", of_radians = Formula }
--: IfLess = { discriminator = "if less", a = Formula, b = Formula, then_ = Formula, otherwise = Formula }
--: Formula = OneOf(Number, values.Moving, ColorOf, Across, Down, Seconds, Sum, Product, Least, Greatest, Difference, Quotient, Power, Sine, IfLess)
--: local Colors = List(Number)

local CHANNELS = { red = 1, green = 2, blue = 3, opacity = 4 } --: is(CHANNELS, Map(String, Number))
-- Deeper ones would be refused by some program.
local DEEPEST = 100

function M.substitute_time(formula, seconds)
	--: is(formula, Formula)
	--: is(seconds, Number)
	--: returns(Formula)
	if type(formula) == "number" then return formula end
	local function all(list)
		--: is(list, List(Formula))
		--: returns(List(Formula))
		local out = {} --: is(out, List(Formula))
		for i, one in ipairs(list) do out[i] = M.substitute_time(one, seconds) end
		return out
	end
	if formula.discriminator == "moving" then return values.evaluate_at(formula, seconds)
	elseif formula.discriminator == "seconds" then return seconds
	elseif formula.discriminator == "color of" or formula.discriminator == "x px" or formula.discriminator == "y px" then return formula
	elseif formula.discriminator == "sum" then return { discriminator = "sum", of = all(formula.of) }
	elseif formula.discriminator == "product" then return { discriminator = "product", of = all(formula.of) }
	elseif formula.discriminator == "least" then return { discriminator = "least", of = all(formula.of) }
	elseif formula.discriminator == "greatest" then return { discriminator = "greatest", of = all(formula.of) }
	elseif formula.discriminator == "difference" then return { discriminator = "difference", a = M.substitute_time(formula.a, seconds), b = M.substitute_time(formula.b, seconds) }
	elseif formula.discriminator == "quotient" then return { discriminator = "quotient", a = M.substitute_time(formula.a, seconds), b = M.substitute_time(formula.b, seconds) }
	elseif formula.discriminator == "power" then return { discriminator = "power", base = M.substitute_time(formula.base, seconds), exponent = M.substitute_time(formula.exponent, seconds) }
	elseif formula.discriminator == "sine" then return { discriminator = "sine", of_radians = M.substitute_time(formula.of_radians, seconds) }
	else return { discriminator = "if less", a = M.substitute_time(formula.a, seconds), b = M.substitute_time(formula.b, seconds), then_ = M.substitute_time(formula.then_, seconds), otherwise = M.substitute_time(formula.otherwise, seconds) } end
end

-- The formulas directly in one.
function M.parts_of(formula)
	--: is(formula, Formula)
	--: returns(List(Formula))
	local none = {} --: is(none, List(Formula))
	if type(formula) == "number" then return none end
	if formula.discriminator == "sum" or formula.discriminator == "product" or formula.discriminator == "least" or formula.discriminator == "greatest" then return formula.of
	elseif formula.discriminator == "difference" or formula.discriminator == "quotient" then return { formula.a, formula.b }
	elseif formula.discriminator == "power" then return { formula.base, formula.exponent }
	elseif formula.discriminator == "sine" then return { formula.of_radians }
	elseif formula.discriminator == "if less" then return { formula.a, formula.b, formula.then_, formula.otherwise }
	else return none end
end

function M.problem_of(formula, pictures, depth)
	--: is(formula, Formula)
	--: is(pictures, Number)
	--: is(depth, Optional(Number))
	--: returns(Optional(String))
	local deep = (depth or 0) + 1
	if deep > DEEPEST then return "the formula is too deep" end
	if type(formula) == "number" then return values.problem_of(formula) end
	if formula.discriminator == "moving" then return values.problem_of(formula) end
	if formula.discriminator == "color of" and (formula.picture < 1 or formula.picture > pictures or formula.picture % 1 ~= 0) then return ("the formula wants picture %s of %d"):format(formula.picture, pictures) end
	if (formula.discriminator == "least" or formula.discriminator == "greatest") and #formula.of == 0 then return "nothing is the " .. formula.discriminator .. " of nothing" end
	for _, one in ipairs(M.parts_of(formula)) do
		local problem = M.problem_of(one, pictures, deep)
		if problem then return problem end
	end
	return nil
end

function M.compiled(formula)
	--: is(formula, Formula)
	--: returns(Function({ Number, Number, Colors }, { Number }))
	if type(formula) == "number" then
		local number = formula
		return function() return number end
	end
	local parts = {} --: is(parts, List(Function({ Number, Number, Colors }, { Number })))
	for i, one in ipairs(M.parts_of(formula)) do parts[i] = M.compiled(one) end
	local function zero() return 0 end
	local a, b, c, d = parts[1] or zero, parts[2] or zero, parts[3] or zero, parts[4] or zero
	if formula.discriminator == "moving" or formula.discriminator == "seconds" then return zero
	elseif formula.discriminator == "color of" then
		local place = (formula.picture - 1) * 4 + (CHANNELS[formula.channel] or 1)
		return function(_, _, colors) return colors[place] or 0 end
	elseif formula.discriminator == "x px" then return function(x) return x end
	elseif formula.discriminator == "y px" then return function(_, y) return y end
	elseif formula.discriminator == "sum" then return function(x, y, colors)
		local sum = 0
		for _, part in ipairs(parts) do sum = sum + part(x, y, colors) end
		return sum
	end elseif formula.discriminator == "product" then return function(x, y, colors)
		local product = 1
		for _, part in ipairs(parts) do product = product * part(x, y, colors) end
		return product
	end elseif formula.discriminator == "least" then return function(x, y, colors)
		local least = math.huge
		for _, part in ipairs(parts) do least = math.min(least, part(x, y, colors)) end
		return least
	end elseif formula.discriminator == "greatest" then return function(x, y, colors)
		local greatest = -math.huge
		for _, part in ipairs(parts) do greatest = math.max(greatest, part(x, y, colors)) end
		return greatest
	end elseif formula.discriminator == "difference" then return function(x, y, colors) return a(x, y, colors) - b(x, y, colors) end
	elseif formula.discriminator == "quotient" then return function(x, y, colors)
		local below = b(x, y, colors)
		return below == 0 and 0 or a(x, y, colors) / below
	end elseif formula.discriminator == "power" then return function(x, y, colors)
		local base = a(x, y, colors)
		return base < 0 and 0 or base ^ b(x, y, colors)
	end elseif formula.discriminator == "sine" then return function(x, y, colors) return math.sin(a(x, y, colors)) end
	else return function(x, y, colors) return a(x, y, colors) < b(x, y, colors) and c(x, y, colors) or d(x, y, colors) end end
end


return M
