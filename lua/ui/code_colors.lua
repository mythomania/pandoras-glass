-- The default colors for code and other structured text, as data, keyed by the names of marks (writing.syntax_highlighter). Names that aren't listed use the text's color, except that
-- a name like "function.call" falls back to "function". All have a contrast of at least 4.5 to white or to 0x1e2126 (WCAG 2.2, 1.4.3).
--
--   code_colors.light, code_colors.dark: for light and dark backgrounds
--   code_colors.on(ink) -> the set that fits text of this color
--   code_colors.is_light(ink): whether that is the set for dark backgrounds
--   code_colors.SYNTAX_KINDS, code_colors.syntax_defaults: the groups below as kinds for the rules of a look, with their two colors. code_colors.get_syntax_kind(name): that of a name, nil: the text's color
--   code_colors.changed(ink) -> the colors behind added and removed text
--   code_colors.marks(ink) -> the colors of the marks beside added and changed lines, and where some were removed
--   code_colors.problems(ink) -> the colors that mark problems, by their kind (writing.language_assistant)
--   code_colors.emphasis: which names are "bold" or "italic"; only for texts where these are markup, such as Markdown
local M = {}

-- What a look can color in code (ui.formatted_text_styles), each for the names of one group below, in their order.
M.SYNTAX_KINDS = { "syntax_removed", "syntax_comment", "syntax_keyword", "syntax_string", "syntax_number", "syntax_function", "syntax_type", "syntax_constant", "syntax_property" } --: is(M.SYNTAX_KINDS, List(String))

--: Group = { color = Number, names = String }
local function named(colors)
	--: is(colors, List(Group))
	--: returns(Map(String, Number))
	local out = {} --: is(out, Map(String, Number))
	for _, one in ipairs(colors) do for name in one.names:gmatch("%S+") do out[name] = one.color end end
	return out
end

local LIGHT = {
	{ color = 0xffb3261e, names = "diff.minus" },
	{ color = 0xff66707c, names = "comment punctuation.special" },
	{ color = 0xff8a2fb0, names = "keyword repeat conditional preproc include import exception storageclass storage function.macro" },
	{ color = 0xff1f7a34, names = "string character char text.literal markup.raw diff.plus" },
	{ color = 0xffa03a12, names = "escape string.escape string.special string.regexp regexp character.special character.escape number float constant.builtin boolean" },
	{ color = 0xff1f5fc4, names = "function method tag text.title text.uri markup.heading markup.link.url" },
	{ color = 0xff0d7377, names = "type constructor attribute label module namespace" },
	{ color = 0xff8b5a00, names = "constant symbol variable.builtin parameter.builtin" },
	{ color = 0xff3f5a86, names = "property field variable.member variable.other.member string.special.key text.reference markup.link" },
} --: is(LIGHT, List(Group))
local DARK = {
	{ color = 0xffff9a90, names = "diff.minus" },
	{ color = 0xff98a2b0, names = "comment punctuation.special" },
	{ color = 0xffd3a0f0, names = "keyword repeat conditional preproc include import exception storageclass storage function.macro" },
	{ color = 0xff9fd58a, names = "string character char text.literal markup.raw diff.plus" },
	{ color = 0xfff0a888, names = "escape string.escape string.special string.regexp regexp character.special character.escape number float constant.builtin boolean" },
	{ color = 0xff8fbcff, names = "function method tag text.title text.uri markup.heading markup.link.url" },
	{ color = 0xff74d3cf, names = "type constructor attribute label module namespace" },
	{ color = 0xffe8c57a, names = "constant symbol variable.builtin parameter.builtin" },
	{ color = 0xffb4c6e4, names = "property field variable.member variable.other.member string.special.key text.reference markup.link" },
} --: is(DARK, List(Group))
M.light, M.dark = named(LIGHT), named(DARK)

