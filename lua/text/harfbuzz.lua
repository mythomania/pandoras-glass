-- HarfBuzz: font faces, shaping, glyph outlines and color glyphs, with its
-- built-in OpenType font and Unicode functions.
--
--   harfbuzz(hb, memory) -> the functions below; hb: the library
--     (c.harfbuzz); memory: bind.memory
--
-- Units: a font has an integer scale, and every position and extent it
-- returns is in the units that scale implies: one em equals `scale` units.
-- Pass the face's upem to get font units. Y grows upward (ascender > 0,
-- descender < 0).
local bit = require("bit")
local c = require("c.harfbuzz")
local font_file = require("text.font_file")
local font_names = require("text.font_names")
local memories = require("bind.memory")
local one_glyph = require("text.one_glyph")
local scripts_of = require("unicode.scripts")
local utf8 = require("unicode.utf8")

local abs = math.abs
local band, rshift = bit.band, bit.rshift

-- A font whose glyphs take more bytes than this isn't read whole. Reading one glyph takes 20 to 40 µs longer than from a
-- font that was, and few that aren't CJK or emoji are larger.
local LARGE = 2 * 1024 * 1024
-- Fonts of one glyph that are kept: text is measured before it's drawn.
local MOST_KEPT = 256
-- The tables that hold them. What they are for can be made for one glyph.
local GLYPH_TABLES = { ["glyf"] = true, ["loca"] = true, ["gvar"] = true, ["CFF "] = true, ["CFF2"] = true, ["CBDT"] = true,
	["CBLC"] = true }
-- What nothing here asks HarfBuzz for: pictures in SVG, vertical text and the signature.
local UNUSED = { ["SVG "] = true, ["vmtx"] = true, ["VVAR"] = true, ["VORG"] = true, ["DSIG"] = true }
-- What a font of one glyph has in common with its font.
local SHARED = { head = true, fvar = true, avar = true }
-- Scripts whose letters HarfBuzz only takes apart if the font doesn't have them.
local WHOLE_LETTERS = { Zyyy = true, Zinh = true, Latn = true, Grek = true, Cyrl = true, Hani = true, Hira = true, Kana = true,
	Bopo = true, Hang = true, Armn = true, Geor = true,
	Hebr = true }

--: local View = memories.View
--: local Library = c.Library
--: Axis = { tag = String, min = Number, default = Number, max = Number }
-- paint: COLRv1, layers: COLRv0, png: CBDT or sbix.
--: Colors = { paint = Boolean, layers = Boolean, png = Boolean }
--: LineExtents = { ascender = Number, descender = Number, line_gap = Number }
-- An ink box relative to the glyph's origin: y_bearing is the top edge, and
-- height is negative for a glyph that extends downward.
--: Extents = { x_bearing = Number, y_bearing = Number, width = Number, height = Number }
-- What takes a shaped glyph: its number; cluster: the byte offset in the text of the first character it comes from; adv,
-- dx, dy; unsafe: whether breaking the text before that character needs both sides shaped again.
--: Take = Function({ Number, Number, Number, Number, Number, Boolean }, {})

-- An outline is a list of closed contours; a contour is a list of points
-- { x, y, kind } in scale units (y up): kind 1 is a point on the curve,
-- 0 the control point of a quadratic Bézier between the on-curve points
-- around it, 2 one of the two control points of a cubic, and 3 an
-- on-curve point exactly midway between the quadratic control points
-- around it, which they imply (TrueType leaves such points out). A
-- contour starts with an on-curve point and closes back to it, which is
-- not repeated.
--: Point = { Number, Number, Number }
--: Contour = List(Point)

