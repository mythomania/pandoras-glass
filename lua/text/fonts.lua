-- Font faces and ordered font lists. A face is loaded once per file,
-- index and variation and shared: HarfBuzz shapes with it, draws its
-- outlines and paints its color glyphs. In a list, each code point is
-- drawn with the first face that has a glyph for it.
--
--   fonts(opts) -> { face, system_face, family_face, list, chosen, families }; opts:
--     hb: text.harfbuzz's functions
--     files: open, as linux.files has it. The file of a large
--       font stays open, as its glyphs are read when they are needed
--     locale: the user's locale (a POSIX name or BCP 47 tag), whose
--       language decides among fonts for text that has none of its own
--     system: the system's fonts (text.system_fonts' database and
--       preferred), or nil to do without
--     home: the directory that ~ means in the path of a font, or nil
local choices = require("text.font_choice")
local describe = require("text.font_names")
local font_file = require("text.font_file")
local harfbuzz = require("text.harfbuzz")
local lang = require("text.language")
local presentation = require("unicode.presentation_data")
local memory = require("bind.memory")
local script = require("unicode.scripts")
local utf8 = require("unicode.utf8")

local huge = math.huge

--: local Variations = harfbuzz.Variations
--: Box = { x0 = Number, y0 = Number, x1 = Number, y1 = Number }
-- langs: the languages it declares, as text.system_fonts has them; nil until
-- asked for. has: whether it has a glyph for a code point, once asked. ink:
-- the ink boxes of glyphs, once asked, in font units.
--: Face = { id = Number, file = String, index = Number, variations = Optional(Variations), hb = harfbuzz.Face, font = harfbuzz.Font, units = Number, ascender = Number, descender = Number, line_gap = Number, color = Boolean, has = Map(Number, Boolean), ink = Map(Number, Box), langs = Optional(Map(String, Number)), wanted = Optional(choices.Choice) }

--: local Axis = harfbuzz.Axis
--: Record = { file = String, index = Number, families = List(String), style = String, weight = Number, width = Number, italic = Boolean, fixed = Optional(Boolean), langs = Map(String, Number), color = Boolean, axes = List(Axis), has = Method({ Number }, { Boolean }), has_any = Method({ Number, Number }, { Boolean }) }
--: Database = { faces = List(Record), by_family = Map(String, List(Record)) }
-- A family, and whether it is preferred strongly.
--: Preference = { String, Boolean }
--: System = { database = Function({}, { Database }), preferred = Function({ Optional(String), Optional(List(String)) }, { List(Preference) }) }
--: local File = font_file.File
--: local View = memory.View
--: Files = { open = Function({ String }, { Optional(File), Optional(String) }) }
-- A font file: the tables of its faces, if it is of the kinds read here, the faces made of them, by index, and all of it
-- once it was read.
--: Opened = { file = File, faces = List(font_file.Tables), made = Map(Number, harfbuzz.Face), bytes = Optional(View) }
--: Options = { hb = harfbuzz.M, files = Files, locale = String, system = Optional(System), home_folder_path = Optional(String) }

local function variations_key(variations)
	--: is(variations, Optional(Variations))
	--: returns(String)
	local values = {}
	for tag, value in pairs(variations or {}) do values[#values + 1] = tag .. "=" .. value end
	table.sort(values)
	return table.concat(values, ",")
end

local function has_glyph(face, cp)
	--: is(face, Face)
	--: returns(Boolean)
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
	--: is(tag, String)
	--: returns(Optional(Language))
	local m = lang.maximize(tag)
	if not m or m.language == "und" or not m.script then return nil end
	return { lang = m.language, script = m.script, region = m.region,
		tag = lang.format({ language = m.language, extlang = nil, script = m.script, region = m.region, variants = {}, rest = nil }) }
end

-- A face's language tags (text.system_fonts' langs keys: BCP 47 tags such as "ja"
-- or "zh-TW", meta ScriptLangTags, or a script alone such as "Latn" or
-- "und-Latn", which declares the script for any language) parsed.
local function parse_declared(langs)
	--: is(langs, Map(String, Number))
	--: returns(List(Declared))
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
	--: returns(Number)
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

