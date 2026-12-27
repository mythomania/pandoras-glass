-- "Show font": which font drew the character under the pointer, and why that one. A tool of a window, as a lens is.
--
--   font_shown({ confirm, name_of }) -> tool. confirm: everything.confirm's, to show the answer. name_of(face) -> the name of its font, with the style
local fonts = require("text.fonts")
local letter_at = require("draw.letter_at")
local shows = require("ui.window")
local utf8 = require("unicode.utf8")

--: Asked = { question = String, about = String, yes = String, no = Optional(String), run = Function({}, {}) }
--: Options = { confirm = Function({ Asked }, {}), say = Function({ String }, {}), name_of = Function({ fonts.Face }, { String }), shown = Function({ String }, { String }) }

-- By the rule that decided.
local RULES = {
	default = "It's the system's default font.",
	only = "It's the only installed font with this character.",
	color = "It has the glyph in the presentation the text asks for: color or monochrome.",
	strong = "The system's font settings (fontconfig) prefer it.",
	language = "It's made for the language of the text.",
	weak = "Of the fonts for the language, the system's font settings (fontconfig) prefer it.",
	rest = "It also covers most of the following characters.",
	style = "Its weight and width are the closest.",
} --: is(RULES, Map(String, String))

local function why(reason)
	--: is(reason, fonts.Reason)
	if reason.by == "none" then return "No installed font has this character." end
	if reason.by == "own" then return ("Chosen by your settings: font %d in your order."):format(reason.n) end
	if reason.by == "program" then return "It's included with this app." end
	local rules = reason.rules
	-- The style only decides between the fonts of a family.
	local rule = #rules > 1 and rules[#rules] == "style" and rules[#rules - 1] or rules[#rules]
	return "Chosen by the system's order. " .. (rule and RULES[rule] or "The characters before it use the same font.")
end
--: is_function(why, { fonts.Reason }, { String })

return function(o)
	--: is(o, Options)
	return { id = "show_font", run = function(inside, at)
		--: is(inside, shows.Inside); is(at, Optional({ x = Number, y = Number }))
		local list = inside.list()
		local found = list and letter_at(list.contents, at and at.x or inside.input.x, at and at.y or inside.input.y)
		if not found then return o.say("No text under the pointer.") end
		local face, reason = found.face, found.fonts:reason(found.cp, found.face, found.language)
		local file = o.shown(face.file) .. (face.index > 0 and "#" .. face.index + 1 or "")
		local name = o.name_of(face)
		local about = ("%s  U+%04X\n%s\n%s"):format(utf8.char(found.cp), found.cp, why(reason), file)
		o.confirm({ question = name, about = about, yes = "Copy", no = "Close", run = function() inside.copy_text("clipboard", name .. "\n" .. about) end })
	end }
end
