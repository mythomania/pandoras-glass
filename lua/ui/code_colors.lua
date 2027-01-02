-- The default colors for code and other structured text by the names of the syntax highlighting (writing.syntax_highlighter). Names that
-- aren't listed use the text color, but a name such as "function.call" falls back to "function". All colors have a contrast of at least 4.5
-- to white or to 0x1e2126 (WCAG 2.2, 1.4.3).
--
-- The functions with a text_color return the colors for the background on which such a text is readable.
local M = {}

-- The kinds for style rules of highlighted code (ui.formatted_text_styles), one for each group of token names below and in the same order.
M.SYNTAX_STYLE_KINDS = { "syntax_removed", "syntax_comment", "syntax_keyword", "syntax_string", "syntax_number", "syntax_function", "syntax_type", "syntax_constant", "syntax_property" } --: is(M.SYNTAX_STYLE_KINDS, List(String))

--: NamedColorGroup = { color = Number, token_names = String }
local function create_colors_by_name(colors)
	--: is(colors, List(NamedColorGroup))
	--: returns(Map(String, Number))
	local highlight_colors = {} --: is(highlight_colors, Map(String, Number))
	for _, color in ipairs(colors) do for name in color.token_names:gmatch("%S+") do highlight_colors[name] = color.color end end
	return highlight_colors
end

local SYNTAX_COLOR_GROUPS_ON_LIGHT = {
	{ color = 0xffb3261e, token_names = "diff.minus" },
	{ color = 0xff66707c, token_names = "comment punctuation.special" },
	{ color = 0xff8a2fb0, token_names = "keyword repeat conditional preproc include import exception storageclass storage function.macro" },
	{ color = 0xff1f7a34, token_names = "string character char text.literal markup.raw diff.plus" },
	{ color = 0xffa03a12, token_names = "escape string.escape string.special string.regexp regexp character.special character.escape number float constant.builtin boolean" },
	{ color = 0xff1f5fc4, token_names = "function method tag text.title text.uri markup.heading markup.link.url" },
	{ color = 0xff0d7377, token_names = "type constructor attribute label module namespace" },
	{ color = 0xff8b5a00, token_names = "constant symbol variable.builtin parameter.builtin" },
	{ color = 0xff3f5a86, token_names = "property field variable.member variable.other.member string.special.key text.reference markup.link" },
} --: is(SYNTAX_COLOR_GROUPS_ON_LIGHT, List(NamedColorGroup))
local SYNTAX_COLOR_GROUPS_ON_DARK = {
	{ color = 0xffff9a90, token_names = "diff.minus" },
	{ color = 0xff98a2b0, token_names = "comment punctuation.special" },
	{ color = 0xffd3a0f0, token_names = "keyword repeat conditional preproc include import exception storageclass storage function.macro" },
	{ color = 0xff9fd58a, token_names = "string character char text.literal markup.raw diff.plus" },
	{ color = 0xfff0a888, token_names = "escape string.escape string.special string.regexp regexp character.special character.escape number float constant.builtin boolean" },
	{ color = 0xff8fbcff, token_names = "function method tag text.title text.uri markup.heading markup.link.url" },
	{ color = 0xff74d3cf, token_names = "type constructor attribute label module namespace" },
	{ color = 0xffe8c57a, token_names = "constant symbol variable.builtin parameter.builtin" },
	{ color = 0xffb4c6e4, token_names = "property field variable.member variable.other.member string.special.key text.reference markup.link" },
} --: is(SYNTAX_COLOR_GROUPS_ON_DARK, List(NamedColorGroup))
local SYNTAX_COLORS_ON_LIGHT, SYNTAX_COLORS_ON_DARK = create_colors_by_name(SYNTAX_COLOR_GROUPS_ON_LIGHT), create_colors_by_name(SYNTAX_COLOR_GROUPS_ON_DARK)

