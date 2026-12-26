-- What is calculated for each pixel, as a value: it can be saved and changed, and each painter writes it in its own language.
--
--   Formula: a Value (media.values), or by `is`:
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
--   formulas.problem_of(formula, pictures) -> why it can't be calculated with so many pictures, or nil
--   formulas.written(formula, language) -> it as a text. language: how a painter writes each of them
local values = require("media.values")

local M = {}

--: Channel = OneOf("red", "green", "blue", "opacity")
--: ColorOf = { is = "color of", picture = Number, channel = Channel }
--: Across = { is = "x px" }
--: Down = { is = "y px" }
--: Seconds = { is = "seconds" }
--: Sum = { is = "sum", of = List(Formula) }
--: Product = { is = "product", of = List(Formula) }
--: Least = { is = "least", of = List(Formula) }
--: Greatest = { is = "greatest", of = List(Formula) }
--: Difference = { is = "difference", a = Formula, b = Formula }
--: Quotient = { is = "quotient", a = Formula, b = Formula }
--: Power = { is = "power", base = Formula, exponent = Formula }
--: Sine = { is = "sine", of_radians = Formula }
--: IfLess = { is = "if less", a = Formula, b = Formula, then_ = Formula, otherwise = Formula }
--: Formula = OneOf(Number, values.Moving, ColorOf, Across, Down, Seconds, Sum, Product, Least, Greatest, Difference, Quotient, Power, Sine, IfLess)
--: Colors = List(Number)
--: Language = { number = Function({ Number }, { String }), color_of = Function({ Number, Channel }, { String }), x_px = String, y_px = String, least = Function({ String, String }, { String }), greatest = Function({ String, String }, { String }), power = Function({ String, String }, { String }), sine = Function({ String }, { String }), if_less = Function({ String, String, String, String }, { String }) }

local CHANNELS = { red = 1, green = 2, blue = 3, opacity = 4 } --: is(CHANNELS, Map(String, Number))
-- Deeper ones would be refused by some program.
local DEEPEST = 100

function M.at(formula, seconds)
	--: is(formula, Formula)
	--: is(seconds, Number)
	if type(formula) == "number" then return formula end
	local function all(list)
		--: is(list, List(Formula))
		local out = {} --: is(out, List(Formula))
		for i, one in ipairs(list) do out[i] = M.at(one, seconds) end
		return out
	end
	--: is_function(all, { List(Formula) }, { List(Formula) })
	if formula.is == "moving" then return values.at(formula, seconds)
	elseif formula.is == "seconds" then return seconds
	elseif formula.is == "color of" or formula.is == "x px" or formula.is == "y px" then return formula
	elseif formula.is == "sum" then return { is = "sum", of = all(formula.of) }
	elseif formula.is == "product" then return { is = "product", of = all(formula.of) }
	elseif formula.is == "least" then return { is = "least", of = all(formula.of) }
	elseif formula.is == "greatest" then return { is = "greatest", of = all(formula.of) }
	elseif formula.is == "difference" then return { is = "difference", a = M.at(formula.a, seconds), b = M.at(formula.b, seconds) }
	elseif formula.is == "quotient" then return { is = "quotient", a = M.at(formula.a, seconds), b = M.at(formula.b, seconds) }
	elseif formula.is == "power" then return { is = "power", base = M.at(formula.base, seconds), exponent = M.at(formula.exponent, seconds) }
	elseif formula.is == "sine" then return { is = "sine", of_radians = M.at(formula.of_radians, seconds) }
	else return { is = "if less", a = M.at(formula.a, seconds), b = M.at(formula.b, seconds), then_ = M.at(formula.then_, seconds), otherwise = M.at(formula.otherwise, seconds) } end
end
--: is_function(M.at, { Formula, Number }, { Formula })

-- The formulas directly in one.
local function inside(formula)
	--: is(formula, Formula)
	local none = {} --: is(none, List(Formula))
	if type(formula) == "number" then return none end
	if formula.is == "sum" or formula.is == "product" or formula.is == "least" or formula.is == "greatest" then return formula.of
	elseif formula.is == "difference" or formula.is == "quotient" then return { formula.a, formula.b }
	elseif formula.is == "power" then return { formula.base, formula.exponent }
	elseif formula.is == "sine" then return { formula.of_radians }
	elseif formula.is == "if less" then return { formula.a, formula.b, formula.then_, formula.otherwise }
	else return none end
end
--: is_function(inside, { Formula }, { List(Formula) })