-- What a color glyph is painted with, in scale units, y up. mode of a group:
-- how it is composited onto what is below, as COMPOSITE_MODES names it.
-- r, g, b, a: 0 to 255, not premultiplied. fg: it is the text color, and a
-- its alpha factor.
--: Color = { r = Number, g = Number, b = Number, a = Number, fg = Boolean }
--: Stop = { offset = Number, color = Color }
-- extend: "pad", "repeat" or "reflect", as the COLR table defines them.
--: Stops = { list = List(Stop), extend = String }
-- x' = a x + c y + e, y' = b x + d y + f. Applied to all until its pop.
--: Affine = { a = Number, b = Number, c = Number, d = Number, e = Number, f = Number }
--: PushTransform = { discriminator = "push_transform", by = Affine }
--: PopTransform = { discriminator = "pop_transform" }
--: PushClipGlyph = { discriminator = "push_clip_glyph", gid = Number }
--: PushClipBox = { discriminator = "push_clip_box", x0 = Number, y0 = Number, x1 = Number, y1 = Number }
--: PopClip = { discriminator = "pop_clip" }
--: Solid = { discriminator = "color", color = Color }
-- format: "png ", "BGRA" or "svg ".
--: Picture = { discriminator = "image", data = String, w = Number, h = Number, format = String, extents = Optional(Extents) }
--: Linear = { discriminator = "linear", stops = Stops, x0 = Number, y0 = Number, x1 = Number, y1 = Number, x2 = Number, y2 = Number }
--: Radial = { discriminator = "radial", stops = Stops, x0 = Number, y0 = Number, r0 = Number, x1 = Number, y1 = Number, r1 = Number }
-- start, finish: radians.
--: Sweep = { discriminator = "sweep", stops = Stops, x = Number, y = Number, start = Number, finish = Number }
--: PushGroup = { discriminator = "push_group" }
--: PopGroup = { discriminator = "pop_group", mode = String }
--: Paint = OneOf(PushTransform, PopTransform, PushClipGlyph, PushClipBox, PopClip, Solid, Picture, Linear, Radial, Sweep, PushGroup, PopGroup)

--: Variations = Map(String, Number)

local function tag(s)
	--: is(s, String)
	--: returns(Number)
	local value = 0
	for i = 1, 4 do value = value * 256 + (s:byte(i) or 32) end
	return value
end

local function tag_string(t)
	--: is(t, Number)
	--: returns(String)
	return string.char(rshift(t, 24), band(rshift(t, 16), 255), band(rshift(t, 8), 255), band(t, 255))
end

-- hb_color_t is BGRA, blue in the high byte.
local function color(value, fg)
	--: is(value, Number); is(fg, Boolean)
	--: returns(Color)
	return { r = band(rshift(value, 8), 255), g = band(rshift(value, 16), 255), b = rshift(value, 24),
		a = band(value, 255), fg = fg }
end

local function point(x, y, kind)
	--: is(x, Number); is(y, Number); is(kind, Number)
	--: returns(Point)
	return { x, y, kind }
end

