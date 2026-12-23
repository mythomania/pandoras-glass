-- HarfBuzz: font faces, shaping, glyph outlines and color glyphs, with its
-- built-in OpenType font and Unicode functions.
--
--   harfbuzz(ffi, lib, uncompiled) -> the functions below; lib: the loaded
--     library; uncompiled(fn): makes LuaJIT run fn in its interpreter
--     (jit.off), as it must run code that calls C which calls back into Lua.
--
-- Units: a font has an integer scale, and every position and extent it
-- returns is in the units that scale implies: one em equals `scale` units.
-- Pass the face's upem to get font units. Y grows upward (ascender > 0,
-- descender < 0).
local bit = require("bit")

local DECLARATIONS = [[
	typedef int hb_bool_t;
	typedef uint32_t hb_codepoint_t;
	typedef int32_t hb_position_t;
	typedef uint32_t hb_mask_t;
	typedef uint32_t hb_tag_t;
	typedef uint32_t hb_script_t;
	typedef int hb_direction_t;
	typedef int hb_memory_mode_t;
	typedef int hb_buffer_cluster_level_t;
	typedef const struct hb_language_impl_t *hb_language_t;
	typedef struct hb_blob_t hb_blob_t;
	typedef struct hb_face_t hb_face_t;
	typedef struct hb_font_t hb_font_t;
	typedef struct hb_buffer_t hb_buffer_t;
	typedef void (*hb_destroy_func_t)(void *user_data);
	typedef union { uint32_t u32; int32_t i32; uint16_t u16[2]; int16_t i16[2]; uint8_t u8[4]; int8_t i8[4]; } hb_var_int_t;
	typedef struct {
		hb_codepoint_t codepoint;
		hb_mask_t mask;
		uint32_t cluster;
		hb_var_int_t var1, var2;
	} hb_glyph_info_t;
	typedef struct {
		hb_position_t x_advance, y_advance, x_offset, y_offset;
		hb_var_int_t var;
	} hb_glyph_position_t;
	typedef struct { hb_tag_t tag; uint32_t value; unsigned int start, end; } hb_feature_t;
	typedef struct { hb_tag_t tag; float value; } hb_variation_t;
	typedef struct { hb_position_t x_bearing, y_bearing, width, height; } hb_glyph_extents_t;
	typedef struct {
		hb_position_t ascender, descender, line_gap;
		hb_position_t reserved9, reserved8, reserved7, reserved6, reserved5, reserved4, reserved3, reserved2, reserved1;
	} hb_font_extents_t;

	hb_tag_t hb_tag_from_string(const char *str, int len);
	void hb_tag_to_string(hb_tag_t tag, char *buf);
	hb_direction_t hb_direction_from_string(const char *str, int len);
	hb_script_t hb_script_from_string(const char *str, int len);
	hb_language_t hb_language_from_string(const char *str, int len);

	hb_blob_t *hb_blob_create(const char *data, unsigned int length, hb_memory_mode_t mode,
		void *user_data, hb_destroy_func_t destroy);
	void hb_blob_destroy(hb_blob_t *blob);

	unsigned int hb_face_count(hb_blob_t *blob);
	hb_face_t *hb_face_create(hb_blob_t *blob, unsigned int index);
	void hb_face_destroy(hb_face_t *face);
	unsigned int hb_face_get_upem(const hb_face_t *face);
	unsigned int hb_face_get_glyph_count(const hb_face_t *face);

	hb_font_t *hb_font_create(hb_face_t *face);
	void hb_font_destroy(hb_font_t *font);
	void hb_font_set_scale(hb_font_t *font, int x_scale, int y_scale);
	void hb_font_set_variations(hb_font_t *font, const hb_variation_t *variations, unsigned int variations_length);
	void hb_font_get_extents_for_direction(hb_font_t *font, hb_direction_t direction, hb_font_extents_t *extents);
	hb_bool_t hb_font_get_glyph_extents(hb_font_t *font, hb_codepoint_t glyph, hb_glyph_extents_t *extents);

	hb_buffer_t *hb_buffer_create(void);
	void hb_buffer_destroy(hb_buffer_t *buffer);
	void hb_buffer_clear_contents(hb_buffer_t *buffer);
	void hb_buffer_add_utf8(hb_buffer_t *buffer, const char *text, int text_length,
		unsigned int item_offset, int item_length);
	void hb_buffer_set_direction(hb_buffer_t *buffer, hb_direction_t direction);
	void hb_buffer_set_script(hb_buffer_t *buffer, hb_script_t script);
	void hb_buffer_set_language(hb_buffer_t *buffer, hb_language_t language);
	void hb_buffer_set_cluster_level(hb_buffer_t *buffer, hb_buffer_cluster_level_t cluster_level);
	unsigned int hb_glyph_info_get_glyph_flags(const hb_glyph_info_t *info);
	void hb_buffer_guess_segment_properties(hb_buffer_t *buffer);
	hb_bool_t hb_buffer_allocation_successful(hb_buffer_t *buffer);
	hb_glyph_info_t *hb_buffer_get_glyph_infos(hb_buffer_t *buffer, unsigned int *length);
	hb_glyph_position_t *hb_buffer_get_glyph_positions(hb_buffer_t *buffer, unsigned int *length);

	void hb_shape(hb_font_t *font, hb_buffer_t *buffer, const hb_feature_t *features, unsigned int num_features);

	typedef uint32_t hb_color_t;
	typedef struct hb_set_t hb_set_t;
	typedef struct hb_draw_funcs_t hb_draw_funcs_t;
	typedef struct hb_paint_funcs_t hb_paint_funcs_t;
	typedef union { float f; uint32_t u32; int32_t i32; uint16_t u16[2]; int16_t i16[2]; uint8_t u8[4]; int8_t i8[4]; } hb_var_num_t;
	typedef struct {
		hb_bool_t path_open;
		float path_start_x, path_start_y, current_x, current_y;
		hb_var_num_t reserved1, reserved2, reserved3, reserved4, reserved5, reserved6, reserved7;
	} hb_draw_state_t;
	typedef void (*hb_draw_move_to_func_t)(hb_draw_funcs_t *, void *, hb_draw_state_t *, float x, float y, void *);
	typedef void (*hb_draw_line_to_func_t)(hb_draw_funcs_t *, void *, hb_draw_state_t *, float x, float y, void *);
	typedef void (*hb_draw_quadratic_to_func_t)(hb_draw_funcs_t *, void *, hb_draw_state_t *,
		float cx, float cy, float x, float y, void *);
	typedef void (*hb_draw_cubic_to_func_t)(hb_draw_funcs_t *, void *, hb_draw_state_t *,
		float c1x, float c1y, float c2x, float c2y, float x, float y, void *);
	typedef void (*hb_draw_close_path_func_t)(hb_draw_funcs_t *, void *, hb_draw_state_t *, void *);
	hb_draw_funcs_t *hb_draw_funcs_create(void);
	void hb_draw_funcs_make_immutable(hb_draw_funcs_t *dfuncs);
	void hb_draw_funcs_set_move_to_func(hb_draw_funcs_t *, hb_draw_move_to_func_t, void *, hb_destroy_func_t);
	void hb_draw_funcs_set_line_to_func(hb_draw_funcs_t *, hb_draw_line_to_func_t, void *, hb_destroy_func_t);
	void hb_draw_funcs_set_quadratic_to_func(hb_draw_funcs_t *, hb_draw_quadratic_to_func_t, void *, hb_destroy_func_t);
	void hb_draw_funcs_set_cubic_to_func(hb_draw_funcs_t *, hb_draw_cubic_to_func_t, void *, hb_destroy_func_t);
	void hb_draw_funcs_set_close_path_func(hb_draw_funcs_t *, hb_draw_close_path_func_t, void *, hb_destroy_func_t);
	hb_bool_t hb_font_draw_glyph_or_fail(hb_font_t *font, hb_codepoint_t glyph, hb_draw_funcs_t *dfuncs, void *draw_data);

	typedef struct { float offset; hb_bool_t is_foreground; hb_color_t color; } hb_color_stop_t;
	typedef struct hb_color_line_t hb_color_line_t;
	unsigned int hb_color_line_get_color_stops(hb_color_line_t *color_line, unsigned int start, unsigned int *count,
		hb_color_stop_t *color_stops);
	int hb_color_line_get_extend(hb_color_line_t *color_line);
	typedef void (*hb_paint_push_transform_func_t)(hb_paint_funcs_t *, void *,
		float xx, float yx, float xy, float yy, float dx, float dy, void *);
	typedef void (*hb_paint_pop_func_t)(hb_paint_funcs_t *, void *, void *);
	typedef void (*hb_paint_push_clip_glyph_func_t)(hb_paint_funcs_t *, void *, hb_codepoint_t glyph, hb_font_t *, void *);
	typedef void (*hb_paint_push_clip_rectangle_func_t)(hb_paint_funcs_t *, void *,
		float xmin, float ymin, float xmax, float ymax, void *);
	typedef hb_draw_funcs_t *(*hb_paint_push_clip_path_start_func_t)(hb_paint_funcs_t *, void *, void **draw_data, void *);
	typedef void (*hb_paint_color_func_t)(hb_paint_funcs_t *, void *, hb_bool_t is_foreground, hb_color_t color, void *);
	typedef hb_bool_t (*hb_paint_image_func_t)(hb_paint_funcs_t *, void *, hb_blob_t *image, unsigned int width,
		unsigned int height, hb_tag_t format, float slant, hb_glyph_extents_t *extents, void *);
	typedef void (*hb_paint_linear_gradient_func_t)(hb_paint_funcs_t *, void *, hb_color_line_t *,
		float x0, float y0, float x1, float y1, float x2, float y2, void *);
	typedef void (*hb_paint_radial_gradient_func_t)(hb_paint_funcs_t *, void *, hb_color_line_t *,
		float x0, float y0, float r0, float x1, float y1, float r1, void *);
	typedef void (*hb_paint_sweep_gradient_func_t)(hb_paint_funcs_t *, void *, hb_color_line_t *,
		float x0, float y0, float start_angle, float end_angle, void *);
	typedef void (*hb_paint_pop_group_func_t)(hb_paint_funcs_t *, void *, int mode, void *);
	hb_paint_funcs_t *hb_paint_funcs_create(void);
	void hb_paint_funcs_make_immutable(hb_paint_funcs_t *funcs);
	void hb_paint_funcs_set_push_transform_func(hb_paint_funcs_t *, hb_paint_push_transform_func_t, void *, hb_destroy_func_t);
	void hb_paint_funcs_set_pop_transform_func(hb_paint_funcs_t *, hb_paint_pop_func_t, void *, hb_destroy_func_t);
	void hb_paint_funcs_set_push_clip_glyph_func(hb_paint_funcs_t *, hb_paint_push_clip_glyph_func_t, void *, hb_destroy_func_t);
	void hb_paint_funcs_set_push_clip_rectangle_func(hb_paint_funcs_t *, hb_paint_push_clip_rectangle_func_t, void *,
		hb_destroy_func_t);
	void hb_paint_funcs_set_push_clip_path_start_func(hb_paint_funcs_t *, hb_paint_push_clip_path_start_func_t, void *,
		hb_destroy_func_t);
	void hb_paint_funcs_set_push_clip_path_end_func(hb_paint_funcs_t *, hb_paint_pop_func_t, void *, hb_destroy_func_t);
	void hb_paint_funcs_set_pop_clip_func(hb_paint_funcs_t *, hb_paint_pop_func_t, void *, hb_destroy_func_t);
	void hb_paint_funcs_set_color_func(hb_paint_funcs_t *, hb_paint_color_func_t, void *, hb_destroy_func_t);
	void hb_paint_funcs_set_image_func(hb_paint_funcs_t *, hb_paint_image_func_t, void *, hb_destroy_func_t);
	void hb_paint_funcs_set_linear_gradient_func(hb_paint_funcs_t *, hb_paint_linear_gradient_func_t, void *,
		hb_destroy_func_t);
	void hb_paint_funcs_set_radial_gradient_func(hb_paint_funcs_t *, hb_paint_radial_gradient_func_t, void *,
		hb_destroy_func_t);
	void hb_paint_funcs_set_sweep_gradient_func(hb_paint_funcs_t *, hb_paint_sweep_gradient_func_t, void *,
		hb_destroy_func_t);
	void hb_paint_funcs_set_push_group_func(hb_paint_funcs_t *, hb_paint_pop_func_t, void *, hb_destroy_func_t);
	void hb_paint_funcs_set_pop_group_func(hb_paint_funcs_t *, hb_paint_pop_group_func_t, void *, hb_destroy_func_t);
	hb_bool_t hb_font_paint_glyph_or_fail(hb_font_t *font, hb_codepoint_t glyph, hb_paint_funcs_t *pfuncs,
		void *paint_data, unsigned int palette_index, hb_color_t foreground);

	const char *hb_blob_get_data(hb_blob_t *blob, unsigned int *length);
	hb_blob_t *hb_face_reference_table(const hb_face_t *face, hb_tag_t tag);
	hb_face_t *hb_face_builder_create(void);
	hb_bool_t hb_face_builder_add_table(hb_face_t *face, hb_tag_t tag, hb_blob_t *blob);

	hb_set_t *hb_set_create(void);
	void hb_set_destroy(hb_set_t *set);
	hb_bool_t hb_set_next_range(const hb_set_t *set, hb_codepoint_t *first, hb_codepoint_t *last);
	void hb_face_collect_unicodes(hb_face_t *face, hb_set_t *out);
	hb_bool_t hb_font_get_nominal_glyph(hb_font_t *font, hb_codepoint_t unicode, hb_codepoint_t *glyph);

	typedef struct { unsigned int name_id; hb_var_int_t var; hb_language_t language; } hb_ot_name_entry_t;
	const hb_ot_name_entry_t *hb_ot_name_list_names(hb_face_t *face, unsigned int *num_entries);
	unsigned int hb_ot_name_get_utf8(hb_face_t *face, unsigned int name_id, hb_language_t language,
		unsigned int *text_size, char *text);
	const char *hb_language_to_string(hb_language_t language);
	float hb_style_get_value(hb_font_t *font, hb_tag_t style_tag);
	hb_blob_t *hb_ot_meta_reference_entry(hb_face_t *face, hb_tag_t meta_tag);
	typedef struct {
		unsigned int axis_index; hb_tag_t tag; unsigned int name_id; int flags;
		float min_value, default_value, max_value;
		unsigned int reserved;
	} hb_ot_var_axis_info_t;
	unsigned int hb_ot_var_get_axis_infos(hb_face_t *face, unsigned int start_offset, unsigned int *axes_count,
		hb_ot_var_axis_info_t *axes_array);
	hb_bool_t hb_ot_color_has_paint(hb_face_t *face);
	hb_bool_t hb_ot_color_has_layers(hb_face_t *face);
	hb_bool_t hb_ot_color_has_png(hb_face_t *face);
	hb_bool_t hb_ot_color_glyph_has_paint(hb_face_t *face, hb_codepoint_t glyph);
	unsigned int hb_ot_color_glyph_get_layers(hb_face_t *face, hb_codepoint_t glyph, unsigned int start_offset,
		unsigned int *layer_count, void *layers);
	hb_blob_t *hb_ot_color_glyph_reference_png(hb_font_t *font, hb_codepoint_t glyph);
]]