function M.problem_of(formula, pictures, depth)
	--: is(formula, Formula)
	--: is(pictures, Number)
	--: is(depth, Optional(Number))
	local deep = (depth or 0) + 1
	if deep > DEEPEST then return "the formula is too deep" end
	if type(formula) == "number" then return values.problem_of(formula) end
	if formula.is == "moving" then return values.problem_of(formula) end
	if formula.is == "color of" and (formula.picture < 1 or formula.picture > pictures or formula.picture % 1 ~= 0) then return ("the formula wants picture %s of %d"):format(formula.picture, pictures) end
	if (formula.is == "least" or formula.is == "greatest") and #formula.of == 0 then return "nothing is the " .. formula.is .. " of nothing" end
	for _, one in ipairs(inside(formula)) do
		local problem = M.problem_of(one, pictures, deep)
		if problem then return problem end
	end
	return nil
end
--: is_function(M.problem_of, { Formula, Number, Optional(Number) }, { Optional(String) })

function M.compiled(formula)
	--: is(formula, Formula)
	if type(formula) == "number" then
		local number = formula
		return function() return number end
	end
	local parts = {} --: is(parts, List(Function({ Number, Number, Colors }, { Number })))
	for i, one in ipairs(inside(formula)) do parts[i] = M.compiled(one) end
	local function zero() return 0 end
	local a, b, c, d = parts[1] or zero, parts[2] or zero, parts[3] or zero, parts[4] or zero
	if formula.is == "moving" or formula.is == "seconds" then return zero
	elseif formula.is == "color of" then
		local place = (formula.picture - 1) * 4 + (CHANNELS[formula.channel] or 1)
		return function(_, _, colors) return colors[place] or 0 end
	elseif formula.is == "x px" then return function(x) return x end
	elseif formula.is == "y px" then return function(_, y) return y end
	elseif formula.is == "sum" then return function(x, y, colors)
		local sum = 0
		for _, part in ipairs(parts) do sum = sum + part(x, y, colors) end
		return sum
	end elseif formula.is == "product" then return function(x, y, colors)
		local product = 1
		for _, part in ipairs(parts) do product = product * part(x, y, colors) end
		return product
	end elseif formula.is == "least" then return function(x, y, colors)
		local least = math.huge
		for _, part in ipairs(parts) do least = math.min(least, part(x, y, colors)) end
		return least
	end elseif formula.is == "greatest" then return function(x, y, colors)
		local greatest = -math.huge
		for _, part in ipairs(parts) do greatest = math.max(greatest, part(x, y, colors)) end
		return greatest
	end elseif formula.is == "difference" then return function(x, y, colors) return a(x, y, colors) - b(x, y, colors) end
	elseif formula.is == "quotient" then return function(x, y, colors)
		local below = b(x, y, colors)
		return below == 0 and 0 or a(x, y, colors) / below
	end elseif formula.is == "power" then return function(x, y, colors)
		local base = a(x, y, colors)
		return base < 0 and 0 or base ^ b(x, y, colors)
	end elseif formula.is == "sine" then return function(x, y, colors) return math.sin(a(x, y, colors)) end
	else return function(x, y, colors) return a(x, y, colors) < b(x, y, colors) and c(x, y, colors) or d(x, y, colors) end end
end
--: is_function(M.compiled, { Formula }, { Function({ Number, Number, Colors }, { Number }) })

function M.written(formula, language)
	--: is(formula, Formula)
	--: is(language, Language)
	if type(formula) == "number" then return language.number(formula) end
	local parts = {} --: is(parts, List(String))
	for i, one in ipairs(inside(formula)) do parts[i] = M.written(one, language) end
	local a, b = parts[1] or language.number(0), parts[2] or language.number(0)
	local function joined(join)
		--: is(join, Function({ String, String }, { String }))
		local all = a
		for i = 2, #parts do all = join(all, parts[i] or "") end
		return all
	end
	if formula.is == "moving" or formula.is == "seconds" then return language.number(0)
	elseif formula.is == "color of" then return language.color_of(formula.picture, formula.channel)
	elseif formula.is == "x px" then return language.x_px
	elseif formula.is == "y px" then return language.y_px
	elseif formula.is == "sum" then return #parts == 0 and language.number(0) or "(" .. table.concat(parts, "+") .. ")"
	elseif formula.is == "product" then return #parts == 0 and language.number(1) or "(" .. table.concat(parts, "*") .. ")"
	elseif formula.is == "least" then return joined(language.least)
	elseif formula.is == "greatest" then return joined(language.greatest)
	elseif formula.is == "difference" then return "(" .. a .. "-" .. b .. ")"
	elseif formula.is == "quotient" then
		-- Divided by something else than 0 in any case, as some calculate both branches.
		local is_none = language.if_less(language.greatest(b, "(0-" .. b .. ")"), language.number(1e-30), language.number(1), language.number(0))
		return "((1-" .. is_none .. ")*" .. a .. "/(" .. b .. "+" .. is_none .. "))"
	elseif formula.is == "power" then return language.if_less(a, language.number(0), language.number(0), language.power(language.greatest(a, language.number(0)), b))
	elseif formula.is == "sine" then return language.sine(a)
	else return language.if_less(a, b, parts[3] or "", parts[4] or "") end
end
--: is_function(M.written, { Formula, Language }, { String })

return M
