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

local huge = math.huge

--: Pixels = Map(Number, Number)
--: Colors = { paint = Boolean, layers = Boolean, png = Boolean }
--: HbFace = { upem = Number, glyph_count = Number, color = Colors, table = Method({ String }, { Optional(String) }), names = Method({}, { List(describe.Name) }), meta = Method({ String }, { Optional(String) }) }
--: extends(HbFace, describe.Face)
--: Extents = { ascender = Number, descender = Number, line_gap = Number }
--: Font = { glyph = Method({ Number }, { Optional(Number) }), extents = Method({ String }, { Extents }) }
--: Variations = Map(String, Number)
--: HarfBuzz = { face = Function({ Pixels, Number, Number }, { HbFace }), font = Function({ HbFace, Number, Optional(Variations) }, { Font }) }
--: Box = { x0 = Number, y0 = Number, x1 = Number, y1 = Number }
-- langs: the languages it declares, as text.system_fonts has them; nil until
-- asked for. has: whether it has a glyph for a code point, once asked. ink:
-- the ink boxes of glyphs, once asked, in font units.
--: Face = { id = Number, file = String, index = Number, variations = Optional(Variations), hb = HbFace, font = Font, units = Number, ascender = Number, descender = Number, line_gap = Number, color = Boolean, has = Map(Number, Boolean), ink = Map(Number, Box), langs = Optional(Map(String, Number)) }

--: Axis = { tag = String, min = Number, default = Number, max = Number }
--: Record = { file = String, index = Number, families = List(String), weight = Number, width = Number, italic = Boolean, langs = Map(String, Number), color = Boolean, axes = List(Axis), has = Method({ Number }, { Boolean }) }
--: Database = { faces = List(Record), by_family = Map(String, List(Record)) }
-- A family, and whether it is preferred strongly.
--: Preference = { String, Boolean }
--: System = { database = Function({}, { Database }), preferred = Function({ Optional(String) }, { List(Preference) }) }
--: Mapped = { ptr = Pixels, size = Number }
--: Options = { hb = HarfBuzz, map_file = Function({ String }, { Optional(Mapped), Optional(String) }), locale = String, system = Optional(System) }

