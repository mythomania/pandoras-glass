-- In which colors programs and other texts with a structure are written, as data, until a person or a look has others: by the names of marks (writing.colorer). What isn't here is in the color of the text, and a
-- name like "function.call" is as "function" if it isn't here itself. All have a contrast of at least 4.5 to white or to 0x1e2126 (WCAG 2.2, 1.4.3).
--
--   code_colors.light, code_colors.dark: on light and on dark ground
--   code_colors.on(ink) -> the one that fits where a text is in this color
--   code_colors.changed(ink) -> the colors behind added and removed text
--   code_colors.emphasis: what is "bold" or "italic", by the same names; only in texts that mean it so, such as Markdown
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

-- Behind what differs from another version: whole lines, and more strongly the words in them.
--: Changed = { added = Number, added_words = Number, removed = Number, removed_words = Number }
local on_light = { added = 0x2600a040, added_words = 0x4000a040, removed = 0x22d03030, removed_words = 0x40d03030 }
local on_dark = { added = 0x2640d070, added_words = 0x4840d070, removed = 0x2cff6060, removed_words = 0x50ff6060 }
--: is(on_light, Changed); is(on_dark, Changed)

local function is_light(ink)
	--: is(ink, Number)
	local red, green, blue = math.floor(ink / 65536) % 256, math.floor(ink / 256) % 256, ink % 256
	return red * 3 + green * 6 + blue > 1280
end
--: is_function(is_light, { Number }, { Boolean })

function M.changed(ink)
	--: is(ink, Number)
	return is_light(ink) and on_dark or on_light
end
--: is_function(M.changed, { Number }, { Changed })

function M.on(ink)
	--: is(ink, Number)
	return is_light(ink) and M.dark or M.light
end
--: is_function(M.on, { Number }, { Map(String, Number) })

return M
