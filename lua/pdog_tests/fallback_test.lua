-- Font fallback: which face itemization picks for text by script,
-- language, presentation and the configuration's preferences, and the
-- system font scanner, against faces described in the tests (no system
-- fonts needed).
local font_names = require("text.font_names")
local script = require("unicode.scripts")
local segment = require("unicode.segmentation")
local support = ...
local system_fonts = require("text.system_fonts")
local utf8 = require("unicode.utf8")

local test_font = support.test_font

local function cps_of(s) return (utf8.decode_lossy(s)) end

-- A system face record as text.system_fonts gives it, covering every
-- code point in `chars`. Records name distinct test font files so each
-- loads as its own face.
local function record(file, family, langs, chars, extra)
	local set = {}
	for _, c in ipairs(cps_of(chars)) do set[c] = true end
	local r = setmetatable({ file = test_font(file), index = 0, family_names = { family }, style_name = "Regular", weight = 400,
		width = 100, is_italic = false, strength_by_language = langs, has_color_glyphs = false, outline_format = "TrueType", axes = {} }, { __index = {
		has_code_point = function(_, cp) return set[cp] == true end, has_code_point_in_range = function() return true end } })
	for k, v in pairs(extra or {}) do r[k] = v end
	return r
end

local function itemize(list, text, lang)
	local cps = cps_of(text)
	local n = #cps
	local scripts = {}
	for _, r in ipairs(script.split_into_script_runs(cps, 1, n)) do
		for k = r.first_code_point_index, r.last_code_point_index do scripts[k] = r.script_tag end
	end
	local faces = {}
	for _, one in ipairs(list:itemize(cps, scripts, segment.find_grapheme_cluster_boundaries(cps), lang)) do
		for k = one.first_code_point_index, one.last_code_point_index do faces[k] = one.face end
	end
	return faces
end

-- A font list of the face at file, and that face, for a user with that locale
-- on a system with these faces that prefers what preferred(tag) lists. The
-- face is loaded apart from a system face of the same file.
local function list_of(file, locale, faces, preferred)
	local fonts = support.fonts(locale, { get_database = function() return { faces = faces, faces_by_family_key = {} } end,
		list_preferred_families = preferred or function() return {} end })
	local face = assert(fonts.load_face(file, 0, { wght = 1 }))
	return fonts.create_font_list({ face }, { uses_system_fonts = true }), face
end

local HAN = "骨直角"

local T = {}

function T.han_follows_the_language()
	local ja = record("cff.otf", "Han JP", { ja = 2, ["zh-Hans"] = 1 }, HAN)
	local sc = record("var.ttf", "Han SC", { ["zh-Hans"] = 2, ja = 1 }, HAN)
	local tc = record("colrv1.ttf", "Han TC", { ["zh-Hant"] = 2 }, HAN)
	local list = list_of(test_font("cff.otf"), "C", { ja, sc, tc })
	assert(itemize(list, HAN, "zh-Hans")[1].file == sc.file, "zh-Hans")
	assert(itemize(list, HAN, "zh-CN")[1].file == sc.file, "zh-CN")
	assert(itemize(list, HAN, "zh-TW")[1].file == tc.file, "zh-TW")
	assert(itemize(list, HAN, "ja")[1].file == ja.file, "ja")
	-- Without a language of its own, text follows the user's locale.
	local f = itemize(list_of(test_font("cff.otf"), "zh_TW.UTF-8", { ja, sc, tc }), HAN, nil)[1]
	assert(f.file == tc.file, "locale zh_TW: " .. f.file)
end

