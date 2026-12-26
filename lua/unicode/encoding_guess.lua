-- Which encoding a text has that doesn't say it. Only a guess: many bytes mean something in all of them.
--
--   guess(decoded, letter_of) -> guessed(bytes, language) -> id. decoded, letter_of: encodings.decoded, and what a code of two bytes stands for in an encoding, or nil
--
-- As in Firefox (https://hsivonen.fi/chardetng/), but with lists of letters instead of tables of pairs: what doesn't fit rules out an encoding with two bytes a letter; then the one wins under which the bytes are the
-- usual letters of some language, in words that can be. That takes a few words. With less, and where several languages would do, it's what Windows uses for the person's language, else for Western Europe.
local json = require("web.json")

-- How much of the lines that have more than ASCII is looked at.
local MOST = 16384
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
local SIGNS = "“”„‘’‚–—…•€°§«»£©®™·´½¼¾²³¿¡№‹›†‡×±\194\160\194\173"
-- https://learn.microsoft.com/en-us/windows/win32/intl/code-page-identifiers
local OF_LANGUAGE = { ja = "shift_jis", ko = "euc-kr", zh = "gb18030", ["zh-TW"] = "big5", ["zh-HK"] = "big5", pl = "windows-1250", cs = "windows-1250", sk = "windows-1250", hu = "windows-1250", ro = "windows-1250",
	hr = "windows-1250", sl = "windows-1250", bs = "windows-1250", sq = "windows-1250", ru = "windows-1251", uk = "windows-1251", be = "windows-1251", bg = "windows-1251", sr = "windows-1251", mk = "windows-1251",
	el = "windows-1253", tr = "windows-1254", az = "windows-1254", he = "windows-1255", ar = "windows-1256", fa = "windows-1256", ur = "windows-1256", lt = "windows-1257", lv = "windows-1257", et = "windows-1257",
	vi = "windows-1258", th = "windows-874" } --: is(OF_LANGUAGE, Map(String, String))
local WESTERN_ONE = "windows-1252"
-- The score that the encoding of the person's language gets on top, and what one with two bytes a letter has to reach.
local BONUS, LEAST_DOUBLE = 0.05, 0.6
-- What a text with nothing but signs gets in the usual encodings, and what one gets less that hardly anybody has used for 20 years: otherwise "It’s" would be "Itís" on a Mac.
local ONLY_SIGNS, RARE = 0.9, 0.3
-- So much less than one with two bytes a letter wins one with one: Cyrillic or Thai words of even lengths are Chinese ones, too, but not the other way round.
local AHEAD = 0.2

local function set_of(text)
	--: is(text, String)
	local out = {} --: is(out, Set(String))
	for letter in text:gmatch("[\192-\255][\128-\191]*") do out[letter] = true end
	return out
end
--: is_function(set_of, { String }, { Set(String) })

-- What a letter can be in a language: "small", "often" (also small), "large". A large one that is often used counts as such in "OFTEN".
--: Known = { encodings = List(String), kinds = Map(String, String), is_latin = Boolean }
local languages = nil --: is(languages, Optional(List(Known)))
local signs = set_of(SIGNS)
local function known_languages()
	local before = languages
	if before then return before end
	local out = {} --: is(out, List(Known))
	for i, one in ipairs(LANGUAGES) do
		local kinds, often = {}, set_of(one.often or one.small) --: is(kinds, Map(String, String))
		local large = {} --: is(large, List(String))
		for letter in one.large:gmatch("[\192-\255][\128-\191]*") do large[#large + 1] = letter end
		local n = 0
		for letter in one.small:gmatch("[\192-\255][\128-\191]*") do
			n = n + 1
			kinds[letter] = often[letter] and "often" or "small"
			local upper = large[n]
			if upper then kinds[upper] = often[letter] and "OFTEN" or "large" end
		end
		out[i] = { encodings = one.encodings, kinds = kinds, is_latin = one.often == nil }
	end
	languages = out
	return out
end
--: is_function(known_languages, {}, { List(Known) })

-- The lines that have more than ASCII.
local function sample_of(bytes)
	--: is(bytes, String)
	local out, size, at = {}, 0, bytes:find("[\128-\255]")
	--: is(out, List(String))
	while at and size < MOST do
		local from, stop = at, bytes:find("\n", at, true) or #bytes + 1
		-- Before the first letter that isn't ASCII, only the word that it's in matters.
		while from > 1 and at - from < 40 and bytes:byte(from - 1) ~= 10 do from = from - 1 end
		-- A character that is cut off would rule out the right encoding.
		if stop - from > MOST then
			local cut = from + MOST
			while cut > from and (bytes:byte(cut) or 0) >= 48 do cut = cut - 1 end
			stop = cut > from and cut or stop
		end
		out[#out + 1] = bytes:sub(from, stop - 1)
		size = size + stop - from
		at = bytes:find("[\128-\255]", stop)
	end
	return table.concat(out, "\n")
end
--: is_function(sample_of, { String }, { String })

-- How well the letters of a text are those of a language: 1 at best.
local function score_of(text, one)
	--: is(text, String); is(one, Known)
	local sum, count = 0, 0
	for before, run, after in text:gmatch("([%z\1-\127]?)([\128-\255]+)([%z\1-\127]?)") do
		--: is(before, String); is(run, String); is(after, String)
		local last, length, in_ascii = before:find("%l") and "small" or before:find("%u") and "large" or "", 0, before:find("%a") ~= nil or after:find("%a") ~= nil
		for letter in run:gmatch("[\192-\255][\128-\191]*") do
			--: is(letter, String)
			if signs[letter] then
				last, length = "", 0
				continue
			end
			local kind = one.kinds[letter]
			count, length = count + 1, length + 1
			if not kind then sum, last = sum - 1, ""
			else
				local is_large = kind == "large" or kind == "OFTEN"
				-- A single one that is no part of a word, such as "Ł", is more likely a sign in another encoding.
				sum = sum + ((kind == "small" or kind == "large" or #run == #letter and not in_ascii) and 0.4 or 1)
				-- No word goes on with a large letter after a small one; and one of Latin letters has no three in a row that aren't in ASCII, others have none that are.
				if is_large and last == "small" then sum = sum - 1.5 end
				if one.is_latin and length > 2 or not one.is_latin and in_ascii then sum = sum - 1.2 end
				last = is_large and "large" or "small"
			end
		end
	end
	return count > 0 and sum / count or nil
end
--: is_function(score_of, { String, Known }, { Optional(Number) })

-- Two bytes a letter ----------------------------------------------------------------------------------------------

-- Whether a code is one of those that are used all the time: signs, the scripts of the language, and the first of the two levels in which the standards sort the others.
--: Double = { id = String, code = String, is_usual = Function({ Number, Number }, { Boolean }), is_kana = Function({ Number, Number }, { Boolean }) }
local function never() return false end
--: is_function(never, {}, { Boolean })
local DOUBLES = {
	{ id = "euc-kr", code = "[\129-\254][A-Za-z\129-\254]", is_usual = function(a, b) return b >= 0xA1 and (a >= 0xB0 and a <= 0xC8 or a == 0xA1 or a == 0xA3) end, is_kana = never },
	{ id = "gb18030", code = "[\129-\254][@-~\128-\254]", is_usual = function(a, b) return b >= 0xA1 and (a >= 0xB0 and a <= 0xD7 or a == 0xA1 or a == 0xA3) end, is_kana = never },
	{ id = "big5", code = "[\129-\254][@-~\161-\254]", is_usual = function(a) return a >= 0xA4 and a <= 0xC6 or a == 0xA1 end, is_kana = never },
	{ id = "shift_jis", code = "[\129-\159\224-\252][@-~\128-\252]", is_usual = function(a, b) return a >= 0x88 and a <= 0x97 or a == 0x81 or a == 0x82 or a == 0x83 and b <= 0x96 end,
		is_kana = function(a, b) return a == 0x82 and b >= 0x9F or a == 0x83 and b <= 0x96 end },
	{ id = "euc-jp", code = "[\161-\254][\161-\254]", is_usual = function(a) return a >= 0xB0 and a <= 0xCF or a == 0xA1 or a >= 0xA3 and a <= 0xA5 end, is_kana = function(a) return a == 0xA4 or a == 0xA5 end },
} --: is(DOUBLES, List(Double))

-- nil: something doesn't fit.
local function double_score(sample, one, letter_of)
	--: is(sample, String); is(one, Double); is(letter_of, Function({ String, String }, { Optional(String) }))
	local count, usual, kana, fits = 0, 0, 0, true
	local pattern, is_japanese = "^" .. one.code, one.id == "shift_jis" or one.id == "euc-jp"
	for run in sample:gmatch("[\128-\255][\48-\255]*") do
		--: is(run, String)
		local at, before = 1, 0
		-- So many letters in a row, and how many of them are usual.
		local row, good = 0, 0
		while fits and at <= #run do
			local a, b = run:byte(at, at + 1)
			if not a or a < 128 then
				-- One alone is more likely an accent or a quotation mark that takes the next byte along.
				if row > 1 then usual = usual + good end
				row, good, at = 0, 0, at + 1
			elseif one.id == "shift_jis" and a >= 0xA1 and a <= 0xDF then row, count, good, at = row + 1, count + 1, good + 0.3, at + 1
			elseif one.id == "euc-jp" and a == 0x8E and b and b >= 0xA1 and b <= 0xDF then row, count, good, at = row + 1, count + 1, good + 0.3, at + 2
			elseif one.id == "gb18030" and run:find("^[\129-\254][0-9][\129-\254][0-9]", at) then row, count, at = row + 1, count + 1, at + 4
			elseif b and run:find(pattern, at) and letter_of(one.id, run:sub(at, at + 1)) then
				row, count, at = row + 1, count + 1, at + 2
				if one.is_usual(a, b) then good = good + 1 end
				if one.is_kana(a, b) then kana = kana + 1 end
			else fits = false end
			before = a
		end
		if row > 1 then usual = usual + good end
		if not fits then return nil end
	end
	if count == 0 then return nil end
	local score = usual / count
	-- Hardly anything Japanese is written without kana.
	if is_japanese and kana / count < 0.05 then score = score * 0.65 end
	return score
end
--: is_function(double_score, { String, Double, Function({ String, String }, { Optional(String) }) }, { Optional(Number) })

-- Others ----------------------------------------------------------------------------------------------------------

local function has_controls(text) return text:find("[%z\1-\8\14-\26\28-\31\127]") ~= nil end
--: is_function(has_controls, { String }, { Boolean })
-- Without a mark: the higher bytes of spaces, line ends and Latin letters are 0, and they are all on the same side.
local function utf16(bytes, decoded)
	--: is(bytes, String); is(decoded, Function({ String, String }, { String }))
	if not bytes:find("%z") then return nil end
	local sample = bytes:sub(1, 4096)
	sample = sample:sub(1, #sample - #sample % 2)
	for _, id in ipairs({ "utf-16le", "utf-16be" }) do
		local text = decoded(sample, id)
		if not has_controls(text) and not text:find("\244\141[\160-\191]") and not text:find("\239\191[\190\191]") and text:find("[ \n]") then return id end
	end
	return nil
end
--: is_function(utf16, { String, Function({ String, String }, { String }) }, { Optional(String) })
-- UTF-8 where some bytes are damaged, such as a log that was cut: letters of several bytes that fit are rare in other encodings.
local function is_mostly_utf8(sample)
	--: is(sample, String)
	local rest, fit = sample:gsub("[\194-\223][\128-\191]", ""):gsub("[\224-\239][\128-\191][\128-\191]", ""), 0
	rest = rest:gsub("[\240-\244][\128-\191][\128-\191][\128-\191]", "")
	local _, wrong = rest:gsub("[\128-\255]", "")
	for _ in sample:gmatch("[\194-\244][\128-\191]+") do fit = fit + 1 end
	return fit > wrong
end
--: is_function(is_mostly_utf8, { String }, { Boolean })

return function(decode, letter_of)
	--: is(decode, Function({ String, String }, { String })); is(letter_of, Function({ String, String }, { Optional(String) }))
	return function(bytes, language)
		--: is(bytes, String); is(language, Optional(String))
		local wide = utf16(bytes, decode)
		if wide then return wide end
		local sample = sample_of(bytes)
		if json.is_utf8(sample) or is_mostly_utf8(sample) then return "utf-8" end
		local tag = (language or ""):gsub("_", "-")
		local usual = OF_LANGUAGE[tag:match("^%a+%-%a+") or ""] or OF_LANGUAGE[tag:match("^%a+") or ""] or WESTERN_ONE
		local best, most = nil, LEAST_DOUBLE --: is(best, Optional(String)); is(most, Number)
		for _, one in ipairs(DOUBLES) do
			local score = double_score(sample, one, letter_of)
			if score and one.id == usual then score = score + BONUS end
			if score and score > most then best, most = one.id, score end
		end
		most = most - AHEAD
		local texts = {} --: is(texts, Map(String, String))
		for _, one in ipairs(known_languages()) do
			for _, id in ipairs(one.encodings) do
				local text = texts[id]
				if not text then
					text = decode(sample, id)
					texts[id] = text
				end
				local score = score_of(text, one) or (id == usual or id == WESTERN_ONE) and ONLY_SIGNS or nil
				if score and id == "macintosh" then score = score - RARE end
				if score and id == usual then score = score + BONUS end
				if score and score > (best and most or 0) then best, most = id, score end
			end
		end
		-- Only signs, or nothing that makes sense
		if not best then
			for _, one in ipairs(DOUBLES) do if one.id == usual then return WESTERN_ONE end end
			return usual
		end
		return best
	end
end
