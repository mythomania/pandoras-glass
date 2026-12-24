-- Font faces and ordered font lists. A face is loaded once per file,
-- index and variation and shared: HarfBuzz shapes with it, draws its
-- outlines and paints its color glyphs. In a list, each code point is
-- drawn with the first face that has a glyph for it.
--
--   fonts(opts) -> { face, system_face, family_face, list }; opts:
--     hb: system.harfbuzz's functions
--     map_file(p) -> { ptr, size }, or nil and why: a font file's bytes
--     locale: the user's locale (a POSIX name or BCP 47 tag), whose
--       language decides among fonts for text that has none of its own
--     system: the system's fonts (text.system_fonts' database and
--       preferred), or nil to do without
local describe = require("text.font_names")
local lang = require("text.language")
local presentation = require("unicode.presentation_data")
local script = require("unicode.script")

local function variations_key(v)
	if not v then return "" end
	local keys = {}
	for t in pairs(v) do keys[#keys + 1] = t end
	table.sort(keys)
	for i, t in ipairs(keys) do keys[i] = t .. "=" .. v[t] end
	return table.concat(keys, ",")
end

-- The face's glyph for code point cp, or nil.
local function glyph(face, cp)
	local g = face.cmap[cp]
	if g == nil then
		g = face.font:glyph(cp) or false
		face.cmap[cp] = g
	end
	return g or nil
end

-- Languages ------------------------------------------------------------------

-- A language tag (BCP 47, POSIX locales too) as { lang, script, region,
-- tag }, the script and region filled in from CLDR's likely subtags where
-- the tag names none (text.language); nil for none.
local function parse_lang(tag)
	local m = lang.maximize(tag)
	if not m or m.language == "und" then return nil end
	return { lang = m.language, script = m.script, region = m.region,
		tag = lang.format({ language = m.language, script = m.script, region = m.region, variants = {} }) }
end

-- A face's language tags (text.system_fonts' langs keys: BCP 47 tags such as "ja"
-- or "zh-TW", meta ScriptLangTags, or a script alone such as "Latn" or
-- "und-Latn", which declares the script for any language) parsed.
local face_tags = setmetatable({}, { __mode = "k" })
local function tags_of(langs)
	local t = face_tags[langs]
	if t then return t end
	t = {}
	for tag, strength in pairs(langs) do
		local p
		if #tag == 4 and tag:match("^%u%l%l%l$") then
			p = { script = tag }
		elseif tag:lower():match("^und[-_]") then
			p = { script = lang.script(tag) }
		else
			p = parse_lang(tag)
		end
		if p and p.script then
			t[#t + 1] = { lang = p.lang, script = p.script, region = p.region, strength = strength }
		end
	end
	face_tags[langs] = t
	return t
end

-- How a face's declared languages suit text in language q of script s:
-- the strength of the best matching declaration (1..3, half a point more
-- where its region is the language's too: zh-TW over zh-HK for zh-Hant), 0
-- when it declares none for s, -1 when it declares only other languages
-- for s.
local function lang_score(langs, q, s)
	if not langs then return 0 end
	local best, other = 0, false
	for _, t in ipairs(tags_of(langs)) do
		if lang.covers(t.script, s) then
			if (t.lang == nil or t.lang == q.lang) and (lang.covers(q.script, s) and (t.script == q.script or lang.covers(t.script, q.script) or lang.covers(q.script, t.script))) then
				local score = t.strength + ((t.region ~= nil and t.region == q.region) and 0.5 or 0)
				if score > best then best = score end
			else
				other = true
			end
		end
	end
	if best > 0 then return best end
	return other and -1 or 0
end

-- The languages text is matched in, most important first: the text's own
-- (or nil), then that of locale.
local function languages(text_lang, locale)
	local out = {}
	for _, tag in ipairs({ text_lang or "", locale }) do
		local p = parse_lang(tag)
		if p and p.script then out[#out + 1] = p end
	end
	return out
end

-- Presentation ----------------------------------------------------------------

local pstarts, pvalues = presentation.starts, presentation.values
local function presentation_of(cp)
	local lo, hi = 1, #pstarts
	while lo < hi do
		local mid = math.floor((lo + hi + 1) / 2)
		if pstarts[mid] <= cp then lo = mid else hi = mid - 1 end
	end
	return pvalues[lo]
end
local EMOJI_PRESENTATION, IGNORABLE = 1, 2
local VS15, VS16 = 0xfe0e, 0xfe0f

local function ignorable(cp)
	return math.floor(presentation_of(cp) / IGNORABLE) % 2 == 1
end

-- Whether a cluster asks for a color (emoji) glyph: true, false (text
-- presentation asked for) or nil (no preference).
local function wants_color(cps, a, b)
	for k = a + 1, b do
		if cps[k] == VS16 then return true end
		if cps[k] == VS15 then return false end
	end
	if presentation_of(cps[a]) % 2 == EMOJI_PRESENTATION then return true end
	return nil
end

-- Font lists ------------------------------------------------------------------

local List = {}
List.__index = List

-- The families preferred for language q: { strong, weak }, each the rank by
-- family key.
local function preferred(self, q)
	local key = q and q.tag or ""
	local r = self.ranked[key]
	if not r then
		r = { strong = {}, weak = {} }
		for i, e in ipairs(self.preferred(q and q.tag or nil)) do
			local k = describe.family_key(e[1])
			local t = e[2] and r.strong or r.weak
			if not t[k] then t[k] = i end
		end
		self.ranked[key] = r
	end
	return r
end

-- System faces mapping code point cp.
local function covering(self, db, cp)
	local c = self.covering[cp]
	if not c then
		c = {}
		for _, f in ipairs(db.faces) do
			if f:has(cp) then c[#c + 1] = f end
		end
		self.covering[cp] = c
	end
	return c
end

local function covers(face, cps, a, b)
	if glyph(face, cps[a]) == nil then return false end
	for k = a + 1, b do
		if not ignorable(cps[k]) and glyph(face, cps[k]) == nil then return false end
	end
	return true
end

local function rec_covers(rec, cps, a, b)
	for k = a, b do
		if (k == a or not ignorable(cps[k])) and not rec:has(cps[k]) then return false end
	end
	return true
end

-- The best system face record for cluster a..b of script s, in run
-- a..run_end, for languages langs; color: wants_color's answer.
local function best_system(self, db, cps, a, b, run_end, s, langs, color)
	local best, best_key
	local want = self.weight
	local pref = preferred(self, langs[1])
	for _, rec in ipairs(covering(self, db, cps[a])) do
		if rec_covers(rec, cps, a, b) then
			local fam = describe.family_key(rec.families[1])
			local strong, weak = math.huge, math.huge
			for _, name in ipairs(rec.families) do
				local k = describe.family_key(name)
				strong = math.min(strong, pref.strong[k] or math.huge)
				weak = math.min(weak, pref.weak[k] or math.huge)
			end
			local run = 0
			for k = b + 1, run_end do
				if not rec:has(cps[k]) and not ignorable(cps[k]) then break end
				run = run + 1
			end
			local wdist
			local wght
			for _, ax in ipairs(rec.axes) do
				if ax[1] == "wght" then wght = ax end
			end
			if wght and want >= wght[2] and want <= wght[4] then wdist = 0 else wdist = math.abs((rec.weight or 400) - want) end
			local key = {
				-- Without a request, text presentation (UTS #51).
				(rec.color and true or false) == (color == true) and 0 or 1,
				strong,
			}
			for _, q in ipairs(langs) do
				if lang.covers(q.script, s) then key[#key + 1] = -lang_score(rec.langs, q, s) end
			end
			key[#key + 1] = weak
			key[#key + 1] = -run
			key[#key + 1] = wdist + (rec.italic and 1000 or 0) + math.abs((rec.width or 100) - 100)
			key[#key + 1] = fam
			key[#key + 1] = rec.file
			key[#key + 1] = rec.index
			local better = not best_key
			if not better then
				for i = 1, #key do
					if key[i] ~= best_key[i] then
						better = key[i] < best_key[i]
						break
					end
				end
			end
			if better then best, best_key = rec, key end
		end
	end
	return best
end

-- The languages a loaded face declares (as text.system_fonts has them).
local function face_langs(face)
	if not face.langs then
		local _, _, langs = describe.names(face.hb, face.hb:table("OS/2"))
		face.langs = langs
	end
	return face.langs
end

-- Whether a list face suits cluster a..b: it has its glyphs, the color
-- presentation asked for, and declares no language for script s other
-- than the text's.
local function suits(face, cps, a, b, s, langs, color)
	if not covers(face, cps, a, b) then return false end
	if color ~= nil and (face.color and true or false) ~= color then return false end
	for _, q in ipairs(langs) do
		if lang.covers(q.script, s) then return lang_score(face_langs(face), q, s) >= 0 end
	end
	return true
end

-- The face for each code point 1..n of cps: faces[k]. scripts[k] is the
-- script of code point k (ISO 15924, nil when unresolved), gb[k] true
-- when a grapheme cluster ends at k, language the text's language (BCP 47 or
-- nil). A cluster keeps one face. The list's faces come first wherever
-- they suit; a system face chosen for part of a run of one script is kept
-- for the rest of the run it covers.
function List:itemize(cps, n, scripts, gb, language, faces)
	faces = faces or {}
	local langs = languages(language, self.locale)
	local db
	local a = 1
	local current, current_script
	while a <= n do
		local b = a
		while b < n and not gb[b] do b = b + 1 end
		local s = scripts[a]
		local color = wants_color(cps, a, b)
		local f
		for _, face in ipairs(self.faces) do
			if suits(face, cps, a, b, s, langs, color) then
				f = face
				break
			end
		end
		if not f and current and s == current_script and covers(current, cps, a, b)
			and (color == nil or (current.color and true or false) == color) then
			f = current
		end
		if not f then
			db = db or self.database()
			local run_end = b
			while run_end < n and scripts[run_end + 1] == s do run_end = run_end + 1 end
			local rec = best_system(self, db, cps, a, b, run_end, s, langs, color)
			if rec then f = self.system_face(rec, self.weight) end
			if not f then
				-- Nothing suits: anything that has the glyphs, else the
				-- primary face's missing glyph.
				for _, face in ipairs(self.faces) do
					if covers(face, cps, a, b) then
						f = face
						break
					end
				end
				local last = self.last
				f = f or (last and covers(last, cps, a, b) and last) or self.faces[1]
			end
			current, current_script = f, s
		end
		for k = a, b do faces[k] = f end
		a = b + 1
	end
	return faces
end

return function(opts)
	local M = {}
	local faces, files = {}, {}
	local next_id = 0

	-- The face at index (from 0, default 0) of a font file (TrueType,
	-- OpenType or a collection), at variation axis values variations (e.g.
	-- { wght = 400 }, nil for the defaults): { id, file, index, variations,
	-- hb (system.harfbuzz face), font (its font at one unit per font unit),
	-- units (per em), ascender, descender (negative), line_gap (font units),
	-- color (true when it has color glyphs), cmap and ink (what is
	-- known of its glyphs, by code point and glyph) }. Returns nil plus a
	-- message when the file can't be used.
	function M.face(file, index, variations)
		index = index or 0
		local key = file .. "\0" .. index .. "\0" .. variations_key(variations)
		local f = faces[key]
		if f then return f end
		local data = files[file]
		if not data then
			local err
			data, err = opts.map_file(file)
			if not data then return nil, err end
			files[file] = data
		end
		local ok, hbface = pcall(opts.hb.face, data.ptr, index, data.size)
		if not ok then return nil, file .. ": " .. tostring(hbface) end
		if hbface.glyph_count == 0 then return nil, file .. " has no glyphs (not a font file HarfBuzz reads)" end
		local font = opts.hb.font(hbface, hbface.upem, variations)
		local metrics = font:extents("ltr")
		next_id = next_id + 1
		f = {
			id = next_id, file = file, index = index, variations = variations, hb = hbface, font = font,
			units = hbface.upem, ascender = metrics.ascender, descender = metrics.descender, line_gap = metrics.line_gap,
			color = hbface.color.paint or hbface.color.layers or hbface.color.png, cmap = {}, ink = {},
		}
		faces[key] = f
		return f
	end

	-- The loaded face (as face gives it) of a system face record
	-- (text.system_fonts) at weight (default 400) when it varies in
	-- weight.
	function M.system_face(rec, weight)
		local v
		weight = weight or 400
		for _, a in ipairs(rec.axes) do
			if a[1] == "wght" and a[3] ~= weight then v = { wght = math.max(a[2], math.min(a[4], weight)) } end
		end
		local f = M.face(rec.file, rec.index, v)
		if f then f.langs = rec.langs end
		return f
	end

	-- The upright face of a family of the system's nearest to regular weight,
	-- or nil when there is no such family.
	function M.family_face(family)
		if not opts.system then return nil end
		local best, key
		for _, rec in ipairs(opts.system.database().by_family[describe.family_key(family)] or {}) do
			local wdist = math.abs((rec.weight or 400) - 400)
			for _, a in ipairs(rec.axes) do
				if a[1] == "wght" and a[2] <= 400 and a[4] >= 400 then wdist = 0 end
			end
			local k = (rec.italic and 10000 or 0) + math.abs((rec.width or 100) - 100) * 10 + wdist
			if not key or k < key then best, key = rec, k end
		end
		return best and M.system_face(best) or nil
	end

	local function no_system() return { faces = {}, by_family = {} } end
	local function no_preference() return {} end

	-- An ordered font list from faces (at least one); the first is primary:
	-- it gives the metrics of empty lines. more (optional):
	--   system: true to fall back on the system's faces (scanned when first
	--     needed)
	--   last: the face of last resort, after the system's
	--   weight: the weight system faces are wanted at (default 400)
	-- Text is drawn with the list's faces in order where they suit it,
	-- falling back to the system's faces that suit it best, then to last.
	function M.list(list, more)
		assert(#list > 0, "a font list needs a face")
		more = more or {}
		local system = more.system and opts.system
		return setmetatable({
			faces = list, last = more.last, weight = more.weight or 400, locale = opts.locale, system_face = M.system_face,
			database = system and system.database or no_system, preferred = system and system.preferred or no_preference,
			covering = {}, ranked = {},
		}, List)
	end

	return M
end
