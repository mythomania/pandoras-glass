-- The default colors for code and other structured text, as data, keyed by the names of marks (writing.syntax_highlighter). Names that aren't listed use the text's color, except that
-- a name like "function.call" falls back to "function". All have a contrast of at least 4.5 to white or to 0x1e2126 (WCAG 2.2, 1.4.3).
--
--   code_colors.light, code_colors.dark: for light and dark backgrounds
--   code_colors.on(ink) -> the set that fits text of this color
--   code_colors.changed(ink) -> the colors behind added and removed text
--   code_colors.marks(ink) -> the colors of the marks beside added and changed lines, and where some were removed
--   code_colors.problems(ink) -> the colors that mark problems, by their kind (writing.language_assistant)
--   code_colors.emphasis: which names are "bold" or "italic"; only for texts where these are markup, such as Markdown
local M = {}

--: NamedColorGroup = { color = Number, token_names = String }
local function create_colors_by_name(colors)
	--: is(colors, List(NamedColorGroup))
	--: returns(Map(String, Number))
	local out = {} --: is(out, Map(String, Number))
	for _, color in ipairs(colors) do for name in color.token_names:gmatch("%S+") do out[name] = color.color end end
	return out
end

M.SYNTAX_COLORS_ON_LIGHT = create_colors_by_name({
	{ color = 0xffb3261e, token_names = "diff.minus" },
	{ color = 0xff66707c, token_names = "comment punctuation.special" },
	{ color = 0xff8a2fb0, token_names = "keyword repeat conditional preproc include import exception storageclass storage function.macro" },
	{ color = 0xff1f7a34, token_names = "string character char text.literal markup.raw diff.plus" },
	{ color = 0xffa03a12, token_names = "escape string.escape string.special string.regexp regexp character.special character.escape number float constant.builtin boolean" },
	{ color = 0xff1f5fc4, token_names = "function method tag text.title text.uri markup.heading markup.link.url" },
	{ color = 0xff0d7377, token_names = "type constructor attribute label module namespace" },
	{ color = 0xff8b5a00, token_names = "constant symbol variable.builtin parameter.builtin" },
	{ color = 0xff3f5a86, token_names = "property field variable.member variable.other.member string.special.key text.reference markup.link" },
})
M.SYNTAX_COLORS_ON_DARK = create_colors_by_name({
	{ color = 0xffff9a90, token_names = "diff.minus" },
	{ color = 0xff98a2b0, token_names = "comment punctuation.special" },
	{ color = 0xffd3a0f0, token_names = "keyword repeat conditional preproc include import exception storageclass storage function.macro" },
	{ color = 0xff9fd58a, token_names = "string character char text.literal markup.raw diff.plus" },
	{ color = 0xfff0a888, token_names = "escape string.escape string.special string.regexp regexp character.special character.escape number float constant.builtin boolean" },
	{ color = 0xff8fbcff, token_names = "function method tag text.title text.uri markup.heading markup.link.url" },
	{ color = 0xff74d3cf, token_names = "type constructor attribute label module namespace" },
	{ color = 0xffe8c57a, token_names = "constant symbol variable.builtin parameter.builtin" },
	{ color = 0xffb4c6e4, token_names = "property field variable.member variable.other.member string.special.key text.reference markup.link" },
})

M.EMPHASIS_BY_NAME = { ["text.strong"] = "bold", ["markup.bold"] = "bold", ["markup.strong"] = "bold", ["text.title"] = "bold", ["markup.heading"] = "bold", ["text.emphasis"] = "italic", ["markup.italic"] = "italic" }
--: is(M.EMPHASIS_BY_NAME, Map(String, String))

-- Behind what differs from another version: whole lines, and more strongly the words in them.
--: DiffBackgroundColors = { added = Number, added_words = Number, removed = Number, removed_words = Number }
local DIFF_COLORS_ON_LIGHT = { added = 0x2600a040, added_words = 0x4000a040, removed = 0x22d03030, removed_words = 0x40d03030 }
local DIFF_COLORS_ON_DARK = { added = 0x2640d070, added_words = 0x4840d070, removed = 0x2cff6060, removed_words = 0x50ff6060 }
--: is(DIFF_COLORS_ON_LIGHT, DiffBackgroundColors); is(DIFF_COLORS_ON_DARK, DiffBackgroundColors)

local function is_light_color(color)
	--: is(color, Number)
	--: returns(Boolean)
	local red, green, blue = math.floor(color / 65536) % 256, math.floor(color / 256) % 256, color % 256
	return red * 3 + green * 6 + blue > 1280
end

function M.get_diff_background_colors(text_color)
	--: is(text_color, Number)
	--: returns(DiffBackgroundColors)
	return is_light_color(text_color) and DIFF_COLORS_ON_DARK or DIFF_COLORS_ON_LIGHT
end

--: ChangeMarkColors = { added = Number, changed = Number, removed = Number }
local MARKS_ON_LIGHT = { added = 0xff1f8a3c, changed = 0xff1f5fc4, removed = 0xffc62828 } --: is(MARKS_ON_LIGHT, ChangeMarkColors)
local MARKS_ON_DARK = { added = 0xff6fcf7f, changed = 0xff6fa8ff, removed = 0xffff8a80 } --: is(MARKS_ON_DARK, ChangeMarkColors)
function M.get_change_mark_colors(text_color)
	--: is(text_color, Number)
	--: returns(ChangeMarkColors)
	return is_light_color(text_color) and MARKS_ON_DARK or MARKS_ON_LIGHT
end

-- Behind what a search has found.
function M.get_search_match_background_color(text_color)
	--: is(text_color, Number)
	--: returns(Number)
	return is_light_color(text_color) and 0x80a06a00 or 0x90ffcf4d
end

-- The plate of a token (text.editor's): what fills it, which is laid twice under its name, and its line. The ink, mostly transparent.
function M.get_token_colors(text_color)
	--: is(text_color, Number)
	--: returns(Number, Number)
	return text_color % 0x1000000 + 0x1c000000, text_color % 0x1000000 + 0x48000000
end

-- Behind other places with the selected text, and for lines and signs that aren't text: the ink, nearly transparent.
function M.get_selection_match_background_color(text_color)
	--: is(text_color, Number)
	--: returns(Number)
	return text_color % 0x1000000 + 0x28000000
end
function M.get_faint_color(text_color)
	--: is(text_color, Number)
	--: returns(Number)
	return text_color % 0x1000000 + 0x38000000
end

local PROBLEMS_ON_LIGHT = { mistake = 0xffc62828, doubt = 0xff9a6200, hint = 0xff3f6fb0 } --: is(PROBLEMS_ON_LIGHT, Map(String, Number))
local PROBLEMS_ON_DARK = { mistake = 0xffff8a80, doubt = 0xffe8b84a, hint = 0xff8fbcff } --: is(PROBLEMS_ON_DARK, Map(String, Number))
function M.get_problem_colors(text_color)
	--: is(text_color, Number)
	--: returns(Map(String, Number))
	return is_light_color(text_color) and PROBLEMS_ON_DARK or PROBLEMS_ON_LIGHT
end

function M.get_syntax_colors(text_color)
	--: is(text_color, Number)
	--: returns(Map(String, Number))
	return is_light_color(text_color) and M.SYNTAX_COLORS_ON_DARK or M.SYNTAX_COLORS_ON_LIGHT
end

return M
