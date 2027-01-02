-- Converts letters to and from the mathematical alphanumeric symbols of Unicode, which differ from them only in style.
local M = {}

-- The code points of A, a, Alpha, alpha and 0 in a style, or 0 if the style doesn't have that alphabet.
--: AlphabetStarts = { Number, Number, Number, Number, Number }
local ALPHABETS_BY_STYLE = {
	bold = { 0x1D400, 0x1D41A, 0x1D6A8, 0x1D6C2, 0x1D7CE }, italic = { 0x1D434, 0x1D44E, 0x1D6E2, 0x1D6FC, 0 }, ["bold-italic"] = { 0x1D468, 0x1D482, 0x1D71C, 0x1D736, 0 },
	script = { 0x1D49C, 0x1D4B6, 0, 0, 0 }, ["bold-script"] = { 0x1D4D0, 0x1D4EA, 0, 0, 0 }, fraktur = { 0x1D504, 0x1D51E, 0, 0, 0 }, ["double-struck"] = { 0x1D538, 0x1D552, 0, 0, 0x1D7D8 },
	["bold-fraktur"] = { 0x1D56C, 0x1D586, 0, 0, 0 }, ["sans-serif"] = { 0x1D5A0, 0x1D5BA, 0, 0, 0x1D7E2 }, ["bold-sans-serif"] = { 0x1D5D4, 0x1D5EE, 0x1D756, 0x1D770, 0x1D7EC },
	["sans-serif-italic"] = { 0x1D608, 0x1D622, 0, 0, 0 }, ["sans-serif-bold-italic"] = { 0x1D63C, 0x1D656, 0x1D790, 0x1D7AA, 0 }, monospace = { 0x1D670, 0x1D68A, 0, 0, 0x1D7F6 },
}
--: is(ALPHABETS_BY_STYLE, Map(String, AlphabetStarts))

-- Letters that Unicode had already. The keys are their unassigned code points in the alphabets.
local EXISTING_LETTERS = { [0x1D455] = 0x210E, [0x1D49D] = 0x212C, [0x1D4A0] = 0x2130, [0x1D4A1] = 0x2131, [0x1D4A3] = 0x210B, [0x1D4A4] = 0x2110, [0x1D4A7] = 0x2112, [0x1D4A8] = 0x2133, [0x1D4AD] = 0x211B,
	[0x1D4BA] = 0x212F, [0x1D4BC] = 0x210A, [0x1D4C4] = 0x2134, [0x1D506] = 0x212D, [0x1D50B] = 0x210C, [0x1D50C] = 0x2111, [0x1D515] = 0x211C, [0x1D51D] = 0x2128, [0x1D53A] = 0x2102, [0x1D53F] = 0x210D,
	[0x1D545] = 0x2115, [0x1D547] = 0x2119, [0x1D548] = 0x211A, [0x1D549] = 0x211D, [0x1D551] = 0x2124 }
--: is(EXISTING_LETTERS, Map(Number, Number))

-- Symbols that follow the Greek letters of a style. The values are the distances from its Alpha.
local GREEK_SYMBOL_OFFSETS = { [0x3F4] = 17, [0x2207] = 25, [0x2202] = 51, [0x3F5] = 52, [0x3D1] = 53, [0x3F0] = 54, [0x3D5] = 55, [0x3F1] = 56, [0x3D6] = 57 }
--: is(GREEK_SYMBOL_OFFSETS, Map(Number, Number))

-- Returns the code point itself if the style doesn't have it. style: a value of the mathvariant attribute.
local function get_styled_code_point(code_point, style)
	--: is(code_point, Number); is(style, String)
	--: returns(Number)
	if style == "italic" and code_point == 0x131 then return 0x1D6A4 end
	if style == "italic" and code_point == 0x237 then return 0x1D6A5 end
	local alphabets = ALPHABETS_BY_STYLE[style]
	if not alphabets then return code_point end
	local symbol_offset, alphabet_start, offset = GREEK_SYMBOL_OFFSETS[code_point], 0, 0
	if code_point >= 0x41 and code_point <= 0x5A then alphabet_start, offset = alphabets[1], code_point - 0x41
	elseif code_point >= 0x61 and code_point <= 0x7A then alphabet_start, offset = alphabets[2], code_point - 0x61
	-- 0x3A2 is unassigned.
	elseif code_point >= 0x391 and code_point <= 0x3A9 and code_point ~= 0x3A2 then alphabet_start, offset = alphabets[3], code_point - 0x391
	elseif code_point >= 0x3B1 and code_point <= 0x3C9 then alphabet_start, offset = alphabets[4], code_point - 0x3B1
	elseif code_point >= 0x30 and code_point <= 0x39 then alphabet_start, offset = alphabets[5], code_point - 0x30
	elseif symbol_offset then alphabet_start, offset = alphabets[3], symbol_offset end
	if alphabet_start == 0 then return code_point end
	return EXISTING_LETTERS[alphabet_start + offset] or alphabet_start + offset
end
M.get_styled_code_point = get_styled_code_point

--: PlainLetter = { code_point = Number, style = String }
local plain_letters = {}
--: is(plain_letters, Map(Number, PlainLetter))
for style in pairs(ALPHABETS_BY_STYLE) do
	local function add_letter(code_point)
		--: is(code_point, Number)
		--: returns()
		local styled_code_point = get_styled_code_point(code_point, style)
		if styled_code_point ~= code_point then plain_letters[styled_code_point] = { code_point = code_point, style = style } end
	end
	for code_point = 0x30, 0x7A do add_letter(code_point) end
	for code_point = 0x391, 0x3C9 do add_letter(code_point) end
	for code_point in pairs(GREEK_SYMBOL_OFFSETS) do add_letter(code_point) end
end

-- The inverse of get_styled_code_point, for fonts without these symbols. Returns other code points unchanged and without a style.
function M.get_plain_letter(code_point)
	--: is(code_point, Number)
	--: returns(Number, Optional(String))
	local plain_letter = plain_letters[code_point]
	if plain_letter then return plain_letter.code_point, plain_letter.style end
	return code_point, nil
end

return M
