-- The text that a font is first shown with: a sentence in a script that it covers, or else some of its own characters.
--
--   samples.of(ranges, languages) -> the text. ranges: the code points that it has, as text.harfbuzz' unicodes gives them; languages: as text.font_names has them
--   samples.letters(ranges, languages) -> one or two characters, for a preview
--   samples.has(ranges, code) -> whether the code point is in them
local utf8 = require("unicode.utf8")

local M = {}

-- languages: tags that a font can declare: the canonical ones of localized names, and those of code pages and the meta table
--: Sample = { languages = List(String), text = String, letters = String }

-- Each uses all letters of its alphabet, or common ones where there are too many. A font for Chinese, Japanese or Korean also has Latin letters, but those aren't what it's for.
local WIDE = {
	{ languages = { "ja", "Jpan" }, text = "いろはにほへと ちりぬるを 色は匂へど 散りぬるを", letters = "あ永" },
	{ languages = { "ko", "Kore" }, text = "다람쥐 헌 쳇바퀴에 타고파", letters = "한글" },
	{ languages = { "zh", "zh-Hans", "Hans" }, text = "视野无限广，窗外有蓝天", letters = "永体" },
	{ languages = { "zh-TW", "zh-HK", "zh-Hant", "Hant" }, text = "視野無限廣，窗外有藍天", letters = "永體" },
}
--: is(WIDE, List(Sample))
local OTHERS = {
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
--: is(OTHERS, List(Sample))
-- Fonts with emoji have digits and signs before them, which aren't what they're for.
local EMOJI = "😀😍😎🤔🥳👋👍🐈🌻🍕🚀🎉"
-- How many of its own characters it gets without a sentence.
local COUNT = 24

function M.has(ranges, code)
	--: is(ranges, List(Number)); is(code, Number)
	local low, high = 1, math.floor(#ranges / 2)
	while low <= high do
		local at = math.floor((low + high) / 2)
		local first, last = ranges[at * 2 - 1] or 0, ranges[at * 2] or 0
		if code < first then high = at - 1 elseif code > last then low = at + 1 else return true end
	end
	return false
end
--: is_function(M.has, { List(Number), Number }, { Boolean })

local function has_all(ranges, text)
	--: is(ranges, List(Number)); is(text, String)
	for _, code in ipairs((utf8.decode(text))) do
		if code ~= 32 and not M.has(ranges, code) then return false end
	end
	return true
end
--: is_function(has_all, { List(Number), String }, { Boolean })

local function best(ranges, languages)
	--: is(ranges, List(Number)); is(languages, Map(String, Number))
	local found, most = nil, -1 --: is(found, Optional(Sample))
	for _, one in ipairs(WIDE) do
		local strength = 0
		for _, tag in ipairs(one.languages) do strength = math.max(strength, languages[tag] or 0) end
		if strength > most and has_all(ranges, one.text) then found, most = one, strength end
	end
	if found then return found end
	for _, one in ipairs(OTHERS) do if has_all(ranges, one.text) then return one end end
	return nil
end
--: is_function(best, { List(Number), Map(String, Number) }, { Optional(Sample) })

-- The first `count` characters that can be seen.
local function own(ranges, count)
	--: is(ranges, List(Number)); is(count, Number)
	local out = {} --: is(out, List(String))
	for i = 1, #ranges, 2 do
		for code = ranges[i] or 0, ranges[i + 1] or -1 do
			-- Not controls, spaces, joiners, marks of direction or selectors, nor the circle that stands for a letter with a mark.
			if code > 0x20 and not (code >= 0x7f and code <= 0xa0) and code ~= 0xad and not (code >= 0x2000 and code <= 0x200f) and not (code >= 0x2028 and code <= 0x202f) and not (code >= 0x205f and code <= 0x206f)
				and not (code >= 0xd800 and code < 0xe000) and not (code >= 0xfe00 and code <= 0xfe0f) and code ~= 0xfeff and code ~= 0x25cc and code < 0xe0000 or code >= 0xf0000 and code <= 0x10ffff then out[#out + 1] = utf8.char(code) end
			if #out == count then return table.concat(out) end
		end
	end
	return table.concat(out)
end
--: is_function(own, { List(Number), Number }, { String })

function M.of(ranges, languages)
	--: is(ranges, List(Number)); is(languages, Map(String, Number))
	local one = best(ranges, languages)
	return one and one.text or has_all(ranges, EMOJI) and EMOJI or own(ranges, COUNT)
end
--: is_function(M.of, { List(Number), Map(String, Number) }, { String })

function M.letters(ranges, languages)
	--: is(ranges, List(Number)); is(languages, Map(String, Number))
	local one = best(ranges, languages)
	if one then return one.letters end
	if has_all(ranges, EMOJI) then return utf8.char(0x1f600) end
	for _, other in ipairs(OTHERS) do if has_all(ranges, other.letters) then return other.letters end end
	return own(ranges, 2)
end
--: is_function(M.letters, { List(Number), Map(String, Number) }, { String })

return M
