-- What the tables of a font face say about it: its families, style and languages.
local lang = require("text.language")
local memories = require("bind.memory")

--: NameRecord = { name_id = Number, language = String, text = String }
--: NamedFace = { list_name_records = Method({}, { List(NameRecord) }), read_meta_entry = Method({ String }, { Optional(String) }) }

local M = {}

local floor = math.floor

-- Returns nil if the bytes end before. Positions are from 1.
local function read_uint16(bytes, position)
	--: is(bytes, String)
	--: returns(Optional(Number))
	local high, low = bytes:byte(position), bytes:byte(position + 1)
	return high and low and high * 256 + low
end
local function read_uint32(bytes, position)
	local high, low = read_uint16(bytes, position), read_uint16(bytes, position + 2)
	return high and low and high * 65536 + low
end

-- Returns the form in which two names of a family are compared.
function M.get_family_key(name)
	--: is(name, String)
	--: returns(String)
	return (name:lower():gsub("%s", ""))
end

-- The bits of ulCodePageRange1 in the OS/2 table that stand for a language or a script.
local LANGUAGE_BY_CODE_PAGE_BIT = {
	[0] = "Latn", [1] = "Latn", [2] = "Cyrl", [3] = "Grek", [4] = "Latn", [5] = "Hebr", [6] = "Arab", [7] = "Latn",
	[8] = "vi", [16] = "th", [17] = "ja", [18] = "zh-Hans", [19] = "ko", [20] = "zh-Hant", [21] = "ko",
}

-- Returns whether the tables say that all characters have the same width. os2_table: Its bytes, or nil. is_fixed_pitch_bytes: The field
-- isFixedPitch of the post table, or nil.
function M.is_monospaced(os2_table, is_fixed_pitch_bytes)
	--: is(os2_table, Optional(String)); is(is_fixed_pitch_bytes, Optional(memories.View))
	--: returns(Boolean)
	if is_fixed_pitch_bytes then for i = 0, is_fixed_pitch_bytes:size() - 1 do if is_fixed_pitch_bytes:get(i) ~= 0 then return true end end end
	-- PANOSE: Latin text, monospaced.
	return os2_table ~= nil and os2_table:byte(33) == 2 and os2_table:byte(36) == 9
end

-- Returns the families, first the English names, the English style name or "", and how strongly the face declares each language: 3 for a
-- design language of the meta table, 2 for a localized family name, and 1 for a supported language of the meta table or a code page of the
-- OS/2 table.
-- os2_table: Its bytes, or nil.
function M.read_names(face, os2_table)
	--: is(face, NamedFace)
	--: is(os2_table, Optional(String))
	--: returns(List(String), String, Map(String, Number))
	local families, localized_families, strength_by_language = {}, {}, {}
	local is_family_listed = {}
	local style_name
	local name_records = face:list_name_records()
	-- English names come first, as in fontconfig.
	for _, name_id in ipairs({ 16, 1, 21 }) do
		for _, name_record in ipairs(name_records) do
			if name_record.name_id == name_id and name_record.text ~= "" then
				local lowercase_name = name_record.text:lower()
				local is_english = name_record.language == "" or name_record.language:match("^en")
				if not is_family_listed[lowercase_name] then
					is_family_listed[lowercase_name] = true
					local target_families = is_english and families or localized_families
					target_families[#target_families + 1] = name_record.text
				end
				if not is_english then
					-- The language comes from a Windows LCID. Its region distinguishes zh-TW (Traditional) from zh-CN (Simplified).
					local language = lang.canonicalize(name_record.language)
					if language then strength_by_language[language] = math.max(strength_by_language[language] or 0, 2) end
				end
			end
		end
	end
	for _, name_id in ipairs({ 17, 2 }) do
		for _, name_record in ipairs(name_records) do
			if not style_name and name_record.name_id == name_id and (name_record.language == "" or name_record.language:match("^en")) then style_name = name_record.text end
		end
	end
	for _, family_name in ipairs(localized_families) do families[#families + 1] = family_name end
	local os2_version = os2_table and #os2_table >= 86 and read_uint16(os2_table, 1)
	local code_page_range = os2_table and os2_version and os2_version >= 1 and read_uint32(os2_table, 79)
	if code_page_range then
		for code_page_bit, language in pairs(LANGUAGE_BY_CODE_PAGE_BIT) do
			if floor(code_page_range / 2 ^ code_page_bit) % 2 == 1 then strength_by_language[language] = math.max(strength_by_language[language] or 0, 1) end
		end
	end
	for meta_tag, strength in pairs({ dlng = 3, slng = 1 }) do
		local meta_value = face:read_meta_entry(meta_tag)
		for language_tag in (meta_value or ""):gmatch("[^,%s]+") do
			strength_by_language[language_tag] = math.max(strength_by_language[language_tag] or 0, strength)
		end
	end
	return families, style_name or "", strength_by_language
end

return M
