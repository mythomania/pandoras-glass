-- Writes a formula (media.formulas) in the language of a renderer.
local formulas = require("media.formulas")

local M = {}

--: local Formula = formulas.Formula
--: local ColorChannel = formulas.ColorChannel
-- How the language writes each operation. Operands are texts in that language.
-- format_if_less(left, right, value_if_less, value_otherwise)
local FormulaSyntax = {} --: is_interface(FormulaSyntax)
function FormulaSyntax.format_number(number_to_format)
	--: is(number_to_format, Number)
	--: returns(String)
end
function FormulaSyntax.format_channel_value(channel_value, color_channel)
	--: is(channel_value, Number)
	--: is(color_channel, ColorChannel)
	--: returns(String)
end
FormulaSyntax.x_px = {} --: is_interface_field(FormulaSyntax.x_px, String)
FormulaSyntax.y_px = {} --: is_interface_field(FormulaSyntax.y_px, String)
function FormulaSyntax.format_minimum(left_operand_text, right_operand_text)
	--: is(left_operand_text, String)
	--: is(right_operand_text, String)
	--: returns(String)
end
function FormulaSyntax.format_maximum(left_operand_text, right_operand_text)
	--: is(left_operand_text, String)
	--: is(right_operand_text, String)
	--: returns(String)
end
function FormulaSyntax.format_power(base_text, exponent_text)
	--: is(base_text, String)
	--: is(exponent_text, String)
	--: returns(String)
end
function FormulaSyntax.format_sine(angle_text)
	--: is(angle_text, String)
	--: returns(String)
end
function FormulaSyntax.format_if_less(left_operand_text, right_operand_text, value_if_less_text, value_otherwise_text)
	--: is(left_operand_text, String)
	--: is(right_operand_text, String)
	--: is(value_if_less_text, String)
	--: is(value_otherwise_text, String)
	--: returns(String)
end

-- Returns the formula as text. It can't depend on time: see formulas.substitute_time().
function M.format_formula(formula, syntax)
	--: is(formula, Formula)
	--: is(syntax, FormulaSyntax)
	--: returns(String)
	if type(formula) == "number" then return syntax.format_number(formula) end
	local operands = {} --: is(operands, List(String))
	for i, operand in ipairs(formulas.list_operands(formula)) do operands[i] = M.format_formula(operand, syntax) end
	local first, second = operands[1] or syntax.format_number(0), operands[2] or syntax.format_number(0)
	local function join_all(format_pair)
		--: is(format_pair, Function({ String, String }, { String }))
		--: returns(String)
		local result = first
		for i = 2, #operands do result = format_pair(result, operands[i] or "") end
		return result
	end
	if formula.discriminator == "keyframes" or formula.discriminator == "seconds" then return syntax.format_number(0)
	elseif formula.discriminator == "channel" then return syntax.format_channel_value(formula.input_number, formula.channel)
	elseif formula.discriminator == "x px" then return syntax.x_px
	elseif formula.discriminator == "y px" then return syntax.y_px
	elseif formula.discriminator == "sum" then return #operands == 0 and syntax.format_number(0) or "(" .. table.concat(operands, "+") .. ")"
	elseif formula.discriminator == "product" then return #operands == 0 and syntax.format_number(1) or "(" .. table.concat(operands, "*") .. ")"
	elseif formula.discriminator == "minimum" then return join_all(syntax.format_minimum)
	elseif formula.discriminator == "maximum" then return join_all(syntax.format_maximum)
	elseif formula.discriminator == "difference" then return "(" .. first .. "-" .. second .. ")"
	elseif formula.discriminator == "quotient" then
		-- Never divides by 0, because some programs calculate both branches.
		local is_zero = syntax.format_if_less(syntax.format_maximum(second, "(0-" .. second .. ")"), syntax.format_number(1e-30), syntax.format_number(1), syntax.format_number(0))
		return "((1-" .. is_zero .. ")*" .. first .. "/(" .. second .. "+" .. is_zero .. "))"
	elseif formula.discriminator == "power" then return syntax.format_if_less(first, syntax.format_number(0), syntax.format_number(0), syntax.format_power(syntax.format_maximum(first, syntax.format_number(0)), second))
	elseif formula.discriminator == "sine" then return syntax.format_sine(first)
	else return syntax.format_if_less(first, second, operands[3] or "", operands[4] or "") end
end

M.FormulaSyntax = FormulaSyntax

return M
