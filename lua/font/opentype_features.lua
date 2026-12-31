-- The names of OpenType features, and which of them a user can turn on or off:
-- https://learn.microsoft.com/typography/opentype/spec/featurelist
local faces = require("font.font_face")

local M = {}

-- is_on_by_default: Whether text uses the feature unless the user turns it off.
--: SelectableFeature = { selectable_feature_tag = String, feature_label = String, is_on_by_default = Boolean }

-- Features that can't be turned off, because text in some scripts would be wrong without them, because they only apply to vertical text, or
-- because the layout selects them itself.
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

function M.list_selectable_features(all)
	--: is(all, List(faces.FontFeature))
	--: returns(List(SelectableFeature))
	local out = {} --: is(out, List(SelectableFeature))
	for _, one in ipairs(all) do
		if not needed[one.feature_tag] then
			local set, variant = one.feature_tag:match("^ss0?(%d+)$"), one.feature_tag:match("^cv0?(%d+)$")
			local label = one.feature_name ~= "" and one.feature_name or LABELS[one.feature_tag] or set and "Stylistic set " .. set or variant and "Character variant " .. variant or one.feature_tag
			out[#out + 1] = { selectable_feature_tag = one.feature_tag, feature_label = label, is_on_by_default = USUAL[one.feature_tag] == true }
		end
	end
	return out
end

return M
