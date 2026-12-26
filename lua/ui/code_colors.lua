-- The default colors for code and other structured text, as data, keyed by the names of marks (writing.colorer). Names that aren't listed use the text's color, except that
-- a name like "function.call" falls back to "function". All have a contrast of at least 4.5 to white or to 0x1e2126 (WCAG 2.2, 1.4.3).
--
--   code_colors.light, code_colors.dark: for light and dark backgrounds
--   code_colors.on(ink) -> the set that fits text of this color
--   code_colors.emphasis: which names are "bold" or "italic"; only for texts where these are markup, such as Markdown
local M = {}

--: Group = { color = Number, names = String }
local function named(colors)
	--: is(colors, List(Group))
	local out = {} --: is(out, Map(String, Number))
	for _, one in ipairs(colors) do for name in one.names:gmatch("%S+") do out[name] = one.color end end
	return out
end
--: is_function(named, { List(Group) }, { Map(String, Number) })

M.light = named({
	{ color = 0xffb3261e, names = "diff.minus" },
	{ color = 0xff66707c, names = "comment punctuation.special" },
	{ color = 0xff8a2fb0, names = "keyword repeat conditional preproc include import exception storageclass storage function.macro" },
	{ color = 0xff1f7a34, names = "string character char text.literal markup.raw diff.plus" },
	{ color = 0xffa03a12, names = "escape string.escape string.special string.regexp regexp character.special character.escape number float constant.builtin boolean" },
	{ color = 0xff1f5fc4, names = "function method tag text.title text.uri markup.heading markup.link.url" },
	{ color = 0xff0d7377, names = "type constructor attribute label module namespace" },
	{ color = 0xff8b5a00, names = "constant symbol variable.builtin parameter.builtin" },
	{ color = 0xff3f5a86, names = "property field variable.member variable.other.member string.special.key text.reference markup.link" },
})
M.dark = named({
	{ color = 0xffff9a90, names = "diff.minus" },
	{ color = 0xff98a2b0, names = "comment punctuation.special" },
	{ color = 0xffd3a0f0, names = "keyword repeat conditional preproc include import exception storageclass storage function.macro" },
	{ color = 0xff9fd58a, names = "string character char text.literal markup.raw diff.plus" },
	{ color = 0xfff0a888, names = "escape string.escape string.special string.regexp regexp character.special character.escape number float constant.builtin boolean" },
	{ color = 0xff8fbcff, names = "function method tag text.title text.uri markup.heading markup.link.url" },
	{ color = 0xff74d3cf, names = "type constructor attribute label module namespace" },
	{ color = 0xffe8c57a, names = "constant symbol variable.builtin parameter.builtin" },
	{ color = 0xffb4c6e4, names = "property field variable.member variable.other.member string.special.key text.reference markup.link" },
})

M.emphasis = { ["text.strong"] = "bold", ["markup.bold"] = "bold", ["markup.strong"] = "bold", ["text.title"] = "bold", ["markup.heading"] = "bold", ["text.emphasis"] = "italic", ["markup.italic"] = "italic" }
--: is(M.emphasis, Map(String, String))

function M.on(ink)
	--: is(ink, Number)
	local red, green, blue = math.floor(ink / 65536) % 256, math.floor(ink / 256) % 256, ink % 256
	return red * 3 + green * 6 + blue > 1280 and M.dark or M.light
end
--: is_function(M.on, { Number }, { Map(String, Number) })

return M
