-- The encodings that a text can be opened in, and the letters by which unicode.encoding_detection recognizes languages. Web pages use this
-- file, too (page/unicode/encodings.js).

-- label: The name for the user.
--: Encoding = { id = String, label = String }
local ENCODINGS = {
	{ id = "utf-8", label = "Unicode (UTF-8)" }, { id = "utf-16le", label = "Unicode (UTF-16 LE)" }, { id = "utf-16be", label = "Unicode (UTF-16 BE)" },
	{ id = "windows-1252", label = "Western (Windows-1252)" }, { id = "iso-8859-15", label = "Western (ISO-8859-15)" }, { id = "macintosh", label = "Western (Mac Roman)" },
	{ id = "windows-1250", label = "Central European (Windows-1250)" }, { id = "iso-8859-2", label = "Central European (ISO-8859-2)" }, { id = "iso-8859-16", label = "Romanian (ISO-8859-16)" },
	{ id = "windows-1251", label = "Cyrillic (Windows-1251)" }, { id = "koi8-r", label = "Cyrillic (KOI8-R)" }, { id = "koi8-u", label = "Cyrillic (KOI8-U)" }, { id = "ibm866", label = "Cyrillic (DOS 866)" },
	{ id = "iso-8859-5", label = "Cyrillic (ISO-8859-5)" }, { id = "x-mac-cyrillic", label = "Cyrillic (Mac)" },
	{ id = "windows-1253", label = "Greek (Windows-1253)" }, { id = "iso-8859-7", label = "Greek (ISO-8859-7)" }, { id = "windows-1254", label = "Turkish (Windows-1254)" },
	{ id = "windows-1255", label = "Hebrew (Windows-1255)" }, { id = "iso-8859-8", label = "Hebrew (ISO-8859-8)" }, { id = "windows-1256", label = "Arabic (Windows-1256)" }, { id = "iso-8859-6", label = "Arabic (ISO-8859-6)" },
	{ id = "windows-1257", label = "Baltic (Windows-1257)" }, { id = "iso-8859-13", label = "Baltic (ISO-8859-13)" }, { id = "iso-8859-4", label = "Baltic (ISO-8859-4)" }, { id = "iso-8859-10", label = "Nordic (ISO-8859-10)" },
	{ id = "iso-8859-14", label = "Celtic (ISO-8859-14)" }, { id = "iso-8859-3", label = "Maltese (ISO-8859-3)" }, { id = "windows-1258", label = "Vietnamese (Windows-1258)" }, { id = "windows-874", label = "Thai (Windows-874)" },
	{ id = "shift_jis", label = "Japanese (Shift-JIS)" }, { id = "euc-jp", label = "Japanese (EUC-JP)" }, { id = "gb18030", label = "Simplified Chinese (GB18030)" },
	{ id = "big5", label = "Traditional Chinese (Big5)" }, { id = "euc-kr", label = "Korean (EUC-KR)" },
} --: is(ENCODINGS, List(Encoding))