--: SyntaxDefault = { syntax_kind = String, on_light = Number, on_dark = Number }
M.syntax_defaults = {} --: is(M.syntax_defaults, List(SyntaxDefault))
local kinds = {} --: is(kinds, Map(String, String))
for i, kind in ipairs(M.SYNTAX_KINDS) do
	local on_light, on_dark = LIGHT[i], DARK[i]
	if on_light and on_dark then
		M.syntax_defaults[#M.syntax_defaults + 1] = { syntax_kind = kind, on_light = on_light.color, on_dark = on_dark.color }
		for name in on_light.names:gmatch("%S+") do kinds[name] = kind end
	end
end

function M.get_syntax_kind(name)
	--: is(name, String)
	--: returns(Optional(String))
	local at = name --: is(at, Optional(String))
	while at do
		local kind = kinds[at]
		if kind then return kind end
		at = at:match("^(.*)%.")
	end
	return nil
end

M.emphasis = { ["text.strong"] = "bold", ["markup.bold"] = "bold", ["markup.strong"] = "bold", ["text.title"] = "bold", ["markup.heading"] = "bold", ["text.emphasis"] = "italic", ["markup.italic"] = "italic" }
--: is(M.emphasis, Map(String, String))

-- Behind what differs from another version: whole lines, and more strongly the words in them.
--: Changed = { added = Number, added_words = Number, removed = Number, removed_words = Number }
local on_light = { added = 0x2600a040, added_words = 0x4000a040, removed = 0x22d03030, removed_words = 0x40d03030 }
local on_dark = { added = 0x2640d070, added_words = 0x4840d070, removed = 0x2cff6060, removed_words = 0x50ff6060 }
--: is(on_light, Changed); is(on_dark, Changed)

-- ui.formatted_text_styles says the same in CSS.
local function is_light(ink)
	--: is(ink, Number)
	--: returns(Boolean)
	local red, green, blue = math.floor(ink / 65536) % 256, math.floor(ink / 256) % 256, ink % 256
	return red * 3 + green * 6 + blue > 1280
end
M.is_light = is_light

function M.get_diff_background_colors(ink)
	--: is(ink, Number)
	--: returns(Changed)
	return is_light(ink) and on_dark or on_light
end

--: Marks = { added = Number, changed = Number, removed = Number }
local MARKS_ON_LIGHT = { added = 0xff1f8a3c, changed = 0xff1f5fc4, removed = 0xffc62828 } --: is(MARKS_ON_LIGHT, Marks)
local MARKS_ON_DARK = { added = 0xff6fcf7f, changed = 0xff6fa8ff, removed = 0xffff8a80 } --: is(MARKS_ON_DARK, Marks)
function M.marks(ink)
	--: is(ink, Number)
	--: returns(Marks)
	return is_light(ink) and MARKS_ON_DARK or MARKS_ON_LIGHT
end

-- Behind what a search has found.
function M.get_search_match_background_color(ink)
	--: is(ink, Number)
	--: returns(Number)
	return is_light(ink) and 0x80a06a00 or 0x90ffcf4d
end

-- The plate of a token (text.editor's): what fills it, which is laid twice under its name, and its line. The ink, mostly transparent.
function M.token(ink)
	--: is(ink, Number)
	--: returns(Number, Number)
	return ink % 0x1000000 + 0x1c000000, ink % 0x1000000 + 0x48000000
end

-- Behind other places with the selected text, and for lines and signs that aren't text: the ink, nearly transparent.
function M.get_selection_match_background_color(ink)
	--: is(ink, Number)
	--: returns(Number)
	return ink % 0x1000000 + 0x28000000
end
function M.faint(ink)
	--: is(ink, Number)
	--: returns(Number)
	return ink % 0x1000000 + 0x38000000
end

local PROBLEMS_ON_LIGHT = { mistake = 0xffc62828, doubt = 0xff9a6200, hint = 0xff3f6fb0 } --: is(PROBLEMS_ON_LIGHT, Map(String, Number))
local PROBLEMS_ON_DARK = { mistake = 0xffff8a80, doubt = 0xffe8b84a, hint = 0xff8fbcff } --: is(PROBLEMS_ON_DARK, Map(String, Number))
function M.problems(ink)
	--: is(ink, Number)
	--: returns(Map(String, Number))
	return is_light(ink) and PROBLEMS_ON_DARK or PROBLEMS_ON_LIGHT
end

function M.get_syntax_colors(ink)
	--: is(ink, Number)
	--: returns(Map(String, Number))
	return is_light(ink) and M.dark or M.light
end

return M
