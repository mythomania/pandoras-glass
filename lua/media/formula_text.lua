-- A Formula (media.formulas) as a text in the language of a painter.
--
--   formula_text.written(formula, language) -> it. language: how each of them is written there
local formulas = require("media.formulas")

local M = {}

--: local Formula = formulas.Formula
--: local Channel = formulas.Channel
--: Language = { number = Function({ Number }, { String }), color_of = Function({ Number, Channel }, { String }), x_px = String, y_px = String, least = Function({ String, String }, { String }), greatest = Function({ String, String }, { String }), power = Function({ String, String }, { String }), sine = Function({ String }, { String }), if_less = Function({ String, String, String, String }, { String }) }

function M.text_from_formula(formula, language)
	--: is(formula, Formula)
	--: is(language, Language)
	--: returns(String)
	if type(formula) == "number" then return language.number(formula) end
	local parts = {} --: is(parts, List(String))
	for i, one in ipairs(formulas.parts_of(formula)) do parts[i] = M.text_from_formula(one, language) end
	local a, b = parts[1] or language.number(0), parts[2] or language.number(0)
	local function joined(join)
		--: is(join, Function({ String, String }, { String }))
		--: returns(String)
		local all = a
		for i = 2, #parts do all = join(all, parts[i] or "") end
		return all
	end
	if formula.discriminator == "moving" or formula.discriminator == "seconds" then return language.number(0)
	elseif formula.discriminator == "color of" then return language.color_of(formula.picture, formula.channel)
	elseif formula.discriminator == "x px" then return language.x_px
	elseif formula.discriminator == "y px" then return language.y_px
	elseif formula.discriminator == "sum" then return #parts == 0 and language.number(0) or "(" .. table.concat(parts, "+") .. ")"
	elseif formula.discriminator == "product" then return #parts == 0 and language.number(1) or "(" .. table.concat(parts, "*") .. ")"
	elseif formula.discriminator == "least" then return joined(language.least)
	elseif formula.discriminator == "greatest" then return joined(language.greatest)
	elseif formula.discriminator == "difference" then return "(" .. a .. "-" .. b .. ")"
	elseif formula.discriminator == "quotient" then
		-- Divided by something else than 0 in any case, as some calculate both branches.
		local is_none = language.if_less(language.greatest(b, "(0-" .. b .. ")"), language.number(1e-30), language.number(1), language.number(0))
		return "((1-" .. is_none .. ")*" .. a .. "/(" .. b .. "+" .. is_none .. "))"
	elseif formula.discriminator == "power" then return language.if_less(a, language.number(0), language.number(0), language.power(language.greatest(a, language.number(0)), b))
	elseif formula.discriminator == "sine" then return language.sine(a)
	else return language.if_less(a, b, parts[3] or "", parts[4] or "") end
end

return M
