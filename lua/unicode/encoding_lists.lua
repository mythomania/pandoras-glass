-- What unicode.encodings and unicode.encoding_guess know of encodings and languages, also for web pages (page/unicode/encodings.js).
--
--   all: the encodings, with what people call them, in the order in which to list them
--   languages: the letters by which a text in a language is recognized. signs: characters that say nothing of the language. of_language: the encoding that Windows uses for a language
--: Encoding = { id = String, label = String }
local ALL = {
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
} --: is(ALL, List(Encoding))

-- Two languages can share an encoding, and a language can have several; the first of those with the same score wins. often: the most frequent letters of a script that has no others, to tell its encodings apart.
--: Language = { encodings = List(String), small = String, large = String, often = Optional(String) }
local RUSSIAN, RUSSIAN_LARGE = "абвгдежзийклмнопрстуфхцчшщъыьэюяё", "АБВГДЕЖЗИЙКЛМНОПРСТУФХЦЧШЩЪЫЬЭЮЯЁ"
local CYRILLIC = { "windows-1251", "koi8-r", "ibm866", "iso-8859-5", "x-mac-cyrillic" } --: is(CYRILLIC, List(String))
local WESTERN, CENTRAL = { "windows-1252", "macintosh" }, { "windows-1250", "iso-8859-2" } --: is(WESTERN, List(String)); is(CENTRAL, List(String))
local LANGUAGES = {
	{ encodings = WESTERN, small = "äöüßé", large = "ÄÖÜ" }, { encodings = WESTERN, small = "éèàùâêîôûëïçœæ", large = "ÉÈÀÙÂÊÎÔÛËÏÇŒ" },
	{ encodings = WESTERN, small = "áéíóúñüç", large = "ÁÉÍÓÚÑ" }, { encodings = WESTERN, small = "ãõáéíóúâêôàç", large = "ÃÕÁÉÍÓÚÂÊÔÀÇ" },
	{ encodings = WESTERN, small = "åäöæøé", large = "ÅÄÖÆØ" }, { encodings = WESTERN, small = "àèéìòù", large = "ÀÈÉÌÒÙ" }, { encodings = WESTERN, small = "áéíóúýðþæö", large = "ÁÉÍÓÚÝÐÞÆÖ" },
	{ encodings = CENTRAL, small = "ąćęłńóśźż", large = "ĄĆĘŁŃÓŚŹŻ" }, { encodings = CENTRAL, small = "áčďéěíňóřšťúůýžľĺŕôä", large = "ÁČĎÉĚÍŇÓŘŠŤÚŮÝŽĽĹŔÔÄ" },
	{ encodings = CENTRAL, small = "áéíóöőúüű", large = "ÁÉÍÓÖŐÚÜŰ" }, { encodings = CENTRAL, small = "čćžšđ", large = "ČĆŽŠĐ" }, { encodings = { "windows-1250", "iso-8859-2" }, small = "ăâîşţ", large = "ĂÂÎŞŢ" },
	{ encodings = { "iso-8859-16" }, small = "ăâîșț", large = "ĂÂÎȘȚ" },
	{ encodings = { "windows-1254" }, small = "ğışçöüâî", large = "ĞİŞÇÖÜ" }, { encodings = { "windows-1257", "iso-8859-13" }, small = "āčēģīķļņšūž", large = "ĀČĒĢĪĶĻŅŠŪŽ" },
	{ encodings = { "windows-1257", "iso-8859-13" }, small = "ąčęėįšųūž", large = "ĄČĘĖĮŠŲŪŽ" }, { encodings = { "windows-1257" }, small = "äöüõšž", large = "ÄÖÜÕŠŽ" },
	{ encodings = CYRILLIC, small = RUSSIAN, large = RUSSIAN_LARGE, often = "оеаинтсрвл" }, { encodings = { "windows-1251", "koi8-u", "iso-8859-5", "x-mac-cyrillic" }, small = RUSSIAN .. "іїєґ", large = RUSSIAN_LARGE .. "ІЇЄҐ", often = "оанівитері" },
	{ encodings = CYRILLIC, small = "абвгдђежзијклљмнњопрстћуфхцчџшќѓѕ", large = "АБВГДЂЕЖЗИЈКЛЉМНЊОПРСТЋУФХЦЧЏШЌЃЅ", often = "аиоенсрјту" },
	{ encodings = { "windows-1253", "iso-8859-7" }, small = "αβγδεζηθικλμνξοπρστυφχψωςάέήίόύώϊϋΐΰ", large = "ΑΒΓΔΕΖΗΘΙΚΛΜΝΞΟΠΡΣΤΥΦΧΨΩΣΆΈΉΊΌΎΏΪΫ", often = "αοιετσνηυρ" },
	{ encodings = { "windows-1255" }, small = "אבגדהוזחטיךכלםמןנסעףפץצקרשתְִֵֶַָֹּ", large = "", often = "יוהלאמרתבש" },
	{ encodings = { "windows-1256", "iso-8859-6" }, small = "ءآأؤإئابةتثجحخدذرزسشصضطظعغفقكلمنهوىيپچژگکیًَُِّْـ،؟", large = "", often = "اليمنوربتةه" },
	{ encodings = { "windows-1258" }, small = "ăâđêôơưàảãáạèéìíòóùúýñç̣̀̉́̃", large = "ĂÂĐÊÔƠƯÀÁÈÉÌÍÒÓÙÚÝ" },
	{ encodings = { "windows-874" }, small = "กขฃคฅฆงจฉชซฌญฎฏฐฑฒณดตถทธนบปผฝพฟภมยรฤลฦวศษสหฬอฮฯะัาำิีึืฺุูเแโใไๅๆ็่้๊๋์ํ๐๑๒๓๔๕๖๗๘๙", large = "", often = "านรอกเงมยล่ว" },
} --: is(LANGUAGES, List(Language))
-- They're used with all languages, so they say nothing.
local SIGNS = "“”„‘’‚–—…•€°§«»£©®™·´½¼¾²³¿¡№‹›†‡×±\u{A0}\u{AD}"
-- https://learn.microsoft.com/en-us/windows/win32/intl/code-page-identifiers
local OF_LANGUAGE = { ja = "shift_jis", ko = "euc-kr", zh = "gb18030", ["zh-TW"] = "big5", ["zh-HK"] = "big5", pl = "windows-1250", cs = "windows-1250", sk = "windows-1250", hu = "windows-1250", ro = "windows-1250",
	hr = "windows-1250", sl = "windows-1250", bs = "windows-1250", sq = "windows-1250", ru = "windows-1251", uk = "windows-1251", be = "windows-1251", bg = "windows-1251", sr = "windows-1251", mk = "windows-1251",
	el = "windows-1253", tr = "windows-1254", az = "windows-1254", he = "windows-1255", ar = "windows-1256", fa = "windows-1256", ur = "windows-1256", lt = "windows-1257", lv = "windows-1257", et = "windows-1257",
	vi = "windows-1258", th = "windows-874" } --: is(OF_LANGUAGE, Map(String, String))

return { encoding_list = ALL, languages = LANGUAGES, signs = SIGNS, of_language = OF_LANGUAGE }