local HB_MEMORY_MODE_READONLY = 1
-- hb_buffer_cluster_level_t
local MONOTONE_GRAPHEMES = 0
-- hb_glyph_flags_t: shaping the text again in two pieces split before the
-- glyph's cluster may give different glyphs on either side.
local UNSAFE_TO_BREAK = 1

-- hb_paint_composite_mode_t and hb_paint_extend_t, in order.
local COMPOSITE_MODES = {
	[0] = "clear", "src", "dest", "src_over", "dest_over", "src_in", "dest_in", "src_out", "dest_out",
	"src_atop", "dest_atop", "xor", "plus", "screen", "overlay", "darken", "lighten", "color_dodge",
	"color_burn", "hard_light", "soft_light", "difference", "exclusion", "multiply", "hsl_hue",
	"hsl_saturation", "hsl_color", "hsl_luminosity",
}
local EXTENDS = { [0] = "pad", "repeat", "reflect" }

return function(ffi, lib, uncompiled)
	-- The declarations are global to the process and can't be repeated.
	if not pcall(ffi.typeof, "hb_glyph_info_t") then ffi.cdef(DECLARATIONS) end

	local M = {}

	local function tag(s)
		return lib.hb_tag_from_string(s, #s)
	end

	local function tag_string(t)
		local b = ffi.new("char[4]")
		lib.hb_tag_to_string(t, b)
		return ffi.string(b, 4)
	end

	-- data: a Lua string, or a pointer with `size` bytes. The blob references
	-- the bytes without copying them.
	local function blob(data, size)
		local len = type(data) == "string" and #data or size
		local b = lib.hb_blob_create(ffi.cast("const char *", data), len, HB_MEMORY_MODE_READONLY, nil, nil)
		return ffi.gc(b, lib.hb_blob_destroy)
	end

	local Face = {}
	Face.__index = Face

	-- Fields: hb, data (kept referenced for the face's lifetime), upem,
	-- glyph_count, color = { paint (COLRv1), layers (COLRv0), png (CBDT or
	-- sbix) }: the kinds of color glyphs it has.
	local function wrap_face(f, data)
		return setmetatable({
			hb = f,
			data = data,
			upem = tonumber(lib.hb_face_get_upem(f)),
			glyph_count = tonumber(lib.hb_face_get_glyph_count(f)),
			color = {
				paint = lib.hb_ot_color_has_paint(f) ~= 0,
				layers = lib.hb_ot_color_has_layers(f) ~= 0,
				png = lib.hb_ot_color_has_png(f) ~= 0,
			},
		}, Face)
	end

	-- A face of a font file held in memory (a Lua string, or a pointer
	-- with `size` bytes).
	-- The bytes are not copied; the face and its fonts keep `data` referenced.
	-- index: face in a collection, from 0. Fields: upem (units per em),
	-- glyph_count.
	function M.face(data, index, size)
		local b = blob(data, size)
		index = index or 0
		if index >= lib.hb_face_count(b) then error("no face " .. index .. " in font data", 2) end
		return wrap_face(ffi.gc(lib.hb_face_create(b, index), lib.hb_face_destroy), data)
	end

	-- A face made of tables: { [tag] = bytes (Lua string) }, e.g. the few a
	-- font file's directory points to that describe it, read without the
	-- rest of the file.
	function M.face_from_tables(tables)
		local f = ffi.gc(lib.hb_face_builder_create(), lib.hb_face_destroy)
		local keep = {}
		for t, bytes in pairs(tables) do
			keep[#keep + 1] = bytes
			local b = lib.hb_blob_create(bytes, #bytes, HB_MEMORY_MODE_READONLY, nil, nil)
			lib.hb_face_builder_add_table(f, tag(t), b)
			lib.hb_blob_destroy(b)
		end
		return wrap_face(f, keep)
	end

	-- The bytes of a table, or nil when the face has none.
	function Face:table(t)
		local b = lib.hb_face_reference_table(self.hb, tag(t))
		local len = ffi.new("unsigned int[1]")
		local data = lib.hb_blob_get_data(b, len)
		local s = len[0] > 0 and ffi.string(data, len[0]) or nil
		lib.hb_blob_destroy(b)
		return s
	end

	-- Code points the face maps to glyphs, as a flat list of inclusive
	-- ranges: first1, last1, first2, last2, ... ascending.
	function Face:unicodes()
		local set = ffi.gc(lib.hb_set_create(), lib.hb_set_destroy)
		lib.hb_face_collect_unicodes(self.hb, set)
		local first, last = ffi.new("hb_codepoint_t[1]", 0xffffffff), ffi.new("hb_codepoint_t[1]", 0xffffffff)
		local out = {}
		while lib.hb_set_next_range(set, first, last) ~= 0 do
			out[#out + 1] = tonumber(first[0])
			out[#out + 1] = tonumber(last[0])
		end
		return out
	end

	-- The name table's strings: a list of { id (name ID), language (BCP 47),
	-- text (UTF-8) }.
	function Face:names()
		local count = ffi.new("unsigned int[1]")
		local entries = lib.hb_ot_name_list_names(self.hb, count)
		local out = {}
		local size = ffi.new("unsigned int[1]")
		for i = 0, count[0] - 1 do
			local e = entries[i]
			size[0] = 0
			local len = lib.hb_ot_name_get_utf8(self.hb, e.name_id, e.language, size, nil)
			local buf = ffi.new("char[?]", len + 1)
			size[0] = len + 1
			lib.hb_ot_name_get_utf8(self.hb, e.name_id, e.language, size, buf)
			local lang = e.language ~= nil and lib.hb_language_to_string(e.language)
			out[#out + 1] = { id = tonumber(e.name_id), language = lang ~= nil and lang and ffi.string(lang) or "",
				text = ffi.string(buf, size[0]) }
		end
		return out
	end

	-- Variation axes: a list of { tag, min, default, max }, empty for a face
	-- that doesn't vary.
	function Face:axes()
		local n = ffi.new("unsigned int[1]", 64)
		local buf = ffi.new("hb_ot_var_axis_info_t[64]")
		lib.hb_ot_var_get_axis_infos(self.hb, 0, n, buf)
		local out = {}
		for i = 0, n[0] - 1 do
			local a = buf[i]
			out[#out + 1] = { tag = tag_string(a.tag), min = a.min_value, default = a.default_value, max = a.max_value }
		end
		return out
	end

	-- A metadata entry of the meta table ("dlng" design languages, "slng"
	-- supported languages: comma-separated ScriptLangTags), or nil.
	function Face:meta(t)
		local b = lib.hb_ot_meta_reference_entry(self.hb, tag(t))
		local len = ffi.new("unsigned int[1]")
		local data = lib.hb_blob_get_data(b, len)
		local s = len[0] > 0 and ffi.string(data, len[0]) or nil
		lib.hb_blob_destroy(b)
		return s
	end

	local Font = {}
	Font.__index = Font

	-- A face at a scale (see Units), optionally at variation axis values in
	-- design-space coordinates, e.g. { wght = 700, wdth = 87.5 }.
	function M.font(face, scale, variations)
		local self = setmetatable({ hb = ffi.gc(lib.hb_font_create(face.hb), lib.hb_font_destroy), face = face }, Font)
		self:set_scale(scale)
		if variations then self:set_variations(variations) end
		return self
	end

	function Font:set_scale(x, y)
		lib.hb_font_set_scale(self.hb, x, y or x)
	end

	-- Axes left out take their default; {} resets all.
	function Font:set_variations(variations)
		local list = {}
		for t, v in pairs(variations) do list[#list + 1] = { tag(t), v } end
		local arr = ffi.new("hb_variation_t[?]", math.max(#list, 1))
		for i, p in ipairs(list) do
			arr[i - 1].tag, arr[i - 1].value = p[1], p[2]
		end
		lib.hb_font_set_variations(self.hb, arr, #list)
	end

	-- Line metrics for horizontal ("ltr", the default) or vertical ("ttb")
	-- text: { ascender, descender, line_gap }, in scale units. Falls back to
	-- synthesized values when the font has none.
	function Font:extents(direction)
		local d = direction or "ltr"
		local e = ffi.new("hb_font_extents_t")
		lib.hb_font_get_extents_for_direction(self.hb, lib.hb_direction_from_string(d, #d), e)
		return { ascender = e.ascender, descender = e.descender, line_gap = e.line_gap }
	end

	-- Ink box of a glyph relative to its origin: { x_bearing, y_bearing, width,
	-- height }, in scale units, y_bearing the top edge and height negative for a
	-- glyph that extends downward. nil if the font has no extents for it.
	function Font:glyph_extents(glyph)
		local e = ffi.new("hb_glyph_extents_t")
		if lib.hb_font_get_glyph_extents(self.hb, glyph, e) == 0 then return nil end
		return { x_bearing = e.x_bearing, y_bearing = e.y_bearing, width = e.width, height = e.height }
	end

	-- The nominal glyph of code point cp, or nil when the font has none.
	function Font:glyph(cp)
		local g = self.gbuf or ffi.new("hb_codepoint_t[1]")
		self.gbuf = g
		if lib.hb_font_get_nominal_glyph(self.hb, cp, g) == 0 then return nil end
		return tonumber(g[0])
	end

	-- The value of a style attribute from the font's OS/2, fvar and STAT
	-- data at its variation coordinates: "wght" (100..900), "wdth" (percent
	-- of normal), "ital" (0 or 1), "slnt" (degrees), "opsz" (points).
	function Font:style(t)
		return tonumber(lib.hb_style_get_value(self.hb, tag(t)))
	end

	local buffer = ffi.gc(lib.hb_buffer_create(), lib.hb_buffer_destroy)
	local glyph_count = ffi.new("unsigned int[1]")

	-- Shapes bytes [offset, offset + length) of the UTF-8 text (offset from
	-- 0); the rest of text is context for joining and reordering. rtl: the
	-- direction; script: ISO 15924 tag, or nil to guess it from the text;
	-- language: BCP 47 tag, or nil. Puts the glyphs, in visual order (left to
	-- right in either direction), in out, whose fields are parallel lists:
	-- gid, cluster (byte offset in text of the first character the glyph
	-- comes from), adv, dx, dy (scale units, y up), unsafe (whether breaking
	-- the text before the glyph's cluster needs both sides shaped again), and
	-- n, their number; entries past n are left from earlier runs.
	function Font:shape(text, offset, length, rtl, script, language, out)
		lib.hb_buffer_clear_contents(buffer)
		lib.hb_buffer_add_utf8(buffer, text, #text, offset, length)
		local direction = rtl and "rtl" or "ltr"
		lib.hb_buffer_set_direction(buffer, lib.hb_direction_from_string(direction, 3))
		if script then lib.hb_buffer_set_script(buffer, lib.hb_script_from_string(script, #script)) end
		if language then lib.hb_buffer_set_language(buffer, lib.hb_language_from_string(language, #language)) end
		lib.hb_buffer_set_cluster_level(buffer, MONOTONE_GRAPHEMES)
		lib.hb_buffer_guess_segment_properties(buffer)
		lib.hb_shape(self.hb, buffer, nil, 0)
		if lib.hb_buffer_allocation_successful(buffer) == 0 then error("harfbuzz: out of memory") end
		local infos = lib.hb_buffer_get_glyph_infos(buffer, glyph_count)
		local positions = lib.hb_buffer_get_glyph_positions(buffer, nil)
		local n = tonumber(glyph_count[0])
		for i = 0, n - 1 do
			local info, p = infos[i], positions[i]
			out.gid[i + 1], out.cluster[i + 1] = info.codepoint, info.cluster
			out.unsafe[i + 1] = bit.band(lib.hb_glyph_info_get_glyph_flags(info), UNSAFE_TO_BREAK) ~= 0
			out.adv[i + 1], out.dx[i + 1], out.dy[i + 1] = p.x_advance, p.x_offset, p.y_offset
		end
		out.n = n
	end

	-- Outlines --------------------------------------------------------------------

	-- An outline is a list of closed contours; a contour is a list of points
	-- { x, y, kind } in scale units (y up): kind 1 is a point on the curve,
	-- 0 the control point of a quadratic Bézier between the on-curve points
	-- around it, 2 one of the two control points of a cubic, and 3 an
	-- on-curve point exactly midway between the quadratic control points
	-- around it, which they imply (TrueType leaves such points out). A
	-- contour starts with an on-curve point and closes back to it, which is
	-- not repeated.

	local draw_funcs
	local sink
	local abs = math.abs

	local function close_contour()
		local c = sink.contour
		if not c then return end
		local n = #c
		if n > 1 and c[n][3] == 1 and c[n][1] == c[1][1] and c[n][2] == c[1][2] then
			c[n] = nil
			n = n - 1
		end
		for i = 1, n do
			local p, a, b = c[i], c[(i - 2) % n + 1], c[i % n + 1]
			-- HarfBuzz computes the midpoint in single precision.
			if p[3] == 1 and a[3] == 0 and b[3] == 0 and abs(p[1] - (a[1] + b[1]) / 2) < 1e-3
				and abs(p[2] - (a[2] + b[2]) / 2) < 1e-3 then
				p[3] = 3
			end
		end
		if n > 0 then sink.out[#sink.out + 1] = c end
		sink.contour = nil
	end

	local function get_draw_funcs()
		if draw_funcs then return draw_funcs end
		local f = lib.hb_draw_funcs_create()
		lib.hb_draw_funcs_set_move_to_func(f, ffi.cast("hb_draw_move_to_func_t", function(_, _, _, x, y)
			close_contour()
			sink.contour = { { x, y, 1 } }
		end), nil, nil)
		lib.hb_draw_funcs_set_line_to_func(f, ffi.cast("hb_draw_line_to_func_t", function(_, _, _, x, y)
			local c = sink.contour
			c[#c + 1] = { x, y, 1 }
		end), nil, nil)
		lib.hb_draw_funcs_set_quadratic_to_func(f, ffi.cast("hb_draw_quadratic_to_func_t", function(_, _, _, cx, cy, x, y)
			local c = sink.contour
			c[#c + 1] = { cx, cy, 0 }
			c[#c + 1] = { x, y, 1 }
		end), nil, nil)
		lib.hb_draw_funcs_set_cubic_to_func(f, ffi.cast("hb_draw_cubic_to_func_t", function(_, _, _, ax, ay, bx, by, x, y)
			local c = sink.contour
			c[#c + 1] = { ax, ay, 2 }
			c[#c + 1] = { bx, by, 2 }
			c[#c + 1] = { x, y, 1 }
		end), nil, nil)
		lib.hb_draw_funcs_set_close_path_func(f, ffi.cast("hb_draw_close_path_func_t", function()
			close_contour()
		end), nil, nil)
		lib.hb_draw_funcs_make_immutable(f)
		draw_funcs = f
		return f
	end

	-- The glyph's outline (glyf, CFF or CFF2, at the font's variation
	-- coordinates), or nil when it has none.
	function Font:outline(glyph)
		local f = get_draw_funcs()
		local outer = sink
		sink = { out = {} }
		local ok = lib.hb_font_draw_glyph_or_fail(self.hb, glyph, f, nil)
		close_contour()
		local out = sink.out
		sink = outer
		if ok == 0 then return nil end
		return out
	end
	-- HarfBuzz calls back into Lua from this call, which LuaJIT allows only
	-- from code it runs uncompiled.
	uncompiled(Font.outline)

	-- Color glyphs ----------------------------------------------------------------

	-- Which color data glyph has: "paint" (COLRv1), "layers" (COLRv0),
	-- "png" (CBDT or sbix bitmaps) or nil.
	function Font:color_kind(glyph)
		local face = self.face.hb
		if self.face.color.paint and lib.hb_ot_color_glyph_has_paint(face, glyph) ~= 0 then return "paint" end
		if self.face.color.layers and lib.hb_ot_color_glyph_get_layers(face, glyph, 0, nil, nil) > 0 then return "layers" end
		if self.face.color.png then
			local b = lib.hb_ot_color_glyph_reference_png(self.hb, glyph)
			local len = ffi.new("unsigned int[1]")
			lib.hb_blob_get_data(b, len)
			lib.hb_blob_destroy(b)
			if len[0] > 0 then return "png" end
		end
		return nil
	end

	local paint_funcs
	local rec

	local function color(c, fg)
		-- hb_color_t is BGRA, blue in the high byte.
		return { r = bit.band(bit.rshift(c, 8), 255), g = bit.band(bit.rshift(c, 16), 255),
			b = bit.rshift(c, 24), a = bit.band(c, 255), fg = fg ~= 0 }
	end

	local function color_line(cl)
		local stops = {}
		local count = ffi.new("unsigned int[1]")
		local buf = ffi.new("hb_color_stop_t[16]")
		local start = 0
		while true do
			count[0] = 16
			lib.hb_color_line_get_color_stops(cl, start, count, buf)
			local n = tonumber(count[0])
			for i = 0, n - 1 do
				local s = color(buf[i].color, buf[i].is_foreground)
				s.offset = buf[i].offset
				stops[#stops + 1] = s
			end
			if n < 16 then break end
			start = start + n
		end
		return stops, EXTENDS[lib.hb_color_line_get_extend(cl)] or "pad"
	end

	local function add(op) rec[#rec + 1] = op end

	local function get_paint_funcs()
		if paint_funcs then return paint_funcs end
		local f = lib.hb_paint_funcs_create()
		local function set(name, ctype, fn)
			lib["hb_paint_funcs_set_" .. name .. "_func"](f, ffi.cast(ctype, fn), nil, nil)
		end
		set("push_transform", "hb_paint_push_transform_func_t", function(_, _, xx, yx, xy, yy, dx, dy)
			add({ "push_transform", xx, yx, xy, yy, dx, dy })
		end)
		set("pop_transform", "hb_paint_pop_func_t", function() add({ "pop_transform" }) end)
		set("push_clip_glyph", "hb_paint_push_clip_glyph_func_t", function(_, _, glyph)
			add({ "push_clip_glyph", tonumber(glyph) })
		end)
		set("push_clip_rectangle", "hb_paint_push_clip_rectangle_func_t", function(_, _, x0, y0, x1, y1)
			add({ "push_clip_rect", x0, y0, x1, y1 })
		end)
		set("push_clip_path_start", "hb_paint_push_clip_path_start_func_t", function()
			rec.path = { out = {}, outer = sink }
			sink = rec.path
			return get_draw_funcs()
		end)
		set("push_clip_path_end", "hb_paint_pop_func_t", function()
			close_contour()
			add({ "push_clip_path", rec.path.out })
			sink = rec.path.outer
			rec.path = nil
		end)
		set("pop_clip", "hb_paint_pop_func_t", function() add({ "pop_clip" }) end)
		set("color", "hb_paint_color_func_t", function(_, _, fg, c) add({ "color", color(c, fg) }) end)
		set("image", "hb_paint_image_func_t", function(_, _, blob, w, hgt, format, _, ext)
			local len = ffi.new("unsigned int[1]")
			local data = lib.hb_blob_get_data(blob, len)
			local e = ext ~= nil and { x_bearing = ext.x_bearing, y_bearing = ext.y_bearing, width = ext.width,
				height = ext.height } or nil
			add({ "image", ffi.string(data, len[0]), tonumber(w), tonumber(hgt), tag_string(format), e })
			return 1
		end)
		set("linear_gradient", "hb_paint_linear_gradient_func_t", function(_, _, cl, x0, y0, x1, y1, x2, y2)
			local stops, extend = color_line(cl)
			add({ "linear", stops, extend, x0, y0, x1, y1, x2, y2 })
		end)
		set("radial_gradient", "hb_paint_radial_gradient_func_t", function(_, _, cl, x0, y0, r0, x1, y1, r1)
			local stops, extend = color_line(cl)
			add({ "radial", stops, extend, x0, y0, r0, x1, y1, r1 })
		end)
		set("sweep_gradient", "hb_paint_sweep_gradient_func_t", function(_, _, cl, x0, y0, a0, a1)
			local stops, extend = color_line(cl)
			add({ "sweep", stops, extend, x0, y0, a0, a1 })
		end)
		set("push_group", "hb_paint_pop_func_t", function() add({ "push_group" }) end)
		set("pop_group", "hb_paint_pop_group_func_t", function(_, _, mode)
			add({ "pop_group", COMPOSITE_MODES[mode] or "src_over" })
		end)
		lib.hb_paint_funcs_make_immutable(f)
		paint_funcs = f
		return f
	end

	-- The paint operations of a color glyph, in order, with palette (index
	-- into the font's CPAL palettes, 0 the default): a list of
	--   { "push_transform", xx, yx, xy, yy, dx, dy } (an affine map applied to
	--     everything until the matching pop: x' = xx x + xy y + dx,
	--     y' = yx x + yy y + dy), { "pop_transform" },
	--   { "push_clip_glyph", glyph } (clip to that glyph's outline),
	--   { "push_clip_rect", x0, y0, x1, y1 }, { "push_clip_path", outline },
	--   { "pop_clip" },
	--   { "color", c } (fill the clip with a color { r, g, b, a (0..255,
	--     not premultiplied), fg (true: the text color, a its alpha factor) }),
	--   { "image", bytes, width, height, format ("png ", "BGRA", "svg "),
	--     extents (as glyph_extents) or nil },
	--   { "linear", stops, extend, x0, y0, x1, y1, x2, y2 },
	--   { "radial", stops, extend, x0, y0, r0, x1, y1, r1 },
	--   { "sweep", stops, extend, cx, cy, start_angle, end_angle } (radians),
	--     stops a list of colors with offset, extend "pad", "repeat" or
	--     "reflect", as the COLR table defines them,
	--   { "push_group" }, { "pop_group", mode } (mode from COMPOSITE_MODES:
	--     how the group is composited onto what is below).
	-- Coordinates in scale units, y up. nil when the glyph has no color
	-- data HarfBuzz can paint.
	function Font:paint(glyph, palette)
		local f = get_paint_funcs()
		local outer = rec
		rec = {}
		local ok = lib.hb_font_paint_glyph_or_fail(self.hb, glyph, f, nil, palette or 0, 0x000000ff)
		local out = rec
		rec = outer
		out.path = nil
		if ok == 0 then return nil end
		return out
	end
	uncompiled(Font.paint)

	return M
end
