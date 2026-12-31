-- Guesses the encoding of a text that has no byte order mark. The guess can be wrong, as many bytes are valid in every encoding.
--
-- The approach is that of Firefox (https://hsivonen.fi/chardetng/), but with lists of letters instead of tables of letter pairs. Bytes that
-- are invalid in a multi-byte encoding rule it out. Of the others, the encoding wins in which the bytes are frequent letters of some
-- language and in which their uppercase and lowercase letters form plausible words. That takes a few words. For shorter texts, and if
-- several encodings fit equally well, the result is the encoding that Windows uses for the user's language, otherwise the Western one.
local json = require("web.json")
local lists = require("unicode.encoding_lists")

-- The number of bytes to examine, of the lines that have other bytes than ASCII.
local MAX_SAMPLE_BYTES = 16384
local LETTERS_BY_LANGUAGE, LANGUAGE_NEUTRAL_CHARACTERS, ENCODING_ID_BY_LANGUAGE = lists.letters_by_language, lists.language_neutral_characters, lists.encoding_id_by_language
local WESTERN_ENCODING_ID = "windows-1252"
-- What is added to the score of the encoding for the user's language, and the score that a multi-byte encoding has to exceed.
local USER_LANGUAGE_BONUS, MIN_MULTIBYTE_SCORE = 0.05, 0.6
-- The score of the usual encodings if a text has only characters that are used with all languages, and what is subtracted for Mac Roman, as
-- it has been rare for 20 years. Otherwise, "It’s" in Windows-1252 would be read as "Itís" in Mac Roman.
local NEUTRAL_SCORE, MACINTOSH_PENALTY = 0.9, 0.3
-- How much better a single-byte encoding has to be than a multi-byte one: Cyrillic or Thai words with an even number of bytes are valid
-- Chinese, too, but Chinese text is hardly ever plausible in a single-byte encoding.
local MULTIBYTE_ADVANTAGE = 0.2

local function character_set_from_text(decoded_text)
	--: is(decoded_text, String)
	--: returns(Set(String))
	local characters = {} --: is(characters, Set(String))
	for character in decoded_text:gmatch("[\192-\255][\128-\191]*") do characters[character] = true end
	return characters
end

-- letter_form_by_letter: "lowercase", "uppercase", "frequent_lowercase" or "frequent_uppercase" for each letter of a language.
--: LetterForms = { candidate_encoding_ids = List(String), letter_form_by_letter = Map(String, String), is_latin_script = Boolean }
local loaded_letter_forms = nil --: is(loaded_letter_forms, Optional(List(LetterForms)))
local neutral_characters = character_set_from_text(LANGUAGE_NEUTRAL_CHARACTERS)
local function get_letter_forms()
	--: returns(List(LetterForms))
	local letter_forms = loaded_letter_forms
	if letter_forms then return letter_forms end
	local new_letter_forms = {} --: is(new_letter_forms, List(LetterForms))
	for index, language_letters in ipairs(LETTERS_BY_LANGUAGE) do
		local form_by_letter, frequent_letters = {}, character_set_from_text(language_letters.frequent_letters or language_letters.lowercase_letters) --: is(form_by_letter, Map(String, String))
		local uppercase_letters = {} --: is(uppercase_letters, List(String))
		for character in language_letters.uppercase_letters:gmatch("[\192-\255][\128-\191]*") do uppercase_letters[#uppercase_letters + 1] = character end
		local letter_index = 0
		for character in language_letters.lowercase_letters:gmatch("[\192-\255][\128-\191]*") do
			letter_index = letter_index + 1
			form_by_letter[character] = frequent_letters[character] and "frequent_lowercase" or "lowercase"
			local uppercase_letter = uppercase_letters[letter_index]
			if uppercase_letter then form_by_letter[uppercase_letter] = frequent_letters[character] and "frequent_uppercase" or "uppercase" end
		end
		new_letter_forms[index] = { candidate_encoding_ids = language_letters.encoding_ids, letter_form_by_letter = form_by_letter, is_latin_script = language_letters.frequent_letters == nil }
	end
	loaded_letter_forms = new_letter_forms
	return new_letter_forms
end

-- Returns the lines that have other bytes than ASCII, up to about MAX_SAMPLE_BYTES. Long lines are shortened.
local function extract_non_ascii_lines(bytes)
	--: is(bytes, String)
	--: returns(String)
	local parts, sample_byte_count, position = {}, 0, bytes:find("[\128-\255]")
	--: is(parts, List(String))
	while position and sample_byte_count < MAX_SAMPLE_BYTES do
		local start_position, end_position = position, bytes:find("\n", position, true) or #bytes + 1
		-- Of the text before the first byte that isn't ASCII, only the word that contains it matters.
		while start_position > 1 and position - start_position < 40 and bytes:byte(start_position - 1) ~= 10 do start_position = start_position - 1 end
		-- Don't cut inside a character, as that would rule out the correct encoding.
		if end_position - start_position > MAX_SAMPLE_BYTES then
			local cut_position = start_position + MAX_SAMPLE_BYTES
			while cut_position > start_position and (bytes:byte(cut_position) or 0) >= 48 do cut_position = cut_position - 1 end
			end_position = cut_position > start_position and cut_position or end_position
		end
		parts[#parts + 1] = bytes:sub(start_position, end_position - 1)
		sample_byte_count = sample_byte_count + end_position - start_position
		position = bytes:find("[\128-\255]", end_position)
	end
	return table.concat(parts, "\n")
end

-- Returns how well the letters of a text match a language, 1 at best. Returns nil if there are only ASCII and language-neutral characters.
local function score_letters(decoded_text, letter_forms)
	--: is(decoded_text, String); is(letter_forms, LetterForms)
	--: returns(Optional(Number))
	local score_sum, character_count = 0, 0
	for character_before, non_ascii_run, character_after in decoded_text:gmatch("([%z\1-\127]?)([\128-\255]+)([%z\1-\127]?)") do
		--: is(character_before, String); is(non_ascii_run, String); is(character_after, String)
		local last_case, run_length, is_beside_ascii_letter = character_before:find("%l") and "lowercase" or character_before:find("%u") and "uppercase" or "", 0, character_before:find("%a") ~= nil or character_after:find("%a") ~= nil
		for character in non_ascii_run:gmatch("[\192-\255][\128-\191]*") do
			--: is(character, String)
			if neutral_characters[character] then
				last_case, run_length = "", 0
				continue
			end
			local form = letter_forms.letter_form_by_letter[character]
			character_count, run_length = character_count + 1, run_length + 1
			if not form then score_sum, last_case = score_sum - 1, ""
			else
				local is_uppercase = form == "uppercase" or form == "frequent_uppercase"
				-- A single character outside a word, such as "Ł", is more likely a symbol in another encoding.
				score_sum = score_sum + ((form == "lowercase" or form == "uppercase" or #non_ascii_run == #character and not is_beside_ascii_letter) and 0.4 or 1)
				-- Words don't have an uppercase letter after a lowercase one. Words in Latin script don't have three consecutive letters
				-- outside ASCII, and words in other scripts don't have ASCII letters.
				if is_uppercase and last_case == "lowercase" then score_sum = score_sum - 1.5 end
				if letter_forms.is_latin_script and run_length > 2 or not letter_forms.is_latin_script and is_beside_ascii_letter then score_sum = score_sum - 1.2 end
				last_case = is_uppercase and "uppercase" or "lowercase"
			end
		end
	end
	return character_count > 0 and score_sum / character_count or nil
end

-- Multi-byte encodings -------------------------------------------------------------------------------------------

-- is_frequent_code: Whether a code is that of punctuation, of a script of the language, or of the first of the two levels into which the
-- standards divide the ideographs or syllables by frequency. Both functions get the first and the second byte.
--: MultibyteEncoding = { multibyte_encoding_id = String, character_pattern = String, is_frequent_code = Function({ Number, Number }, { Boolean }), is_kana_code = Function({ Number, Number }, { Boolean }) }
local function never()
	--: returns(Boolean)
	return false
end
local MULTIBYTE_ENCODINGS = {
	{ multibyte_encoding_id = "euc-kr", character_pattern = "[\129-\254][A-Za-z\129-\254]", is_frequent_code = function(a, b) return b >= 0xA1 and (a >= 0xB0 and a <= 0xC8 or a == 0xA1 or a == 0xA3) end, is_kana_code = never },
	{ multibyte_encoding_id = "gb18030", character_pattern = "[\129-\254][@-~\128-\254]", is_frequent_code = function(a, b) return b >= 0xA1 and (a >= 0xB0 and a <= 0xD7 or a == 0xA1 or a == 0xA3) end, is_kana_code = never },
	{ multibyte_encoding_id = "big5", character_pattern = "[\129-\254][@-~\161-\254]", is_frequent_code = function(a) return a >= 0xA4 and a <= 0xC6 or a == 0xA1 end, is_kana_code = never },
	{ multibyte_encoding_id = "shift_jis", character_pattern = "[\129-\159\224-\252][@-~\128-\252]", is_frequent_code = function(a, b) return a >= 0x88 and a <= 0x97 or a == 0x81 or a == 0x82 or a == 0x83 and b <= 0x96 end,
		is_kana_code = function(a, b) return a == 0x82 and b >= 0x9F or a == 0x83 and b <= 0x96 end },
	{ multibyte_encoding_id = "euc-jp", character_pattern = "[\161-\254][\161-\254]", is_frequent_code = function(a) return a >= 0xB0 and a <= 0xCF or a == 0xA1 or a >= 0xA3 and a <= 0xA5 end, is_kana_code = function(a) return a == 0xA4 or a == 0xA5 end },
} --: is(MULTIBYTE_ENCODINGS, List(MultibyteEncoding))

-- Returns the share of frequent characters, or nil if the text is invalid in the encoding or has only ASCII characters.
local function score_multibyte_encoding(sample, encoding, find_character)
	--: is(sample, String); is(encoding, MultibyteEncoding); is(find_character, Function({ String, String }, { Optional(String) }))
	--: returns(Optional(Number))
	local character_count, frequent_count, kana_count, is_valid = 0, 0, 0, true
	local pattern, is_japanese = "^" .. encoding.character_pattern, encoding.multibyte_encoding_id == "shift_jis" or encoding.multibyte_encoding_id == "euc-jp"
	for byte_run in sample:gmatch("[\128-\255][\48-\255]*") do
		--: is(byte_run, String)
		local position = 1
		-- The number of consecutive characters outside ASCII, and the score of the frequent ones among them.
		local consecutive_count, consecutive_frequent_score = 0, 0
		while is_valid and position <= #byte_run do
			local first_byte, second_byte = byte_run:byte(position, position + 1)
			if not first_byte or first_byte < 128 then
				-- A single character is more likely an accented letter or a quotation mark in a single-byte encoding, and the byte after
				-- it.
				if consecutive_count > 1 then frequent_count = frequent_count + consecutive_frequent_score end
				consecutive_count, consecutive_frequent_score, position = 0, 0, position + 1
			elseif encoding.multibyte_encoding_id == "shift_jis" and first_byte >= 0xA1 and first_byte <= 0xDF then consecutive_count, character_count, consecutive_frequent_score, position = consecutive_count + 1, character_count + 1, consecutive_frequent_score + 0.3, position + 1
			elseif encoding.multibyte_encoding_id == "euc-jp" and first_byte == 0x8E and second_byte and second_byte >= 0xA1 and second_byte <= 0xDF then consecutive_count, character_count, consecutive_frequent_score, position = consecutive_count + 1, character_count + 1, consecutive_frequent_score + 0.3, position + 2
			elseif encoding.multibyte_encoding_id == "gb18030" and byte_run:find("^[\129-\254][0-9][\129-\254][0-9]", position) then consecutive_count, character_count, position = consecutive_count + 1, character_count + 1, position + 4
			elseif second_byte and byte_run:find(pattern, position) and find_character(encoding.multibyte_encoding_id, byte_run:sub(position, position + 1)) then
				consecutive_count, character_count, position = consecutive_count + 1, character_count + 1, position + 2
				if encoding.is_frequent_code(first_byte, second_byte) then consecutive_frequent_score = consecutive_frequent_score + 1 end
				if encoding.is_kana_code(first_byte, second_byte) then kana_count = kana_count + 1 end
			else is_valid = false end
		end
		if consecutive_count > 1 then frequent_count = frequent_count + consecutive_frequent_score end
		if not is_valid then return nil end
	end
	if character_count == 0 then return nil end
	local score = frequent_count / character_count
	-- Japanese text is hardly ever written without kana.
	if is_japanese and kana_count / character_count < 0.05 then score = score * 0.65 end
	return score
end

-- UTF-16 and UTF-8 ------------------------------------------------------------------------------------------------

local function has_control_characters(decoded_text)
	--: is(decoded_text, String)
	--: returns(Boolean)
	return decoded_text:find("[%z\1-\8\14-\26\28-\31\127]") ~= nil
end
-- In UTF-16, the high byte of spaces, line feeds and Latin letters is 0, always at the same place in the code unit.
local function detect_utf16_without_mark(bytes, decode_text)
	--: is(bytes, String); is(decode_text, Function({ String, String }, { String }))
	--: returns(Optional(String))
	if not bytes:find("%z") then return nil end
	local sample = bytes:sub(1, 4096)
	sample = sample:sub(1, #sample - #sample % 2)
	for _, encoding_id in ipairs({ "utf-16le", "utf-16be" }) do
		local decoded_text = decode_text(sample, encoding_id)
		if not has_control_characters(decoded_text) and not decoded_text:find("\244\141[\160-\191]") and not decoded_text:find("\239\191[\190\191]") and decoded_text:find("[ \n]") then return encoding_id end
	end
	return nil
end
-- Returns whether a text is UTF-8 with some invalid bytes, such as a truncated log. Text in other encodings rarely has valid multi-byte
-- sequences of UTF-8.
local function is_mostly_utf8(sample)
	--: is(sample, String)
	--: returns(Boolean)
	local remaining_text, multibyte_character_count = sample:gsub("[\194-\223][\128-\191]", ""):gsub("[\224-\239][\128-\191][\128-\191]", ""), 0
	remaining_text = remaining_text:gsub("[\240-\244][\128-\191][\128-\191][\128-\191]", "")
	local _, invalid_byte_count = remaining_text:gsub("[\128-\255]", "")
	for _ in sample:gmatch("[\194-\244][\128-\191]+") do multibyte_character_count = multibyte_character_count + 1 end
	return multibyte_character_count > invalid_byte_count
end

local M = {}

-- Returns a function that takes the bytes of a text, and the user's language or nil, and returns the ID of an encoding.
-- decode_text(bytes, encoding_id): Decodes bytes to UTF-8, and represents invalid ones as described in lua/unicode/encodings.lua.
-- find_character(encoding_id, code): Returns the character for a two-byte code of a multi-byte encoding, or nil if there is none.
function M.create_encoding_guesser(decode_text, find_character)
	--: is(decode_text, Function({ String, String }, { String })); is(find_character, Function({ String, String }, { Optional(String) }))
	--: returns(Function({ String, Optional(String) }, { String }))
	return function(bytes, user_language)
		--: is(bytes, String); is(user_language, Optional(String))
		local utf16_encoding_id = detect_utf16_without_mark(bytes, decode_text)
		if utf16_encoding_id then return utf16_encoding_id end
		local sample = extract_non_ascii_lines(bytes)
		if json.is_utf8(sample) or is_mostly_utf8(sample) then return "utf-8" end
		local language_tag = (user_language or ""):gsub("_", "-")
		local usual_encoding_id = ENCODING_ID_BY_LANGUAGE[language_tag:match("^%a+%-%a+") or ""] or ENCODING_ID_BY_LANGUAGE[language_tag:match("^%a+") or ""] or WESTERN_ENCODING_ID
		local best_encoding_id, best_score = nil, MIN_MULTIBYTE_SCORE --: is(best_encoding_id, Optional(String)); is(best_score, Number)
		for _, encoding in ipairs(MULTIBYTE_ENCODINGS) do
			local score = score_multibyte_encoding(sample, encoding, find_character)
			if score and encoding.multibyte_encoding_id == usual_encoding_id then score = score + USER_LANGUAGE_BONUS end
			if score and score > best_score then best_encoding_id, best_score = encoding.multibyte_encoding_id, score end
		end
		best_score = best_score - MULTIBYTE_ADVANTAGE
		local text_by_encoding_id = {} --: is(text_by_encoding_id, Map(String, String))
		for _, letter_forms in ipairs(get_letter_forms()) do
			for _, encoding_id in ipairs(letter_forms.candidate_encoding_ids) do
				local decoded_text = text_by_encoding_id[encoding_id]
				if not decoded_text then
					decoded_text = decode_text(sample, encoding_id)
					text_by_encoding_id[encoding_id] = decoded_text
				end
				local score = score_letters(decoded_text, letter_forms) or (encoding_id == usual_encoding_id or encoding_id == WESTERN_ENCODING_ID) and NEUTRAL_SCORE or nil
				if score and encoding_id == "macintosh" then score = score - MACINTOSH_PENALTY end
				if score and encoding_id == usual_encoding_id then score = score + USER_LANGUAGE_BONUS end
				if score and score > (best_encoding_id and best_score or 0) then best_encoding_id, best_score = encoding_id, score end
			end
		end
		-- The text has only language-neutral characters, or no encoding is plausible.
		if not best_encoding_id then
			for _, encoding in ipairs(MULTIBYTE_ENCODINGS) do if encoding.multibyte_encoding_id == usual_encoding_id then return WESTERN_ENCODING_ID end end
			return usual_encoding_id
		end
		return best_encoding_id
	end
end

return M
