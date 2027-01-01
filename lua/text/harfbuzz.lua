-- Font faces, shaping, outlines and color glyphs with HarfBuzz, and its built-in OpenType font and Unicode functions.
--
-- A font has an integer scale: one em is `scale` units, and all positions and sizes of the font are in these units. With the face's
-- units_per_em, they are font units. y grows upward, so ascender is positive and descender is negative.
local bit = require("bit")
local c = require("c.harfbuzz")
local font_file = require("text.font_file")
local font_names = require("text.font_names")
local memories = require("bind.memory")
local one_glyph = require("text.one_glyph")
local script_properties = require("unicode.scripts")
local utf8 = require("unicode.utf8")

local abs = math.abs
local band, rshift = bit.band, bit.rshift

-- A font with larger glyph tables isn't read as a whole. Reading a single glyph takes 20 to 40 µs longer than in a font that was read, and
-- few fonts are larger, except those for CJK and emoji.
local LARGE_GLYPH_TABLE_BYTES = 2 * 1024 * 1024
-- Text is measured before it is drawn, so its glyphs are needed again.
local MAX_CACHED_GLYPH_FONTS = 256
-- The tables that contain glyphs. text.one_glyph can create them for a single glyph.
local IS_GLYPH_TABLE = { ["glyf"] = true, ["loca"] = true, ["gvar"] = true, ["CFF "] = true, ["CFF2"] = true, ["CBDT"] = true,
	["CBLC"] = true }
-- Tables that HarfBuzz isn't asked for here: SVG glyphs, vertical text and the signature.
local IS_UNUSED_TABLE = { ["SVG "] = true, ["vmtx"] = true, ["VVAR"] = true, ["VORG"] = true, ["DSIG"] = true }
-- Tables that a font of one glyph has unchanged from its font.
local IS_COPIED_TABLE = { head = true, fvar = true, avar = true }
-- Scripts whose letters HarfBuzz only decomposes if the font doesn't have them.
local HAS_PRECOMPOSED_LETTERS = { Zyyy = true, Zinh = true, Latn = true, Grek = true, Cyrl = true, Hani = true, Hira = true, Kana = true,
	Bopo = true, Hang = true, Armn = true, Geor = true,
	Hebr = true }

--: local View = memories.View
--: local Library = c.Library
--: AxisInfo = { tag = String, min = Number, default = Number, max = Number }
-- has_paint: COLRv1. has_layers: COLRv0. has_bitmaps: PNG images in CBDT or sbix.
--: ColorFormats = { has_paint = Boolean, has_layers = Boolean, has_bitmaps = Boolean }
--: LineExtents = { ascender = Number, descender = Number, line_gap = Number }
-- The box around the ink, relative to the glyph's origin. y_bearing is the upper edge. height is negative for a glyph that extends
-- downward.
--: GlyphExtents = { x_bearing = Number, y_bearing = Number, width = Number, height = Number }
-- The parameters: glyph ID; cluster, the byte offset of the first character that the glyph comes from; advance; x offset; y offset; and
-- whether both sides have to be shaped again if the text is broken before the cluster.
--: GlyphCallback = Function({ Number, Number, Number, Number, Number, Boolean }, {})

-- An outline is a list of closed contours. A contour is a list of points { x, y, kind } in scale units, y up. The kinds:
--   0: The control point of a quadratic Bézier curve between the points around it.
--   1: A point on the curve.
--   2: One of the two control points of a cubic curve.
--   3: A point on the curve that is exactly in the middle between the quadratic control points around it, which imply it. TrueType can
--      leave out such points.
-- A contour begins with a point on the curve. It closes to this point, which isn't repeated at the end.
--: OutlinePoint = { Number, Number, Number }
--: GlyphContour = List(OutlinePoint)

-- The operations that paint a color glyph, in scale units, y up.
--
-- r, g, b, a: 0 to 255, not premultiplied. is_text_color: The color is that of the text, with a as an additional alpha factor.
--: Color = { r = Number, g = Number, b = Number, a = Number, is_text_color = Boolean }
--: PaintColorStop = { offset = Number, color = Color }
-- extend_mode: "pad", "repeat" or "reflect", as in the COLR table.
--: ColorLine = { color_stops = List(PaintColorStop), extend_mode = String }
-- x' = a x + c y + e, y' = b x + d y + f. Applies to all operations up to its pop_transform.
--: AffineTransform = { a = Number, b = Number, c = Number, d = Number, e = Number, f = Number }
--: PushTransform = { discriminator = "push_transform", transform = AffineTransform }
--: PopTransform = { discriminator = "pop_transform" }
--: PushClipGlyph = { discriminator = "push_clip_glyph", glyph_id = Number }
--: PushClipBox = { discriminator = "push_clip_box", x0 = Number, y0 = Number, x1 = Number, y1 = Number }
--: PopClip = { discriminator = "pop_clip" }
--: PaintSolid = { discriminator = "color", color = Color }
-- format: "png ", "BGRA" or "svg ".
--: GlyphImage = { discriminator = "image", data = String, width = Number, height = Number, format = String, extents = Optional(GlyphExtents) }
--: PaintLinearGradient = { discriminator = "linear", color_line = ColorLine, x0 = Number, y0 = Number, x1 = Number, y1 = Number, x2 = Number, y2 = Number }
--: PaintRadialGradient = { discriminator = "radial", color_line = ColorLine, x0 = Number, y0 = Number, r0 = Number, x1 = Number, y1 = Number, r1 = Number }
-- The angles are in radians.
--: PaintSweepGradient = { discriminator = "sweep", color_line = ColorLine, center_x = Number, center_y = Number, start_angle = Number, end_angle = Number }
-- composite_mode: How the group is composited onto what is below: one of COMPOSITE_MODE_NAMES.
--: PushGroup = { discriminator = "push_group" }
--: PopGroup = { discriminator = "pop_group", composite_mode = String }
--: PaintOperation = OneOf(PushTransform, PopTransform, PushClipGlyph, PushClipBox, PopClip, PaintSolid, GlyphImage, PaintLinearGradient, PaintRadialGradient, PaintSweepGradient, PushGroup, PopGroup)

