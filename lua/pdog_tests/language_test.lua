-- Language tags: parsing, canonical form and CLDR's likely subtags.
local lang = require("text.language")

local T = {}

function T.parse_and_canonical_form()
	local t = lang.parse("zh_hant_tw")
	assert(t.language == "zh" and t.script == "hant" and t.region == "tw")
	assert(lang.canonicalize("zh_hant_tw") == "zh-TW")
	assert(lang.canonicalize("EN-gb") == "en-GB")
	assert(lang.canonicalize("sl-rozaj-biske") == "sl-rozaj-biske")
	assert(lang.canonicalize("es-419") == "es-419")
	assert(lang.canonicalize("de-CH-x-phonebk") == "de-CH-x-phonebk")
	-- POSIX locale names: the codeset goes, a modifier naming a script
	-- gives it.
	assert(lang.canonicalize("ja_JP.UTF-8") == "ja")
	assert(lang.canonicalize("sr_RS.UTF-8@latin") == "sr-Latn")
	assert(lang.canonicalize("de_AT@euro") == "de-AT")
	assert(lang.canonicalize("C") == nil and lang.canonicalize("POSIX") == nil and lang.canonicalize("") == nil)
	assert(lang.canonicalize("not a tag") == nil and lang.canonicalize("x") == nil)
	-- Extended language subtags and CLDR's aliases.
	assert(lang.canonicalize("zh-yue") == "yue")
	assert(lang.canonicalize("iw") == "he" and lang.canonicalize("in-ID") == "id")
	assert(lang.canonicalize("sh") == "sr-Latn")
	assert(lang.canonicalize("cmn-Hant") == "zh-TW")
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
		for _, tag in ipairs(group) do assert(lang.canonicalize(tag) == group[1], tag .. ": " .. tostring(lang.canonicalize(tag))) end
	end
	assert(lang.minimize("zh-Hant-TW") == "zh-TW" and lang.minimize("ja-Jpan-JP-u-ca-japanese") == "ja-u-ca-japanese")
	-- Unknown to CLDR: as written, in canonical case.
	assert(lang.canonicalize("QAA-latn") == "qaa-Latn")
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
	assert(lang.get_script("yue") == "Hant")
	-- Not known to CLDR: left as it is.
	assert(max("qaa") == "qaa")
end

return T
