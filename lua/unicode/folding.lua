-- What a text is for whoever looks for it: two texts are the same here if a person would take one for the other when searching.
--
--   fold(text) -> the text, with
--     small letters, also beyond ASCII: É, Я and Σ, ß as ss
--     no accents: é is e, ё is е, ø is o. й stays, and so do the marks of scripts in which they are letters, such as Hindi's.
--       The points of Hebrew and Arabic are left out
--     Katakana as Hiragana: リンゴ is りんご. か isn't が, and っ isn't つ
--     one form for wide, narrow and otherwise styled characters: ＡＢＣ is abc, ｶﾞ is が, ① is 1
--     one space for any spaces and line breaks, and nothing for bytes that are 0
--   What is filed was folded with it: whoever changes what comes out raises VERSION in search/index_file.lua and in object_store/store_database.lua, so that each index is made anew.
--   Folded twice, it's the same as folded once. text has to be UTF-8. The data is that of lua/unicode/from_ucd/unicode.lua.
local data = require("unicode.folding_data")

local byte, char = string.byte, string.char

local VOICED = "\227\130\153"

local all = nil
--: is(all, Optional(Map(String, String)))

-- Read only when something that isn't ASCII is folded for the first time.
local function table_of_all()
	--: returns(Map(String, String))
	local known = all
	if known then return known end
	local made = {}
	--: is(made, Map(String, String))
	for _, line in ipairs(data) do
		for from, to in line:gmatch("([\194-\244][\128-\191]+)([^\t]*)\t") do made[from] = to end
	end
	all = made
	return made
end

local function code(bytes)
	--: is(bytes, String)
	--: returns(Number)
	local a, b, c = byte(bytes, 1, 3)
	return ((a or 0) - 224) * 4096 + ((b or 0) - 128) * 64 + (c or 0) - 128
end

local function three_bytes(n)
	--: is(n, Number)
	--: returns(String)
	return char(224 + math.floor(n / 4096), 128 + math.floor(n / 64) % 64, 128 + n % 64)
end

-- は and the mark after it are one character, ば, whose number is the next, or the next but one with the half-voiced mark.
local function voice(kana, mark)
	--: is(kana, String)
	--: is(mark, String)
	--: returns(String)
	local n, by = code(kana), mark == VOICED and 1 or 2
	-- う to ゔ is the only one that is further away.
	if n == 0x3046 and by == 1 then return "\227\130\148" end
	local is_h = n >= 0x306F and n <= 0x307B and (n - 0x306F) % 3 == 0
	local is_other = n >= 0x304B and n <= 0x3061 and n % 2 == 1 or n >= 0x3064 and n <= 0x3068 and n % 2 == 0 or n == 0x309D
	if is_h or by == 1 and is_other then return three_bytes(n + by) end
	return kana .. mark
end

-- Hangul that is written as its letters, as in the file names of macOS (Unicode, section 3.12).
local function syllables(text)
	--: is(text, String)
	--: returns(String)
	text = text:gsub("(\225\132[\128-\146])(\225\133[\161-\181])", function(lead, vowel)
		return three_bytes(0xAC00 + ((code(lead) - 0x1100) * 21 + code(vowel) - 0x1161) * 28)
	end)
	return (text:gsub("([\234-\237][\128-\191][\128-\191])(\225[\134\135][\128-\191])", function(syllable, tail)
		local n, last = code(syllable), code(tail) - 0x11A7
		if n < 0xAC00 or n > 0xD7A3 or (n - 0xAC00) % 28 ~= 0 or last < 1 or last > 27 then return syllable .. tail end
		return three_bytes(n + last)
	end))
end

return function(text)
	--: is(text, String)
	if text:find("[\128-\255]") then
		local known = table_of_all()
		-- И and a breve after it.
		text = text:gsub("\208[\152\184]\204\134", "\208\185")
		text = text:gsub("[\194-\244][\128-\191]+", known)
		if text:find("\227\130[\153\154]") then text = text:gsub("(\227[\129\130][\128-\191])(\227\130[\153\154])", voice) end
		if text:find("\225\132") then text = syllables(text) end
	end
	return (text:lower():gsub("%z+", ""):gsub("%s+", " "))
end
