-- The names of characters and of Unicode blocks (https://www.unicode.org/versions/latest/core-spec/chapter-4/#G2082).
local M = {}

--: UnicodeBlock = { first_code_point = Number, last_code_point = Number, block_name = String }
-- blocks: In the order of their code points.
-- find_character_name(code_point): Returns a name such as "LATIN SMALL LETTER A", or nil if the character has none in this version of
-- Unicode.
--: CharacterNames = { blocks = List(UnicodeBlock), find_character_name = Function({ Number }, { Optional(String) }) }

-- Ranges of characters whose names are a prefix and their code point (table 4-8 there): first code point, last code point, prefix.
local NAMED_BY_CODE_POINT = {
	{ 0x3400, 0x4DBF, "CJK UNIFIED IDEOGRAPH-" }, { 0x4E00, 0x9FFF, "CJK UNIFIED IDEOGRAPH-" }, { 0xF900, 0xFAD9, "CJK COMPATIBILITY IDEOGRAPH-" }, { 0x17000, 0x187FF, "TANGUT IDEOGRAPH-" },
	{ 0x18B00, 0x18CFF, "KHITAN SMALL SCRIPT CHARACTER-" }, { 0x18D00, 0x18D1E, "TANGUT IDEOGRAPH-" }, { 0x1B170, 0x1B2FB, "NUSHU CHARACTER-" }, { 0x20000, 0x2A6DF, "CJK UNIFIED IDEOGRAPH-" },
	{ 0x2A700, 0x2EE5D, "CJK UNIFIED IDEOGRAPH-" }, { 0x2F800, 0x2FA1D, "CJK COMPATIBILITY IDEOGRAPH-" }, { 0x30000, 0x33479, "CJK UNIFIED IDEOGRAPH-" },
}
--: is(NAMED_BY_CODE_POINT, List({ Number, Number, String }))
-- The short names of the parts of Hangul syllables (section 3.12 there).
local LEADING_CONSONANTS = { "G", "GG", "N", "D", "DD", "R", "M", "B", "BB", "S", "SS", "", "J", "JJ", "C", "K", "T", "P", "H" }
local VOWELS = { "A", "AE", "YA", "YAE", "EO", "E", "YEO", "YE", "O", "WA", "WAE", "OE", "YO", "U", "WEO", "WE", "WI", "YU", "EU", "YI", "I" }
local TRAILING_CONSONANTS = { "", "G", "GG", "GS", "N", "NJ", "NH", "D", "L", "LG", "LM", "LB", "LS", "LT", "LP", "LH", "M", "B", "BS", "S", "SS", "NG", "J", "C", "K", "T", "P", "H" }
--: is(LEADING_CONSONANTS, List(String)); is(VOWELS, List(String)); is(TRAILING_CONSONANTS, List(String))
local FIRST_HANGUL_SYLLABLE, LAST_HANGUL_SYLLABLE = 0xAC00, 0xD7A3
-- The number of syllables with the same leading consonant, and with the same leading consonant and vowel.
local SYLLABLES_PER_LEADING_CONSONANT, SYLLABLES_PER_VOWEL = 588, 28

-- Reads the decompressed content of data/unicode/names.txt.gz. lua/unicode/from_ucd/character_names.lua describes the format.
function M.parse_character_names(text)
	--: is(text, String)
	--: returns(CharacterNames)
	local blocks, name_by_code_point, code_point = {}, {}, -1 --: is(blocks, List(UnicodeBlock)); is(name_by_code_point, Map(Number, String))
	for line in text:gmatch("[^\n]+") do
		local first_hex, last_hex, block_name = line:match("^B (%x+) (%x+) (.+)$")
		if first_hex and last_hex and block_name then
			blocks[#blocks + 1] = { first_code_point = tonumber(first_hex, 16) or 0, last_code_point = tonumber(last_hex, 16) or 0, block_name = block_name }
		else
			local distance_hex, character_name = line:match("^(%x*) (.+)$")
			if distance_hex and character_name then
				code_point = code_point + (distance_hex == "" and 1 or tonumber(distance_hex, 16) or 1)
				name_by_code_point[code_point] = character_name
			end
		end
	end
	return { blocks = blocks, find_character_name = function(requested_code_point)
		local character_name = name_by_code_point[requested_code_point]
		if character_name then return character_name end
		if requested_code_point >= FIRST_HANGUL_SYLLABLE and requested_code_point <= LAST_HANGUL_SYLLABLE then
			local syllable = requested_code_point - FIRST_HANGUL_SYLLABLE
			return "HANGUL SYLLABLE " .. (LEADING_CONSONANTS[math.floor(syllable / SYLLABLES_PER_LEADING_CONSONANT) + 1] or "")
				.. (VOWELS[math.floor(syllable % SYLLABLES_PER_LEADING_CONSONANT / SYLLABLES_PER_VOWEL) + 1] or "")
				.. (TRAILING_CONSONANTS[syllable % SYLLABLES_PER_VOWEL + 1] or "")
		end
		for _, range in ipairs(NAMED_BY_CODE_POINT) do
			if requested_code_point >= range[1] and requested_code_point <= range[2] then return range[3] .. ("%X"):format(requested_code_point) end
		end
		return nil
	end }
end

return M