--: Variations = Map(String, Number)

local function parse_tag(text)
	--: is(text, String)
	--: returns(Number)
	local tag_number = 0
	for i = 1, 4 do tag_number = tag_number * 256 + (text:byte(i) or 32) end
	return tag_number
end

local function format_tag(tag_number)
	--: is(tag_number, Number)
	--: returns(String)
	return string.char(rshift(tag_number, 24), band(rshift(tag_number, 16), 255), band(rshift(tag_number, 8), 255), band(tag_number, 255))
end

-- hb_color_t is BGRA, with blue in the highest byte.
local function create_color(color_number, is_text_color)
	--: is(color_number, Number); is(is_text_color, Boolean)
	--: returns(Color)
	return { r = band(rshift(color_number, 8), 255), g = band(rshift(color_number, 16), 255), b = rshift(color_number, 24),
		a = band(color_number, 255), is_text_color = is_text_color }
end

local function create_point(x, y, kind)
	--: is(x, Number); is(y, Number); is(kind, Number)
	--: returns(OutlinePoint)
	return { x, y, kind }
end

return function(hb, memory)
	--: is(hb, Library)
	--: is(memory, memories.Memory)
	local new = hb.new

	-- If there isn't enough memory, HarfBuzz returns an empty object instead of a new one.
	local function require_created(object, object_name)
		return object or error("HarfBuzz can't make a " .. object_name)
	end

	local Face = {}
	Face.__index = Face

	-- Where the glyphs of a face come from if its HarfBuzz face doesn't contain them. create_glyph_tables: See text.one_glyph. font_tables:
	-- All tables of the font. copied_tables: Those of IS_COPIED_TABLE.
	--: GlyphSource = { create_glyph_tables = Function({ Number }, { Optional(Map(String, String)) }), font_tables = font_file.FontTablesByTag, copied_tables = Map(String, String) }

	local function wrap_face(face, glyph_source)
		--: is(face, c.hb_face_t)
		--: is(glyph_source, Optional(GlyphSource))
		--: returns(Face)
		return setmetatable({
			face_handle = face, units_per_em = hb.hb_face_get_upem(face), glyph_count = hb.hb_face_get_glyph_count(face) or 0,
			color_formats = { has_paint = hb.hb_ot_color_has_paint(face), has_layers = hb.hb_ot_color_has_layers(face),
				has_bitmaps = hb.hb_ot_color_has_png(face) or (glyph_source and glyph_source.font_tables.CBDT and glyph_source.font_tables.CBLC) ~= nil },
			glyph_source = glyph_source, has_positions = hb.hb_ot_layout_has_positioning(face), needs_no_outline_by_code_point = {},
		}, Face)
	end

	local function create_blob(data)
		--: is(data, View)
		--: returns(c.hb_blob_t)
		return require_created(hb.hb_blob_create_HB_MEMORY_MODE_READONLY(data), "blob")
	end

	-- Creates a face from the content of a font file, which is kept in memory without copying it. face_index: From 0.
	local function create_face(data, face_index)
		--: is(data, View); is(face_index, Number)
		--: returns(Face)
		local blob = create_blob(data)
		if face_index >= (hb.hb_face_count(blob) or 0) then error("no face " .. face_index .. " in font data", 2) end
		return wrap_face(require_created(hb.hb_face_create(blob, face_index), "face"))
	end

	local function build_face(tables)
		--: is(tables, Map(String, View))
		--: returns(c.hb_face_t)
		local face = require_created(hb.hb_face_builder_create(), "face")
		for table_tag, bytes in pairs(tables) do
			local blob = create_blob(bytes)
			if not hb.hb_face_builder_add_table(face, parse_tag(table_tag), blob) then error("HarfBuzz can't add a table") end
			hb.hb_blob_destroy(blob)
		end
		return face
	end

	-- Reads the tables for which is_wanted(tag) returns true.
	local function read_table_views(tables, is_wanted)
		--: is(tables, font_file.FontTablesByTag)
		--: is(is_wanted, Function({ String }, { Boolean }))
		--: returns(Map(String, View))
		local view_by_tag = {}
		for table_tag, font_table in pairs(tables) do
			local bytes = is_wanted(table_tag) and font_table.size > 0 and font_table:read_all_bytes()
			if bytes and bytes:size() > 0 then view_by_tag[table_tag] = bytes end
		end
		return view_by_tag
	end

	-- Creates a face from some of its tables, such as those that describe it.
	local function create_face_from_tables(view_by_tag)
		--: is(view_by_tag, Map(String, View))
		--: returns(Face)
		return wrap_face(build_face(view_by_tag))
	end

	-- Creates a face whose glyphs are read when they are needed. Returns nil if the font should be read as a whole. min_glyph_table_bytes:
	-- Replaces LARGE_GLYPH_TABLE_BYTES.
	local function create_large_face(tables, min_glyph_table_bytes)
		--: is(tables, font_file.FontTablesByTag)
		--: is(min_glyph_table_bytes, Optional(Number))
		--: returns(Optional(Face))
		local glyph_table_bytes = 0
		for table_tag, font_table in pairs(tables) do
			if IS_GLYPH_TABLE[table_tag] then glyph_table_bytes = glyph_table_bytes + font_table.size end
		end
		local create_glyph_tables = glyph_table_bytes > (min_glyph_table_bytes or LARGE_GLYPH_TABLE_BYTES) and one_glyph(tables)
		if not create_glyph_tables then return nil end
		local copied_tables = {}
		for table_tag, bytes in pairs(read_table_views(tables, function(table_tag) return IS_COPIED_TABLE[table_tag] == true end)) do
			copied_tables[table_tag] = bytes:text(0, bytes:size())
		end
		return wrap_face(build_face(read_table_views(tables, function(table_tag) return not (IS_GLYPH_TABLE[table_tag] or IS_UNUSED_TABLE[table_tag]) end)),
			{ create_glyph_tables = create_glyph_tables, font_tables = tables, copied_tables = copied_tables })
	end

	-- Returns the bytes of a blob, or nil if it is empty, and destroys the blob.
	local function take_blob_bytes(blob)
		--: is(blob, Optional(c.hb_blob_t))
		--: returns(Optional(String))
		if not blob then return nil end
		local data = hb.hb_blob_get_data(blob)
		local bytes = data and data:size() > 0 and data:text(0, data:size()) or nil
		hb.hb_blob_destroy(blob)
		return bytes
	end

	-- Creates a font file with a single face for programs that only support the first face and the default axis values. weight: As in CSS,
	-- for a variable font. Returns nil if the face has no glyphs or is damaged. For a font with all Chinese characters, this takes almost a
	-- second.
	local function create_single_font_file(data, face_index, weight)
		--: is(data, View)
		--: is(face_index, Number)
		--: is(weight, Number)
		--: returns(Optional(String))
		local blob = create_blob(data)
		local face = require_created(hb.hb_face_create(blob, face_index), "face")
		local subset_input = require_created(hb.hb_subset_input_create_or_fail(), "list of what to keep")
		hb.hb_subset_input_keep_everything(subset_input)
		hb.hb_subset_input_pin_axis_location(subset_input, face, parse_tag("wght"), weight)
		local subset_face = hb.hb_subset_or_fail(face, subset_input)
		local bytes = subset_face and take_blob_bytes(hb.hb_face_reference_blob(subset_face))
		if subset_face then hb.hb_face_destroy(subset_face) end
		hb.hb_subset_input_destroy(subset_input)
		hb.hb_face_destroy(face)
		hb.hb_blob_destroy(blob)
		return bytes
	end

	-- Returns the bytes of a table, or nil if the face doesn't have it.
	function Face:read_table(table_tag)
		--: is(table_tag, String)
		--: returns(Optional(String))
		return take_blob_bytes(hb.hb_face_reference_table(self.face_handle, parse_tag(table_tag)))
	end

	-- Returns the code points that have a glyph as { first, last, first, last, ... }, in ascending order.
	function Face:list_code_point_ranges()
		--: returns(List(Number))
		local code_point_set = require_created(hb.hb_set_create(), "set")
		hb.hb_face_collect_unicodes(self.face_handle, code_point_set)
		local ranges = {}
		local first, last = hb.hb_set_next_range(code_point_set, hb.HB_SET_VALUE_INVALID)
		while first and last do
			ranges[#ranges + 1] = first
			ranges[#ranges + 1] = last
			first, last = hb.hb_set_next_range(code_point_set, last)
		end
		hb.hb_set_destroy(code_point_set)
		return ranges
	end

	-- Returns the entries of the name table, with BCP 47 language tags.
	--: local Name = font_names.NameRecord
	function Face:list_name_records()
		--: returns(List(Name))
		local name_entries = hb.hb_ot_name_list_names(self.face_handle)
		local name_records = {}
		--: is(name_records, List(Name))
		if not name_entries then return name_records end
		for i = 0, name_entries:size() - 1 do
			local name_id, language = name_entries:get_name_id(i), name_entries:get_language(i)
			if language then
				local text_length = hb.hb_ot_name_get_utf8(self.face_handle, name_id, language, memory.Bytes(1)) or 0
				local text_buffer = memory.Bytes(text_length + 1)
				local _, written_length = hb.hb_ot_name_get_utf8(self.face_handle, name_id, language, text_buffer)
				name_records[#name_records + 1] = { name_id = name_id, language = hb.hb_language_to_string(language) or "", text = text_buffer:text(0, written_length or 0) }
			end
		end
		return name_records
	end

	-- Returns an empty list if the face isn't variable.
	function Face:list_axes()
		--: returns(List(AxisInfo))
		local axis_infos = new.hb_ot_var_axis_info_t(64)
		local _, axis_count = hb.hb_ot_var_get_axis_infos(self.face_handle, 0, axis_infos)
		local axes = {}
		--: is(axes, List(AxisInfo))
		for i = 0, axis_count - 1 do
			axes[#axes + 1] = { tag = format_tag(axis_infos:get_tag(i)), min = axis_infos:get_min_value(i), default = axis_infos:get_default_value(i),
				max = axis_infos:get_max_value(i) }
		end
		return axes
	end

	-- Returns an entry of the meta table, or nil: "dlng" for the design languages, or "slng" for the supported ones, both as ScriptLangTags
	-- separated by commas.
	function Face:read_meta_entry(meta_tag)
		--: is(meta_tag, String)
		--: returns(Optional(String))
		return take_blob_bytes(hb.hb_ot_meta_reference_entry(self.face_handle, parse_tag(meta_tag)))
	end
	--: extends(Face, font_names.NamedFace)

	local Font = {}
	Font.__index = Font

	-- For families without a bold or italic face. bold_ems: How much wider all strokes become. slant_ratio: How far a glyph leans, relative
	-- to its height.
	--: SyntheticStyle = { bold_ems = Number, slant_ratio = Number }
	local function create_font_handle(face, scale, variations, synthetic_style)
		--: is(face, c.hb_face_t)
		--: is(variations, c.hb_variation_t)
		--: is(synthetic_style, Optional(SyntheticStyle))
		--: returns(c.hb_font_t)
		local font = require_created(hb.hb_font_create(face), "font")
		hb.hb_font_set_scale(font, scale, scale)
		if variations:size() > 0 then hb.hb_font_set_variations(font, variations) end
		if synthetic_style then
			-- Advances stay the same, so that a monospaced font remains monospaced.
			if synthetic_style.bold_ems ~= 0 then hb.hb_font_set_synthetic_bold(font, synthetic_style.bold_ems, 0, true) end
			if synthetic_style.slant_ratio ~= 0 then hb.hb_font_set_synthetic_slant(font, synthetic_style.slant_ratio) end
		end
		return font
	end

	-- Returns a font with all glyphs. Reads the tables that weren't read before.
	local function get_complete_font(font)
		--: is(font, Font)
		--: returns(c.hb_font_t)
		local face = font.face
		local glyph_source = face.glyph_source
		if glyph_source then
			face.face_handle = build_face(read_table_views(glyph_source.font_tables, function(table_tag) return table_tag ~= "SVG " end))
			face.glyph_source = nil
		end
		if font.source_face_handle ~= face.face_handle then
			font.font_handle, font.source_face_handle = create_font_handle(face.face_handle, font.scale, font.variations, font.synthetic_style), face.face_handle
			font.font_handle_by_glyph, font.cached_glyph_count = {}, 0
		end
		return font.font_handle
	end

	-- Creates a font of a face. variations: Axis values in design coordinates, such as { wght = 700, wdth = 87.5 }. value_by_feature:
	-- OpenType features that apply to all text that is shaped with the font: 1 for on, 0 for off, or the number of an alternative.
	local function create_font(face, scale, variations, synthetic_style, value_by_feature)
		--: is(face, Face); is(scale, Number)
		--: is(value_by_feature, Optional(Map(String, Number)))
		--: is(synthetic_style, Optional(SyntheticStyle))
		--: is(variations, Optional(Variations))
		--: returns(Font)
		local axis_tags = {}
		for axis_tag in pairs(variations or {}) do axis_tags[#axis_tags + 1] = axis_tag end
		local variation_list = new.hb_variation_t(#axis_tags)
		for i, axis_tag in ipairs(axis_tags) do
			variation_list:set_tag(i - 1, parse_tag(axis_tag))
			variation_list:set_value(i - 1, variations and variations[axis_tag] or 0)
		end
		local feature_tags, feature_list = {}, nil --: is(feature_tags, List(String)); is(feature_list, Optional(c.hb_feature_t))
		for feature_tag in pairs(value_by_feature or {}) do feature_tags[#feature_tags + 1] = feature_tag end
		if #feature_tags > 0 then
			table.sort(feature_tags)
			local all_features = new.hb_feature_t(#feature_tags)
			for i, feature_tag in ipairs(feature_tags) do
				all_features:set_tag(i - 1, parse_tag(feature_tag))
				all_features:set_value(i - 1, value_by_feature and value_by_feature[feature_tag] or 0)
				all_features:set_start(i - 1, hb.HB_FEATURE_GLOBAL_START)
				all_features:set_end(i - 1, hb.HB_FEATURE_GLOBAL_END)
			end
			feature_list = all_features
		end
		local font_handle = create_font_handle(face.face_handle, scale, variation_list, synthetic_style)
		return setmetatable({ font_handle = font_handle, face = face, source_face_handle = face.face_handle, scale = scale, variations = variation_list, synthetic_style = synthetic_style, feature_list = feature_list, font_handle_by_glyph = {}, cached_glyph_count = 0 }, Font)
	end

	-- Returns a font that can draw the glyph, and the ID of the glyph in it. If the glyphs of the face are read one by one, this is a font
	-- of this glyph only.
	local function get_drawing_font(font, glyph_id)
		--: is(font, Font)
		--: is(glyph_id, Number)
		--: returns(c.hb_font_t, Number)
		local glyph_source = font.face.glyph_source
		local cached_font = font.font_handle_by_glyph[glyph_id]
		if glyph_source and cached_font then return cached_font, 0 end
		local glyph_tables = glyph_source and glyph_source.create_glyph_tables(glyph_id)
		if not glyph_source or not glyph_tables then return get_complete_font(font), glyph_id end
		-- join copies the tables. A call that calls back marks everything that is connected, and shared memory would connect all fonts.
		for table_tag, bytes in pairs(glyph_source.copied_tables) do glyph_tables[table_tag] = glyph_tables[table_tag] or bytes end
		local blob = create_blob(memory.view(font_file.serialize_font(glyph_tables)))
		local glyph_face = require_created(hb.hb_face_create(blob, 0), "face")
		hb.hb_blob_destroy(blob)
		local glyph_font = create_font_handle(glyph_face, font.scale, font.variations, font.synthetic_style)
		hb.hb_face_destroy(glyph_face)
		if font.cached_glyph_count == MAX_CACHED_GLYPH_FONTS then
			for _, old_font in pairs(font.font_handle_by_glyph) do hb.hb_font_destroy(old_font) end
			font.font_handle_by_glyph, font.cached_glyph_count = {}, 0
		end
		font.font_handle_by_glyph[glyph_id], font.cached_glyph_count = glyph_font, font.cached_glyph_count + 1
		return glyph_font, 0
	end

	-- Returns the metrics of horizontal ("ltr") or vertical ("ttb") lines. HarfBuzz estimates them if the font has none.
	function Font:get_line_extents(direction)
		--: is(direction, String)
		--: returns(LineExtents)
		local font_extents = new.hb_font_extents_t(1)
		hb.hb_font_get_extents_for_direction(self.font_handle, direction == "ttb" and hb.HB_DIRECTION_TTB or hb.HB_DIRECTION_LTR, font_extents)
		return { ascender = font_extents:get_ascender(0), descender = font_extents:get_descender(0), line_gap = font_extents:get_line_gap(0) }
	end

	-- Returns whether a glyph that can't be drawn may consist of two others, such as an accented letter in CFF (`endchar` with four
	-- arguments).
	local function may_refer_to_glyphs(font)
		--: is(font, Font)
		--: returns(Boolean)
		local glyph_source = font.face.glyph_source
		return glyph_source ~= nil and glyph_source.font_tables["CFF "] ~= nil
	end

	local function read_glyph_extents(extents_buffer)
		--: is(extents_buffer, c.hb_glyph_extents_t)
		--: returns(GlyphExtents)
		return { x_bearing = extents_buffer:get_x_bearing(0), y_bearing = extents_buffer:get_y_bearing(0), width = extents_buffer:get_width(0), height = extents_buffer:get_height(0) }
	end

	-- Returns nil if the font has no extents for the glyph.
	function Font:get_glyph_extents(glyph_id)
		--: is(glyph_id, Number)
		--: returns(Optional(GlyphExtents))
		local extents_buffer = new.hb_glyph_extents_t(1)
		local font, drawn_glyph_id = get_drawing_font(self, glyph_id)
		local has_extents = hb.hb_font_get_glyph_extents(font, drawn_glyph_id, extents_buffer)
		if not has_extents and may_refer_to_glyphs(self) then has_extents = hb.hb_font_get_glyph_extents(get_complete_font(self), glyph_id, extents_buffer) end
		return has_extents and read_glyph_extents(extents_buffer) or nil
	end

	-- Returns the nominal glyph of a code point, or nil if the font has none.
	function Font:find_glyph(code_point)
		--: is(code_point, Number)
		--: returns(Optional(Number))
		return hb.hb_font_get_nominal_glyph(self.font_handle, code_point)
	end

	-- Returns a value from the OS/2, fvar and STAT tables at the font's axis values: "wght" (100 to 900), "wdth" (percent of normal),
	-- "ital" (0 or 1), "slnt" (degrees) or "opsz" (points).
	function Font:get_style_value(style_tag)
		--: is(style_tag, String)
		--: returns(Number)
		return hb.hb_style_get_value(self.font_handle, parse_tag(style_tag))
	end

	-- Returns whether HarfBuzz can shape a text without reading outlines. It reads them to position marks if the font doesn't say where
	-- they go (position_around_base in hb-ot-shape-fallback.cc): if it has no GPOS table, or for Hebrew, one for other scripts only. In
	-- these cases, the text may not contain marks, or letters that HarfBuzz would decompose into one.
	local unicode_functions = hb.hb_unicode_funcs_get_default()
	local function can_shape_without_outlines(font, text, script)
		--: is(font, Font)
		--: is(text, String)
		--: is(script, Optional(String))
		--: returns(Boolean)
		local face = font.face
		if face.has_positions and script and script ~= "Hebr" then return true end
		-- Without a script, HarfBuzz uses the script of a letter.
		if not unicode_functions or script and not HAS_PRECOMPOSED_LETTERS[script] then return false end
		local needs_no_outline_by_code_point = face.needs_no_outline_by_code_point
		for _, code_point in ipairs((utf8.decode_lossy(text))) do
			local is_simple = needs_no_outline_by_code_point[code_point]
			if is_simple == nil then
				-- Joiners and selectors. Few fonts have glyphs for them.
				local is_ignorable_control = code_point == 0x200c or code_point == 0x200d or code_point >= 0xfe00 and code_point <= 0xfe0f or code_point >= 0xe0000 and code_point <= 0xe0fff
				local script_tag = script_properties.get_script_tag(code_point)
				is_simple = script_tag ~= nil and HAS_PRECOMPOSED_LETTERS[script_tag] == true and hb.hb_unicode_combining_class(unicode_functions, code_point) == 0
					and (is_ignorable_control or font:find_glyph(code_point) ~= nil)
				needs_no_outline_by_code_point[code_point] = is_simple
			end
			if not is_simple then return false end
		end
		return true
	end

	local buffer = require_created(hb.hb_buffer_create(), "buffer")
	local script_number_by_tag, language_by_tag = {}, {}
	--: is(script_number_by_tag, Map(String, Number))
	--: is(language_by_tag, Map(String, c.hb_language_t))

	-- Shapes byte_count bytes of the UTF-8 text from start_byte (from 0) on. The rest of the text is the context for joining and
	-- reordering. script: ISO 15924, or nil to guess it from the text. language: BCP 47, or nil. Calls on_glyph for each glyph from left to
	-- right, whatever the direction is, with y up.
	function Font:shape(text, start_byte, byte_count, is_right_to_left, script, language, on_glyph)
		--: is(text, String); is(start_byte, Number); is(byte_count, Number); is(is_right_to_left, Boolean)
		--: is(script, Optional(String))
		--: is(language, Optional(String))
		--: is(on_glyph, GlyphCallback)
		--: returns()
		local font_handle = self.font_handle
		if self.face.glyph_source and not can_shape_without_outlines(self, text:sub(start_byte + 1, start_byte + byte_count), script) then font_handle = get_complete_font(self) end
		hb.hb_buffer_clear_contents(buffer)
		hb.hb_buffer_add_utf8(buffer, memory.view(text), start_byte, byte_count)
		hb.hb_buffer_set_direction(buffer, is_right_to_left and hb.HB_DIRECTION_RTL or hb.HB_DIRECTION_LTR)
		if script then
			local value = script_number_by_tag[script] or hb.hb_script_from_string(memory.view(script))
			script_number_by_tag[script] = value
			hb.hb_buffer_set_script(buffer, value)
		end
		if language then
			local value = language_by_tag[language] or hb.hb_language_from_string(memory.view(language))
			if value then
				language_by_tag[language] = value
				hb.hb_buffer_set_language(buffer, value)
			end
		end
		hb.hb_buffer_set_cluster_level(buffer, hb.HB_BUFFER_CLUSTER_LEVEL_MONOTONE_GRAPHEMES)
		hb.hb_buffer_guess_segment_properties(buffer)
		hb.hb_shape(font_handle, buffer, self.feature_list)
		if not hb.hb_buffer_allocation_successful(buffer) then error("harfbuzz: out of memory") end
		local infos, positions = hb.hb_buffer_get_glyph_infos(buffer), hb.hb_buffer_get_glyph_positions(buffer)
		if not infos or not positions then return end
		for i = 0, infos:size() - 1 do
			on_glyph(infos:get_codepoint(i), infos:get_cluster(i), positions:get_x_advance(i), positions:get_x_offset(i),
				positions:get_y_offset(i), band(infos:get_mask(i), hb.HB_GLYPH_FLAG_UNSAFE_TO_BREAK) ~= 0)
		end
	end

	-- Outlines --------------------------------------------------------------------

	-- The outline that is being drawn, and its current contour, which is empty between two contours.
	local contours, contour = {}, {}
	--: is(contours, List(GlyphContour))
	--: is(contour, GlyphContour)

	local function close_contour()
		local points = contour
		contour = {}
		local first_point, last_point = points[1], points[#points]
		if #points > 1 and first_point and last_point and last_point[3] == 1 and last_point[1] == first_point[1] and last_point[2] == first_point[2] then
			points[#points] = nil
			last_point = points[#points]
		end
		if not first_point or not last_point then return end
		local previous_point = last_point
		for point_index, current_point in ipairs(points) do
			local next_point = points[point_index + 1] or first_point
			-- HarfBuzz computes the midpoint in single precision.
			if current_point[3] == 1 and previous_point[3] == 0 and next_point[3] == 0 and abs(current_point[1] - (previous_point[1] + next_point[1]) / 2) < 1e-3
				and abs(current_point[2] - (previous_point[2] + next_point[2]) / 2) < 1e-3 then
				current_point[3] = 3
			end
			previous_point = current_point
		end
		contours[#contours + 1] = points
	end

	local function create_draw_functions()
		local functions = require_created(hb.hb_draw_funcs_create(), "draw_funcs")
		hb.hb_draw_funcs_set_move_to_func(functions, function(_, _, x, y)
			close_contour()
			contour[1] = create_point(x, y, 1)
		end)
		hb.hb_draw_funcs_set_line_to_func(functions, function(_, _, x, y) contour[#contour + 1] = create_point(x, y, 1) end)
		hb.hb_draw_funcs_set_quadratic_to_func(functions, function(_, _, cx, cy, x, y)
			contour[#contour + 1] = create_point(cx, cy, 0)
			contour[#contour + 1] = create_point(x, y, 1)
		end)
		hb.hb_draw_funcs_set_cubic_to_func(functions, function(_, _, ax, ay, bx, by, x, y)
			contour[#contour + 1] = create_point(ax, ay, 2)
			contour[#contour + 1] = create_point(bx, by, 2)
			contour[#contour + 1] = create_point(x, y, 1)
		end)
		hb.hb_draw_funcs_set_close_path_func(functions, function() close_contour() end)
		hb.hb_draw_funcs_make_immutable(functions)
		return functions
	end
	local draw_functions = nil

	-- Returns the outline (glyf, CFF or CFF2) at the font's axis values, or nil if the glyph has none.
	function Font:get_outline(glyph_id)
		--: is(glyph_id, Number)
		--: returns(Optional(List(GlyphContour)))
		local functions = draw_functions or create_draw_functions()
		draw_functions, contours, contour = functions, {}, {}
		local font, drawn_glyph_id = get_drawing_font(self, glyph_id)
		local has_outline = hb.hb_font_draw_glyph_or_fail(font, drawn_glyph_id, functions)
		if not has_outline and may_refer_to_glyphs(self) then
			contours, contour = {}, {}
			has_outline = hb.hb_font_draw_glyph_or_fail(get_complete_font(self), glyph_id, functions)
		end
		close_contour()
		return has_outline and contours or nil
	end

	-- Color glyphs ----------------------------------------------------------------

	-- Returns the kind of color data that the glyph has: "paint" (COLRv1), "layers" (COLRv0), "png" (bitmaps in CBDT or sbix), or nil.
	function Font:find_color_format(glyph_id)
		--: is(glyph_id, Number)
		--: returns(Optional(String))
		local face = self.face
		if face.color_formats.has_paint and hb.hb_ot_color_glyph_has_paint(face.face_handle, glyph_id) then return "paint" end
		if face.color_formats.has_layers and hb.hb_ot_color_glyph_get_layers(face.face_handle, glyph_id, 0, nil) > 0 then return "layers" end
		if not face.color_formats.has_bitmaps then return nil end
		local font, drawn_glyph_id = get_drawing_font(self, glyph_id)
		return take_blob_bytes(hb.hb_ot_color_glyph_reference_png(font, drawn_glyph_id)) and "png" or nil
	end

	local COMPOSITE_MODE_NAMES = {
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
	local EXTEND_MODE_NAMES = { [hb.HB_PAINT_EXTEND_PAD] = "pad", [hb.HB_PAINT_EXTEND_REPEAT] = "repeat",
		[hb.HB_PAINT_EXTEND_REFLECT] = "reflect" }

	-- How many color stops are read at once.
	local STOPS_PER_READ = 16
	local function read_color_line(color_line)
		--: is(color_line, Optional(c.hb_color_line_t))
		--: returns(ColorLine)
		local color_stops = {}
		--: is(color_stops, List(PaintColorStop))
		if not color_line then return { color_stops = color_stops, extend_mode = "pad" } end
		local stop_buffer = new.hb_color_stop_t(STOPS_PER_READ)
		local first_stop, read_count = 0, STOPS_PER_READ
		while read_count == STOPS_PER_READ do
			local _, stop_count = hb.hb_color_line_get_color_stops(color_line, first_stop, stop_buffer)
			for i = 0, stop_count - 1 do
				color_stops[#color_stops + 1] = { offset = stop_buffer:get_offset(i), color = create_color(stop_buffer:get_color(i), stop_buffer:get_is_foreground(i)) }
			end
			first_stop, read_count = first_stop + stop_count, stop_count
		end
		return { color_stops = color_stops, extend_mode = EXTEND_MODE_NAMES[hb.hb_color_line_get_extend(color_line)] or "pad" }
	end

	-- The operations of the glyph that is being painted.
	local paint_operations = {}
	--: is(paint_operations, List(PaintOperation))
	local function add_operation(operation)
		--: is(operation, PaintOperation)
		--: returns()
		paint_operations[#paint_operations + 1] = operation
	end

	local function create_paint_functions()
		local functions = require_created(hb.hb_paint_funcs_create(), "paint_funcs")
		hb.hb_paint_funcs_set_push_transform_func(functions, function(_, xx, yx, xy, yy, dx, dy)
			add_operation({ discriminator = "push_transform", transform = { a = xx, b = yx, c = xy, d = yy, e = dx, f = dy } })
		end)
		hb.hb_paint_funcs_set_pop_transform_func(functions, function() add_operation({ discriminator = "pop_transform" }) end)
		hb.hb_paint_funcs_set_push_clip_glyph_func(functions, function(_, glyph_id) add_operation({ discriminator = "push_clip_glyph", glyph_id = glyph_id }) end)
		hb.hb_paint_funcs_set_push_clip_rectangle_func(functions, function(_, x0, y0, x1, y1)
			add_operation({ discriminator = "push_clip_box", x0 = x0, y0 = y0, x1 = x1, y1 = y1 })
		end)
		hb.hb_paint_funcs_set_pop_clip_func(functions, function() add_operation({ discriminator = "pop_clip" }) end)
		hb.hb_paint_funcs_set_color_func(functions, function(_, is_text_color, color_number) add_operation({ discriminator = "color", color = create_color(color_number, is_text_color) }) end)
		hb.hb_paint_funcs_set_image_func(functions, function(_, blob, width, height, format_number, _, extents_buffer)
			local data = blob and hb.hb_blob_get_data(blob)
			add_operation({ discriminator = "image", data = data and data:text(0, data:size()) or "", width = width, height = height, format = format_tag(format_number),
				extents = extents_buffer and read_glyph_extents(extents_buffer) })
			return true
		end)
		hb.hb_paint_funcs_set_linear_gradient_func(functions, function(_, color_line, x0, y0, x1, y1, x2, y2)
			add_operation({ discriminator = "linear", color_line = read_color_line(color_line), x0 = x0, y0 = y0, x1 = x1, y1 = y1, x2 = x2, y2 = y2 })
		end)
		hb.hb_paint_funcs_set_radial_gradient_func(functions, function(_, color_line, x0, y0, r0, x1, y1, r1)
			add_operation({ discriminator = "radial", color_line = read_color_line(color_line), x0 = x0, y0 = y0, r0 = r0, x1 = x1, y1 = y1, r1 = r1 })
		end)
		hb.hb_paint_funcs_set_sweep_gradient_func(functions, function(_, color_line, x, y, start_angle, end_angle)
			add_operation({ discriminator = "sweep", color_line = read_color_line(color_line), center_x = x, center_y = y, start_angle = start_angle, end_angle = end_angle })
		end)
		hb.hb_paint_funcs_set_push_group_func(functions, function() add_operation({ discriminator = "push_group" }) end)
		hb.hb_paint_funcs_set_pop_group_func(functions, function(_, mode_number)
			add_operation({ discriminator = "pop_group", composite_mode = COMPOSITE_MODE_NAMES[mode_number] or "src_over" })
		end)
		hb.hb_paint_funcs_make_immutable(functions)
		return functions
	end
	local paint_functions = nil

	-- Returns the operations that paint a color glyph, or nil if it has no color data that HarfBuzz can paint. palette_index: From 0, which
	-- is the default palette of the font (CPAL).
	function Font:list_paint_operations(glyph_id, palette_index)
		--: is(glyph_id, Number); is(palette_index, Number)
		--: returns(Optional(List(PaintOperation)))
		local functions = paint_functions or create_paint_functions()
		paint_functions, paint_operations = functions, {}
		local font, drawn_glyph_id = get_drawing_font(self, glyph_id)
		local has_color_data = hb.hb_font_paint_glyph_or_fail(font, drawn_glyph_id, functions, palette_index, 0x000000ff)
		return has_color_data and paint_operations or nil
	end

	--: HarfBuzz = {
	--:   create_face = Function({ View, Number }, { Face }), create_face_from_tables = Function({ Map(String, View) }, { Face }),
	--:   create_large_face = Function({ font_file.FontTablesByTag, Optional(Number) }, { Optional(Face) }),
	--:   create_single_font_file = Function({ View, Number, Number }, { Optional(String) }),
	--:   create_font = Function({ Face, Number, Optional(Variations), Optional(SyntheticStyle), Optional(Map(String, Number)) }, { Font }),
	--: }
	local harfbuzz = {
		create_face = create_face, create_face_from_tables = create_face_from_tables, create_large_face = create_large_face,
		create_single_font_file = create_single_font_file, create_font = create_font,
	} --: is(harfbuzz, HarfBuzz)
	return harfbuzz
end
