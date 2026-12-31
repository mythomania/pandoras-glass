-- Parses formulas in several notations into MathML elements, and lays them out for our own drawing.
local formula_layout = require("pages.formulas.formula_layout")
local mathml = require("pages.formulas.mathml")
local office = require("pages.formulas.office")
local tex = require("pages.formulas.tex")
local dom_tree = require("pages.dom_tree")

--: local Element = dom_tree.Element
--: local Options = formula_layout.Options
--: local FormulaLayout = formula_layout.FormulaLayout
--: local UnsupportedMathFeature = mathml.UnsupportedMathFeature

local M = {}

-- Returns a <math> element, or nil and an error message or the first part that isn't supported, such as "\\foo" or "<m:foo>".
-- source: TeX without $, a MathML document, or an <m:oMath> or <m:oMathPara> element of an Office document.
-- is_display: whether the formula has a line of its own. If it's nil, MathML and Office sources say so themselves, and TeX formulas don't.
function M.parse_formula(source, notation, is_display)
	--: is(source, String); is(notation, OneOf("TeX", "MathML", "Office")); is(is_display, Optional(Boolean))
	--: returns(Optional(Element), Optional(String))
	if notation == "TeX" then return tex.parse_tex(source, is_display or false) end
	local element, error_message = nil, nil
	if notation == "MathML" then element, error_message = mathml.parse_mathml(source) else element, error_message = office.parse_omml(source) end
	if element and is_display ~= nil then element.attributes.display = is_display and "block" or "inline" end
	return element, error_message
end

M.layout_formula = formula_layout.layout_formula
M.find_unsupported_features = mathml.find_unsupported_features

return M