return function(hb, memory)
	--: is(hb, Library)
	--: is(memory, memories.Memory)
	local M = {}
	local new = hb.new

	-- HarfBuzz gives an empty object in place of a new one when it's out of
	-- memory.
	local function made(object, what)
		return object or error("HarfBuzz can't make a " .. what)
	end

	local Face = {}
	Face.__index = Face

	-- glyph: as text.one_glyph makes it, if `face` has no glyphs itself; tables: what it was made of; shared: SHARED.
	--: Split = { glyph = Function({ Number }, { Optional(Map(String, String)) }), tables = font_file.FontTablesByTag, shared = Map(String, String) }

	local function wrap_face(face, split)
		--: is(face, c.hb_face_t)
		--: is(split, Optional(Split))
		--: returns(Face)
		return setmetatable({
			hb = face, upem = hb.hb_face_get_upem(face), glyph_count = hb.hb_face_get_glyph_count(face) or 0,
			color = { paint = hb.hb_ot_color_has_paint(face), layers = hb.hb_ot_color_has_layers(face),
				png = hb.hb_ot_color_has_png(face) or (split and split.tables.CBDT and split.tables.CBLC) ~= nil },
			split = split, has_positions = hb.hb_ot_layout_has_positioning(face), is_simple = {},
		}, Face)
	end

	local function blob_of(data)
		--: is(data, View)
		--: returns(c.hb_blob_t)
		return made(hb.hb_blob_create_HB_MEMORY_MODE_READONLY(data), "blob")
	end

	-- Face index (from 0) of the bytes of a font file, which are kept, not
	-- copied. Fields: upem (units per em), glyph_count, color (Colors); split:
	-- nil.
	function M.face(data, index)
		--: is(data, View)
		--: returns(Face)
		local blob = blob_of(data)
		if index >= (hb.hb_face_count(blob) or 0) then error("no face " .. index .. " in font data", 2) end
		return wrap_face(made(hb.hb_face_create(blob, index), "face"))
	end

	local function build(tables)
		--: is(tables, Map(String, View))
		--: returns(c.hb_face_t)
		local face = made(hb.hb_face_builder_create(), "face")
		for t, bytes in pairs(tables) do
			local blob = blob_of(bytes)
			if not hb.hb_face_builder_add_table(face, tag(t), blob) then error("HarfBuzz can't add a table") end
			hb.hb_blob_destroy(blob)
		end
		return face
	end

	-- The tables of a face that `is_wanted` says.
	local function read_tables(tables, is_wanted)
		--: is(tables, font_file.FontTablesByTag)
		--: is(is_wanted, Function({ String }, { Boolean }))
		--: returns(Map(String, View))
		local read = {}
		for t, one in pairs(tables) do
			local bytes = is_wanted(t) and one.size > 0 and one:read_all_bytes()
			if bytes and bytes:size() > 0 then read[t] = bytes end
		end
		return read
	end

	-- A face made of tables, e.g. the few that describe it.
	function M.face_from_tables(tables) return wrap_face(build(tables)) end

	-- A face of a large font file (text.font_file), whose glyphs are read when
	-- they are needed, or nil if this one should be read whole. large
	-- (optional): instead of LARGE.
	function M.large_face(tables, large)
		--: is(tables, font_file.FontTablesByTag)
		--: is(large, Optional(Number))
		local size = 0
		for t, one in pairs(tables) do
			if GLYPH_TABLES[t] then size = size + one.size end
		end
		local glyph = size > (large or LARGE) and one_glyph(tables)
		if not glyph then return nil end
		local shared = {}
		for t, bytes in pairs(read_tables(tables, function(t) return SHARED[t] == true end)) do
			shared[t] = bytes:text(0, bytes:size())
		end
		return wrap_face(build(read_tables(tables, function(t) return not (GLYPH_TABLES[t] or UNUSED[t]) end)),
			{ glyph = glyph, tables = tables, shared = shared })
	end

	-- A blob's bytes, or nil when it has none. Ends it.
	local function take(blob)
		--: is(blob, Optional(c.hb_blob_t))
		--: returns(Optional(String))
		if not blob then return nil end
		local data = hb.hb_blob_get_data(blob)
		local s = data and data:size() > 0 and data:text(0, data:size()) or nil
		hb.hb_blob_destroy(blob)
		return s
	end

	-- Face index (from 0) of the bytes of a font file as a file of its own, in one weight (as in CSS) if it's a variable font, for programs that only take the first face and the default of its
	-- axes. nil: it has no glyphs, or is damaged. A font with all of Chinese takes most of a second.
	function M.single(data, index, weight)
		--: is(data, View)
		--: is(index, Number)
		--: is(weight, Number)
		--: returns(Optional(String))
		local blob = blob_of(data)
		local face = made(hb.hb_face_create(blob, index), "face")
		local wanted = made(hb.hb_subset_input_create_or_fail(), "list of what to keep")
		hb.hb_subset_input_keep_everything(wanted)
		hb.hb_subset_input_pin_axis_location(wanted, face, tag("wght"), weight)
		local own = hb.hb_subset_or_fail(face, wanted)
		local bytes = own and take(hb.hb_face_reference_blob(own))
		if own then hb.hb_face_destroy(own) end
		hb.hb_subset_input_destroy(wanted)
		hb.hb_face_destroy(face)
		hb.hb_blob_destroy(blob)
		return bytes
	end

	-- The bytes of a table, or nil when the face has none.
	function Face:table(t) return take(hb.hb_face_reference_table(self.hb, tag(t))) end

	-- Code points the face maps to glyphs, as a flat list of inclusive
	-- ranges: first1, last1, first2, last2, ... ascending.
	function Face:unicodes()
		local set = made(hb.hb_set_create(), "set")
		hb.hb_face_collect_unicodes(self.hb, set)
		local out = {}
		local first, last = hb.hb_set_next_range(set, hb.HB_SET_VALUE_INVALID)
		while first and last do
			out[#out + 1] = first
			out[#out + 1] = last
			first, last = hb.hb_set_next_range(set, last)
		end
		hb.hb_set_destroy(set)
		return out
	end

	-- The name table's strings; language is BCP 47, text UTF-8.
	--: local Name = font_names.NameRecord
	function Face:names()
		local entries = hb.hb_ot_name_list_names(self.hb)
		local out = {}
		--: is(out, List(Name))
		if not entries then return out end
		for i = 0, entries:size() - 1 do
			local id, language = entries:get_name_id(i), entries:get_language(i)
			if language then
				local length = hb.hb_ot_name_get_utf8(self.hb, id, language, memory.Bytes(1)) or 0
				local text = memory.Bytes(length + 1)
				local _, written = hb.hb_ot_name_get_utf8(self.hb, id, language, text)
				out[#out + 1] = { name_id = id, language = hb.hb_language_to_string(language) or "", text = text:text(0, written or 0) }
			end
		end
		return out
	end

	-- Variation axes, none for a face that doesn't vary.
	function Face:axes()
		local buf = new.hb_ot_var_axis_info_t(64)
		local _, n = hb.hb_ot_var_get_axis_infos(self.hb, 0, buf)
		local out = {}
		--: is(out, List(Axis))
		for i = 0, n - 1 do
			out[#out + 1] = { tag = tag_string(buf:get_tag(i)), min = buf:get_min_value(i), default = buf:get_default_value(i),
				max = buf:get_max_value(i) }
		end
		return out
	end

	-- A metadata entry of the meta table ("dlng" design languages, "slng"
	-- supported languages: comma-separated ScriptLangTags), or nil.
	function Face:meta(t) return take(hb.hb_ot_meta_reference_entry(self.hb, tag(t))) end
	--: extends(Face, font_names.NamedFace)

	local Font = {}
	Font.__index = Font

	-- For a family without such faces. bold: how much wider all strokes are, slant: how far a glyph leans for its height, both from 0 to 1, in ems.
	--: Synthetic = { bold = Number, slant = Number }
	local function make_font(face, scale, variations, synthetic)
		--: is(face, c.hb_face_t)
		--: is(variations, c.hb_variation_t)
		--: is(synthetic, Optional(Synthetic))
		--: returns(c.hb_font_t)
		local font = made(hb.hb_font_create(face), "font")
		hb.hb_font_set_scale(font, scale, scale)
		if variations:size() > 0 then hb.hb_font_set_variations(font, variations) end
		if synthetic then
			-- Advances stay the same, so that a fixed-width font stays that.
			if synthetic.bold ~= 0 then hb.hb_font_set_synthetic_bold(font, synthetic.bold, 0, true) end
			if synthetic.slant ~= 0 then hb.hb_font_set_synthetic_slant(font, synthetic.slant) end
		end
		return font
	end

	-- The font of a face with all tables, which are read now if they weren't.
	local function whole(font)
		--: is(font, Font)
		--: returns(c.hb_font_t)
		local face = font.face
		local split = face.split
		if split then
			face.hb = build(read_tables(split.tables, function(t) return t ~= "SVG " end))
			face.split = nil
		end
		if font.of ~= face.hb then
			font.hb, font.of = make_font(face.hb, font.scale, font.variations, font.synthetic), face.hb
			font.by_glyph, font.kept = {}, 0
		end
		return font.hb
	end

	-- A face at a scale (see Units), optionally at variation axis values in
	-- design-space coordinates, e.g. { wght = 700, wdth = 87.5 }.
	-- features: OpenType features by their four letters, on (1), off (0) or a number that chooses among several, for all text that is shaped with it.
	function M.font(face, scale, variations, synthetic, features)
		--: is(face, Face)
		--: is(features, Optional(Map(String, Number)))
		--: is(synthetic, Optional(Synthetic))
		--: is(variations, Optional(Variations))
		--: returns(Font)
		local tags = {}
		for t in pairs(variations or {}) do tags[#tags + 1] = t end
		local list = new.hb_variation_t(#tags)
		for i, t in ipairs(tags) do
			list:set_tag(i - 1, tag(t))
			list:set_value(i - 1, variations and variations[t] or 0)
		end
		local names, wanted = {}, nil --: is(names, List(String)); is(wanted, Optional(c.hb_feature_t))
		for t in pairs(features or {}) do names[#names + 1] = t end
		if #names > 0 then
			table.sort(names)
			local all = new.hb_feature_t(#names)
			for i, t in ipairs(names) do
				all:set_tag(i - 1, tag(t))
				all:set_value(i - 1, features and features[t] or 0)
				all:set_start(i - 1, hb.HB_FEATURE_GLOBAL_START)
				all:set_end(i - 1, hb.HB_FEATURE_GLOBAL_END)
			end
			wanted = all
		end
		local font = make_font(face.hb, scale, list, synthetic)
		return setmetatable({ hb = font, face = face, of = face.hb, scale = scale, variations = list, synthetic = synthetic, features = wanted, by_glyph = {}, kept = 0 }, Font)
	end

	-- What draws a glyph: a font, and the glyph's number in it. Those of a face that is split have only that one.
	local function drawing(font, glyph)
		--: is(font, Font)
		--: is(glyph, Number)
		--: returns(c.hb_font_t, Number)
		local split = font.face.split
		local known = font.by_glyph[glyph]
		if split and known then return known, 0 end
		local parts = split and split.glyph(glyph)
		if not split or not parts then return whole(font), glyph end
		-- Copied: a call that calls back marks all that is connected, and one memory in every font would connect them.
		for t, bytes in pairs(split.shared) do parts[t] = parts[t] or bytes end
		local blob = blob_of(memory.view(font_file.serialize_font(parts)))
		local built = made(hb.hb_face_create(blob, 0), "face")
		hb.hb_blob_destroy(blob)
		local one = make_font(built, font.scale, font.variations, font.synthetic)
		hb.hb_face_destroy(built)
		if font.kept == MOST_KEPT then
			for _, old in pairs(font.by_glyph) do hb.hb_font_destroy(old) end
			font.by_glyph, font.kept = {}, 0
		end
		font.by_glyph[glyph], font.kept = one, font.kept + 1
		return one, 0
	end

	-- Line metrics for horizontal ("ltr") or vertical ("ttb") text, in scale
	-- units. Falls back to synthesized values when the font has none.
	function Font:extents(direction)
		local e = new.hb_font_extents_t(1)
		hb.hb_font_get_extents_for_direction(self.hb, direction == "ttb" and hb.HB_DIRECTION_TTB or hb.HB_DIRECTION_LTR, e)
		return { ascender = e:get_ascender(0), descender = e:get_descender(0), line_gap = e:get_line_gap(0) }
	end

	-- Whether a glyph that can't be drawn may be made of two others, as a letter with an accent can be in CFF (endchar
	-- with four arguments).
	local function names_others(font)
		--: is(font, Font)
		--: returns(Boolean)
		local split = font.face.split
		return split ~= nil and split.tables["CFF "] ~= nil
	end

	local function extents(e)
		--: is(e, c.hb_glyph_extents_t)
		--: returns(Extents)
		return { x_bearing = e:get_x_bearing(0), y_bearing = e:get_y_bearing(0), width = e:get_width(0), height = e:get_height(0) }
	end

	-- Ink box of a glyph (Extents), in scale units. nil if the font has no
	-- extents for it.
	function Font:glyph_extents(glyph)
		local e = new.hb_glyph_extents_t(1)
		local font, id = drawing(self, glyph)
		local ok = hb.hb_font_get_glyph_extents(font, id, e)
		if not ok and names_others(self) then ok = hb.hb_font_get_glyph_extents(whole(self), glyph, e) end
		return ok and extents(e) or nil
	end

	-- The nominal glyph of code point cp, or nil when the font has none.
	function Font:glyph(cp) return hb.hb_font_get_nominal_glyph(self.hb, cp) end

	-- The value of a style attribute from the font's OS/2, fvar and STAT
	-- data at its variation coordinates: "wght" (100..900), "wdth" (percent
	-- of normal), "ital" (0 or 1), "slnt" (degrees), "opsz" (points).
	function Font:style(t) return hb.hb_style_get_value(self.hb, tag(t)) end

	-- Whether HarfBuzz can shape a text without looking at an outline. It does that to place marks if the font doesn't say
	-- where they go (position_around_base in hb-ot-shape-fallback.cc): if it has no GPOS table, or in Hebrew one for other
	-- scripts. Then the text may have no mark, nor a letter that HarfBuzz would take apart into one.
	local characters = hb.hb_unicode_funcs_get_default()
	local function needs_no_outline(font, text, script)
		--: is(font, Font)
		--: is(text, String)
		--: is(script, Optional(String))
		--: returns(Boolean)
		local face = font.face
		if face.has_positions and script and script ~= "Hebr" then return true end
		-- Without a script, HarfBuzz takes that of a letter.
		if not characters or script and not WHOLE_LETTERS[script] then return false end
		local simple = face.is_simple
		for _, cp in ipairs((utf8.decode_lossy(text))) do
			local is_simple = simple[cp]
			if is_simple == nil then
				-- Joiners and selectors, which few fonts have.
				local is_control = cp == 0x200c or cp == 0x200d or cp >= 0xfe00 and cp <= 0xfe0f or cp >= 0xe0000 and cp <= 0xe0fff
				local script_of = scripts_of.get_script_tag(cp)
				is_simple = script_of ~= nil and WHOLE_LETTERS[script_of] == true and hb.hb_unicode_combining_class(characters, cp) == 0
					and (is_control or font:glyph(cp) ~= nil)
				simple[cp] = is_simple
			end
			if not is_simple then return false end
		end
		return true
	end

	local buffer = made(hb.hb_buffer_create(), "buffer")
	local scripts, languages = {}, {}
	--: is(scripts, Map(String, Number))
	--: is(languages, Map(String, c.hb_language_t))

	-- Shapes bytes [offset, offset + length) of the UTF-8 text (offset from
	-- 0); the rest of text is context for joining and reordering. rtl: the
	-- direction; script: ISO 15924 tag, or nil to guess it from the text;
	-- language: BCP 47 tag, or nil. Calls take for each glyph in visual order (left
	-- to right in either direction), in scale units, y up.
	function Font:shape(text, offset, length, rtl, script, language, take)
		--: is(text, String)
		--: is(script, Optional(String))
		--: is(language, Optional(String))
		--: is(take, Take)
		--: returns()
		local font = self.hb
		if self.face.split and not needs_no_outline(self, text:sub(offset + 1, offset + length), script) then font = whole(self) end
		hb.hb_buffer_clear_contents(buffer)
		hb.hb_buffer_add_utf8(buffer, memory.view(text), offset, length)
		hb.hb_buffer_set_direction(buffer, rtl and hb.HB_DIRECTION_RTL or hb.HB_DIRECTION_LTR)
		if script then
			local value = scripts[script] or hb.hb_script_from_string(memory.view(script))
			scripts[script] = value
			hb.hb_buffer_set_script(buffer, value)
		end
		if language then
			local value = languages[language] or hb.hb_language_from_string(memory.view(language))
			if value then
				languages[language] = value
				hb.hb_buffer_set_language(buffer, value)
			end
		end
		hb.hb_buffer_set_cluster_level(buffer, hb.HB_BUFFER_CLUSTER_LEVEL_MONOTONE_GRAPHEMES)
		hb.hb_buffer_guess_segment_properties(buffer)
		hb.hb_shape(font, buffer, self.features)
		if not hb.hb_buffer_allocation_successful(buffer) then error("harfbuzz: out of memory") end
		local infos, positions = hb.hb_buffer_get_glyph_infos(buffer), hb.hb_buffer_get_glyph_positions(buffer)
		if not infos or not positions then return end
		for i = 0, infos:size() - 1 do
			take(infos:get_codepoint(i), infos:get_cluster(i), positions:get_x_advance(i), positions:get_x_offset(i),
				positions:get_y_offset(i), band(infos:get_mask(i), hb.HB_GLYPH_FLAG_UNSAFE_TO_BREAK) ~= 0)
		end
	end

	-- Outlines --------------------------------------------------------------------

	-- The outline being drawn, and the contour, empty between two of them.
	local contours, contour = {}, {}
	--: is(contours, List(Contour))
	--: is(contour, Contour)

	local function close_contour()
		local points = contour
		contour = {}
		local first, last = points[1], points[#points]
		if #points > 1 and first and last and last[3] == 1 and last[1] == first[1] and last[2] == first[2] then
			points[#points] = nil
			last = points[#points]
		end
		if not first or not last then return end
		local a = last
		for i, p in ipairs(points) do
			local b = points[i + 1] or first
			-- HarfBuzz computes the midpoint in single precision.
			if p[3] == 1 and a[3] == 0 and b[3] == 0 and abs(p[1] - (a[1] + b[1]) / 2) < 1e-3
				and abs(p[2] - (a[2] + b[2]) / 2) < 1e-3 then
				p[3] = 3
			end
			a = p
		end
		contours[#contours + 1] = points
	end

	local function make_draw_funcs()
		local f = made(hb.hb_draw_funcs_create(), "draw_funcs")
		hb.hb_draw_funcs_set_move_to_func(f, function(_, _, x, y)
			close_contour()
			contour[1] = point(x, y, 1)
		end)
		hb.hb_draw_funcs_set_line_to_func(f, function(_, _, x, y) contour[#contour + 1] = point(x, y, 1) end)
		hb.hb_draw_funcs_set_quadratic_to_func(f, function(_, _, cx, cy, x, y)
			contour[#contour + 1] = point(cx, cy, 0)
			contour[#contour + 1] = point(x, y, 1)
		end)
		hb.hb_draw_funcs_set_cubic_to_func(f, function(_, _, ax, ay, bx, by, x, y)
			contour[#contour + 1] = point(ax, ay, 2)
			contour[#contour + 1] = point(bx, by, 2)
			contour[#contour + 1] = point(x, y, 1)
		end)
		hb.hb_draw_funcs_set_close_path_func(f, function() close_contour() end)
		hb.hb_draw_funcs_make_immutable(f)
		return f
	end
	local draw_funcs = nil

	-- The glyph's outline (glyf, CFF or CFF2, at the font's variation
	-- coordinates), or nil when it has none.
	function Font:outline(glyph)
		local funcs = draw_funcs or make_draw_funcs()
		draw_funcs, contours, contour = funcs, {}, {}
		local font, id = drawing(self, glyph)
		local ok = hb.hb_font_draw_glyph_or_fail(font, id, funcs)
		if not ok and names_others(self) then
			contours, contour = {}, {}
			ok = hb.hb_font_draw_glyph_or_fail(whole(self), glyph, funcs)
		end
		close_contour()
		return ok and contours or nil
	end

	-- Color glyphs ----------------------------------------------------------------

	-- Which color data glyph has: "paint" (COLRv1), "layers" (COLRv0),
	-- "png" (CBDT or sbix bitmaps) or nil.
	function Font:color_kind(glyph)
		local face = self.face
		if face.color.paint and hb.hb_ot_color_glyph_has_paint(face.hb, glyph) then return "paint" end
		if face.color.layers and hb.hb_ot_color_glyph_get_layers(face.hb, glyph, 0, nil) > 0 then return "layers" end
		if not face.color.png then return nil end
		local font, id = drawing(self, glyph)
		return take(hb.hb_ot_color_glyph_reference_png(font, id)) and "png" or nil
	end

	local COMPOSITE_MODES = {
		[hb.HB_PAINT_COMPOSITE_MODE_CLEAR] = "clear", [hb.HB_PAINT_COMPOSITE_MODE_SRC] = "src",
		[hb.HB_PAINT_COMPOSITE_MODE_DEST] = "dest", [hb.HB_PAINT_COMPOSITE_MODE_SRC_OVER] = "src_over",
		[hb.HB_PAINT_COMPOSITE_MODE_DEST_OVER] = "dest_over", [hb.HB_PAINT_COMPOSITE_MODE_SRC_IN] = "src_in",
		[hb.HB_PAINT_COMPOSITE_MODE_DEST_IN] = "dest_in", [hb.HB_PAINT_COMPOSITE_MODE_SRC_OUT] = "src_out",
		[hb.HB_PAINT_COMPOSITE_MODE_DEST_OUT] = "dest_out", [hb.HB_PAINT_COMPOSITE_MODE_SRC_ATOP] = "src_atop",
		[hb.HB_PAINT_COMPOSITE_MODE_DEST_ATOP] = "dest_atop", [hb.HB_PAINT_COMPOSITE_MODE_XOR] = "xor",
		[hb.HB_PAINT_COMPOSITE_MODE_PLUS] = "plus", [hb.HB_PAINT_COMPOSITE_MODE_SCREEN] = "screen",
		[hb.HB_PAINT_COMPOSITE_MODE_OVERLAY] = "overlay", [hb.HB_PAINT_COMPOSITE_MODE_DARKEN] = "darken",
		[hb.HB_PAINT_COMPOSITE_MODE_LIGHTEN] = "lighten", [hb.HB_PAINT_COMPOSITE_MODE_COLOR_DODGE] = "color_dodge",
		[hb.HB_PAINT_COMPOSITE_MODE_COLOR_BURN] = "color_burn", [hb.HB_PAINT_COMPOSITE_MODE_HARD_LIGHT] = "hard_light",
		[hb.HB_PAINT_COMPOSITE_MODE_SOFT_LIGHT] = "soft_light", [hb.HB_PAINT_COMPOSITE_MODE_DIFFERENCE] = "difference",
		[hb.HB_PAINT_COMPOSITE_MODE_EXCLUSION] = "exclusion", [hb.HB_PAINT_COMPOSITE_MODE_MULTIPLY] = "multiply",
		[hb.HB_PAINT_COMPOSITE_MODE_HSL_HUE] = "hsl_hue", [hb.HB_PAINT_COMPOSITE_MODE_HSL_SATURATION] = "hsl_saturation",
		[hb.HB_PAINT_COMPOSITE_MODE_HSL_COLOR] = "hsl_color", [hb.HB_PAINT_COMPOSITE_MODE_HSL_LUMINOSITY] = "hsl_luminosity",
	}
	local EXTENDS = { [hb.HB_PAINT_EXTEND_PAD] = "pad", [hb.HB_PAINT_EXTEND_REPEAT] = "repeat",
		[hb.HB_PAINT_EXTEND_REFLECT] = "reflect" }

	-- Color stops read at once.
	local STOPS = 16
	local function stops_of(line)
		--: is(line, Optional(c.hb_color_line_t))
		--: returns(Stops)
		local stops = {}
		--: is(stops, List(Stop))
		if not line then return { list = stops, extend = "pad" } end
		local buf = new.hb_color_stop_t(STOPS)
		local start, count = 0, STOPS
		while count == STOPS do
			local _, n = hb.hb_color_line_get_color_stops(line, start, buf)
			for i = 0, n - 1 do
				stops[#stops + 1] = { offset = buf:get_offset(i), color = color(buf:get_color(i), buf:get_is_foreground(i)) }
			end
			start, count = start + n, n
		end
		return { list = stops, extend = EXTENDS[hb.hb_color_line_get_extend(line)] or "pad" }
	end

	-- What has been painted so far.
	local painted = {}
	--: is(painted, List(Paint))
	local function add(op)
		--: is(op, Paint)
		--: returns()
		painted[#painted + 1] = op
	end

	local function make_paint_funcs()
		local f = made(hb.hb_paint_funcs_create(), "paint_funcs")
		hb.hb_paint_funcs_set_push_transform_func(f, function(_, xx, yx, xy, yy, dx, dy)
			add({ discriminator = "push_transform", by = { a = xx, b = yx, c = xy, d = yy, e = dx, f = dy } })
		end)
		hb.hb_paint_funcs_set_pop_transform_func(f, function() add({ discriminator = "pop_transform" }) end)
		hb.hb_paint_funcs_set_push_clip_glyph_func(f, function(_, glyph) add({ discriminator = "push_clip_glyph", gid = glyph }) end)
		hb.hb_paint_funcs_set_push_clip_rectangle_func(f, function(_, x0, y0, x1, y1)
			add({ discriminator = "push_clip_box", x0 = x0, y0 = y0, x1 = x1, y1 = y1 })
		end)
		hb.hb_paint_funcs_set_pop_clip_func(f, function() add({ discriminator = "pop_clip" }) end)
		hb.hb_paint_funcs_set_color_func(f, function(_, fg, value) add({ discriminator = "color", color = color(value, fg) }) end)
		hb.hb_paint_funcs_set_image_func(f, function(_, blob, w, h, format, _, box)
			local data = blob and hb.hb_blob_get_data(blob)
			add({ discriminator = "image", data = data and data:text(0, data:size()) or "", w = w, h = h, format = tag_string(format),
				extents = box and extents(box) })
			return true
		end)
		hb.hb_paint_funcs_set_linear_gradient_func(f, function(_, line, x0, y0, x1, y1, x2, y2)
			add({ discriminator = "linear", stops = stops_of(line), x0 = x0, y0 = y0, x1 = x1, y1 = y1, x2 = x2, y2 = y2 })
		end)
		hb.hb_paint_funcs_set_radial_gradient_func(f, function(_, line, x0, y0, r0, x1, y1, r1)
			add({ discriminator = "radial", stops = stops_of(line), x0 = x0, y0 = y0, r0 = r0, x1 = x1, y1 = y1, r1 = r1 })
		end)
		hb.hb_paint_funcs_set_sweep_gradient_func(f, function(_, line, x, y, start, finish)
			add({ discriminator = "sweep", stops = stops_of(line), x = x, y = y, start = start, finish = finish })
		end)
		hb.hb_paint_funcs_set_push_group_func(f, function() add({ discriminator = "push_group" }) end)
		hb.hb_paint_funcs_set_pop_group_func(f, function(_, mode)
			add({ discriminator = "pop_group", mode = COMPOSITE_MODES[mode] or "src_over" })
		end)
		hb.hb_paint_funcs_make_immutable(f)
		return f
	end
	local paint_funcs = nil

	-- The paint operations of a color glyph, in order, with palette (index
	-- into the font's CPAL palettes, 0 the default). nil when the glyph has no
	-- color data HarfBuzz can paint. Clips to paths are only for painting that
	-- isn't a font's: HarfBuzz itself never starts one.
	function Font:paint(glyph, palette)
		--: is(palette, Number)
		--: returns(Optional(List(Paint)))
		local funcs = paint_funcs or make_paint_funcs()
		paint_funcs, painted = funcs, {}
		local font, id = drawing(self, glyph)
		local ok = hb.hb_font_paint_glyph_or_fail(font, id, funcs, palette, 0x000000ff)
		return ok and painted or nil
	end

	return M
end
