-- What the features of OpenType are called for people, and which of them can be chosen (https://learn.microsoft.com/typography/opentype/spec/featurelist).
--
--   features.shown(all) -> those that can be switched: tag, label, is_usual: whether text has it unless somebody turns it off. all: of a face, as font.reading has them
local readings = require("font.reading")

local M = {}

--: Shown = { tag = String, label = String, is_usual = Boolean }

-- Without these, text in some scripts is written wrongly, or they're only for vertical text or chosen by the layout itself.
local NEEDED = "ccmp locl mark mkmk rlig rclt rvrn curs init medi fina isol med2 fin2 fin3 abvf abvm abvs blwf blwm blws pref pres pstf psts half haln akhn rphf rkrf vatu cjct nukt cfar dist ljmo vjmo tjmo stch ltra ltrm rtla rtlm size aalt vert vrt2 vkrn vpal vhal valt vkna vrtr vchw"
local needed = {} --: is(needed, Set(String))
for tag in NEEDED:gmatch("%S+") do needed[tag] = true end

local USUAL = { calt = true, clig = true, kern = true, liga = true } --: is(USUAL, Set(String))
local LABELS = {
	c2pc = "Petite capitals from capitals", c2sc = "Small capitals from capitals", calt = "Contextual alternates", case = "Case-sensitive forms", clig = "Contextual ligatures", cpct = "Centered CJK punctuation",
	cpsp = "Capital spacing", cswh = "Contextual swash", dlig = "Discretionary ligatures", dnom = "Denominators", expt = "Expert forms", falt = "Final glyph on line alternates", frac = "Fractions", fwid = "Full widths",
	halt = "Alternate half widths", hist = "Historical forms", hkna = "Horizontal kana alternates", hlig = "Historical ligatures", hngl = "Hangul", hojo = "Hojo kanji forms", hwid = "Half widths", ital = "Italics",
	jalt = "Justification alternates", jp04 = "JIS2004 forms", jp78 = "JIS78 forms", jp83 = "JIS83 forms", jp90 = "JIS90 forms", kern = "Kerning", lfbd = "Left bounds", liga = "Standard ligatures", lnum = "Lining figures",
	mgrk = "Mathematical Greek", nalt = "Alternate annotation forms", nlck = "NLC kanji forms", numr = "Numerators", onum = "Oldstyle figures", opbd = "Optical bounds", ordn = "Ordinals", ornm = "Ornaments",
	palt = "Proportional alternate widths", pcap = "Petite capitals", pkna = "Proportional kana", pnum = "Proportional figures", pwid = "Proportional widths", qwid = "Quarter widths", rand = "Randomize", rtbd = "Right bounds",
	ruby = "Ruby notation forms", salt = "Stylistic alternates", sinf = "Scientific inferiors", smcp = "Small capitals", smpl = "Simplified forms", ssty = "Math script style alternates", subs = "Subscript", sups = "Superscript",
	swsh = "Swash", titl = "Titling", tnam = "Traditional name forms", tnum = "Tabular figures", trad = "Traditional forms", twid = "Third widths", unic = "Unicase", zero = "Slashed zero",
}
--: is(LABELS, Map(String, String))

function M.shown(all)
	--: is(all, List(readings.Feature))
	local out = {} --: is(out, List(Shown))
	for _, one in ipairs(all) do
		if not needed[one.tag] then
			local set, variant = one.tag:match("^ss(%d%d)$"), one.tag:match("^cv(%d%d)$")
			local label = one.name ~= "" and one.name or LABELS[one.tag] or set and ("Stylistic set %d"):format(tonumber(set) or 0) or variant and ("Character variant %d"):format(tonumber(variant) or 0) or one.tag
			out[#out + 1] = { tag = one.tag, label = label, is_usual = USUAL[one.tag] == true }
		end
	end
	return out
end
--: is_function(M.shown, { List(readings.Feature) }, { List(Shown) })

return M
