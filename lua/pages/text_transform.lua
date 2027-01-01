-- Capitals and small letters: text-transform of CSS Text 3.
--
--   casing.changed(text, how, language, before) -> the text. how: "uppercase", "lowercase", "capitalize" or "none". before: the letter before it, or ""
--   casing.is_known(language) -> whether its letters change as those of most. Greek leaves out accents, Lithuanian keeps dots, and Dutch takes IJ for one letter, which isn't done
local data = require("pages.text_transform_data")
local segment = require("unicode.segmentation")
local utf8 = require("unicode.utf8")

local M = {}


local function table_of(lines)
	--: is(lines, List(String))
	--: returns(Map(String, String))
	local all = {}
	--: is(all, Map(String, String))
	for _, line in ipairs(lines) do
		for from, to in line:gmatch("([\194-\244][\128-\191]*)(%S+) ") do all[from] = to end
	end
	return all
end
local uppers, lowers = nil, nil
--: is(uppers, Optional(Map(String, String))); is(lowers, Optional(Map(String, String)))

local function main(language)
	--: is(language, Optional(String))
	--: returns(String)
	return language and language:lower():match("^%a+") or ""
end

function M.is_known(language)
	--: is(language, Optional(String))
	--: returns(Boolean)
	local own = main(language)
	return own ~= "el" and own ~= "lt" and own ~= "nl"
end

local function upper(text, is_dotted)
	--: is(text, String); is(is_dotted, Boolean)
	--: returns(String)
	if is_dotted then text = text:gsub("i", "\196\176") end
	text = text:upper()
	if not text:find("[\128-\255]") then return text end
	local all = uppers or table_of(data.upper)
	uppers = all
	return (text:gsub("[\194-\244][\128-\191]*", all))
end

local function lower(text, is_dotted)
	--: is(text, String); is(is_dotted, Boolean)
	--: returns(String)
	if is_dotted then text = text:gsub("\196\176", "i"):gsub("I", "\196\177") end
	if text:find("\206\163", 1, true) then
		-- A sigma at the end of a word: after a letter, and with none after it.
		text = text:gsub("([%a\128-\255])\206\163(.?)", function(before, after)
			--: is(before, String); is(after, String)
			if after == "" or not after:find("[%a\128-\255]") then return before .. "\207\130" .. after end
			return nil
		end)
	end
	text = text:lower()
	if not text:find("[\128-\255]") then return text end
	local all = lowers or table_of(data.lower)
	lowers = all
	return (text:gsub("[\194-\244][\128-\191]*", all))
end

function M.apply(text, how, language, before)
	--: is(before, String); is(text, String); is(how, String); is(language, Optional(String))
	--: returns(String)
	if how == "none" then return text end
	local own = main(language)
	local is_dotted = own == "tr" or own == "az"
	if how == "uppercase" then return upper(text, is_dotted) end
	if how == "lowercase" then return lower(text, is_dotted) end
	local cps, offsets = utf8.decode_lossy(text)
	local ends, out, last = segment.find_word_boundaries(cps), {}, utf8.decode_lossy(before)
	local is_first = not (last[1] and segment.is_letter_or_number(last[1]))
	--: is(out, List(String))
	for i, cp in ipairs(cps) do
		local from = offsets[i] or 0
		local letter = text:sub(from + 1, offsets[i + 1] or #text)
		if is_first and segment.is_letter_or_number(cp) then out[i], is_first = upper(letter, is_dotted), false else out[i] = letter end
		-- To browsers, a dot or colon ends a word, unlike in UAX 29.
		if ends[i] or cp == 0x2E or cp == 0x3A then is_first = true end
	end
	return table.concat(out)
end

return M
