-- Font faces, and ordered lists of them. A face is loaded once for each combination of file, index, axis values, synthetic style and
-- features. HarfBuzz shapes text with it, and returns its outlines and color glyphs. A font list draws each character with the first face
-- that suits it.
--
-- Options:
--   files.open_file_for_reading(path): As in files.file_system. The file of a large font stays open, because its glyphs are read when they are needed.
--   locale: A POSIX name or BCP 47 tag. Its language decides between fonts for text without a language.
--   system_fonts: The fonts of the system (text.system_fonts), or nil.
--   home_folder_path: What ~ stands for in the path of a font, or nil.
local choices = require("text.font_choice")
local describe = require("text.font_names")
local font_file = require("text.font_file")
local harfbuzz = require("text.harfbuzz")
local language_tags = require("text.language")
local presentation = require("unicode.presentation_data")
local memory = require("bind.memory")
local script = require("unicode.scripts")
local utf8 = require("unicode.utf8")

local huge = math.huge

--: local Variations = harfbuzz.Variations
--: InkBox = { x0 = Number, y0 = Number, x1 = Number, y1 = Number }
-- strength_by_language: The languages that it declares, as in text.system_fonts. nil until it is needed. has_glyph_by_code_point: For the
-- code points that were looked up. ink_box_by_glyph: In font units, for the glyphs that were measured. font_choice: What the user chose
-- this face with, or nil.
-- ascender, descender (negative), line_gap: In font units.
--: Face = { id = Number, file = String, index = Number, variations = Optional(Variations), harfbuzz_face = harfbuzz.Face, harfbuzz_font = harfbuzz.Font, units_per_em = Number, ascender = Number, descender = Number, line_gap = Number, has_color_glyphs = Boolean, has_glyph_by_code_point = Map(Number, Boolean), ink_box_by_glyph = Map(Number, InkBox), strength_by_language = Optional(Map(String, Number)), font_choice = Optional(choices.FontChoice) }

--: local Axis = harfbuzz.AxisInfo
--: SystemFace = { file = String, index = Number, family_names = List(String), style_name = String, weight = Number, width = Number, is_italic = Boolean, is_monospaced = Optional(Boolean), strength_by_language = Map(String, Number), has_color_glyphs = Boolean, axes = List(Axis), has_code_point = Method({ Number }, { Boolean }), has_code_point_in_range = Method({ Number, Number }, { Boolean }) }
--: SystemFaceDatabase = { faces = List(SystemFace), faces_by_family_key = Map(String, List(SystemFace)) }
-- is_strong: The preference is more important than the language that a face is made for.
--: FamilyPreference = { family_name = String, is_strong = Boolean }
local SystemFonts = {} --: is_interface(SystemFonts)
function SystemFonts.get_database()
	--: returns(SystemFaceDatabase)
end
function SystemFonts.list_preferred_families(language, family_names)
	--: is(language, Optional(String)); is(family_names, Optional(List(String)))
	--: returns(List(FamilyPreference))
end
--: local File = font_file.FontFile
--: local View = memory.View
local FileAccess = {} --: is_interface(FileAccess)
function FileAccess.open_file_for_reading(file_path)
	--: is(file_path, String)
	--: returns(Optional(File), Optional(String))
end
-- tables_by_face: Empty if it isn't a font. harfbuzz_face_by_index: From 0. file_content: The whole file, once it was read.
--: OpenedFontFile = { file = File, tables_by_face = List(font_file.FontTablesByTag), harfbuzz_face_by_index = Map(Number, harfbuzz.Face), file_content = Optional(View) }
--: Options = { harfbuzz = harfbuzz.HarfBuzz, files = FileAccess, locale = String, system_fonts = Optional(SystemFonts), home_folder_path = Optional(String) }

