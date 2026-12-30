-- The names of characters and of blocks (https://www.unicode.org/versions/latest/core-spec/chapter-4/#G2082).
--
--   names.new(text) -> { blocks, of }. text: what lua/unicode/from_ucd/character_names.lua writes, without its compression
--   blocks: all of them, in order: { first, last, name }
--   of(code) -> such as "LATIN SMALL LETTER A", or nil: it has none, or this version of Unicode doesn't know it
local M = {}

--: Block = { first_code_point = Number, last_code_point = Number, name = String }
--: Names = { blocks = List(Block), find_name = Function({ Number }, { Optional(String) }) }

-- Characters that are named by their code points, and what is before those (table 4-8 there). From, to.
local BY_CODE = {
	{ 0x3400, 0x4DBF, "CJK UNIFIED IDEOGRAPH-" }, { 0x4E00, 0x9FFF, "CJK UNIFIED IDEOGRAPH-" }, { 0xF900, 0xFAD9, "CJK COMPATIBILITY IDEOGRAPH-" }, { 0x17000, 0x187FF, "TANGUT IDEOGRAPH-" },
	{ 0x18B00, 0x18CFF, "KHITAN SMALL SCRIPT CHARACTER-" }, { 0x18D00, 0x18D1E, "TANGUT IDEOGRAPH-" }, { 0x1B170, 0x1B2FB, "NUSHU CHARACTER-" }, { 0x20000, 0x2A6DF, "CJK UNIFIED IDEOGRAPH-" },
	{ 0x2A700, 0x2EE5D, "CJK UNIFIED IDEOGRAPH-" }, { 0x2F800, 0x2FA1D, "CJK COMPATIBILITY IDEOGRAPH-" }, { 0x30000, 0x33479, "CJK UNIFIED IDEOGRAPH-" },
}
--: is(BY_CODE, List({ Number, Number, String }))
-- The parts of Hangul syllables (section 3.12 there).
local LEADS = { "G", "GG", "N", "D", "DD", "R", "M", "B", "BB", "S", "SS", "", "J", "JJ", "C", "K", "T", "P", "H" } --: is(LEADS, List(String))
local VOWELS = { "A", "AE", "YA", "YAE", "EO", "E", "YEO", "YE", "O", "WA", "WAE", "OE", "YO", "U", "WEO", "WE", "WI", "YU", "EU", "YI", "I" } --: is(VOWELS, List(String))
local TAILS = { "", "G", "GG", "GS", "N", "NJ", "NH", "D", "L", "LG", "LM", "LB", "LS", "LT", "LP", "LH", "M", "B", "BS", "S", "SS", "NG", "J", "C", "K", "T", "P", "H" } --: is(TAILS, List(String))
local FIRST_SYLLABLE, LAST_SYLLABLE = 0xAC00, 0xD7A3

function M.new(text)
	--: is(text, String)
	--: returns(Names)
	local blocks, by_code, before = {}, {}, -1 --: is(blocks, List(Block)); is(by_code, Map(Number, String))
	for line in text:gmatch("[^\n]+") do
		local first, last, name = line:match("^B (%x+) (%x+) (.+)$")
		if first and last and name then
			blocks[#blocks + 1] = { first_code_point = tonumber(first, 16) or 0, last_code_point = tonumber(last, 16) or 0, name = name }
		else
			local far, own = line:match("^(%x*) (.+)$")
			if far and own then
				before = before + (far == "" and 1 or tonumber(far, 16) or 1)
				by_code[before] = own
			end
		end
	end
	return { blocks = blocks, find_name = function(code)
		local own = by_code[code]
		if own then return own end
		if code >= FIRST_SYLLABLE and code <= LAST_SYLLABLE then
			local at = code - FIRST_SYLLABLE
			return "HANGUL SYLLABLE " .. (LEADS[math.floor(at / 588) + 1] or "") .. (VOWELS[math.floor(at % 588 / 28) + 1] or "") .. (TAILS[at % 28 + 1] or "")
		end
		for _, one in ipairs(BY_CODE) do if code >= one[1] and code <= one[2] then return one[3] .. ("%X"):format(code) end end
		return nil
	end }
end

return M
