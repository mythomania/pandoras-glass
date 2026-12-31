-- Language tags (BCP 47, RFC 5646), with the likely subtags, aliases and
-- script names of the Unicode CLDR (text.language_data, made by
-- lua/text/from_cldr.lua).
--
-- lang.parse(tag) -> { language, script, region, variants (list), rest },
--   or nil when tag isn't a language tag. Subtags may be separated by "-"
--   or "_", and a POSIX locale name reads as its tag: the codeset (".UTF-8")
--   is dropped, and a modifier that is a script's English name (glibc's
--   "sr_RS@latin") gives the script. Case is as written; rest is what
--   follows the variants (extensions, private use), lower case.
-- lang.canonical(tag) -> string, or nil: the one form of every tag
--   equivalent to tag, as CLDR canonicalizes: canonical case, an extended
--   language subtag in place of its prefix ("zh-yue" -> "yue"), CLDR's
--   replacement for a deprecated or legacy language ("iw" -> "he", "sh" ->
--   "sr-Latn"), then likely subtags added and removed again (lang.minimize):
--   "zh-Hans" and "zh-Hans-CN" are "zh", "zh-Hant" is "zh-TW", "ja-JP" is
--   "ja", "sr-Latn" stays. A tag whose language CLDR doesn't know keeps its
--   subtags.
-- lang.maximize(tag) -> parsed tag (as parse, canonical), with the script
--   and region CLDR says are likely filled in where they are missing (UTS
--   #35 "Add Likely Subtags": "zh" -> zh-Hans-CN, "zh-TW" -> zh-Hant-TW,
--   "sr-ME" -> sr-Latn-ME); fields stay nil where CLDR knows nothing.
-- lang.minimize(tag) -> string, or nil: the shortest of language,
--   language-region and language-script (in that order) that maximizes to
--   what tag maximizes to (UTS #35 "Remove Likely Subtags"), with tag's
--   variants and extensions.
-- lang.format(t) -> string: a parsed tag written out.
-- lang.name(tag) -> the English name of the language ("eng" -> "English", "pt-BR" -> "Brazilian Portuguese"), or nil if CLDR has
--   none or the tag says that it's unknown ("und").
-- lang.script(tag) -> ISO 15924 tag of the script tag's text is written in,
--   or nil.
-- lang.covers(script, s) -> whether text of script s (as unicode.scripts
--   names it) is written in script: the same, or a part of
--   a writing system ISO 15924 defines as a union (Jpan: Han, Hiragana,
--   Katakana; Kore: Hangul, Han; Hanb: Han, Bopomofo) or as a variant of
--   Han (Hans, Hant).
local data = require("text.language_data")

--: Tag = { language = String, extlang = Optional(String), script = Optional(String), region = Optional(String), variants = List(String), rest = Optional(String) }

local M = {}

local function title(s)
	--: is(s, String)
	--: returns(String)
	return s:sub(1, 1):upper() .. s:sub(2):lower()
end

local function alpha(s, a, b)
	--: is(s, String)
	--: returns(Boolean)
	return #s >= a and #s <= b and s:find("^%a+$") ~= nil
end

local function digits(s, n)
	--: is(s, String)
	--: returns(Boolean)
	return #s == n and s:find("^%d+$") ~= nil
end

local function variant(s)
	--: is(s, String)
	--: returns(Boolean)
	return (#s >= 5 and #s <= 8 and s:find("^%w+$") ~= nil) or (#s == 4 and s:find("^%d%w%w%w$") ~= nil)
end

-- Unpacked data ---------------------------------------------------------------

local likely_table, alias_table, script_by_name, name_table = nil, nil, nil, nil

local function likely()
	if likely_table then return likely_table end
	local t = {}
	for suffix, langs in pairs(data.likely_groups) do
		for l in langs:gmatch("%S+") do t[l] = l .. "-" .. suffix end
	end
	for k, v in data.likely:gmatch("(%S+)=(%S+)") do t[k] = v end
	likely_table = t
	return t
end

local function aliases()
	if alias_table then return alias_table end
	local t = {}
	for k, v in data.aliases:gmatch("(%S+)=(%S+)") do t[k] = v end
	alias_table = t
	return t
end

-- ISO 15924 tags by lower-case English name ("latin" -> Latn).
local function scripts_by_name()
	if script_by_name then return script_by_name end
	local t = {}
	for code, name in data.scripts:gmatch("([^=|]+)=([^|]+)") do t[name:lower()] = code end
	script_by_name = t
	return t
end

local function names()
	if name_table then return name_table end
	local t = {}
	for code, name in data.names:gmatch("([^=|]+)=([^|]+)") do t[code] = name end
	name_table = t
	return t
end

-- Parsing ---------------------------------------------------------------------

function M.parse(tag)
	--: is(tag, Optional(String))
	--: returns(Optional(Tag))
	if not tag then return nil end
	local body, modifier = tag:match("^([^.@]*)[^@]*@?(.*)$")
	if not body or not modifier or body == "C" or body == "POSIX" then return nil end
	local parts = {}
	for p in body:gmatch("[^-_]+") do parts[#parts + 1] = p end
	local first = parts[1]
	if not first or not (alpha(first, 2, 3) or alpha(first, 5, 8)) then return nil end
	local t = { language = first, extlang = nil, script = nil, region = nil, variants = {}, rest = nil }
	--: is(t, Tag)
	local rest = nil
	for index = 2, #parts do
		local part = parts[index]
		if not part then break end
		if rest then
			rest[#rest + 1] = part:lower()
		elseif index == 2 and #first <= 3 and alpha(part, 3, 3) then
			t.extlang = part
		elseif not (t.script or t.region or t.variants[1]) and alpha(part, 4, 4) then
			t.script = part
		elseif not (t.region or t.variants[1]) and (alpha(part, 2, 2) or digits(part, 3)) then
			t.region = part
		elseif variant(part) then
			t.variants[#t.variants + 1] = part
		elseif #part == 1 then
			rest = { part:lower() }
		else
			return nil
		end
	end
	if rest then t.rest = table.concat(rest, "-") end
	if modifier ~= "" and not t.script then t.script = scripts_by_name()[modifier:lower()] end
	return t
end

function M.format(t)
	--: is(t, Tag)
	--: returns(String)
	local out = { t.language }
	if t.script then out[#out + 1] = t.script end
	if t.region then out[#out + 1] = t.region end
	for _, v in ipairs(t.variants) do out[#out + 1] = v end
	if t.rest then out[#out + 1] = t.rest end
	return table.concat(out, "-")
end

-- Canonical case, extended language subtag and aliases.
local function canonical(tag)
	local t = M.parse(tag)
	if not t then return nil end
	local c = { language = (t.extlang or t.language):lower(), extlang = nil, script = t.script and title(t.script),
		region = t.region and t.region:upper(), variants = {}, rest = t.rest }
	--: is(c, Tag)
	for i, v in ipairs(t.variants) do c.variants[i] = v:lower() end
	local replacement = aliases()[c.language]
	local r = replacement and M.parse(replacement)
	if r then
		c.language = r.language
		c.script = c.script or r.script
		c.region = c.region or r.region
	end
	return c
end


-- Likely subtags ----------------------------------------------------------------

function M.maximize(tag)
	local c = canonical(tag)
	if not c then return nil end
	local l, s, r = c.language, c.script, c.region
	local keys = {}
	if s and r then keys[#keys + 1] = l .. "-" .. s .. "-" .. r end
	if r then keys[#keys + 1] = l .. "-" .. r end
	if s then keys[#keys + 1] = l .. "-" .. s end
	keys[#keys + 1] = l
	if s and l ~= "und" then keys[#keys + 1] = "und-" .. s end
	local table_ = likely()
	for _, k in ipairs(keys) do
		local v = table_[k]
		local m = v and M.parse(v)
		if m then
			if l == "und" then c.language = m.language end
			c.script = c.script or m.script
			c.region = c.region or m.region
			return c
		end
	end
	return c
end

function M.minimize(tag)
	local m = M.maximize(tag)
	if not m then return nil end
	local function written(script, region, variants, rest)
		return M.format({ language = m.language, extlang = nil, script = script, region = region, variants = variants, rest = rest })
	end
	local function is_enough(script, region)
		local t = M.maximize(written(script, region, {}, nil))
		return t ~= nil and t.language == m.language and t.script == m.script and t.region == m.region
	end
	local script, region = m.script, m.region
	if script and region then
		if is_enough(nil, nil) then
			script, region = nil, nil
		elseif is_enough(nil, region) then
			script = nil
		elseif is_enough(script, nil) then
			region = nil
		end
	end
	return written(script, region, m.variants, m.rest)
end

function M.canonical(tag)
	local m = M.maximize(tag)
	if not m then return nil end
	if m.language == "und" or not (m.script and m.region) then
		local c = canonical(tag)
		return c and M.format(c)
	end
	return M.minimize(tag)
end

function M.name(tag)
	--: is(tag, String)
	--: returns(Optional(String))
	local c, known = canonical(tag), names()
	if not c or c.language == "und" then return nil end
	return c.region and known[c.language .. "-" .. c.region] or c.script and known[c.language .. "-" .. c.script] or known[c.language]
end

function M.script(tag)
	local m = M.maximize(tag)
	return m and m.script or nil
end

-- Writing systems ISO 15924 defines as unions of scripts, or as variants of
-- one.
local UNIONS = {
	Jpan = { Hani = true, Hira = true, Kana = true },
	Kore = { Hang = true, Hani = true },
	Hanb = { Hani = true, Bopo = true },
	Hans = { Hani = true },
	Hant = { Hani = true },
}

function M.covers(script, s)
	if not script or not s then return false end
	if script == s then return true end
	local u = UNIONS[script]
	return u ~= nil and u[s] == true
end

return M