local function serialize_variations(variations)
	--: is(variations, Optional(Variations))
	--: returns(String)
	local values = {}
	for tag, value in pairs(variations or {}) do values[#values + 1] = tag .. "=" .. value end
	table.sort(values)
	return table.concat(values, ",")
end

local function has_glyph(face, code_point)
	--: is(face, Face)
	--: returns(Boolean)
	local has_glyph_for_code_point = face.has_glyph_by_code_point[code_point]
	if has_glyph_for_code_point == nil then
		has_glyph_for_code_point = face.harfbuzz_font:find_glyph(code_point) ~= nil
		face.has_glyph_by_code_point[code_point] = has_glyph_for_code_point
	end
	return has_glyph_for_code_point
end

-- Languages ------------------------------------------------------------------

--: TextLanguage = { language = String, script = String, region = Optional(String), tag = String }
-- A language that a face declares. language is nil if it declares the script for all languages.
--: DeclaredLanguage = { language = Optional(String), script = String, region = Optional(String), strength = Number }

-- Parses a language tag or a POSIX locale name, and adds the likely script and region. Returns nil if there is no known script for it.
local function parse_text_language(language_tag)
	--: is(language_tag, String)
	--: returns(Optional(TextLanguage))
	local maximized_tag = language_tags.maximize(language_tag)
	if not maximized_tag or maximized_tag.language == "und" or not maximized_tag.script then return nil end
	return { language = maximized_tag.language, script = maximized_tag.script, region = maximized_tag.region,
		tag = language_tags.format({ language = maximized_tag.language, extlang = nil, script = maximized_tag.script, region = maximized_tag.region, variants = {}, extensions = nil }) }
end

-- Parses the languages of a face. Tags are BCP 47 tags such as "ja" or "zh-TW", ScriptLangTags of the meta table, or only a script, such as
-- "Latn" or "und-Latn".
local function parse_declared_languages(strength_by_language)
	--: is(strength_by_language, Map(String, Number))
	--: returns(List(DeclaredLanguage))
	local declared_languages = {}
	--: is(declared_languages, List(DeclaredLanguage))
	for tag, strength in pairs(strength_by_language) do
		local script_tag = tag:match("^%u%l%l%l$") or tag:lower():match("^und[-_]") and language_tags.get_script(tag)
		local text_language = not script_tag and parse_text_language(tag)
		if script_tag then
			declared_languages[#declared_languages + 1] = { language = nil, script = script_tag, region = nil, strength = strength }
		elseif text_language then
			declared_languages[#declared_languages + 1] = { language = text_language.language, script = text_language.script, region = text_language.region, strength = strength }
		end
	end
	return declared_languages
end

-- Returns how well a face suits text in this language and script: the strength of the best declaration (1 to 3), and 0.5 more if the region
-- is the same too, so that zh-TW is preferred to zh-HK for zh-Hant. Returns 0 if the face declares nothing for the script, and -1 if it
-- declares only other languages for it.
local function score_language_match(declared_languages, text_language, script_tag)
	--: is(declared_languages, List(DeclaredLanguage))
	--: is(text_language, TextLanguage)
	--: returns(Number)
	local best_score, has_other_language = 0, false
	for _, declared_language in ipairs(declared_languages) do
		if language_tags.does_writing_system_include(declared_language.script, script_tag) then
			if (not declared_language.language or declared_language.language == text_language.language) and (language_tags.does_writing_system_include(declared_language.script, text_language.script) or language_tags.does_writing_system_include(text_language.script, declared_language.script)) then
				best_score = math.max(best_score, declared_language.strength + (declared_language.region and declared_language.region == text_language.region and 0.5 or 0))
			else
				has_other_language = true
			end
		end
	end
	if best_score > 0 then return best_score end
	return has_other_language and -1 or 0
end


-- Presentation ----------------------------------------------------------------

local range_starts, range_values = presentation.starts, presentation.values
local function get_presentation(code_point)
	local low, high = 1, #range_starts
	while low < high do
		local middle = math.floor((low + high + 1) / 2)
		local range_start = range_starts[middle]
		if range_start and range_start <= code_point then low = middle else high = middle - 1 end
	end
	return range_values[low] or 0
end
local EMOJI_PRESENTATION, DEFAULT_IGNORABLE = 1, 2
local TEXT_PRESENTATION_SELECTOR, EMOJI_PRESENTATION_SELECTOR = 0xfe0e, 0xfe0f

local function is_default_ignorable(code_point)
	return math.floor(get_presentation(code_point) / DEFAULT_IGNORABLE) % 2 == 1
end

-- Font lists ------------------------------------------------------------------

-- What a grapheme cluster needs from a face. required_code_points: The first one, and all others that aren't ignorable. needs_color: true
-- for emoji, false for text presentation, nil if both are possible. script: ISO 15924, or nil if it isn't known.
--: Cluster = { required_code_points = List(Number), needs_color = Optional(Boolean), script = Optional(String) }

--: RankByFamilyKey = Map(String, Number)
-- The rank of each preferred family. A lower one is better.
--: FamilyRanks = { strong = RankByFamilyKey, weak = RankByFamilyKey }

--: FaceRun = { first_code_point_index = Number, last_code_point_index = Number, face = Face }
--: extends(FaceRun, utf8.CodePointRange)

local FontList = {}
FontList.__index = FontList

-- Returns the languages to choose fonts for, the most important one first: that of the text, if it has one, and that of the locale.
local function list_matched_languages(font_list, language_tag)
	--: is(font_list, FontList)
	--: is(language_tag, Optional(String))
	--: returns(List(TextLanguage))
	local cached_languages = font_list.matched_languages_by_tag[language_tag or ""]
	if cached_languages then return cached_languages end
	local matched_languages = {}
	--: is(matched_languages, List(TextLanguage))
	matched_languages[1] = language_tag and parse_text_language(language_tag)
	matched_languages[#matched_languages + 1] = parse_text_language(font_list.locale)
	font_list.matched_languages_by_tag[language_tag or ""] = matched_languages
	return matched_languages
end

-- Returns the ranks of the families that the configuration prefers for this language.
local function get_family_ranks(font_list, text_language)
	--: is(font_list, FontList)
	--: is(text_language, Optional(TextLanguage))
	local language_tag = text_language and text_language.tag
	local family_ranks = font_list.family_ranks_by_language[language_tag or ""]
	if not family_ranks then
		family_ranks = { strong = {}, weak = {} }
		for preference_index, family_preference in ipairs(font_list.list_preferred_families(language_tag)) do
			local family_key = describe.get_family_key(family_preference.family_name)
			local rank_by_family_key = family_preference.is_strong and family_ranks.strong or family_ranks.weak
			rank_by_family_key[family_key] = rank_by_family_key[family_key] or preference_index
		end
		font_list.family_ranks_by_language[language_tag or ""] = family_ranks
	end
	return family_ranks
end

local function get_best_rank(family_names, rank_by_family_key)
	--: is(family_names, List(String))
	--: is(rank_by_family_key, RankByFamilyKey)
	--: returns(Number)
	local best_rank = huge
	for _, family_name in ipairs(family_names) do best_rank = math.min(best_rank, rank_by_family_key[describe.get_family_key(family_name)] or huge) end
	return best_rank
end

-- Returns the system faces with a glyph for the code point. Results are kept for blocks of 256 code points too, because few faces have any
-- of a block, and a text uses few blocks.
local function list_system_faces_with(font_list, code_point)
	--: is(font_list, FontList)
	--: returns(List(SystemFace))
	local faces_with_code_point = font_list.system_faces_by_code_point[code_point]
	if not faces_with_code_point then
		local block_index = math.floor(code_point / 256)
		local faces_in_block = font_list.system_faces_by_block[block_index]
		if not faces_in_block then
			faces_in_block = {}
			for _, system_face in ipairs(font_list.get_database().faces) do
				if system_face:has_code_point_in_range(256 * block_index, 256 * block_index + 255) then faces_in_block[#faces_in_block + 1] = system_face end
			end
			font_list.system_faces_by_block[block_index] = faces_in_block
		end
		faces_with_code_point = {}
		for _, system_face in ipairs(faces_in_block) do
			if system_face:has_code_point(code_point) then faces_with_code_point[#faces_with_code_point + 1] = system_face end
		end
		font_list.system_faces_by_code_point[code_point] = faces_with_code_point
	end
	return faces_with_code_point
end

local function has_all_glyphs(face, code_points)
	--: is(code_points, List(Number))
	--: returns(Boolean)
	for _, code_point in ipairs(code_points) do
		if not has_glyph(face, code_point) then return false end
	end
	return true
end

-- Returns all faces with the lowest cost.
local function select_cheapest(system_faces, get_cost)
	--: is(system_faces, List(SystemFace)); is(get_cost, Function({ SystemFace }, { Number }))
	--: returns(List(SystemFace))
	if #system_faces < 2 then return system_faces end
	local cheapest_faces, lowest_cost = {}, huge
	for _, system_face in ipairs(system_faces) do
		local face_cost = get_cost(system_face)
		if face_cost < lowest_cost then cheapest_faces, lowest_cost = {}, face_cost end
		if face_cost == lowest_cost then cheapest_faces[#cheapest_faces + 1] = system_face end
	end
	return cheapest_faces
end

local function get_weight_distance(system_face, weight)
	--: is(system_face, SystemFace)
	--: returns(Number)
	for _, axis in ipairs(system_face.axes) do
		if axis.tag == "wght" and weight >= axis.min and weight <= axis.max then return 0 end
	end
	return math.abs(system_face.weight - weight)
end

local BOLD_WEIGHT = 700
-- A slant of 0.2 is about 11 degrees, as in most italics.
local SYNTHETIC_BOLD_EMS, SYNTHETIC_SLANT_RATIO = 0.03, 0.2
local SYNTHETIC_ITALIC = { bold_ems = 0, slant_ratio = SYNTHETIC_SLANT_RATIO } --: is(SYNTHETIC_ITALIC, harfbuzz.SyntheticStyle)

-- Returns whether a face comes before another one if nothing else distinguishes them.
local function is_ordered_before(a, b)
	--: is(a, SystemFace); is(b, SystemFace)
	--: returns(Boolean)
	local a_family_key, b_family_key = describe.get_family_key(a.family_names[1] or ""), describe.get_family_key(b.family_names[1] or "")
	if a_family_key ~= b_family_key then return a_family_key < b_family_key end
	if a.file ~= b.file then return a.file < b.file end
	return a.index < b.index
end

-- Returns the best system face for a cluster, or nil if none has its glyphs. next_index: Where the text after the cluster begins in
-- code_points.
-- on_rule_applied: Is called with the name of each rule that excluded a face, or with "only" if there is only one face.
local function find_best_system_face(font_list, cluster, code_points, script_by_index, next_index, matched_languages, on_rule_applied)
	--: is(font_list, FontList)
	--: is(cluster, Cluster)
	--: is(script_by_index, Map(Number, String))
	--: is(matched_languages, List(TextLanguage))
	--: is(on_rule_applied, Optional(Function({ String }, {})))
	--: returns(Optional(SystemFace))
	local first_code_point, script_tag = cluster.required_code_points[1], cluster.script
	local candidates = {}
	for _, system_face in ipairs(first_code_point and list_system_faces_with(font_list, first_code_point) or {}) do
		local has_all_code_points = true
		for _, code_point in ipairs(cluster.required_code_points) do has_all_code_points = has_all_code_points and system_face:has_code_point(code_point) end
		if has_all_code_points then candidates[#candidates + 1] = system_face end
	end
	local function narrow_candidates(rule, get_cost)
		--: is(rule, String)
		--: is(get_cost, Function({ SystemFace }, { Number }))
		--: returns()
		local previous_count = #candidates
		candidates = select_cheapest(candidates, get_cost)
		if on_rule_applied and #candidates < previous_count then on_rule_applied(rule) end
	end
	if on_rule_applied and #candidates == 1 then on_rule_applied("only") end
	-- Without a request for color, text presentation is the default (UTS #51).
	narrow_candidates("color", function(system_face) return system_face.has_color_glyphs == (cluster.needs_color == true) and 0 or 1 end)
	local family_ranks = get_family_ranks(font_list, matched_languages[1])
	narrow_candidates("strong", function(system_face) return get_best_rank(system_face.family_names, family_ranks.strong) end)
	for _, text_language in ipairs(matched_languages) do
		if language_tags.does_writing_system_include(text_language.script, script_tag) then
			narrow_candidates("language", function(system_face) return -score_language_match(font_list.get_parsed_languages(system_face.strength_by_language), text_language, script_tag) end)
		end
	end
	narrow_candidates("weak", function(system_face) return get_best_rank(system_face.family_names, family_ranks.weak) end)
	narrow_candidates("rest", function(system_face)
		local index = next_index
		local code_point = code_points[index]
		while code_point and script_by_index[index] == script_tag and (system_face:has_code_point(code_point) or is_default_ignorable(code_point)) do
			index = index + 1
			code_point = code_points[index]
		end
		return next_index - index
	end)
	narrow_candidates("style", function(system_face)
		return get_weight_distance(system_face, font_list.weight) + (system_face.is_italic ~= font_list.is_italic and 1000 or 0) + math.abs(system_face.width - 100)
	end)
	table.sort(candidates, is_ordered_before)
	return candidates[1]
end

-- Reads the declared languages of a face, if they aren't known from the system fonts.
local function get_declared_languages(face)
	--: is(face, Face)
	--: returns(Map(String, Number))
	local strength_by_language = face.strength_by_language
	if not strength_by_language then
		local _, _, read_languages = describe.read_names(face.harfbuzz_face, face.harfbuzz_face:read_table("OS/2"))
		strength_by_language = read_languages
		face.strength_by_language = read_languages
	end
	return strength_by_language
end

-- Returns whether a face of the list can be used for a cluster: it has the glyphs and the requested color presentation, and it doesn't
-- declare only other languages for the script. A font that the user has chosen suits all languages.
local function is_face_suitable(font_list, face, cluster, matched_languages)
	--: is(font_list, FontList)
	--: is(face, Face)
	--: is(cluster, Cluster)
	--: is(matched_languages, List(TextLanguage))
	--: returns(Boolean)
	if not has_all_glyphs(face, cluster.required_code_points) then return false end
	if cluster.needs_color ~= nil and face.has_color_glyphs ~= cluster.needs_color then return false end
	if font_list.is_user_selected[face] then return true end
	for _, text_language in ipairs(matched_languages) do
		if language_tags.does_writing_system_include(text_language.script, cluster.script) then
			return score_language_match(font_list.get_parsed_languages(get_declared_languages(face)), text_language, cluster.script) >= 0
		end
	end
	return true
end

function FontList:get_emphasized_list(emphasis)
	--: is(emphasis, String)
	--: returns(FontList)
	return self:create_emphasized_list(emphasis)
end

-- Returns the faces to draw the text with, as runs of code points. script_by_index: The script of each code point (ISO 15924), or nil if it
-- isn't known.
-- is_cluster_end_by_index: Whether a grapheme cluster ends with it. language_tag: The language of the text, or nil.
--
-- A cluster is never split. Faces of the list are preferred wherever they suit. A system face that was chosen for a part of a run of one
-- script is used for the rest of the run too, as far as it has the glyphs.
function FontList:itemize(code_points, script_by_index, is_cluster_end_by_index, language_tag)
	--: is(code_points, List(Number))
	--: is(script_by_index, Map(Number, String))
	--: is(is_cluster_end_by_index, List(Boolean)); is(language_tag, Optional(String))
	--: returns(List(FaceRun))
	local face_runs = {}
	--: is(face_runs, List(FaceRun))
	local face_run = nil
	--: is(face_run, Optional(FaceRun))
	local matched_languages = list_matched_languages(self, language_tag)
	local run_face, run_script = nil, nil

	local function choose_face(cluster, next_index)
		--: is(cluster, Cluster)
		--: returns(Face)
		-- Control characters aren't drawn. Otherwise, one of the few fonts that have a glyph for them would also be used for the text after
		-- them.
		if (cluster.required_code_points[1] or 0) < 0x20 then return self.primary end
		for _, face in ipairs(self.faces) do
			if is_face_suitable(self, face, cluster, matched_languages) then return face end
		end
		local previous_face = run_face
		-- Emoji fonts have spaces and digits too, but those belong to the text.
		if previous_face and cluster.script == run_script and has_all_glyphs(previous_face, cluster.required_code_points) and previous_face.has_color_glyphs == (cluster.needs_color == true) then
			return previous_face
		end
		local system_face = find_best_system_face(self, cluster, code_points, script_by_index, next_index, matched_languages)
		local primary = self.primary
		local chosen_face = system_face and (#self.faces == 0 and system_face.file == primary.file and system_face.index == primary.index and primary or self.load_system_face(system_face, self.weight, self.is_italic and not system_face.is_italic and SYNTHETIC_ITALIC or nil))
		-- If nothing suits, use any face with the glyphs, or else the missing glyph of the primary face.
		for _, face in ipairs(self.faces) do
			if not chosen_face and has_all_glyphs(face, cluster.required_code_points) then chosen_face = face end
		end
		local last_resort_face = self.last_resort_face
		if not chosen_face and last_resort_face and has_all_glyphs(last_resort_face, cluster.required_code_points) then chosen_face = last_resort_face end
		run_face, run_script = chosen_face or self.primary, cluster.script
		return chosen_face or self.primary
	end

	local cluster = { required_code_points = {}, needs_color = nil, script = nil }
	--: is(cluster, Cluster)
	local first_index, presentation_selector = 1, nil
	for index, code_point in ipairs(code_points) do
		local presentation_flags = get_presentation(code_point)
		if index == first_index then
			cluster.required_code_points[1] = code_point
			cluster.script = script_by_index[index]
			cluster.needs_color = presentation_flags % 2 == EMOJI_PRESENTATION or nil
			presentation_selector = nil
		else
			if math.floor(presentation_flags / DEFAULT_IGNORABLE) % 2 == 0 then cluster.required_code_points[#cluster.required_code_points + 1] = code_point end
			if not presentation_selector and (code_point == TEXT_PRESENTATION_SELECTOR or code_point == EMOJI_PRESENTATION_SELECTOR) then
				presentation_selector = code_point
				cluster.needs_color = code_point == EMOJI_PRESENTATION_SELECTOR
			end
		end
		if is_cluster_end_by_index[index] or index == #code_points then
			local face = choose_face(cluster, index + 1)
			if face_run and face_run.face == face then
				face_run.last_code_point_index = index
			else
				local run_index = #face_runs + 1
				face_runs[run_index] = { first_code_point_index = first_index, last_code_point_index = index, face = face }
				face_run = face_runs[run_index]
			end
			for i = 2, #cluster.required_code_points do cluster.required_code_points[i] = nil end
			first_index = index + 1
		end
	end
	return face_runs
end

local EMPHASES = { "bold", "italic", "bold italic" }
function FontList:has_face(face)
	--: is(face, Face)
	--: returns(Boolean)
	for _, listed_face in ipairs(self.faces) do if listed_face == face then return true end end
	return false
end

-- Why a character is drawn with a face.
--
-- font_source:
--   "own": The user has chosen the font. user_font_index says which of the chosen fonts it is.
--   "program": Another font of the list.
--   "system": Chosen from all fonts of the system.
--   "none": No font has a glyph for it.
-- selection_rules: By what a system face was chosen, in this order: "only" (no other font has the character), "color", "strong",
--   "language", "weak" (the preferences of fontconfig), "rest" (it has more of the text that follows), "style"; or only "default": the font
--   that fontconfig prefers in general.
--: FontSelectionReason = { font_source = String, user_font_index = Number, selection_rules = List(String) }

-- language_tag: That of the text, or nil. If the character is drawn with the font of the text before it, the reason isn't known here, and
-- selection_rules is empty.
function FontList:explain_face_choice(code_point, face, language_tag)
	--: is(code_point, Number); is(face, Face); is(language_tag, Optional(String))
	--: returns(FontSelectionReason)
	local user_font_index = 0
	for _, emphasis in ipairs(EMPHASES) do
		-- Bold and italic text has a list of its own.
		if not self.is_emphasized and self:get_emphasized_list(emphasis):has_face(face) then return self:get_emphasized_list(emphasis):explain_face_choice(code_point, face, language_tag) end
	end
	for _, listed_face in ipairs(self.faces) do
		if self.is_user_selected[listed_face] then user_font_index = user_font_index + 1 end
		if listed_face == face then
			if not has_glyph(face, code_point) then return { font_source = "none", user_font_index = user_font_index, selection_rules = {} } end
			if self.is_user_selected[listed_face] then return { font_source = "own", user_font_index = user_font_index, selection_rules = {} } end
			if not self.last_resort_face or listed_face.file == self.last_resort_face.file then return { font_source = "program", user_font_index = 0, selection_rules = {} } end
			return { font_source = "system", user_font_index = 0, selection_rules = { "default" } }
		end
	end
	if self.last_resort_face and face.file == self.last_resort_face.file then return { font_source = "program", user_font_index = 0, selection_rules = {} } end
	local selection_rules, presentation_flags, script_tag = {}, get_presentation(code_point), script.get_script_tag(code_point) --: is(selection_rules, List(String))
	local cluster = { required_code_points = { code_point }, needs_color = presentation_flags % 2 == EMOJI_PRESENTATION or nil, script = script_tag } --: is(cluster, Cluster)
	local system_face = find_best_system_face(self, cluster, { code_point }, {}, 2, list_matched_languages(self, language_tag), function(rule) selection_rules[#selection_rules + 1] = rule end)
	if not system_face or system_face.file ~= face.file or system_face.index ~= face.index then selection_rules = {} end
	return { font_source = "system", user_font_index = 0, selection_rules = selection_rules }
end

-- resolve_font_choice(font_choice, letters, program_face): Returns nil if nothing was chosen, and what can't be used.
--: FontFamily = { name = String, is_monospaced = Boolean }
--: Fonts = {
--:   load_face = Function({ String, Optional(Number), Optional(Variations), Optional(harfbuzz.SyntheticStyle), Optional(Map(String, Number)) }, { Optional(Face), Optional(String) }),
--:   load_family_face = Function({ String, Optional(Number), Optional(choices.FontChoice) }, { Optional(Face) }),
--:   create_font_list = Function({ List(Face), Optional(FontListOptions) }, { FontList }),
--:   load_face_for_letters = Function({ String }, { Optional(Face) }),
--:   load_system_face = Function({ SystemFace, Optional(Number), Optional(harfbuzz.SyntheticStyle), Optional(choices.FontChoice) }, { Optional(Face) }),
--:   list_families = Function({}, { List(FontFamily) }),
--:   list_font_paths = Function({ String, String }, { List(String) }),
--:   get_display_name = Function({ Face }, { String }),
--:   get_family_name = Function({ Face }, { String }),
--:   load_preferred_face = Function({ List(String), Optional(Number), Optional(choices.FontChoice) }, { Optional(Face) }),
--:   resolve_font_choice = Function({ choices.FontChoice, Optional(String), Face }, { Optional(FontList), List(String) }),
--: }

return function(options)
	--: is(options, Options)
	--: returns(Fonts)
	local fonts = {}
	local face_by_key, opened_file_by_path = {}, {}
	local last_face_id = 0

	-- By the table of a face's languages, which exists as long as this one does.
	local declared_languages_by_table = {}
	--: is(declared_languages_by_table, Map(Map(String, Number), List(DeclaredLanguage)))
	local function get_parsed_languages(strength_by_language)
		--: is(strength_by_language, Map(String, Number))
		--: returns(List(DeclaredLanguage))
		local declared_languages = declared_languages_by_table[strength_by_language]
		if not declared_languages then
			declared_languages = parse_declared_languages(strength_by_language)
			declared_languages_by_table[strength_by_language] = declared_languages
		end
		return declared_languages
	end

	local function create_harfbuzz_face(font_path, opened_file, face_index)
		--: is(font_path, String)
		--: is(opened_file, OpenedFontFile)
		local face_tables = opened_file.tables_by_face[face_index + 1]
		local large_face = face_tables and options.harfbuzz.create_large_face(face_tables)
		if large_face then return large_face end
		local file_bytes = opened_file.file_content
		if not file_bytes then
			local file_size, size_error = opened_file.file:size()
			if not file_size then error(size_error or "") end
			local read_bytes, read_error = opened_file.file:read_at(0, file_size)
			if not read_bytes then error(read_error or "") end
			file_bytes = read_bytes
			opened_file.file_content = read_bytes
		end
		return options.harfbuzz.create_face(file_bytes, face_index)
	end

	local function open_font_file(font_path)
		--: is(font_path, String)
		--: returns(Optional(OpenedFontFile), Optional(String))
		local opened_file = opened_file_by_path[font_path]
		if not opened_file then
			local file, error_message = options.files.open_file_for_reading(font_path)
			if not file then return nil, error_message end
			opened_file = { file = file, tables_by_face = font_file.list_face_tables(file), harfbuzz_face_by_index = {}, file_content = nil }
			--: is(opened_file, OpenedFontFile)
			opened_file_by_path[font_path] = opened_file
		end
		return opened_file
	end

	-- face_index: From 0. Returns nil and an error message if the file can't be used.
	local function open_harfbuzz_face(font_path, face_index)
		--: is(font_path, String)
		--: is(face_index, Number)
		--: returns(Optional(harfbuzz.Face), Optional(String))
		local opened_file, error_message = open_font_file(font_path)
		if not opened_file then return nil, error_message end
		local cached_face = opened_file.harfbuzz_face_by_index[face_index]
		if cached_face then return cached_face end
		local has_succeeded, face_or_error = pcall(function() return create_harfbuzz_face(font_path, opened_file, face_index) end)
		if not has_succeeded then return nil, font_path .. ": " .. face_or_error end
		local face = face_or_error
		opened_file.harfbuzz_face_by_index[face_index] = face
		-- Nothing else will be read from it.
		if #opened_file.tables_by_face < 2 and not face.glyph_source then opened_file.file:close() end
		return face
	end

	-- Loads a face of a font file, or returns the one that was loaded before. face_index: From 0, which is the default. variations: Axis
	-- values, such as { wght = 400 }, or nil for the defaults. synthetic: Makes the font bolder or slanted. features: Apply to all text in
	-- this face. Returns nil and an error message if the file can't be used.
	function fonts.load_face(font_path, face_index, variations, synthetic, features)
		--: is(features, Optional(Map(String, Number)))
		--: is(synthetic, Optional(harfbuzz.SyntheticStyle))
		--: is(font_path, String)
		--: is(face_index, Optional(Number))
		local face_index_or_default = face_index or 0
		local face_key = font_path .. "\0" .. face_index_or_default .. "\0" .. serialize_variations(variations) .. (synthetic and "\0" .. synthetic.bold_ems .. "\0" .. synthetic.slant_ratio or "") .. (features and next(features) and "\0features " .. choices.serialize_tag_values(features) or "")
		local face = face_by_key[face_key]
		if face then return face end
		local harfbuzz_face, error_message = open_harfbuzz_face(font_path, face_index_or_default)
		if not harfbuzz_face then return nil, error_message end
		if harfbuzz_face.glyph_count == 0 then return nil, font_path .. " has no glyphs: not a supported font file" end
		local harfbuzz_font = options.harfbuzz.create_font(harfbuzz_face, harfbuzz_face.units_per_em, variations, synthetic, features)
		local metrics = harfbuzz_font:get_line_extents("ltr")
		last_face_id = last_face_id + 1
		face = {
			id = last_face_id, file = font_path, index = face_index_or_default, variations = variations, harfbuzz_face = harfbuzz_face, harfbuzz_font = harfbuzz_font,
			units_per_em = harfbuzz_face.units_per_em, ascender = metrics.ascender, descender = metrics.descender, line_gap = metrics.line_gap,
			has_color_glyphs = harfbuzz_face.color_formats.has_paint or harfbuzz_face.color_formats.has_layers or harfbuzz_face.color_formats.has_bitmaps, has_glyph_by_code_point = {}, ink_box_by_glyph = {}, strength_by_language = nil, font_choice = nil,
		}
		--: is(face, Face)
		face_by_key[face_key] = face
		return face
	end

	-- Returns the axis values for this weight and choice, or nil if all are the defaults.
	local function resolve_axis_values(axes, weight, font_choice)
		--: is(axes, List(Axis)); is(weight, Number); is(font_choice, Optional(choices.FontChoice))
		--: returns(Optional(Variations))
		local variations = {} --: is(variations, Variations)
		for _, axis in ipairs(axes) do
			local value = font_choice and font_choice.axes[axis.tag] or axis.tag == "wght" and weight or axis.default
			if value ~= axis.default then variations[axis.tag] = math.max(axis.min, math.min(axis.max, value)) end
		end
		return next(variations) and variations or nil
	end

	-- Loads a face of the system. weight: Applies if the face has a weight axis; the default is 400. font_choice: Its features and axis
	-- values are used.
	function fonts.load_system_face(system_face, weight, synthetic, font_choice)
		--: is(font_choice, Optional(choices.FontChoice))
		--: is(synthetic, Optional(harfbuzz.SyntheticStyle))
		--: is(system_face, SystemFace)
		--: is(weight, Optional(Number))
		--: returns(Optional(Face))
		local target_weight = weight or 400
		local face = fonts.load_face(system_face.file, system_face.index, resolve_axis_values(system_face.axes, target_weight, font_choice), synthetic, font_choice and font_choice.features)
		if face then face.strength_by_language, face.font_choice = system_face.strength_by_language, font_choice end
		return face
	end

	local function get_bold_weight(weight)
		--: is(weight, Number)
		--: returns(Number)
		return math.max(BOLD_WEIGHT, math.min(1000, weight + 200))
	end

	-- Returns the bold or italic face of the same family. If the family has none, the nearest one is made bolder or slanted.
	-- regular_weight: That of text that isn't bold.
	local function load_emphasized_face(face, is_bold, is_italic, regular_weight)
		--: is(regular_weight, Number)
		--: is(face, Face)
		--: is(is_bold, Boolean)
		--: is(is_italic, Boolean)
		--: returns(Face)
		local system_fonts, family_name = options.system_fonts, nil
		--: is(family_name, Optional(String))
		if system_fonts then
			for _, system_face in ipairs(system_fonts.get_database().faces) do
				if system_face.file == face.file and system_face.index == face.index then
					family_name = system_face.family_names[1]
					break
				end
			end
		end
		local weight = is_bold and get_bold_weight(regular_weight) or regular_weight
		if system_fonts and family_name then
			local best_match = select_cheapest(system_fonts.get_database().faces_by_family_key[describe.get_family_key(family_name)] or {}, function(system_face)
				return math.abs(system_face.width - 100) * 100000 + (system_face.is_italic ~= is_italic and 10000 or 0) + get_weight_distance(system_face, weight)
			end)[1]
			if best_match then
				local bold_ems = is_bold and get_weight_distance(best_match, weight) > 100 and SYNTHETIC_BOLD_EMS or 0
				local slant_ratio = is_italic and not best_match.is_italic and SYNTHETIC_SLANT_RATIO or 0
				local synthetic = { bold_ems = bold_ems, slant_ratio = slant_ratio } --: is(synthetic, harfbuzz.SyntheticStyle)
				local system_emphasized_face = fonts.load_system_face(best_match, weight, (bold_ems > 0 or slant_ratio > 0) and synthetic or nil, face.font_choice)
				if system_emphasized_face then return system_emphasized_face end
			end
		end
		return fonts.load_face(face.file, face.index, face.variations, { bold_ems = is_bold and SYNTHETIC_BOLD_EMS or 0, slant_ratio = is_italic and SYNTHETIC_SLANT_RATIO or 0 }, face.font_choice and face.font_choice.features) or face
	end

	-- Returns the upright face with the nearest weight (default 400) and width, or nil if the system doesn't have the family.
	function fonts.load_family_face(family_name, weight, font_choice)
		--: is(weight, Optional(Number)); is(font_choice, Optional(choices.FontChoice))
		--: returns(Optional(Face))
		local system_fonts = options.system_fonts
		if not system_fonts then return nil end
		local candidates = system_fonts.get_database().faces_by_family_key[describe.get_family_key(family_name)] or {}
		candidates = select_cheapest(candidates, function(system_face)
			return (system_face.is_italic and 10000 or 0) + math.abs(system_face.width - 100) * 10 + get_weight_distance(system_face, weight or 400)
		end)
		local best_match = candidates[1]
		return best_match and (fonts.load_system_face(best_match, weight, nil, font_choice))
	end

	local function get_empty_database()
		--: returns(SystemFaceDatabase)
		return { faces = {}, faces_by_family_key = {} }
	end

	-- letters: "fixed" for monospaced text, or the name of a family. Returns nil if the system has none.
	function fonts.load_face_for_letters(letters)
		--: is(letters, String)
		local system_fonts = options.system_fonts
		if letters ~= "fixed" or not system_fonts then return fonts.load_family_face(letters) end
		return fonts.load_preferred_face({ "monospace" }, nil, nil)
	end

	-- Creates a font list. Text is drawn with the first of its faces that suits it, then with a system face, and then with
	-- last_resort_face. The first face is the primary one, which determines the height of empty lines.
	--
	-- Options:
	--   primary: The primary face if `faces` is empty. Then the system's order decides for every character.
	--   uses_system_fonts: Without it, only the faces of the list are used.
	--   weight, is_italic: Of system faces. The default is 400 and upright.
	--   user_selected_faces: The faces that the user has chosen. They suit all languages.
	--   preferred_family_names: The families that the user has chosen. fontconfig returns its preferences for them.
	--: FontListOptions = { is_italic = Optional(Boolean), primary = Optional(Face), uses_system_fonts = Optional(Boolean), last_resort_face = Optional(Face), weight = Optional(Number), user_selected_faces = Optional(Map(Face, Boolean)), preferred_family_names = Optional(List(String)) }
	function fonts.create_font_list(listed_faces, list_options)
		--: is(listed_faces, List(Face))
		--: is(list_options, Optional(FontListOptions))
		--: returns(FontList)
		local primary_face = assert(listed_faces[1] or list_options and list_options.primary, "a font list needs a face")
		list_options = list_options or { primary = nil, uses_system_fonts = false, last_resort_face = nil, weight = nil, user_selected_faces = nil, preferred_family_names = nil }
		local system_fonts, uses_system_fonts = list_options.uses_system_fonts and options.system_fonts, list_options.uses_system_fonts
		local is_user_selected, preferred_family_names, regular_weight = list_options.user_selected_faces or {}, list_options.preferred_family_names, list_options.weight or 400
		local list_by_emphasis = {}
		--: is(list_by_emphasis, Map(String, FontList))
		local function list_preferred_families(language_tag)
			--: is(language_tag, Optional(String))
			--: returns(List(FamilyPreference))
			return system_fonts and system_fonts.list_preferred_families(language_tag, preferred_family_names) or {}
		end
		return setmetatable({
			create_emphasized_list = function(font_list, emphasis)
				--: is(font_list, FontList)
				--: is(emphasis, String)
				--: returns(FontList)
				local emphasized_list = list_by_emphasis[emphasis]
				if emphasized_list then return emphasized_list end
				local is_bold, is_italic = emphasis:find("bold", 1, true) ~= nil, emphasis:find("italic", 1, true) ~= nil
				local emphasized_faces = {}
				--: is(emphasized_faces, List(Face))
				local is_emphasized_user_selected = {} --: is(is_emphasized_user_selected, Map(Face, Boolean))
				for i, face in ipairs(font_list.faces) do
					local new_face = load_emphasized_face(face, is_bold, is_italic, regular_weight)
					emphasized_faces[i] = new_face
					if is_user_selected[face] then is_emphasized_user_selected[new_face] = true end
				end
				local emphasized_options = { is_italic = is_italic, primary = #listed_faces == 0 and load_emphasized_face(primary_face, is_bold, is_italic, regular_weight) or nil, uses_system_fonts = uses_system_fonts, last_resort_face = font_list.last_resort_face, weight = is_bold and get_bold_weight(regular_weight) or regular_weight, user_selected_faces = is_emphasized_user_selected, preferred_family_names = preferred_family_names }
				--: is(emphasized_options, FontListOptions)
				emphasized_list = fonts.create_font_list(emphasized_faces, emphasized_options)
				emphasized_list.is_emphasized = true
				list_by_emphasis[emphasis] = emphasized_list
				return emphasized_list
			end,
			is_emphasized = false, is_italic = list_options.is_italic == true, faces = listed_faces, primary = primary_face, last_resort_face = list_options.last_resort_face, weight = regular_weight, is_user_selected = is_user_selected, locale = options.locale, load_system_face = fonts.load_system_face,
			get_database = system_fonts and system_fonts.get_database or get_empty_database, list_preferred_families = list_preferred_families,
			system_faces_by_code_point = {}, system_faces_by_block = {}, family_ranks_by_language = {}, matched_languages_by_tag = {}, get_parsed_languages = get_parsed_languages,
		}, FontList)
	end

	-- By the first name of each family, in alphabetical order.
	local cached_families = nil --: is(cached_families, Optional(List(FontFamily)))
	function fonts.list_families()
		--: returns(List(FontFamily))
		local families = cached_families
		if families then return families end
		local system_families, family_by_name = {}, {} --: is(system_families, List(FontFamily)); is(family_by_name, Map(String, FontFamily))
		for _, system_face in ipairs(options.system_fonts and options.system_fonts.get_database().faces or {}) do
			local family_name = system_face.family_names[1] or ""
			local family = family_by_name[family_name]
			if family then family.is_monospaced = family.is_monospaced or system_face.is_monospaced == true
			-- Names that begin with a period are fonts for menus of macOS.
			elseif family_name ~= "" and family_name:sub(1, 1) ~= "." then
				local new_family = { name = family_name, is_monospaced = system_face.is_monospaced == true } --: is(new_family, FontFamily)
				family_by_name[family_name], system_families[#system_families + 1] = new_family, new_family
			end
		end
		table.sort(system_families, function(a, b) return a.name:lower() < b.name:lower() end)
		cached_families = system_families
		return system_families
	end

	-- Returns the files of the system's fonts with this family and style.
	function fonts.list_font_paths(family_name, style_name)
		--: is(family_name, String); is(style_name, String)
		--: returns(List(String))
		local font_paths = {} --: is(font_paths, List(String))
		if not options.system_fonts then return font_paths end
		for _, system_face in ipairs(options.system_fonts.get_database().faces_by_family_key[describe.get_family_key(family_name)] or {}) do if system_face.style_name == style_name then font_paths[#font_paths + 1] = system_face.file end end
		return font_paths
	end

	-- Returns the name of the family with the style, or with the axis values.
	function fonts.get_display_name(face)
		--: is(face, Face)
		--: returns(String)
		local family_names, style_name = describe.read_names(face.harfbuzz_face, face.harfbuzz_face:read_table("OS/2"))
		local display_name = family_names[1] or face.file:match("[^/]*$") or face.file
		local axis_values = face.variations and choices.serialize_tag_values(face.variations) or ""
		if axis_values ~= "" then return display_name .. " (" .. axis_values:gsub("=", " "):gsub(",", ", ") .. ")" end
		return display_name .. (style_name ~= "" and " " .. style_name or "")
	end

	-- Names for which fontconfig selects an installed font.
	local IS_GENERIC_FAMILY = { ["sans-serif"] = true, serif = true, monospace = true, ["system-ui"] = true, cursive = true, fantasy = true, math = true, emoji = true } --: is(IS_GENERIC_FAMILY, Set(String))

	function fonts.get_family_name(face)
		--: is(face, Face)
		--: returns(String)
		return describe.read_names(face.harfbuzz_face, face.harfbuzz_face:read_table("OS/2"))[1] or ""
	end

	-- Returns the first installed font that fontconfig prefers for these families, or nil.
	function fonts.load_preferred_face(family_names, weight, font_choice)
		--: is(family_names, List(String)); is(weight, Optional(Number)); is(font_choice, Optional(choices.FontChoice))
		--: returns(Optional(Face))
		for _, family_preference in ipairs(options.system_fonts and options.system_fonts.list_preferred_families(nil, family_names) or {}) do
			local face = fonts.load_family_face(family_preference.family_name, weight, font_choice)
			if face then return face end
		end
		return nil
	end

	-- Returns the program's font with this weight, and with the features and axis values of the choice.
	local function load_styled_program_face(program_face, weight, font_choice)
		--: is(program_face, Face); is(weight, Number); is(font_choice, choices.FontChoice)
		--: returns(Face)
		local axes = program_face.harfbuzz_face:list_axes()
		local synthetic_bold = { bold_ems = SYNTHETIC_BOLD_EMS, slant_ratio = 0 } --: is(synthetic_bold, harfbuzz.SyntheticStyle)
		local face = fonts.load_face(program_face.file, program_face.index, resolve_axis_values(axes, weight, font_choice), weight >= 600 and #axes == 0 and synthetic_bold or nil, font_choice.features)
		if not face then return program_face end
		face.font_choice = font_choice
		return face
	end

	-- Loads the font that the user named. Returns nil and an error message if that isn't possible.
	local function load_named_face(font_name, weight, font_choice, program_face)
		--: is(font_name, String); is(weight, Number); is(font_choice, choices.FontChoice); is(program_face, Face)
		--: returns(Optional(Face), String)
		if IS_GENERIC_FAMILY[font_name] then
			local face = fonts.load_preferred_face({ font_name }, weight, font_choice)
			return face, face and "" or "“" .. font_name .. "” has no installed font"
		elseif font_name == fonts.get_family_name(program_face) then return load_styled_program_face(program_face, weight, font_choice), "" end
		if not font_name:find("^~?/") then
			local face = fonts.load_family_face(font_name, weight, font_choice)
			if face then return face, "" end
			return nil, "“" .. font_name .. "” isn't installed"
		end
		local font_path, face_number = font_name:match("^(.*)#(%d+)$")
		font_path = font_path or font_name
		if font_path:sub(1, 1) == "~" then font_path = (options.home_folder_path or "") .. font_path:sub(2) end
		local face_index = math.max(0, (tonumber(face_number) or 1) - 1)
		local harfbuzz_face, error_message = open_harfbuzz_face(font_path, face_index)
		local face = harfbuzz_face and fonts.load_face(font_path, face_index, resolve_axis_values(harfbuzz_face:list_axes(), weight, font_choice), nil, font_choice.features)
		if not face then return nil, tostring(error_message or font_name .. " can't be used") end
		face.font_choice = font_choice
		return face, ""
	end

	-- Returns the font list for a choice, and an error message for each font that can't be used. Returns nil if nothing was chosen.
	-- letters: "fixed" for code, nil for other text. It decides about the general family, which is used if no family was chosen.
	-- program_face: The last resort.
	function fonts.resolve_font_choice(font_choice, letters, program_face)
		--: is(font_choice, choices.FontChoice); is(letters, Optional(String)); is(program_face, Face)
		--: returns(Optional(FontList), List(String))
		local error_messages, empty_choice = {}, choices.create_empty() --: is(error_messages, List(String))
		if choices.get_cache_key(font_choice) == choices.get_cache_key(empty_choice) then return nil, error_messages end
		local generic_family = letters and "monospace" or "sans-serif"
		local first_family, fallback_families = font_choice.family or generic_family, font_choice.fallback_families or {}
		local weight, faces, is_user_selected, family_names, is_face_listed = font_choice.weight or 400, {}, {}, {}, {} --: is(faces, List(Face)); is(is_user_selected, Map(Face, Boolean)); is(family_names, List(String)); is(is_face_listed, Set(Face))
		local system_primary_face = nil --: is(system_primary_face, Optional(Face))
		for fallback_index = 0, #fallback_families do
			local font_name = fallback_index == 0 and first_family or fallback_families[fallback_index] or ""
			local face, error_message = load_named_face(font_name, weight, fallback_index == 0 and font_choice or empty_choice, program_face)
			local is_program_font = font_name == fonts.get_family_name(program_face)
			if not font_name:find("^~?/") and not is_program_font then family_names[#family_names + 1] = font_name end
			-- If the user hasn't named a family, a missing general one isn't an error.
			if not face then error_messages[#error_messages + 1] = (fallback_index > 0 or font_choice.family) and error_message or nil
			elseif not is_face_listed[face] then
				-- The font for a general name can depend on the language. So if it's the only one, the system's order decides alone.
				if fallback_index == 0 and IS_GENERIC_FAMILY[font_name] and #fallback_families == 0 then system_primary_face = face
				else faces[#faces + 1], is_face_listed[face] = face, true end
				-- With a general name, the user hasn't chosen a specific font.
				is_user_selected[face] = not IS_GENERIC_FAMILY[font_name] and not is_program_font or nil
			end
		end
		-- If a font isn't installed, fontconfig can have a replacement, such as one with the same widths. So the system's order decides.
		if #faces == 0 and not system_primary_face then system_primary_face = fonts.load_preferred_face({ first_family, generic_family }, weight, nil) or program_face end
		if #family_names > 0 and family_names[#family_names] ~= generic_family then family_names[#family_names + 1] = generic_family end
		return fonts.create_font_list(faces, { primary = system_primary_face, uses_system_fonts = true, last_resort_face = program_face, weight = weight, user_selected_faces = is_user_selected, preferred_family_names = #family_names > 0 and family_names or nil }), error_messages
	end

	local exported_fonts = { load_face = fonts.load_face, load_system_face = fonts.load_system_face, load_family_face = fonts.load_family_face, load_face_for_letters = fonts.load_face_for_letters, create_font_list = fonts.create_font_list, list_families = fonts.list_families, list_font_paths = fonts.list_font_paths, get_display_name = fonts.get_display_name, get_family_name = fonts.get_family_name,
		load_preferred_face = fonts.load_preferred_face, resolve_font_choice = fonts.resolve_font_choice } --: is(exported_fonts, Fonts)
	return exported_fonts
end
