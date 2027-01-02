-- Implements the text-transform property (CSS Text 3).
local case_mappings = require("pages.text_transform_data")
local segmentation = require("unicode.segmentation")
local utf8 = require("unicode.utf8")

local M = {}


local function parse_case_mapping(lines)
	--: is(lines, List(String))
	--: returns(Map(String, String))
	local mapping = {}
	--: is(mapping, Map(String, String))
	for _, line in ipairs(lines) do
		for character, mapped_text in line:gmatch("([\194-\244][\128-\191]*)(%S+) ") do mapping[character] = mapped_text end
	end
	return mapping
end
local uppercase_mapping, lowercase_mapping = nil, nil
--: is(uppercase_mapping, Optional(Map(String, String))); is(lowercase_mapping, Optional(Map(String, String)))

local function get_primary_language(language)
	--: is(language, Optional(String))
	--: returns(String)
	return language and language:lower():match("^%a+") or ""
end

-- False for languages whose special case mappings we don't support: Greek drops accents, Lithuanian keeps dots, and Dutch treats IJ as one
-- letter.
function M.is_language_supported(language)
	--: is(language, Optional(String))
	--: returns(Boolean)
	local primary_language = get_primary_language(language)
	return primary_language ~= "el" and primary_language ~= "lt" and primary_language ~= "nl"
end

local function to_uppercase(text, has_dotted_i)
	--: is(text, String); is(has_dotted_i, Boolean)
	--: returns(String)
	if has_dotted_i then text = text:gsub("i", "\196\176") end
	text = text:upper()
	if not text:find("[\128-\255]") then return text end
	local mapping = uppercase_mapping or parse_case_mapping(case_mappings.upper)
	uppercase_mapping = mapping
	return (text:gsub("[\194-\244][\128-\191]*", mapping))
end

local function to_lowercase(text, has_dotted_i)
	--: is(text, String); is(has_dotted_i, Boolean)
	--: returns(String)
	if has_dotted_i then text = text:gsub("\196\176", "i"):gsub("I", "\196\177") end
	if text:find("\206\163", 1, true) then
		-- A sigma at the end of a word becomes "ς".
		text = text:gsub("([%a\128-\255])\206\163(.?)", function(before, after)
			--: is(before, String); is(after, String)
			if after == "" or not after:find("[%a\128-\255]") then return before .. "\207\130" .. after end
			return nil
		end)
	end
	text = text:lower()
	if not text:find("[\128-\255]") then return text end
	local mapping = lowercase_mapping or parse_case_mapping(case_mappings.lower)
	lowercase_mapping = mapping
	return (text:gsub("[\194-\244][\128-\191]*", mapping))
end

-- transform: "uppercase", "lowercase", "capitalize" or "none". previous_character: the one before the text, or "".
function M.apply(text, transform, language, previous_character)
	--: is(previous_character, String); is(text, String); is(transform, String); is(language, Optional(String))
	--: returns(String)
	if transform == "none" then return text end
	local primary_language = get_primary_language(language)
	local has_dotted_i = primary_language == "tr" or primary_language == "az"
	if transform == "uppercase" then return to_uppercase(text, has_dotted_i) end
	if transform == "lowercase" then return to_lowercase(text, has_dotted_i) end
	local code_points, offsets = utf8.decode_lossy(text)
	local word_boundaries, parts, previous_code_points = segmentation.find_word_boundaries(code_points), {}, utf8.decode_lossy(previous_character)
	local is_at_word_start = not (previous_code_points[1] and segmentation.is_letter_or_number(previous_code_points[1]))
	--: is(parts, List(String))
	for i, code_point in ipairs(code_points) do
		local start_byte = offsets[i] or 0
		local character = text:sub(start_byte + 1, offsets[i + 1] or #text)
		if is_at_word_start and segmentation.is_letter_or_number(code_point) then parts[i], is_at_word_start = to_uppercase(character, has_dotted_i), false else parts[i] = character end
		-- In browsers, a dot or colon ends a word, unlike in UAX #29.
		if word_boundaries[i] or code_point == 0x2E or code_point == 0x3A then is_at_word_start = true end
	end
	return table.concat(parts)
end

return M
