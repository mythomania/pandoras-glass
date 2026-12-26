-- Unicode's mathematical alphanumerics: letters of a formula that differ only in how they are written.
--
--   letters.styled(cp, style) -> the code point of a letter or digit in this style, or itself if there is none. style: a value of MathML's mathvariant
--   letters.plain(cp) -> the letter that it is, and the style; cp itself and nil for any other. For fonts without these letters
local M = {}

-- For each style: where A, a, Alpha, alpha and 0 begin; 0 if there are none.
--: Places = { Number, Number, Number, Number, Number }
local STYLES = {
	bold = { 0x1D400, 0x1D41A, 0x1D6A8, 0x1D6C2, 0x1D7CE }, italic = { 0x1D434, 0x1D44E, 0x1D6E2, 0x1D6FC, 0 }, ["bold-italic"] = { 0x1D468, 0x1D482, 0x1D71C, 0x1D736, 0 },
	script = { 0x1D49C, 0x1D4B6, 0, 0, 0 }, ["bold-script"] = { 0x1D4D0, 0x1D4EA, 0, 0, 0 }, fraktur = { 0x1D504, 0x1D51E, 0, 0, 0 }, ["double-struck"] = { 0x1D538, 0x1D552, 0, 0, 0x1D7D8 },
	["bold-fraktur"] = { 0x1D56C, 0x1D586, 0, 0, 0 }, ["sans-serif"] = { 0x1D5A0, 0x1D5BA, 0, 0, 0x1D7E2 }, ["bold-sans-serif"] = { 0x1D5D4, 0x1D5EE, 0x1D756, 0x1D770, 0x1D7EC },
	["sans-serif-italic"] = { 0x1D608, 0x1D622, 0, 0, 0 }, ["sans-serif-bold-italic"] = { 0x1D63C, 0x1D656, 0x1D790, 0x1D7AA, 0 }, monospace = { 0x1D670, 0x1D68A, 0, 0, 0x1D7F6 },
}
--: is(STYLES, Map(String, Places))

-- Letters that Unicode had before, so that their places in the blocks above are empty.
local ELSEWHERE = { [0x1D455] = 0x210E, [0x1D49D] = 0x212C, [0x1D4A0] = 0x2130, [0x1D4A1] = 0x2131, [0x1D4A3] = 0x210B, [0x1D4A4] = 0x2110, [0x1D4A7] = 0x2112, [0x1D4A8] = 0x2133, [0x1D4AD] = 0x211B,
	[0x1D4BA] = 0x212F, [0x1D4BC] = 0x210A, [0x1D4C4] = 0x2134, [0x1D506] = 0x212D, [0x1D50B] = 0x210C, [0x1D50C] = 0x2111, [0x1D515] = 0x211C, [0x1D51D] = 0x2128, [0x1D53A] = 0x2102, [0x1D53F] = 0x210D,
	[0x1D545] = 0x2115, [0x1D547] = 0x2119, [0x1D548] = 0x211A, [0x1D549] = 0x211D, [0x1D551] = 0x2124 }
--: is(ELSEWHERE, Map(Number, Number))

-- Signs that come after the Greek letters of a style, by how far from its Alpha they are.
local SIGNS = { [0x3F4] = 17, [0x2207] = 25, [0x2202] = 51, [0x3F5] = 52, [0x3D1] = 53, [0x3F0] = 54, [0x3D5] = 55, [0x3F1] = 56, [0x3D6] = 57 }
--: is(SIGNS, Map(Number, Number))

local function styled(cp, style)
	--: is(cp, Number); is(style, String)
	if style == "italic" and cp == 0x131 then return 0x1D6A4 end
	if style == "italic" and cp == 0x237 then return 0x1D6A5 end
	local places = STYLES[style]
	if not places then return cp end
	local sign, from, by = SIGNS[cp], 0, 0
	if cp >= 0x41 and cp <= 0x5A then from, by = places[1], cp - 0x41
	elseif cp >= 0x61 and cp <= 0x7A then from, by = places[2], cp - 0x61
	-- 0x3A2 is no letter.
	elseif cp >= 0x391 and cp <= 0x3A9 and cp ~= 0x3A2 then from, by = places[3], cp - 0x391
	elseif cp >= 0x3B1 and cp <= 0x3C9 then from, by = places[4], cp - 0x3B1
	elseif cp >= 0x30 and cp <= 0x39 then from, by = places[5], cp - 0x30
	elseif sign then from, by = places[3], sign end
	if from == 0 then return cp end
	return ELSEWHERE[from + by] or from + by
end
--: is_function(styled, { Number, String }, { Number })
M.styled = styled

--: Plain = { cp = Number, style = String }
local back = {}
--: is(back, Map(Number, Plain))
for style in pairs(STYLES) do
	local function add(cp)
		--: is(cp, Number)
		local to = styled(cp, style)
		if to ~= cp then back[to] = { cp = cp, style = style } end
	end
	for cp = 0x30, 0x7A do add(cp) end
	for cp = 0x391, 0x3C9 do add(cp) end
	for cp in pairs(SIGNS) do add(cp) end
end

function M.plain(cp)
	--: is(cp, Number)
	local one = back[cp]
	if one then return one.cp, one.style end
	return cp, nil
end
--: is_function(M.plain, { Number }, { Number, Optional(String) })

return M
