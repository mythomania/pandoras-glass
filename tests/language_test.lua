-- Language tags: parsing, canonical form and CLDR's likely subtags.
local lang = require("text.language")

local T = {}

function T.parse_and_canonical_form()
	local t = lang.parse("zh_hant_tw")
	assert(t.language == "zh" and t.script == "hant" and t.region == "tw")
	assert(lang.canonical("zh_hant_tw") == "zh-TW")
	assert(lang.canonical("EN-gb") == "en-GB")
	assert(lang.canonical("sl-rozaj-biske") == "sl-rozaj-biske")
	assert(lang.canonical("es-419") == "es-419")
	assert(lang.canonical("de-CH-x-phonebk") == "de-CH-x-phonebk")
	-- POSIX locale names: the codeset goes, a modifier naming a script
	-- gives it.
	assert(lang.canonical("ja_JP.UTF-8") == "ja")
	assert(lang.canonical("sr_RS.UTF-8@latin") == "sr-Latn")
	assert(lang.canonical("de_AT@euro") == "de-AT")
	assert(lang.canonical("C") == nil and lang.canonical("POSIX") == nil and lang.canonical("") == nil)
	assert(lang.canonical("not a tag") == nil and lang.canonical("x") == nil)
	-- Extended language subtags and CLDR's aliases.
	assert(lang.canonical("zh-yue") == "yue")
	assert(lang.canonical("iw") == "he" and lang.canonical("in-ID") == "id")
	assert(lang.canonical("sh") == "sr-Latn")
	assert(lang.canonical("cmn-Hant") == "zh-TW")
end

-- Equivalent tags are one value: CLDR's minimal form, preferring a region
-- to a script where either would do.
function T.canonical_form_is_minimal()
	for _, group in ipairs({
		{ "zh", "zh-Hans", "zh-CN", "zh-Hans-CN", "cmn" },
		{ "zh-TW", "zh-Hant", "zh-Hant-TW", "und-Hant" },
		{ "zh-HK", "zh-Hant-HK" },
		{ "ja", "ja-JP", "ja-Jpan", "ja-Jpan-JP", "ja_JP.UTF-8" },
		{ "sr", "sr-Cyrl", "sr-RS", "sr-Cyrl-RS" },
		{ "sr-Latn", "sr-Latn-RS", "sh" },
		{ "sr-ME", "sr-Latn-ME" },
		{ "pt", "pt-BR", "pt-Latn-BR" },
		{ "en", "en-US", "en-Latn-US" },
	}) do
		for _, tag in ipairs(group) do assert(lang.canonical(tag) == group[1], tag .. ": " .. tostring(lang.canonical(tag))) end
	end
	assert(lang.minimize("zh-Hant-TW") == "zh-TW" and lang.minimize("ja-Jpan-JP-u-ca-japanese") == "ja-u-ca-japanese")
	-- Unknown to CLDR: as written, in canonical case.
	assert(lang.canonical("QAA-latn") == "qaa-Latn")
end

function T.likely_subtags()
	local function max(tag) return lang.format(lang.maximize(tag)) end
	assert(max("zh") == "zh-Hans-CN")
	assert(max("zh-TW") == "zh-Hant-TW" and max("zh-HK") == "zh-Hant-HK")
	assert(max("zh-Hant") == "zh-Hant-TW")
	assert(max("sr") == "sr-Cyrl-RS" and max("sr-ME") == "sr-Latn-ME" and max("sr-Latn") == "sr-Latn-RS")
	assert(max("ja") == "ja-Jpan-JP" and max("ko") == "ko-Kore-KR")
	assert(max("en") == "en-Latn-US" and max("pt") == "pt-Latn-BR")
	assert(max("und-Hant") == "zh-Hant-TW")
	assert(lang.script("yue") == "Hant")
	-- Not known to CLDR: left as it is.
	assert(max("qaa") == "qaa")
end

function T.scripts_that_cover_others()
	assert(lang.covers("Jpan", "Kana") and lang.covers("Hant", "Hani") and not lang.covers("Hans", "Hant"))
end

return T
