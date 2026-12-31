-- A style that keeps nothing of how the author wrote a program but the comments, so that each program has only one text. If it makes
-- different texts of the same program, they differ in a way that no style can choose. lua/annotated_lua/places.lua looks for such
-- differences.
local s = require("formatting.style")

local at, gap = s.position_pattern, s.gap
local BLOCKS = "body orelse statements"
local spelled = {} --: is(spelled, List(s.Style))
for choice, answer in pairs({
	["and"] = "and", ["or"] = "or", ["not"] = "not", unequal = "~=", ["compound assignment"] = "=", semicolons = "needed", ["annotation semicolons"] = "needed", ["table separators"] = ",", ["last separator"] = "none", strings = "double", ["long strings"] = "for escapes",
	numbers = "lower", ["sole argument"] = "parentheses", keys = "names", ["short functions"] = "arrow", ["lone parameter"] = "bare", ["no parameters"] = "||", ["ends of comments"] = "trimmed",
	["byte order mark"] = "none", ["line end"] = "line feed", indentation = "tab", ["annotation indentation"] = "tab", ["tab width"] = "4",
}) do
	spelled[#spelled + 1] = s.spelling(choice, answer)
end

return s.first_match({
	gap(at("_", BLOCKS, BLOCKS), "line"), gap(at("Call MethodCall", "_", "("), "none"), gap(at("_", "_", "_"), "space"),
	s.depth(at("_", "_", "_"), "same"), s.run(at("_", "_", "_"), "apart"), s.first_match(spelled),
})
