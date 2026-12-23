-- What a font face says of itself: its families, style and languages.
local lang = require("text.language")

local M = {}

local floor = math.floor

local function u16(s, o) return s:byte(o) * 256 + s:byte(o + 1) end
local function u32(s, o) return u16(s, o) * 65536 + u16(s, o + 2) end

-- A family name as names are compared.
function M.family_key(name)
	return (name:lower():gsub("%s", ""))
end

-- OS/2 ulCodePageRange1 bits naming a language (with its script) or a
-- script alone.
local CODEPAGES = {
	[0] = "Latn", [1] = "Latn", [2] = "Cyrl", [3] = "Grek", [4] = "Latn", [5] = "Hebr", [6] = "Arab", [7] = "Latn",
	[8] = "vi", [16] = "th", [17] = "ja", [18] = "zh-Hans", [19] = "ko", [20] = "zh-Hant", [21] = "ko",
}

-- A face's families (English first), English style name and declared
-- languages ({ [tag] = strength: 3 meta design language, 2 localized
-- family name, 1 meta supported language or OS/2 code page }), from its
-- name, OS/2 (bytes, or nil) and meta tables.
function M.names(face, os2)
	local families, localized, langs = {}, {}, {}
	local seen = {}
	local style
	local names = face:names()
	-- English names first, as fontconfig lists them.
	for _, id in ipairs({ 16, 1, 21 }) do
		for _, e in ipairs(names) do
			if e.id == id and e.text ~= "" then
				local key = e.text:lower()
				local english = e.language == "" or e.language:match("^en")
				if not seen[key] then
					seen[key] = true
					local list = english and families or localized
					list[#list + 1] = e.text
				end
				if not english then
					-- BCP 47 from the Windows LCID; its region tells zh-TW
					-- (Traditional) from zh-CN (Simplified).
					local l = lang.canonical(e.language)
					if l then langs[l] = math.max(langs[l] or 0, 2) end
				end
			end
		end
	end
	for _, id in ipairs({ 17, 2 }) do
		for _, e in ipairs(names) do
			if not style and e.id == id and (e.language == "" or e.language:match("^en")) then style = e.text end
		end
	end
	for _, name in ipairs(localized) do families[#families + 1] = name end
	if os2 and #os2 >= 86 and u16(os2, 1) >= 1 then
		local bits = u32(os2, 79)
		for b, l in pairs(CODEPAGES) do
			if floor(bits / 2 ^ b) % 2 == 1 then langs[l] = math.max(langs[l] or 0, 1) end
		end
	end
	for t, strength in pairs({ dlng = 3, slng = 1 }) do
		local v = face:meta(t)
		for tagv in (v or ""):gmatch("[^,%s]+") do
			langs[tagv] = math.max(langs[tagv] or 0, strength)
		end
	end
	return families, style or "", langs
end

return M