local function variations_key(variations)
	--: is(variations, Optional(Variations))
	local values = {}
	for tag, value in pairs(variations or {}) do values[#values + 1] = tag .. "=" .. value end
	table.sort(values)
	return table.concat(values, ",")
end

local function has_glyph(face, cp)
	--: is(face, Face)
	local has = face.has[cp]
	if has == nil then
		has = face.font:glyph(cp) ~= nil
		face.has[cp] = has
	end
	return has
end

-- Languages ------------------------------------------------------------------

--: Language = { lang = String, script = String, region = Optional(String), tag = String }
-- What a face declares: a language in a script, or the script for any language.
--: Declared = { lang = Optional(String), script = String, region = Optional(String), strength = Number }

-- A language tag (BCP 47, POSIX locales too) parsed, the script and region
-- filled in from CLDR's likely subtags where the tag names none
-- (text.language); nil for none, or when no script is known for it.
local function parse_lang(tag)
	local m = lang.maximize(tag)
	if not m or m.language == "und" or not m.script then return nil end
	return { lang = m.language, script = m.script, region = m.region,
		tag = lang.format({ language = m.language, extlang = nil, script = m.script, region = m.region, variants = {}, rest = nil }) }
end
--: is_function(parse_lang, { String }, { Optional(Language) })

-- A face's language tags (text.system_fonts' langs keys: BCP 47 tags such as "ja"
-- or "zh-TW", meta ScriptLangTags, or a script alone such as "Latn" or
-- "und-Latn", which declares the script for any language) parsed.
local function parse_declared(langs)
	--: is(langs, Map(String, Number))
	local declared = {}
	--: is(declared, List(Declared))
	for tag, strength in pairs(langs) do
		local script_alone = tag:match("^%u%l%l%l$") or tag:lower():match("^und[-_]") and lang.script(tag)
		local q = not script_alone and parse_lang(tag)
		if script_alone then
			declared[#declared + 1] = { lang = nil, script = script_alone, region = nil, strength = strength }
		elseif q then
			declared[#declared + 1] = { lang = q.lang, script = q.script, region = q.region, strength = strength }
		end
	end
	return declared
end

-- How the languages a face declares suit text in language q of script s,
-- which q is written in: the strength of the best matching declaration
-- (1..3, half a point more where its region is the language's too: zh-TW
-- over zh-HK for zh-Hant), 0 when it declares none for s, -1 when it
-- declares only other languages for s.
local function lang_score(declared, q, s)
	--: is(declared, List(Declared))
	--: is(q, Language)
	local best, other = 0, false
	for _, t in ipairs(declared) do
		if lang.covers(t.script, s) then
			if (not t.lang or t.lang == q.lang) and (lang.covers(t.script, q.script) or lang.covers(q.script, t.script)) then
				best = math.max(best, t.strength + (t.region and t.region == q.region and 0.5 or 0))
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
	--: is(text_lang, Optional(String))
	local out = {}
	--: is(out, List(Language))
	out[1] = text_lang and parse_lang(text_lang)
	out[#out + 1] = parse_lang(locale)
	return out
end

-- Presentation ----------------------------------------------------------------

local pstarts, pvalues = presentation.starts, presentation.values
local function presentation_of(cp)
	local lo, hi = 1, #pstarts
	while lo < hi do
		local mid = math.floor((lo + hi + 1) / 2)
		local start = pstarts[mid]
		if start and start <= cp then lo = mid else hi = mid - 1 end
	end
	return pvalues[lo] or 0
end
local EMOJI_PRESENTATION, IGNORABLE = 1, 2
local VS15, VS16 = 0xfe0e, 0xfe0f

local function ignorable(cp)
	return math.floor(presentation_of(cp) / IGNORABLE) % 2 == 1
end

-- Font lists ------------------------------------------------------------------

-- What a grapheme cluster asks of a face. needs: the code points it has to
-- have, the first and those after it that aren't ignorable; color: whether a
-- color (emoji) glyph is wanted, or nil for no preference; script: ISO 15924,
-- or nil when unresolved.
--: Cluster = { needs = List(Number), color = Optional(Boolean), script = Optional(String) }

--: Ranks = Map(String, Number)
-- The rank of each preferred family, by family key.
--: Ranked = { strong = Ranks, weak = Ranks }

local FontList = {}
FontList.__index = FontList

-- The families preferred for language q.
local function preferred(self, q)
	--: is(self, FontList)
	--: is(q, Optional(Language))
	local tag = q and q.tag
	local r = self.ranked[tag or ""]
	if not r then
		r = { strong = {}, weak = {} }
		for i, e in ipairs(self.preferred(tag)) do
			local k = describe.family_key(e[1])
			local ranks = e[2] and r.strong or r.weak
			ranks[k] = ranks[k] or i
		end
		self.ranked[tag or ""] = r
	end
	return r
end

local function rank(families, ranks)
	--: is(families, List(String))
	--: is(ranks, Ranks)
	local best = huge
	for _, name in ipairs(families) do best = math.min(best, ranks[describe.family_key(name)] or huge) end
	return best
end

-- System faces mapping code point cp.
local function covering(self, cp)
	--: is(self, FontList)
	local c = self.covering[cp]
	if not c then
		c = {}
		for _, f in ipairs(self.database().faces) do
			if f:has(cp) then c[#c + 1] = f end
		end
		self.covering[cp] = c
	end
	return c
end

local function covers(face, needs)
	--: is(needs, List(Number))
	for _, cp in ipairs(needs) do
		if not has_glyph(face, cp) then return false end
	end
	return true
end

-- Those of records with the least cost.
local function least(records, cost)
	if #records < 2 then return records end
	local best, lowest = {}, huge
	for _, rec in ipairs(records) do
		local c = cost(rec)
		if c < lowest then best, lowest = {}, c end
		if c == lowest then best[#best + 1] = rec end
	end
	return best
end
--: is_function(least, { List(Record), Function({ Record }, { Number }) }, { List(Record) })

local function weight_distance(rec, want)
	--: is(rec, Record)
	for _, axis in ipairs(rec.axes) do
		if axis.tag == "wght" and want >= axis.min and want <= axis.max then return 0 end
	end
	return math.abs(rec.weight - want)
end

-- An order of faces that nothing else tells apart.
local function comes_first(a, b)
	local x, y = describe.family_key(a.families[1] or ""), describe.family_key(b.families[1] or "")
	if x ~= y then return x < y end
	if a.file ~= b.file then return a.file < b.file end
	return a.index < b.index
end
--: is_function(comes_first, { Record, Record }, { Boolean })

-- The best system face record for a cluster that text of the same script
-- follows (from code point after of cps on), for languages langs, or nil.
local function best_system(self, cluster, cps, scripts, after, langs)
	--: is(self, FontList)
	--: is(cluster, Cluster)
	--: is(scripts, Map(Number, String))
	--: is(langs, List(Language))
	local base, s = cluster.needs[1], cluster.script
	local records = {}
	for _, rec in ipairs(base and covering(self, base) or {}) do
		local has_all = true
		for _, cp in ipairs(cluster.needs) do has_all = has_all and rec:has(cp) end
		if has_all then records[#records + 1] = rec end
	end
	-- Without a request, text presentation (UTS #51).
	records = least(records, function(rec) return rec.color == (cluster.color == true) and 0 or 1 end)
	local pref = preferred(self, langs[1])
	records = least(records, function(rec) return rank(rec.families, pref.strong) end)
	for _, q in ipairs(langs) do
		if lang.covers(q.script, s) then
			records = least(records, function(rec) return -lang_score(self.declared(rec.langs), q, s) end)
		end
	end
	records = least(records, function(rec) return rank(rec.families, pref.weak) end)
	records = least(records, function(rec)
		local k = after
		local cp = cps[k]
		while cp and scripts[k] == s and (rec:has(cp) or ignorable(cp)) do
			k = k + 1
			cp = cps[k]
		end
		return after - k
	end)
	records = least(records, function(rec)
		return weight_distance(rec, self.weight) + (rec.italic and 1000 or 0) + math.abs(rec.width - 100)
	end)
	table.sort(records, comes_first)
	return records[1]
end

-- The languages a loaded face declares.
local function face_langs(face)
	--: is(face, Face)
	local langs = face.langs
	if not langs then
		local _, _, named = describe.names(face.hb, face.hb:table("OS/2"))
		langs = named
		face.langs = named
	end
	return langs
end

-- Whether a list face suits a cluster: it has its glyphs, the color
-- presentation asked for, and declares no language for the cluster's script
-- other than the text's.
local function suits(self, face, cluster, langs)
	--: is(self, FontList)
	--: is(face, Face)
	--: is(cluster, Cluster)
	--: is(langs, List(Language))
	if not covers(face, cluster.needs) then return false end
	if cluster.color ~= nil and face.color ~= cluster.color then return false end
	for _, q in ipairs(langs) do
		if lang.covers(q.script, cluster.script) then
			return lang_score(self.declared(face_langs(face)), q, cluster.script) >= 0
		end
	end
	return true
end

-- The face for each code point of cps: faces[k]. scripts[k] is the script
-- of code point k (ISO 15924, nil when unresolved), gb[k] true when a
-- grapheme cluster ends at k, language the text's language (BCP 47 or
-- nil). A cluster keeps one face. The list's faces come first wherever
-- they suit; a system face chosen for part of a run of one script is kept
-- for the rest of the run it covers.
function FontList:itemize(cps, scripts, gb, language)
	--: is(cps, List(Number))
	--: is(scripts, Map(Number, String))
	local faces = {}
	local langs = languages(language, self.locale)
	local current, current_script = nil, nil

	local function choose(cluster, after)
		--: is(cluster, Cluster)
		for _, face in ipairs(self.faces) do
			if suits(self, face, cluster, langs) then return face end
		end
		local kept = current
		if kept and cluster.script == current_script and covers(kept, cluster.needs)
			and (cluster.color == nil or kept.color == cluster.color) then
			return kept
		end
		local rec = best_system(self, cluster, cps, scripts, after, langs)
		local found = rec and self.system_face(rec, self.weight)
		-- Nothing suits: anything that has the glyphs, else the primary
		-- face's missing glyph.
		for _, face in ipairs(self.faces) do
			if not found and covers(face, cluster.needs) then found = face end
		end
		local last = self.last
		if not found and last and covers(last, cluster.needs) then found = last end
		current, current_script = found or self.primary, cluster.script
		return found or self.primary
	end

	local cluster = { needs = {}, color = nil, script = nil }
	--: is(cluster, Cluster)
	local first, selector = 1, nil
	for k, cp in ipairs(cps) do
		local kind = presentation_of(cp)
		if k == first then
			cluster.needs[1] = cp
			cluster.script = scripts[k]
			cluster.color = kind % 2 == EMOJI_PRESENTATION or nil
			selector = nil
		else
			if math.floor(kind / IGNORABLE) % 2 == 0 then cluster.needs[#cluster.needs + 1] = cp end
			if not selector and (cp == VS15 or cp == VS16) then
				selector = cp
				cluster.color = cp == VS16
			end
		end
		if gb[k] or k == #cps then
			local face = choose(cluster, k + 1)
			for i = first, k do faces[i] = face end
			for i = 2, #cluster.needs do cluster.needs[i] = nil end
			first = k + 1
		end
	end
	return faces
end

return function(opts)
	--: is(opts, Options)
	local M = {}
	local faces, files = {}, {}
	local next_id = 0

	-- By the languages of a face, which are kept as long as this is.
	local parsed = {}
	--: is(parsed, Map(Map(String, Number), List(Declared)))
	local function declared(langs)
		local list = parsed[langs]
		if not list then
			list = parse_declared(langs)
			parsed[langs] = list
		end
		return list
	end

	local function open_face(data, index)
		--: is(data, Mapped)
		return attempt(function() return opts.hb.face(data.ptr, index, data.size) end)
	end

	-- The face at index (from 0, default 0) of a font file (TrueType,
	-- OpenType or a collection), at variation axis values variations (e.g.
	-- { wght = 400 }, nil for the defaults): { id, file, index, variations,
	-- hb (system.harfbuzz face), font (its font at one unit per font unit),
	-- units (per em), ascender, descender (negative), line_gap (font units),
	-- color (whether it has color glyphs), has and ink (what is
	-- known of its glyphs, by code point and glyph) }. Returns nil plus a
	-- message when the file can't be used.
	function M.face(file, index, variations)
		--: is(file, String)
		--: is(index, Optional(Number))
		local at = index or 0
		local key = file .. "\0" .. at .. "\0" .. variations_key(variations)
		local f = faces[key]
		if f then return f end
		local data = files[file]
		if not data then
			local mapped, err = opts.map_file(file)
			if not mapped then return nil, err end
			data = mapped
			files[file] = data
		end
		local hbface, why = open_face(data, at)
		if not hbface then return nil, table.concat({ file, why }, ": ") end
		if hbface.glyph_count == 0 then return nil, file .. " has no glyphs (not a font file HarfBuzz reads)" end
		local font = opts.hb.font(hbface, hbface.upem, variations)
		local metrics = font:extents("ltr")
		next_id = next_id + 1
		f = {
			id = next_id, file = file, index = at, variations = variations, hb = hbface, font = font,
			units = hbface.upem, ascender = metrics.ascender, descender = metrics.descender, line_gap = metrics.line_gap,
			color = hbface.color.paint or hbface.color.layers or hbface.color.png, has = {}, ink = {}, langs = nil,
		}
		--: is(f, Face)
		faces[key] = f
		return f
	end

	-- The loaded face (as face gives it) of a system face record
	-- (text.system_fonts) at weight (default 400) when it varies in
	-- weight.
	function M.system_face(rec, weight)
		--: is(rec, Record)
		--: is(weight, Optional(Number))
		local want = weight or 400
		local variations = nil
		for _, axis in ipairs(rec.axes) do
			if axis.tag == "wght" and axis.default ~= want then
				variations = { wght = math.max(axis.min, math.min(axis.max, want)) }
			end
		end
		local f = M.face(rec.file, rec.index, variations)
		if f then f.langs = rec.langs end
		return f
	end

	-- The upright face of a family of the system's nearest to regular weight,
	-- or nil when there is no such family.
	function M.family_face(family)
		local system = opts.system
		if not system then return nil end
		local records = system.database().by_family[describe.family_key(family)] or {}
		records = least(records, function(rec)
			return (rec.italic and 10000 or 0) + math.abs(rec.width - 100) * 10 + weight_distance(rec, 400)
		end)
		local best = records[1]
		return best and (M.system_face(best))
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
	--: More = { system = Optional(Boolean), last = Optional(Face), weight = Optional(Number) }
	function M.list(list, more)
		--: is(list, List(Face))
		--: is(more, Optional(More))
		local primary = assert(list[1], "a font list needs a face")
		more = more or { system = false, last = nil, weight = nil }
		local system = more.system and opts.system
		return setmetatable({
			faces = list, primary = primary, last = more.last, weight = more.weight or 400, locale = opts.locale, system_face = M.system_face,
			database = system and system.database or no_system, preferred = system and system.preferred or no_preference,
			covering = {}, ranked = {}, declared = declared,
		}, FontList)
	end

	return M
end
