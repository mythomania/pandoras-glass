-- Chooses the text that a font is first shown with: a sentence in a script that it supports, or else some of its own characters.
--
-- ranges: The first and last code point of each range, as text.harfbuzz returns them. languages: As text.font_names returns them.
local utf8 = require("unicode.utf8")

local M = {}

-- languages: tags that a font can declare: the canonical ones of localized names, and those of code pages and the meta table
--: Sample = { languages = List(String), text = String, letters = String }

-- Each uses all letters of its alphabet, or common ones where there are too many. A font for Chinese, Japanese or Korean also has Latin
-- letters, but those aren't what it's for.
local CJK_SAMPLES = {
	{ languages = { "ja", "Jpan" }, text = "いろはにほへと ちりぬるを 色は匂へど 散りぬるを", letters = "あ永" },
	{ languages = { "ko", "Kore" }, text = "다람쥐 헌 쳇바퀴에 타고파", letters = "한글" },
	{ languages = { "zh", "zh-Hans", "Hans" }, text = "视野无限广，窗外有蓝天", letters = "永体" },
	{ languages = { "zh-TW", "zh-HK", "zh-Hant", "Hant" }, text = "視野無限廣，窗外有藍天", letters = "永體" },
}
--: is(CJK_SAMPLES, List(Sample))
local OTHER_SAMPLES = {
	{ languages = { "en" }, text = "The quick brown fox jumps over the lazy dog. 0123456789", letters = "Aa" },
	{ languages = { "el" }, text = "Ξεσκεπάζω την ψυχοφθόρα βδελυγμία", letters = "Αα" },
	{ languages = { "ru" }, text = "Съешь же ещё этих мягких французских булок да выпей чаю", letters = "Аа" },
	{ languages = { "ar" }, text = "نص حكيم له سر قاطع وذو شأن عظيم مكتوب على ثوب أخضر", letters = "أب" },
	{ languages = { "he" }, text = "דג סקרן שט בים מאוכזב ולפתע מצא חברה", letters = "אב" },
	{ languages = { "hi" }, text = "ऋषियों को सताने वाले दुष्ट राक्षसों के राजा रावण का सर्वनाश", letters = "अआ" },
	{ languages = { "bn" }, text = "আমার সোনার বাংলা আমি তোমায় ভালোবাসি", letters = "অআ" },
	{ languages = { "ta" }, text = "யாதும் ஊரே யாவரும் கேளிர்", letters = "அஆ" },
	{ languages = { "te" }, text = "దేశ భాషలందు తెలుగు లెస్స", letters = "అఆ" },
	{ languages = { "kn" }, text = "ಕನ್ನಡ ನಾಡು ನುಡಿ", letters = "ಅಆ" },
	{ languages = { "ml" }, text = "മലയാളം എന്റെ ഭാഷ", letters = "അആ" },
	{ languages = { "gu" }, text = "જય જય ગરવી ગુજરાત", letters = "અઆ" },
	{ languages = { "pa" }, text = "ਪੰਜਾਬੀ ਮੇਰੀ ਬੋਲੀ", letters = "ਅਆ" },
	{ languages = { "th" }, text = "เป็นมนุษย์สุดประเสริฐเลิศคุณค่า", letters = "กข" },
	{ languages = { "ka" }, text = "გთხოვთ ახლავე გაიაროთ რეგისტრაცია", letters = "აბ" },
	{ languages = { "hy" }, text = "Բել դղյակի ձախ ժամն օֆ ազգությանը", letters = "Աա" },
	{ languages = { "am" }, text = "ሰላም ለሁሉም ሰው", letters = "ሀለ" },
}
--: is(OTHER_SAMPLES, List(Sample))
-- Fonts with emoji have digits and signs before them, which aren't what they're for.
local EMOJI = "😀😍😎🤔🥳👋👍🐈🌻🍕🚀🎉"
-- How many of its own characters it gets without a sentence.
local FALLBACK_CHARACTER_COUNT = 24

function M.has_code_point(ranges, code_point)
	--: is(ranges, List(Number)); is(code_point, Number)
	--: returns(Boolean)
	local low, high = 1, math.floor(#ranges / 2)
	while low <= high do
		local middle = math.floor((low + high) / 2)
		local first_code_point, last_code_point = ranges[middle * 2 - 1] or 0, ranges[middle * 2] or 0
		if code_point < first_code_point then high = middle - 1 elseif code_point > last_code_point then low = middle + 1 else return true end
	end
	return false
end

local function has_all_code_points(ranges, text)
	--: is(ranges, List(Number)); is(text, String)
	--: returns(Boolean)
	for _, code in ipairs((utf8.decode_lossy(text))) do
		if code ~= 32 and not M.has_code_point(ranges, code) then return false end
	end
	return true
end

local function find_sample(ranges, languages)
	--: is(ranges, List(Number)); is(languages, Map(String, Number))
	--: returns(Optional(Sample))
	local best_sample, best_strength = nil, -1 --: is(best_sample, Optional(Sample))
	for _, one in ipairs(CJK_SAMPLES) do
		local strength = 0
		for _, tag in ipairs(one.languages) do strength = math.max(strength, languages[tag] or 0) end
		if strength > best_strength and has_all_code_points(ranges, one.text) then best_sample, best_strength = one, strength end
	end
	if best_sample then return best_sample end
	for _, one in ipairs(OTHER_SAMPLES) do if has_all_code_points(ranges, one.text) then return one end end
	return nil
end

-- The first `count` characters that can be seen.
local function get_first_characters(ranges, count)
	--: is(ranges, List(Number)); is(count, Number)
	--: returns(String)
	local parts = {} --: is(parts, List(String))
	for i = 1, #ranges, 2 do
		for code = ranges[i] or 0, ranges[i + 1] or -1 do
			-- Not controls, spaces, joiners, marks of direction or selectors, nor the circle that stands for a letter with a mark.
			if code > 0x20 and not (code >= 0x7f and code <= 0xa0) and code ~= 0xad and not (code >= 0x2000 and code <= 0x200f) and not (code >= 0x2028 and code <= 0x202f) and not (code >= 0x205f and code <= 0x206f)
				and not (code >= 0xd800 and code < 0xe000) and not (code >= 0xfe00 and code <= 0xfe0f) and code ~= 0xfeff and code ~= 0x25cc and code < 0xe0000 or code >= 0xf0000 and code <= 0x10ffff then parts[#parts + 1] = utf8.encode_code_point(code) end
			if #parts == count then return table.concat(parts) end
		end
	end
	return table.concat(parts)
end

function M.get_sample_text(ranges, languages)
	--: is(ranges, List(Number)); is(languages, Map(String, Number))
	--: returns(String)
	local sample = find_sample(ranges, languages)
	return sample and sample.text or has_all_code_points(ranges, EMOJI) and EMOJI or get_first_characters(ranges, FALLBACK_CHARACTER_COUNT)
end

-- Returns one or two characters for a preview.
function M.get_sample_letters(ranges, languages)
	--: is(ranges, List(Number)); is(languages, Map(String, Number))
	--: returns(String)
	local sample = find_sample(ranges, languages)
	if sample then return sample.letters end
	if has_all_code_points(ranges, EMOJI) then return utf8.encode_code_point(0x1f600) end
	for _, other in ipairs(OTHER_SAMPLES) do if has_all_code_points(ranges, other.letters) then return other.letters end end
	return get_first_characters(ranges, 2)
end

return M
