-- Formulas: read into a MathML tree, which a web page can have as it is, and laid out for our own drawing.
--
--   formulas.read(source, notation, is_display) -> an Element <math> of pages.tree, or nil and what in it isn't known, such as "\\foo". notation: "TeX", without $; "MathML"; "Office": Word's. is_display:
--     whether it stands alone; nil: as the source says, and TeX says nothing of it
--   formulas.laid(element, options) -> Laid: { w, ascent, descent, draw(list, x, y, color), text, places }, in logical pixels; y is that of the baseline. options: { fonts(weight, is_italic), size, is_display }
--     (pages.formulas.laid)
--   formulas.outside(element) -> what in it formulas.laid doesn't do: a list of { what, element }. Whatever isn't in it is laid out as browsers do it by MathML Core
local laying = require("pages.formulas.laid")
local mathml = require("pages.formulas.mathml")
local office = require("pages.formulas.office")
local tex = require("pages.formulas.tex")
local trees = require("pages.tree")

--: local Element = trees.Element
--: local Options = laying.Options
--: local Laid = laying.Laid
--: local Outside = mathml.Outside

local M = {}

function M.read(source, notation, is_display)
	--: is(source, String); is(notation, OneOf("TeX", "MathML", "Office")); is(is_display, Optional(Boolean))
	if notation == "TeX" then return tex.read(source, is_display or false) end
	local element, why = nil, nil
	if notation == "MathML" then element, why = mathml.read(source) else element, why = office.read(source) end
	if element and is_display ~= nil then element.attributes.display = is_display and "block" or "inline" end
	return element, why
end
--: is_function(M.read, { String, OneOf("TeX", "MathML", "Office"), Optional(Boolean) }, { Optional(Element), Optional(String) })

M.laid = laying.laid
M.outside = mathml.outside

return M
