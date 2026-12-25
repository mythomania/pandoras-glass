-- What is the same for whoever looks for a text (unicode.folding).
local support = ...
local fold = require("unicode.folding")
local eq = support.eq
local T = {}

function T.what_a_person_takes_for_the_same_is_the_same()
	for from, to in pairs({
		["Straße"] = "strasse", ["ÉCOLE"] = "ecole", ["e\204\129"] = "e", ["Ελλάς"] = "ελλασ", ["ΕΛΛΆΣ"] = "ελλασ", ["Ёлка"] = "елка",
		["Йод"] = "йод", ["И\204\134од"] = "йод", ["İstanbul ısı"] = "istanbul isi", ["Łódź"] = "lodz", ["Ærø"] = "aero",
		["リンゴ"] = "りんご", ["ガッコウ"] = "がっこう", ["ｶﾞｯｺｳ"] = "がっこう", ["か\227\130\153"] = "が", ["ハ\227\130\154"] = "ぱ", ["ウ\227\130\153"] = "ゔ", ["ヴ"] = "ゔ",
		["ＡＢＣ　１"] = "abc 1", ["①"] = "1", ["ﬁn"] = "fin", ["時間"] = "時間", ["a \n\t b"] = "a b", ["ラーメン"] = "らーめん",
		["\225\132\146\225\133\161\225\134\171"] = "한", ["한"] = "한", ["हिन्दी"] = "हिन्दी", ["שָׁלוֹם"] = "שלום", ["😀"] = "😀", ["ñandú 𝔸"] = "nandu a", [""] = "",
	}) do eq(fold(from), to, from) end
	for _, pair in ipairs({ { "か", "が" }, { "つ", "っ" }, { "は", "ぱ" }, { "и", "й" }, { "剣", "劍" } }) do assert(fold(pair[1]) ~= fold(pair[2])) end
end

local function utf8(n)
	if n < 0x80 then return string.char(n) end
	if n < 0x800 then return string.char(192 + math.floor(n / 64), 128 + n % 64) end
	if n < 0x10000 then return string.char(224 + math.floor(n / 4096), 128 + math.floor(n / 64) % 64, 128 + n % 64) end
	return string.char(240 + math.floor(n / 262144), 128 + math.floor(n / 4096) % 64, 128 + math.floor(n / 64) % 64, 128 + n % 64)
end

function T.each_character_is_folded_once()
	local is_text = require("things.packed").is_text
	for n = 1, 0x10FFFF do
		if n < 0xD800 or n > 0xDFFF then
			local once = fold(utf8(n))
			if fold(once) ~= once or not is_text(once) then error(("U+%04X is %q, then %q"):format(n, once, fold(once)), 0) end
			-- Beside others it's the same as alone.
			if n % 37 == 0 and fold("a" .. utf8(n) .. "b") ~= "a" .. once .. "b" and not once:find("^[\204\205\227]") then error(("U+%04X beside others"):format(n), 0) end
		end
	end
end

return T