-- Faces declaring their languages as name tables do (a region, no
-- script): the language's script tells Simplified from Traditional, and
-- both from Japanese and Korean. The configuration is asked in its own
-- terms for the tag with its likely script and region.
function T.han_follows_the_script()
	local ja = record("cff.otf", "Han JP", { ja = 2 }, HAN)
	local sc = record("var.ttf", "Han SC", { ["zh-CN"] = 2 }, HAN)
	local tc = record("colrv1.ttf", "Han TC", { ["zh-TW"] = 2 }, HAN)
	local kr = record("cff.otf", "Han KR", { ko = 2 }, HAN, { index = 1 })
	local asked = {}
	local list = list_of(test_font("cff.otf"), "C", { ja, sc, tc, kr }, function(tag)
		asked[#asked + 1] = tag
		return {}
	end)
	assert(itemize(list, HAN, "zh-Hant")[1].file == tc.file, "zh-Hant")
	assert(itemize(list, HAN, "zh-HK")[1].file == tc.file, "zh-HK")
	assert(itemize(list, HAN, "zh")[1].file == sc.file, "zh")
	assert(itemize(list, HAN, "zh-Hans-SG")[1].file == sc.file, "zh-Hans-SG")
	assert(itemize(list, HAN, "ja-JP")[1].file == ja.file, "ja-JP")
	assert(asked[1] == "zh-Hant-TW", tostring(asked[1]))
end

function T.list_face_kept_unless_it_declares_another_language()
	local sc = record("var.ttf", "Han SC", { ["zh-Hans"] = 2 }, "骨")
	local list, bundled = list_of(support.BUNDLED, "en_US.UTF-8", { sc })
	assert(itemize(list, "骨", "ja")[1] == bundled, "Japanese text keeps the bundled Japanese font")
	assert(itemize(list, "骨", nil)[1] == bundled, "text without a language keeps it")
	assert(itemize(list, "骨", "zh-Hans")[1].file == sc.file, "Chinese text goes to the Chinese face")
	assert(itemize(list, "abc", "zh-Hans")[1] == bundled, "Latin text stays")
end

function T.whole_run_on_one_face()
	local partial = record("cff.otf", "Partial", { ko = 2 }, "한")
	local whole = record("var.ttf", "Whole", { ko = 2 }, "한국어")
	local list = list_of(support.BUNDLED, "C", { partial, whole })
	local faces = itemize(list, "한국어", "ko")
	assert(faces[1].file == whole.file and faces[2] == faces[1] and faces[3] == faces[1], "one face for the run")
end

function T.preferences_rank_with_their_binding()
	local a = record("cff.otf", "Alpha", { ["zh-Hans"] = 2 }, HAN)
	local b = record("var.ttf", "Beta", { ja = 2 }, HAN)
	local function list(binding)
		return (list_of(support.BUNDLED, "C", { a, b }, function() return { { family_name = "Beta", is_strong = binding } } end))
	end
	assert(itemize(list(true), HAN, "zh-Hans")[1].file == b.file, "a strong family outranks the language")
	assert(itemize(list(false), HAN, "zh-Hans")[1].file == a.file, "a weak one doesn't")
end

function T.emoji_presentation()
	local mono = record("cff.otf", "Symbols", {}, "❤😀")
	local color = record("colrv1.ttf", "Emoji", {}, "❤😀\u{fe0f}", { has_color_glyphs = true })
	local list = list_of(support.BUNDLED, "C", { mono, color })
	assert(itemize(list, "😀", nil)[1].file == color.file, "emoji presentation by default")
	assert(itemize(list, "😀\u{fe0e}", nil)[1].file == mono.file, "VS15 asks for text")
	assert(itemize(list, "❤\u{fe0f}", nil)[1].file == color.file, "VS16 asks for emoji")
	assert(itemize(list, "❤", nil)[1].file == mono.file, "text presentation by default")
end

function T.last_resort_and_missing()
	local fonts = support.fonts()
	local primary, bundled = assert(fonts.load_face(test_font("cff.otf"))), assert(fonts.load_face(support.BUNDLED))
	local list = fonts.create_font_list({ primary }, { last_resort_face = bundled })
	assert(itemize(list, "あ", nil)[1] == bundled, "the last resort draws what nothing else has")
	assert(itemize(list, "\u{10ffff}", nil)[1] == primary, "nothing has it: the primary face's missing glyph")
end

-- The scanner's database of data/tests/fonts, opened(path) called for every font
-- file read.
local function scan(cache, opened)
	local files = setmetatable({ open_file_for_reading = function(p)
		opened(p)
		return support.files.open_file_for_reading(p)
	end }, { __index = support.files })
	local dir = support.files.realpath(support.root .. "/data/tests/fonts")
	return system_fonts({ harfbuzz = support.hb, memory = support.memory, files = files, cache = cache,
		config = { directories = { dir }, accepts_path = function() return true end, accepts_font = function() return true end } })
		.get_database()
end

function T.scan_test_fonts()
	local kept
	local cache = { read_cache = function() return kept end, write_cache = function(text) kept = text end }
	local reads = 0
	local function opened() reads = reads + 1 end
	scan(cache, opened)
	assert(reads > 0 and kept, "the font files are read and remembered")
	reads = 0
	local db = scan(cache, opened)
	assert(reads == 0, "a remembered directory isn't read again")
	local by = {}
	for _, f in ipairs(db.faces) do by[f.family_names[1]] = f end
	local cff, var, colr = by["Test CFF"], by["Test Var"], by["Test COLRv1"]
	assert(cff and var and colr, "all three test fonts found")
	assert(cff.outline_format == "CFF" and var.outline_format == "TrueType", "formats")
	assert(colr.has_color_glyphs and not cff.has_color_glyphs, "color")
	assert(#var.axes == 1 and var.axes[1].tag == "wght" and var.axes[1].max == 900, "axes")
	assert(cff:has_code_point(0x4f) and cff:has_code_point(0x49) and not cff:has_code_point(0x41), "coverage")
	assert(db.faces_by_family_key[font_names.get_family_key("Test CFF")][1] == cff, "by family")
	local face = support.fonts().load_system_face(var, 700)
	assert(face.variations.wght == 700, "instanced at the wanted weight")
end

return T
