-- Converts a text to a form for searching, in which texts that a user considers the same when searching are equal.
local data = require("unicode.search_folding_data")

local M = {}

local byte, char = string.byte, string.char

local VOICED_SOUND_MARK = "\227\130\153"
-- Code points of Hangul (Unicode, section 3.12).
local FIRST_SYLLABLE, LAST_SYLLABLE, FIRST_LEADING_CONSONANT, FIRST_VOWEL, BEFORE_TRAILING_CONSONANTS = 0xAC00, 0xD7A3, 0x1100, 0x1161, 0x11A7
local VOWEL_COUNT, TRAILING_CONSONANT_COUNT = 21, 28
local HIRAGANA_U = 0x3046
local HIRAGANA_VU = "\227\130\148"

local loaded_foldings = nil
--: is(loaded_foldings, Optional(Map(String, String)))

-- Reads the table when a text that isn't ASCII is folded for the first time.
local function get_foldings()
	--: returns(Map(String, String))
	local foldings = loaded_foldings
	if foldings then return foldings end
	local new_foldings = {}
	--: is(new_foldings, Map(String, String))
	for _, line in ipairs(data) do
		for character, folded_text in line:gmatch("([\194-\244][\128-\191]+)([^\t]*)\t") do new_foldings[character] = folded_text end
	end
	loaded_foldings = new_foldings
	return new_foldings
end

-- For characters of three bytes in UTF-8.
local function code_point_from_utf8(character)
	--: is(character, String)
	--: returns(Number)
	local a, b, c = byte(character, 1, 3)
	return ((a or 0) - 224) * 4096 + ((b or 0) - 128) * 64 + (c or 0) - 128
end

local function utf8_from_code_point(code_point)
	--: is(code_point, Number)
	--: returns(String)
	return char(224 + math.floor(code_point / 4096), 128 + math.floor(code_point / 64) % 64, 128 + code_point % 64)
end

-- Composes a kana and a combining voiced or semi-voiced sound mark, such as は and the mark to ば. The voiced kana is the next code point,
-- the semi-voiced one the code point after that.
local function compose_kana(kana, mark)
	--: is(kana, String)
	--: is(mark, String)
	--: returns(String)
	local code_point, distance = code_point_from_utf8(kana), mark == VOICED_SOUND_MARK and 1 or 2
	-- The only kana whose voiced form is elsewhere.
	if code_point == HIRAGANA_U and distance == 1 then return HIRAGANA_VU end
	-- は to ほ, which have both forms.
	local is_h_kana = code_point >= 0x306F and code_point <= 0x307B and (code_point - 0x306F) % 3 == 0
	local has_voiced_form = code_point >= 0x304B and code_point <= 0x3061 and code_point % 2 == 1 or code_point >= 0x3064 and code_point <= 0x3068 and code_point % 2 == 0 or code_point == 0x309D
	if is_h_kana or distance == 1 and has_voiced_form then return utf8_from_code_point(code_point + distance) end
	return kana .. mark
end

-- Composes Hangul syllables from conjoining jamo, which the file names of macOS consist of (Unicode, section 3.12).
local function compose_hangul(text)
	--: is(text, String)
	--: returns(String)
	text = text:gsub("(\225\132[\128-\146])(\225\133[\161-\181])", function(leading_consonant, vowel)
		return utf8_from_code_point(FIRST_SYLLABLE + ((code_point_from_utf8(leading_consonant) - FIRST_LEADING_CONSONANT) * VOWEL_COUNT + code_point_from_utf8(vowel) - FIRST_VOWEL) * TRAILING_CONSONANT_COUNT)
	end)
	return (text:gsub("([\234-\237][\128-\191][\128-\191])(\225[\134\135][\128-\191])", function(syllable, trailing_consonant)
		local code_point, trailing_index = code_point_from_utf8(syllable), code_point_from_utf8(trailing_consonant) - BEFORE_TRAILING_CONSONANTS
		if code_point < FIRST_SYLLABLE or code_point > LAST_SYLLABLE or (code_point - FIRST_SYLLABLE) % TRAILING_CONSONANT_COUNT ~= 0 or trailing_index < 1 or trailing_index > 27 then return syllable .. trailing_consonant end
		return utf8_from_code_point(code_point + trailing_index)
	end))
end

-- Returns the text for searching. Folding the result again doesn't change it. text: Must be valid UTF-8. The result differs in this:
--   Letters are lowercase, also beyond ASCII. ß is ss.
--   Accents are removed: é is e, ё is е, ø is o. й stays, and so do the marks of scripts in which they are letters, such as those of
--     Devanagari. The points of Hebrew and Arabic are removed.
--   Katakana are Hiragana: リンゴ is りんご. か and が stay different, and so do っ and つ.
--   Fullwidth, halfwidth and other compatibility characters are ordinary ones: ＡＢＣ is abc, ｶﾞ is が, ① is 1.
--   Consecutive spaces and line breaks are one space. Zero bytes are removed.
-- Indexes store the result. After a change of it, increase VERSION in search/index_file.lua and in object_store/store_database.lua, so
-- that every index is built again.
function M.fold_for_search(text)
	--: is(text, String)
	--: returns(String)
	if text:find("[\128-\255]") then
		-- и with a combining breve is й.
		text = text:gsub("\208[\152\184]\204\134", "\208\185")
		text = text:gsub("[\194-\244][\128-\191]+", get_foldings())
		if text:find("\227\130[\153\154]") then text = text:gsub("(\227[\129\130][\128-\191])(\227\130[\153\154])", compose_kana) end
		if text:find("\225\132") then text = compose_hangul(text) end
	end
	return (text:lower():gsub("%z+", ""):gsub("%s+", " "))
end

return M