--: Stretch = { first_code_point_index = Number, last_code_point_index = Number, face = Face }
--: extends(Stretch, utf8.CodePointRange)

local FontList = {}
FontList.__index = FontList

-- The languages text is matched in, most important first: the text's own
-- (or nil), then that of the locale.
local function languages(self, text_lang)
	--: is(self, FontList)
	--: is(text_lang, Optional(String))
	--: returns(List(Language))
	local known = self.languages[text_lang or ""]
	if known then return known end
	local out = {}
	--: is(out, List(Language))
	out[1] = text_lang and parse_lang(text_lang)
	out[#out + 1] = parse_lang(self.locale)
	self.languages[text_lang or ""] = out
	return out
end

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
	--: returns(Number)
	local best = huge
	for _, name in ipairs(families) do best = math.min(best, ranks[describe.family_key(name)] or huge) end
	return best
end

-- System faces mapping code point cp. Few of them have any of its page of 256
-- code points, and a text uses few pages.
local function covering(self, cp)
	--: is(self, FontList)
	--: returns(List(Record))
	local c = self.covering[cp]
	if not c then
		local page = math.floor(cp / 256)
		local near = self.near[page]
		if not near then
			near = {}
			for _, f in ipairs(self.database().faces) do
				if f:has_any(256 * page, 256 * page + 255) then near[#near + 1] = f end
			end
			self.near[page] = near
		end
		c = {}
		for _, f in ipairs(near) do
			if f:has(cp) then c[#c + 1] = f end
		end
		self.covering[cp] = c
	end
	return c
end

local function covers(face, needs)
	--: is(needs, List(Number))
	--: returns(Boolean)
	for _, cp in ipairs(needs) do
		if not has_glyph(face, cp) then return false end
	end
	return true
end

-- Those of records with the least cost.
local function least(records, cost)
	--: is(records, List(Record)); is(cost, Function({ Record }, { Number }))
	--: returns(List(Record))
	if #records < 2 then return records end
	local best, lowest = {}, huge
	for _, rec in ipairs(records) do
		local c = cost(rec)
		if c < lowest then best, lowest = {}, c end
		if c == lowest then best[#best + 1] = rec end
	end
	return best
end

local function weight_distance(rec, want)
	--: is(rec, Record)
	--: returns(Number)
	for _, axis in ipairs(rec.axes) do
		if axis.tag == "wght" and want >= axis.min and want <= axis.max then return 0 end
	end
	return math.abs(rec.weight - want)
end

local BOLD = 700
-- In ems; a slant of 0.2 is about 11 degrees, as in most italics.
local SYNTHETIC_BOLD, SYNTHETIC_SLANT = 0.03, 0.2
local SLANTED = { bold = 0, slant = SYNTHETIC_SLANT } --: is(SLANTED, harfbuzz.Synthetic)

-- An order of faces that nothing else tells apart.
local function comes_first(a, b)
	--: is(a, Record); is(b, Record)
	--: returns(Boolean)
	local x, y = describe.family_key(a.families[1] or ""), describe.family_key(b.families[1] or "")
	if x ~= y then return x < y end
	if a.file ~= b.file then return a.file < b.file end
	return a.index < b.index
end

-- The best system face record for a cluster that text of the same script
-- follows (from code point after of cps on), for languages langs, or nil. said: told by what it was chosen, if there was more than one.
local function best_system(self, cluster, cps, scripts, after, langs, said)
	--: is(self, FontList)
	--: is(cluster, Cluster)
	--: is(scripts, Map(Number, String))
	--: is(langs, List(Language))
	--: is(said, Optional(Function({ String }, {})))
	--: returns(Optional(Record))
	local base, s = cluster.needs[1], cluster.script
	local records = {}
	for _, rec in ipairs(base and covering(self, base) or {}) do
		local has_all = true
		for _, cp in ipairs(cluster.needs) do has_all = has_all and rec:has(cp) end
		if has_all then records[#records + 1] = rec end
	end
	local function narrow(rule, cost)
		--: is(rule, String)
		--: is(cost, Function({ Record }, { Number }))
		--: returns()
		local before = #records
		records = least(records, cost)
		if said and #records < before then said(rule) end
	end
	if said and #records == 1 then said("only") end
	-- Without a request, text presentation (UTS #51).
	narrow("color", function(rec) return rec.color == (cluster.color == true) and 0 or 1 end)
	local pref = preferred(self, langs[1])
	narrow("strong", function(rec) return rank(rec.families, pref.strong) end)
	for _, q in ipairs(langs) do
		if lang.covers(q.script, s) then
			narrow("language", function(rec) return -lang_score(self.declared(rec.langs), q, s) end)
		end
	end
	narrow("weak", function(rec) return rank(rec.families, pref.weak) end)
	narrow("rest", function(rec)
		local k = after
		local cp = cps[k]
		while cp and scripts[k] == s and (rec:has(cp) or ignorable(cp)) do
			k = k + 1
			cp = cps[k]
		end
		return after - k
	end)
	narrow("style", function(rec)
		return weight_distance(rec, self.weight) + (rec.italic ~= self.is_italic and 1000 or 0) + math.abs(rec.width - 100)
	end)
	table.sort(records, comes_first)
	return records[1]
end

-- The languages a loaded face declares.
local function face_langs(face)
	--: is(face, Face)
	--: returns(Map(String, Number))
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
-- other than the text's. That doesn't matter for what the user has chosen.
local function suits(self, face, cluster, langs)
	--: is(self, FontList)
	--: is(face, Face)
	--: is(cluster, Cluster)
	--: is(langs, List(Language))
	--: returns(Boolean)
	if not covers(face, cluster.needs) then return false end
	if cluster.color ~= nil and face.color ~= cluster.color then return false end
	if self.own[face] then return true end
	for _, q in ipairs(langs) do
		if lang.covers(q.script, cluster.script) then
			return lang_score(self.declared(face_langs(face)), q, cluster.script) >= 0
		end
	end
	return true
end

function FontList:emphasized(kind)
	--: is(kind, String)
	--: returns(FontList)
	return self:emphasis(kind)
end

-- The faces of cps, as stretches of code points with the same one: { first,
-- last, face }. scripts[k] is the script of code point k (ISO 15924, nil when unresolved), gb[k] true when a
-- grapheme cluster ends at k, language the text's language (BCP 47 or
-- nil). A cluster keeps one face. The list's faces come first wherever
-- they suit; a system face chosen for part of a run of one script is kept
-- for the rest of the run it covers.
function FontList:itemize(cps, scripts, gb, language)
	--: is(cps, List(Number))
	--: is(scripts, Map(Number, String))
	--: returns(List(Stretch))
	local stretches = {}
	--: is(stretches, List(Stretch))
	local stretch = nil
	--: is(stretch, Optional(Stretch))
	local langs = languages(self, language)
	local current, current_script = nil, nil

	local function choose(cluster, after)
		--: is(cluster, Cluster)
		--: returns(Face)
		-- Tabs and line breaks aren't drawn. The few fonts that have a glyph for them would get the text after them, too.
		if (cluster.needs[1] or 0) < 0x20 then return self.primary end
		for _, face in ipairs(self.faces) do
			if suits(self, face, cluster, langs) then return face end
		end
		local kept = current
		-- Emoji fonts have spaces and digits, too, but those belong to the text.
		if kept and cluster.script == current_script and covers(kept, cluster.needs) and kept.color == (cluster.color == true) then
			return kept
		end
		local rec = best_system(self, cluster, cps, scripts, after, langs)
		local primary = self.primary
		local found = rec and (#self.faces == 0 and rec.file == primary.file and rec.index == primary.index and primary or self.system_face(rec, self.weight, self.is_italic and not rec.italic and SLANTED or nil))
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
			if stretch and stretch.face == face then
				stretch.last_code_point_index = k
			else
				local place = #stretches + 1
				stretches[place] = { first_code_point_index = first, last_code_point_index = k, face = face }
				stretch = stretches[place]
			end
			for i = 2, #cluster.needs do cluster.needs[i] = nil end
			first = k + 1
		end
	end
	return stretches
end

local KINDS = { "bold", "italic", "bold italic" }
function FontList:holds(face)
	--: is(face, Face)
	--: returns(Boolean)
	for _, one in ipairs(self.faces) do if one == face then return true end end
	return false
end

-- Why a list draws a character with a face of its own. by: "own": the user's. "program": one of the list that isn't. "system": found among all. "none": no font has a glyph. n: which one of the user's. rules: by what the system's
-- was chosen, in this order: "only" (no other has it), "color", "strong", "language", "weak" (what fontconfig prefers), "rest" (it has more of the text after it), "style"; or only "default": the one that fontconfig names first
--: FontSelectionReason = { font_source = String, n = Number, rules = List(String) }

-- Why cp is drawn with face. language: that of the text, or nil. What is drawn with the font of the letters before it has their reason, which isn't known here; then rules is empty.
function FontList:reason(cp, face, language)
	--: is(cp, Number); is(face, Face); is(language, Optional(String))
	--: returns(FontSelectionReason)
	local n = 0
	for _, kind in ipairs(KINDS) do
		-- Bold or italic text has a list of its own.
		if not self.is_emphasized and self:emphasized(kind):holds(face) then return self:emphasized(kind):reason(cp, face, language) end
	end
	for _, one in ipairs(self.faces) do
		if self.own[one] then n = n + 1 end
		if one == face then
			if not has_glyph(face, cp) then return { font_source = "none", n = n, rules = {} } end
			if self.own[one] then return { font_source = "own", n = n, rules = {} } end
			if not self.last or one.file == self.last.file then return { font_source = "program", n = 0, rules = {} } end
			return { font_source = "system", n = 0, rules = { "default" } }
		end
	end
	if self.last and face.file == self.last.file then return { font_source = "program", n = 0, rules = {} } end
	local rules, kind, wanted = {}, presentation_of(cp), script.get_script_tag(cp) --: is(rules, List(String))
	local cluster = { needs = { cp }, color = kind % 2 == EMOJI_PRESENTATION or nil, script = wanted } --: is(cluster, Cluster)
	local rec = best_system(self, cluster, { cp }, {}, 2, languages(self, language), function(rule) rules[#rules + 1] = rule end)
	if not rec or rec.file ~= face.file or rec.index ~= face.index then rules = {} end
	return { font_source = "system", n = 0, rules = rules }
end

-- What a program does with the fonts of its system. chosen(choice, letters, usual) -> the fonts for that choice, or nil where they'd be those that there are anyway, and what of the choice can't be used
--: Family = { name = String, is_fixed = Boolean }
--: Fonts = {
--:   face = Function({ String, Optional(Number), Optional(Variations), Optional(harfbuzz.Synthetic), Optional(Map(String, Number)) }, { Optional(Face), Optional(String) }),
--:   family_face = Function({ String, Optional(Number), Optional(choices.Choice) }, { Optional(Face) }),
--:   list = Function({ List(Face), Optional(FontListOptions) }, { FontList }),
--:   lettered_face = Function({ String }, { Optional(Face) }),
--:   system_face = Function({ Record, Optional(Number), Optional(harfbuzz.Synthetic), Optional(choices.Choice) }, { Optional(Face) }),
--:   families = Function({}, { List(Family) }),
--:   files_of = Function({ String, String }, { List(String) }),
--:   name = Function({ Face }, { String }),
--:   family = Function({ Face }, { String }),
--:   preferred_face = Function({ List(String), Optional(Number), Optional(choices.Choice) }, { Optional(Face) }),
--:   resolve_font_choice = Function({ choices.Choice, Optional(String), Face }, { Optional(FontList), List(String) }),
--: }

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

	local function make_face(path_, opened, index)
		--: is(path_, String)
		--: is(opened, Opened)
		local tables = opened.faces[index + 1]
		local large = tables and opts.hb.large_face(tables)
		if large then return large end
		local bytes = opened.bytes
		if not bytes then
			local size, err = opened.file:size()
			if not size then error(err or "") end
			local read, why = opened.file:bytes(0, size)
			if not read then error(why or "") end
			bytes = read
			opened.bytes = read
		end
		return opts.hb.face(bytes, index)
	end

	local function open_file(path_)
		--: is(path_, String)
		--: returns(Optional(Opened), Optional(String))
		local opened = files[path_]
		if not opened then
			local file, err = opts.files.open(path_)
			if not file then return nil, err end
			opened = { file = file, faces = font_file.faces(file), made = {}, bytes = nil }
			--: is(opened, Opened)
			files[path_] = opened
		end
		return opened
	end

	-- Face `index` of a font file, or nil and why.
	local function open_face(path_, index)
		--: is(path_, String)
		--: is(index, Number)
		--: returns(Optional(harfbuzz.Face), Optional(String))
		local opened, err = open_file(path_)
		if not opened then return nil, err end
		local known = opened.made[index]
		if known then return known end
		local worked, face_or_why = pcall(function() return make_face(path_, opened, index) end)
		if not worked then return nil, path_ .. ": " .. face_or_why end
		local face = face_or_why
		opened.made[index] = face
		-- Nothing more is read of it then.
		if #opened.faces < 2 and not face.split then opened.file:close() end
		return face
	end

	-- The face at index (from 0, default 0) of a font file (TrueType,
	-- OpenType or a collection), at variation axis values variations (e.g.
	-- { wght = 400 }, nil for the defaults): { id, file, index, variations,
	-- hb (text.harfbuzz face), font (its font at one unit per font unit),
	-- units (per em), ascender, descender (negative), line_gap (font units),
	-- color (whether it has color glyphs), has and ink (what is
	-- known of its glyphs, by code point and glyph) }. Returns nil plus a
	-- message when the file can't be used.
	-- synthetic: made bolder or slanted, features: on or off for all of its text (text.harfbuzz).
	function M.face(file, index, variations, synthetic, features)
		--: is(features, Optional(Map(String, Number)))
		--: is(synthetic, Optional(harfbuzz.Synthetic))
		--: is(file, String)
		--: is(index, Optional(Number))
		local at = index or 0
		local key = file .. "\0" .. at .. "\0" .. variations_key(variations) .. (synthetic and "\0" .. synthetic.bold .. "\0" .. synthetic.slant or "") .. (features and next(features) and "\0features " .. choices.serialize_tag_values(features) or "")
		local f = faces[key]
		if f then return f end
		local hbface, why = open_face(file, at)
		if not hbface then return nil, why end
		if hbface.glyph_count == 0 then return nil, file .. " has no glyphs: not a supported font file" end
		local font = opts.hb.font(hbface, hbface.upem, variations, synthetic, features)
		local metrics = font:extents("ltr")
		next_id = next_id + 1
		f = {
			id = next_id, file = file, index = at, variations = variations, hb = hbface, font = font,
			units = hbface.upem, ascender = metrics.ascender, descender = metrics.descender, line_gap = metrics.line_gap,
			color = hbface.color.paint or hbface.color.layers or hbface.color.png, has = {}, ink = {}, langs = nil, wanted = nil,
		}
		--: is(f, Face)
		faces[key] = f
		return f
	end

	-- Where on its axes a face is for that weight, and the axes that are wanted. nil: at the defaults of all.
	local function placed(axes, weight, wanted)
		--: is(axes, List(Axis)); is(weight, Number); is(wanted, Optional(choices.Choice))
		--: returns(Optional(Variations))
		local out = {} --: is(out, Variations)
		for _, axis in ipairs(axes) do
			local value = wanted and wanted.axes[axis.tag] or axis.tag == "wght" and weight or axis.default
			if value ~= axis.default then out[axis.tag] = math.max(axis.min, math.min(axis.max, value)) end
		end
		return next(out) and out or nil
	end

	-- The loaded face (as face gives it) of a system face record
	-- (text.system_fonts) at weight (default 400) when it varies in
	-- weight. wanted: whose features and axes it gets, or nil.
	function M.system_face(rec, weight, synthetic, wanted)
		--: is(wanted, Optional(choices.Choice))
		--: is(synthetic, Optional(harfbuzz.Synthetic))
		--: is(rec, Record)
		--: is(weight, Optional(Number))
		--: returns(Optional(Face))
		local want = weight or 400
		local f = M.face(rec.file, rec.index, placed(rec.axes, want, wanted), synthetic, wanted and wanted.features)
		if f then f.langs, f.wanted = rec.langs, wanted end
		return f
	end

	local function bolder(weight)
		--: is(weight, Number)
		--: returns(Number)
		return math.max(BOLD, math.min(1000, weight + 200))
	end

	-- The bold or italic face of the family that a face is from; made from the nearest one if the family has none.
	-- usual: the weight of text that isn't bold.
	local function emphasized_face(face, is_bold, is_italic, usual)
		--: is(usual, Number)
		--: is(face, Face)
		--: is(is_bold, Boolean)
		--: is(is_italic, Boolean)
		--: returns(Face)
		local system, family = opts.system, nil
		--: is(family, Optional(String))
		if system then
			for _, rec in ipairs(system.database().faces) do
				if rec.file == face.file and rec.index == face.index then
					family = rec.families[1]
					break
				end
			end
		end
		local weight = is_bold and bolder(usual) or usual
		if system and family then
			local best = least(system.database().by_family[describe.family_key(family)] or {}, function(rec)
				return math.abs(rec.width - 100) * 100000 + (rec.italic ~= is_italic and 10000 or 0) + weight_distance(rec, weight)
			end)[1]
			if best then
				local bold = is_bold and weight_distance(best, weight) > 100 and SYNTHETIC_BOLD or 0
				local slant = is_italic and not best.italic and SYNTHETIC_SLANT or 0
				local synthetic = { bold = bold, slant = slant } --: is(synthetic, harfbuzz.Synthetic)
				local made = M.system_face(best, weight, (bold > 0 or slant > 0) and synthetic or nil, face.wanted)
				if made then return made end
			end
		end
		return M.face(face.file, face.index, face.variations, { bold = is_bold and SYNTHETIC_BOLD or 0, slant = is_italic and SYNTHETIC_SLANT or 0 }, face.wanted and face.wanted.features) or face
	end

	-- The upright face of a family of the system's nearest to regular weight,
	-- or nil when there is no such family. weight: another weight. wanted: as for system_face.
	function M.family_face(family, weight, wanted)
		--: is(weight, Optional(Number)); is(wanted, Optional(choices.Choice))
		--: returns(Optional(Face))
		local system = opts.system
		if not system then return nil end
		local records = system.database().by_family[describe.family_key(family)] or {}
		records = least(records, function(rec)
			return (rec.italic and 10000 or 0) + math.abs(rec.width - 100) * 10 + weight_distance(rec, weight or 400)
		end)
		local best = records[1]
		return best and (M.system_face(best, weight, nil, wanted))
	end

	local function no_system() return { faces = {}, by_family = {} } end
	local function no_preference() return {} end

	-- The face for text in these letters: "fixed", which are all as wide as each other, or the name of a family. nil if the system has none.
	function M.lettered_face(letters)
		--: is(letters, String)
		local system = opts.system
		if letters ~= "fixed" or not system then return M.family_face(letters) end
		return M.preferred_face({ "monospace" }, nil, nil)
	end

	-- An ordered font list from faces; the first is primary:
	-- it gives the metrics of empty lines. more (optional):
	--   primary: if there are no faces, so that the system's order decides about every character
	--   system: true to fall back on the system's faces (scanned when first
	--     needed)
	--   last: the face of last resort, after the system's
	--   weight: the weight system faces are wanted at (default 400). is_italic: whether italic ones are
	--   own: those of the faces that the user has chosen, which suit any language
	--   families: what the user has chosen, from which fontconfig says what it prefers
	-- Text is drawn with the list's faces in order where they suit it,
	-- falling back to the system's faces that suit it best, then to last.
	-- all:emphasized(kind) -> the list for "bold", "italic" or "bold italic" text of the same families.
	--: FontListOptions = { is_italic = Optional(Boolean), primary = Optional(Face), system = Optional(Boolean), last_resort_face = Optional(Face), weight = Optional(Number), user_selected_faces = Optional(Map(Face, Boolean)), families = Optional(List(String)) }
	function M.list(list, more)
		--: is(list, List(Face))
		--: is(more, Optional(FontListOptions))
		--: returns(FontList)
		local primary = assert(list[1] or more and more.primary, "a font list needs a face")
		more = more or { primary = nil, system = false, last_resort_face = nil, weight = nil, user_selected_faces = nil, families = nil }
		local system, uses_system = more.system and opts.system, more.system
		local own_faces, families, usual = more.user_selected_faces or {}, more.families, more.weight or 400
		local by_kind = {}
		--: is(by_kind, Map(String, FontList))
		return setmetatable({
			emphasis = function(own, kind)
				--: is(own, FontList)
				--: is(kind, String)
				local found = by_kind[kind]
				if found then return found end
				local is_bold, is_italic = kind:find("bold", 1, true) ~= nil, kind:find("italic", 1, true) ~= nil
				local emphasized = {}
				--: is(emphasized, List(Face))
				local own_too = {} --: is(own_too, Map(Face, Boolean))
				for i, face in ipairs(own.faces) do
					local new = emphasized_face(face, is_bold, is_italic, usual)
					emphasized[i] = new
					if own_faces[face] then own_too[new] = true end
				end
				local as_here = { is_italic = is_italic, primary = #list == 0 and emphasized_face(primary, is_bold, is_italic, usual) or nil, system = uses_system, last_resort_face = own.last, weight = is_bold and bolder(usual) or usual, user_selected_faces = own_too, families = families }
				--: is(as_here, FontListOptions)
				found = M.list(emphasized, as_here)
				found.is_emphasized = true
				by_kind[kind] = found
				return found
			end,
			is_emphasized = false, is_italic = more.is_italic == true, faces = list, primary = primary, last = more.last_resort_face, weight = usual, own = own_faces, locale = opts.locale, system_face = M.system_face,
			database = system and system.database or no_system, preferred = system and (families and function(tag) return system.preferred(tag, families) end or system.preferred) or no_preference,
			covering = {}, near = {}, ranked = {}, languages = {}, declared = declared,
		}, FontList)
	end

	-- All families of the system by their first names, in the order of the alphabet. is_fixed: all of its letters are as wide as each other.
	local all_families = nil --: is(all_families, Optional(List(Family)))
	function M.families()
		--: returns(List(Family))
		local known = all_families
		if known then return known end
		local out, by_name = {}, {} --: is(out, List(Family)); is(by_name, Map(String, Family))
		for _, rec in ipairs(opts.system and opts.system.database().faces or {}) do
			local name = rec.families[1] or ""
			local one = by_name[name]
			if one then one.is_fixed = one.is_fixed or rec.fixed == true
			-- Those of a system's own menus, on macOS.
			elseif name ~= "" and name:sub(1, 1) ~= "." then
				local new = { name = name, is_fixed = rec.fixed == true } --: is(new, Family)
				by_name[name], out[#out + 1] = new, new
			end
		end
		table.sort(out, function(a, b) return a.name:lower() < b.name:lower() end)
		all_families = out
		return out
	end

	-- The files of the system's fonts with this family and style.
	function M.files_of(family, style)
		--: is(family, String); is(style, String)
		--: returns(List(String))
		local out = {} --: is(out, List(String))
		if not opts.system then return out end
		for _, rec in ipairs(opts.system.database().by_family[describe.family_key(family)] or {}) do if rec.style == style then out[#out + 1] = rec.file end end
		return out
	end

	-- What a font calls itself, with its style, or with where on its axes it is.
	function M.name(face)
		--: is(face, Face)
		--: returns(String)
		local names, style = describe.names(face.hb, face.hb:table("OS/2"))
		local name = names[1] or face.file:match("[^/]*$") or face.file
		local places = face.variations and choices.serialize_tag_values(face.variations) or ""
		if places ~= "" then return name .. " (" .. places:gsub("=", " "):gsub(",", ", ") .. ")" end
		return name .. (style ~= "" and " " .. style or "")
	end

	-- Names that fontconfig has an installed font for, instead of being the name of one.
	local GENERIC = { ["sans-serif"] = true, serif = true, monospace = true, ["system-ui"] = true, cursive = true, fantasy = true, math = true, emoji = true } --: is(GENERIC, Set(String))

	function M.family(face)
		--: is(face, Face)
		--: returns(String)
		return describe.names(face.hb, face.hb:table("OS/2"))[1] or ""
	end

	-- The installed font that fontconfig names first for these families.
	function M.preferred_face(families, weight, wanted)
		--: is(families, List(String)); is(weight, Optional(Number)); is(wanted, Optional(choices.Choice))
		--: returns(Optional(Face))
		for _, one in ipairs(opts.system and opts.system.preferred(nil, families) or {}) do
			local face = M.family_face(one[1], weight, wanted)
			if face then return face end
		end
		return nil
	end

	-- The program's font in this weight and with these features.
	local function styled(usual, weight, wanted)
		--: is(usual, Face); is(weight, Number); is(wanted, choices.Choice)
		--: returns(Face)
		local axes = usual.hb:axes()
		local bold = { bold = SYNTHETIC_BOLD, slant = 0 } --: is(bold, harfbuzz.Synthetic)
		local face = M.face(usual.file, usual.index, placed(axes, weight, wanted), weight >= 600 and #axes == 0 and bold or nil, wanted.features)
		if not face then return usual end
		face.wanted = wanted
		return face
	end

	-- The font that one entry of the user's names, or nil and why.
	local function named_face(name, weight, wanted, usual)
		--: is(name, String); is(weight, Number); is(wanted, choices.Choice); is(usual, Face)
		--: returns(Optional(Face), String)
		if GENERIC[name] then
			local face = M.preferred_face({ name }, weight, wanted)
			return face, face and "" or "“" .. name .. "” has no installed font"
		elseif name == M.family(usual) then return styled(usual, weight, wanted), "" end
		if not name:find("^~?/") then
			local face = M.family_face(name, weight, wanted)
			if face then return face, "" end
			return nil, "“" .. name .. "” isn't installed"
		end
		local path, number = name:match("^(.*)#(%d+)$")
		path = path or name
		if path:sub(1, 1) == "~" then path = (opts.home_folder_path or "") .. path:sub(2) end
		local index = math.max(0, (tonumber(number) or 1) - 1)
		local opened, why = open_face(path, index)
		local face = opened and M.face(path, index, placed(opened:axes(), weight, wanted), nil, wanted.features)
		if not face then return nil, tostring(why or name .. " can't be used") end
		face.wanted = wanted
		return face, ""
	end

	-- The fonts for what the user has chosen, and why some of them can't be used. letters: "fixed" for code, nil for other text. Without a family it's the system's general one. usual: the program's font, for what the system has none for.
	-- nil: nothing is chosen.
	function M.chosen(choice, letters, usual)
		--: is(choice, choices.Choice); is(letters, Optional(String)); is(usual, Face)
		--: returns(Optional(FontList), List(String))
		local faults, nothing = {}, choices.none() --: is(faults, List(String))
		if choices.key(choice) == choices.key(nothing) then return nil, faults end
		local general = letters and "monospace" or "sans-serif"
		local family, more = choice.family or general, choice.fallback or {}
		local weight, faces, own, names, has = choice.weight or 400, {}, {}, {}, {} --: is(faces, List(Face)); is(own, Map(Face, Boolean)); is(names, List(String)); is(has, Set(Face))
		local first = nil --: is(first, Optional(Face))
		for i = 0, #more do
			local name = i == 0 and family or more[i] or ""
			local face, why = named_face(name, weight, i == 0 and choice or nothing, usual)
			local is_program = name == M.family(usual)
			if not name:find("^~?/") and not is_program then names[#names + 1] = name end
			-- Nobody has asked for the general one.
			if not face then faults[#faults + 1] = (i > 0 or choice.family) and why or nil
			elseif not has[face] then
				-- Which font a general name stands for can depend on the language, so without others after it, the system's order decides alone.
				if i == 0 and GENERIC[name] and #more == 0 then first = face
				else faces[#faces + 1], has[face] = face, true end
				-- The user has only said which font it is if they've named one.
				own[face] = not GENERIC[name] and not is_program or nil
			end
		end
		-- Fontconfig has another in the place of one that isn't installed, such as one with the same widths. The system's order then says which.
		if #faces == 0 and not first then first = M.preferred_face({ family, general }, weight, nil) or usual end
		if #names > 0 and names[#names] ~= general then names[#names + 1] = general end
		return M.list(faces, { primary = first, system = true, last_resort_face = usual, weight = weight, user_selected_faces = own, families = #names > 0 and names or nil }), faults
	end

	local own = { face = M.face, system_face = M.system_face, family_face = M.family_face, lettered_face = M.lettered_face, list = M.list, families = M.families, files_of = M.files_of, name = M.name, family = M.family,
		preferred_face = M.preferred_face, resolve_font_choice = M.chosen } --: is(own, Fonts)
	return own
end
