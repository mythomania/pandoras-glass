-- What a font face says of itself: its families, style and languages.
local lang = require("text.language")
local memories = require("bind.memory")

--: NameRecord = { id = Number, language = String, text = String }
--: Face = { names = Method({}, { List(NameRecord) }), meta = Method({ String }, { Optional(String) }) }

local M = {}

local floor = math.floor

-- The number at byte o, or nil when s ends before.
local function u16(s, o)
	--: is(s, String)
	--: returns(Optional(Number))
	local high, low = s:byte(o), s:byte(o + 1)
	return high and low and high * 256 + low
end
local function u32(s, o)
	local high, low = u16(s, o), u16(s, o + 2)
	return high and low and high * 65536 + low
end

-- A family name as names are compared.
function M.family_key(name)
	--: is(name, String)
	--: returns(String)
	return (name:lower():gsub("%s", ""))
end

-- OS/2 ulCodePageRange1 bits naming a language (with its script) or a
-- script alone.
local CODEPAGES = {
	[0] = "Latn", [1] = "Latn", [2] = "Cyrl", [3] = "Grek", [4] = "Latn", [5] = "Hebr", [6] = "Arab", [7] = "Latn",
	[8] = "vi", [16] = "th", [17] = "ja", [18] = "zh-Hans", [19] = "ko", [20] = "zh-Hant", [21] = "ko",
}

-- Whether all letters of a face are as wide as each other, by what it says of itself. os2: as for M.names. pitch: isFixedPitch of its post table, or nil.
function M.is_fixed(os2, pitch)
	--: is(os2, Optional(String)); is(pitch, Optional(memories.View))
	--: returns(Boolean)
	if pitch then for i = 0, pitch:size() - 1 do if pitch:get(i) ~= 0 then return true end end end
	-- PANOSE: Latin text, monospaced.
	return os2 ~= nil and os2:byte(33) == 2 and os2:byte(36) == 9
end

-- A face's families (English first), English style name and declared
-- languages ({ [tag] = strength: 3 meta design language, 2 localized
-- family name, 1 meta supported language or OS/2 code page }), from its
-- name, OS/2 (bytes, or nil) and meta tables.
function M.names(face, os2)
	--: is(face, Face)
	--: is(os2, Optional(String))
	--: returns(List(String), String, Map(String, Number))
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
	local version = os2 and #os2 >= 86 and u16(os2, 1)
	local bits = os2 and version and version >= 1 and u32(os2, 79)
	if bits then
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