-- The letters that a language uses in addition to ASCII, and the encodings that its texts can have. If several encodings have the same
-- score, the first one in the list of languages wins.
-- uppercase_letters: In the same order as lowercase_letters. Scripts without case have none.
-- frequent_letters: The most frequent letters in scripts that have no ASCII letters, to distinguish the encodings of the same language. Is
-- nil for languages in Latin script, where all letters of the list count as frequent.
--: LanguageLetters = { encoding_ids = List(String), lowercase_letters = String, uppercase_letters = String, frequent_letters = Optional(String) }
local RUSSIAN_LOWERCASE, RUSSIAN_UPPERCASE = "абвгдежзийклмнопрстуфхцчшщъыьэюяё", "АБВГДЕЖЗИЙКЛМНОПРСТУФХЦЧШЩЪЫЬЭЮЯЁ"
local CYRILLIC_ENCODING_IDS = { "windows-1251", "koi8-r", "ibm866", "iso-8859-5", "x-mac-cyrillic" } --: is(CYRILLIC_ENCODING_IDS, List(String))
local WESTERN_ENCODING_IDS, CENTRAL_EUROPEAN_ENCODING_IDS = { "windows-1252", "macintosh" }, { "windows-1250", "iso-8859-2" } --: is(WESTERN_ENCODING_IDS, List(String)); is(CENTRAL_EUROPEAN_ENCODING_IDS, List(String))
local LETTERS_BY_LANGUAGE = {
	{ encoding_ids = WESTERN_ENCODING_IDS, lowercase_letters = "äöüßé", uppercase_letters = "ÄÖÜ" }, { encoding_ids = WESTERN_ENCODING_IDS, lowercase_letters = "éèàùâêîôûëïçœæ", uppercase_letters = "ÉÈÀÙÂÊÎÔÛËÏÇŒ" },
	{ encoding_ids = WESTERN_ENCODING_IDS, lowercase_letters = "áéíóúñüç", uppercase_letters = "ÁÉÍÓÚÑ" }, { encoding_ids = WESTERN_ENCODING_IDS, lowercase_letters = "ãõáéíóúâêôàç", uppercase_letters = "ÃÕÁÉÍÓÚÂÊÔÀÇ" },
	{ encoding_ids = WESTERN_ENCODING_IDS, lowercase_letters = "åäöæøé", uppercase_letters = "ÅÄÖÆØ" }, { encoding_ids = WESTERN_ENCODING_IDS, lowercase_letters = "àèéìòù", uppercase_letters = "ÀÈÉÌÒÙ" }, { encoding_ids = WESTERN_ENCODING_IDS, lowercase_letters = "áéíóúýðþæö", uppercase_letters = "ÁÉÍÓÚÝÐÞÆÖ" },
	{ encoding_ids = CENTRAL_EUROPEAN_ENCODING_IDS, lowercase_letters = "ąćęłńóśźż", uppercase_letters = "ĄĆĘŁŃÓŚŹŻ" }, { encoding_ids = CENTRAL_EUROPEAN_ENCODING_IDS, lowercase_letters = "áčďéěíňóřšťúůýžľĺŕôä", uppercase_letters = "ÁČĎÉĚÍŇÓŘŠŤÚŮÝŽĽĹŔÔÄ" },
	{ encoding_ids = CENTRAL_EUROPEAN_ENCODING_IDS, lowercase_letters = "áéíóöőúüű", uppercase_letters = "ÁÉÍÓÖŐÚÜŰ" }, { encoding_ids = CENTRAL_EUROPEAN_ENCODING_IDS, lowercase_letters = "čćžšđ", uppercase_letters = "ČĆŽŠĐ" }, { encoding_ids = { "windows-1250", "iso-8859-2" }, lowercase_letters = "ăâîşţ", uppercase_letters = "ĂÂÎŞŢ" },
	{ encoding_ids = { "iso-8859-16" }, lowercase_letters = "ăâîșț", uppercase_letters = "ĂÂÎȘȚ" },
	{ encoding_ids = { "windows-1254" }, lowercase_letters = "ğışçöüâî", uppercase_letters = "ĞİŞÇÖÜ" }, { encoding_ids = { "windows-1257", "iso-8859-13" }, lowercase_letters = "āčēģīķļņšūž", uppercase_letters = "ĀČĒĢĪĶĻŅŠŪŽ" },
	{ encoding_ids = { "windows-1257", "iso-8859-13" }, lowercase_letters = "ąčęėįšųūž", uppercase_letters = "ĄČĘĖĮŠŲŪŽ" }, { encoding_ids = { "windows-1257" }, lowercase_letters = "äöüõšž", uppercase_letters = "ÄÖÜÕŠŽ" },
	{ encoding_ids = CYRILLIC_ENCODING_IDS, lowercase_letters = RUSSIAN_LOWERCASE, uppercase_letters = RUSSIAN_UPPERCASE, frequent_letters = "оеаинтсрвл" }, { encoding_ids = { "windows-1251", "koi8-u", "iso-8859-5", "x-mac-cyrillic" }, lowercase_letters = RUSSIAN_LOWERCASE .. "іїєґ", uppercase_letters = RUSSIAN_UPPERCASE .. "ІЇЄҐ", frequent_letters = "оанівитері" },
	{ encoding_ids = CYRILLIC_ENCODING_IDS, lowercase_letters = "абвгдђежзијклљмнњопрстћуфхцчџшќѓѕ", uppercase_letters = "АБВГДЂЕЖЗИЈКЛЉМНЊОПРСТЋУФХЦЧЏШЌЃЅ", frequent_letters = "аиоенсрјту" },
	{ encoding_ids = { "windows-1253", "iso-8859-7" }, lowercase_letters = "αβγδεζηθικλμνξοπρστυφχψωςάέήίόύώϊϋΐΰ", uppercase_letters = "ΑΒΓΔΕΖΗΘΙΚΛΜΝΞΟΠΡΣΤΥΦΧΨΩΣΆΈΉΊΌΎΏΪΫ", frequent_letters = "αοιετσνηυρ" },
	{ encoding_ids = { "windows-1255" }, lowercase_letters = "אבגדהוזחטיךכלםמןנסעףפץצקרשתְִֵֶַָֹּ", uppercase_letters = "", frequent_letters = "יוהלאמרתבש" },
	{ encoding_ids = { "windows-1256", "iso-8859-6" }, lowercase_letters = "ءآأؤإئابةتثجحخدذرزسشصضطظعغفقكلمنهوىيپچژگکیًَُِّْـ،؟", uppercase_letters = "", frequent_letters = "اليمنوربتةه" },
	{ encoding_ids = { "windows-1258" }, lowercase_letters = "ăâđêôơưàảãáạèéìíòóùúýñç̣̀̉́̃", uppercase_letters = "ĂÂĐÊÔƠƯÀÁÈÉÌÍÒÓÙÚÝ" },
	{ encoding_ids = { "windows-874" }, lowercase_letters = "กขฃคฅฆงจฉชซฌญฎฏฐฑฒณดตถทธนบปผฝพฟภมยรฤลฦวศษสหฬอฮฯะัาำิีึืฺุูเแโใไๅๆ็่้๊๋์ํ๐๑๒๓๔๕๖๗๘๙", uppercase_letters = "", frequent_letters = "านรอกเงมยล่ว" },
} --: is(LETTERS_BY_LANGUAGE, List(LanguageLetters))
-- Characters that are used with all languages, so they don't help to recognize one.
local LANGUAGE_NEUTRAL_CHARACTERS = "“”„‘’‚–—…•€°§«»£©®™·´½¼¾²³¿¡№‹›†‡×±\u{A0}\u{AD}"
-- The encoding that Windows uses for a language: https://learn.microsoft.com/en-us/windows/win32/intl/code-page-identifiers
local ENCODING_ID_BY_LANGUAGE = { ja = "shift_jis", ko = "euc-kr", zh = "gb18030", ["zh-TW"] = "big5", ["zh-HK"] = "big5", pl = "windows-1250", cs = "windows-1250", sk = "windows-1250", hu = "windows-1250", ro = "windows-1250",
	hr = "windows-1250", sl = "windows-1250", bs = "windows-1250", sq = "windows-1250", ru = "windows-1251", uk = "windows-1251", be = "windows-1251", bg = "windows-1251", sr = "windows-1251", mk = "windows-1251",
	el = "windows-1253", tr = "windows-1254", az = "windows-1254", he = "windows-1255", ar = "windows-1256", fa = "windows-1256", ur = "windows-1256", lt = "windows-1257", lv = "windows-1257", et = "windows-1257",
	vi = "windows-1258", th = "windows-874" } --: is(ENCODING_ID_BY_LANGUAGE, Map(String, String))

return { encoding_list = ENCODINGS, letters_by_language = LETTERS_BY_LANGUAGE, language_neutral_characters = LANGUAGE_NEUTRAL_CHARACTERS, encoding_id_by_language = ENCODING_ID_BY_LANGUAGE }