--: SyntaxStyleDefault = { syntax_style_kind = String, color_on_light_background = Number, color_on_dark_background = Number }
M.SYNTAX_STYLE_DEFAULTS = {} --: is(M.SYNTAX_STYLE_DEFAULTS, List(SyntaxStyleDefault))
local SYNTAX_STYLE_KINDS_BY_TOKEN_NAME = {} --: is(SYNTAX_STYLE_KINDS_BY_TOKEN_NAME, Map(String, String))
for i, syntax_style_kind in ipairs(M.SYNTAX_STYLE_KINDS) do
	local group_on_light, group_on_dark = SYNTAX_COLOR_GROUPS_ON_LIGHT[i], SYNTAX_COLOR_GROUPS_ON_DARK[i]
	if group_on_light and group_on_dark then
		M.SYNTAX_STYLE_DEFAULTS[#M.SYNTAX_STYLE_DEFAULTS + 1] = { syntax_style_kind = syntax_style_kind, color_on_light_background = group_on_light.color, color_on_dark_background = group_on_dark.color }
		for token_name in group_on_light.token_names:gmatch("%S+") do SYNTAX_STYLE_KINDS_BY_TOKEN_NAME[token_name] = syntax_style_kind end
	end
end

-- Returns nil for tokens that have the color of the text.
function M.get_syntax_style_kind(token_name)
	--: is(token_name, String)
	--: returns(Optional(String))
	local name = token_name --: is(name, Optional(String))
	while name do
		local syntax_style_kind = SYNTAX_STYLE_KINDS_BY_TOKEN_NAME[name]
		if syntax_style_kind then return syntax_style_kind end
		name = name:match("^(.*)%.")
	end
	return nil
end

M.EMPHASIS_BY_NAME = { ["text.strong"] = "bold", ["markup.bold"] = "bold", ["markup.strong"] = "bold", ["text.title"] = "bold", ["markup.heading"] = "bold", ["text.emphasis"] = "italic", ["markup.italic"] = "italic" }
--: is(M.EMPHASIS_BY_NAME, Map(String, String))

-- The backgrounds of changed lines, and the stronger ones of the changed words inside.
--: DiffBackgroundColors = { added = Number, added_words = Number, removed = Number, removed_words = Number }
local DIFF_COLORS_ON_LIGHT = { added = 0x2600a040, added_words = 0x4000a040, removed = 0x22d03030, removed_words = 0x40d03030 }
local DIFF_COLORS_ON_DARK = { added = 0x2640d070, added_words = 0x4840d070, removed = 0x2cff6060, removed_words = 0x50ff6060 }
--: is(DIFF_COLORS_ON_LIGHT, DiffBackgroundColors); is(DIFF_COLORS_ON_DARK, DiffBackgroundColors)

-- ui.formatted_text_styles contains the same formula as CSS.
local function is_light_color(color)
	--: is(color, Number)
	--: returns(Boolean)
	local red, green, blue = math.floor(color / 65536) % 256, math.floor(color / 256) % 256, color % 256
	return red * 3 + green * 6 + blue > 1280
end
M.is_light_color = is_light_color

-- Returns the backgrounds of added and removed text.
function M.get_diff_background_colors(text_color)
	--: is(text_color, Number)
	--: returns(DiffBackgroundColors)
	return is_light_color(text_color) and DIFF_COLORS_ON_DARK or DIFF_COLORS_ON_LIGHT
end

--: ChangeMarkColors = { added = Number, changed = Number, removed = Number }
local MARKS_ON_LIGHT = { added = 0xff1f8a3c, changed = 0xff1f5fc4, removed = 0xffc62828 } --: is(MARKS_ON_LIGHT, ChangeMarkColors)
local MARKS_ON_DARK = { added = 0xff6fcf7f, changed = 0xff6fa8ff, removed = 0xffff8a80 } --: is(MARKS_ON_DARK, ChangeMarkColors)
-- Returns the colors of the marks beside added and changed lines, and where lines were removed.
function M.get_change_mark_colors(text_color)
	--: is(text_color, Number)
	--: returns(ChangeMarkColors)
	return is_light_color(text_color) and MARKS_ON_DARK or MARKS_ON_LIGHT
end

-- The background of search results.
function M.get_search_match_background_color(text_color)
	--: is(text_color, Number)
	--: returns(Number)
	return is_light_color(text_color) and 0x80a06a00 or 0x90ffcf4d
end

-- Returns the fill color and the line color of a token (text.editor): the text color, mostly transparent. The fill is drawn twice below the
-- name of the token.
function M.get_token_colors(text_color)
	--: is(text_color, Number)
	--: returns(Number, Number)
	return text_color % 0x1000000 + 0x1c000000, text_color % 0x1000000 + 0x48000000
end

-- The background of other occurrences of the selected text, also used for lines and symbols that aren't text: the text color, almost
-- transparent.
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
-- Returns the colors that mark problems, by the kind of the problem (writing.language_assistant).
function M.get_problem_colors(text_color)
	--: is(text_color, Number)
	--: returns(Map(String, Number))
	return is_light_color(text_color) and PROBLEMS_ON_DARK or PROBLEMS_ON_LIGHT
end

function M.get_syntax_colors(text_color)
	--: is(text_color, Number)
	--: returns(Map(String, Number))
	return is_light_color(text_color) and SYNTAX_COLORS_ON_DARK or SYNTAX_COLORS_ON_LIGHT
end

return M
