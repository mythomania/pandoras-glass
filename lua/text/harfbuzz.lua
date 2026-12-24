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
local font_names = require("text.font_names")
local memories = require("bind.memory")

local abs = math.abs
local band, rshift = bit.band, bit.rshift

--: local View = memories.View
--: local Library = c.Library
--: Axis = { tag = String, min = Number, default = Number, max = Number }
-- paint: COLRv1, layers: COLRv0, png: CBDT or sbix.
--: Colors = { paint = Boolean, layers = Boolean, png = Boolean }
--: LineExtents = { ascender = Number, descender = Number, line_gap = Number }
-- An ink box relative to the glyph's origin: y_bearing is the top edge, and
-- height is negative for a glyph that extends downward.
--: Extents = { x_bearing = Number, y_bearing = Number, width = Number, height = Number }
-- cluster: byte offset in the text of the first character it comes from.
-- unsafe: whether breaking the text before that needs both sides shaped again.
--: Glyph = { gid = Number, cluster = Number, adv = Number, dx = Number, dy = Number, unsafe = Boolean }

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
--: PushTransform = { kind = "push_transform", by = Affine }
--: PopTransform = { kind = "pop_transform" }
--: PushClipGlyph = { kind = "push_clip_glyph", gid = Number }
--: PushClipBox = { kind = "push_clip_box", x0 = Number, y0 = Number, x1 = Number, y1 = Number }
--: PopClip = { kind = "pop_clip" }
--: Solid = { kind = "color", color = Color }
-- format: "png ", "BGRA" or "svg ".
--: Picture = { kind = "image", data = String, w = Number, h = Number, format = String, extents = Optional(Extents) }
--: Linear = { kind = "linear", stops = Stops, x0 = Number, y0 = Number, x1 = Number, y1 = Number, x2 = Number, y2 = Number }
--: Radial = { kind = "radial", stops = Stops, x0 = Number, y0 = Number, r0 = Number, x1 = Number, y1 = Number, r1 = Number }
-- start, finish: radians.
--: Sweep = { kind = "sweep", stops = Stops, x = Number, y = Number, start = Number, finish = Number }
--: PushGroup = { kind = "push_group" }
--: PopGroup = { kind = "pop_group", mode = String }
--: Paint = OneOf(PushTransform, PopTransform, PushClipGlyph, PushClipBox, PopClip, Solid, Picture, Linear, Radial, Sweep, PushGroup, PopGroup)

--: Variations = Map(String, Number)

local function tag(s)
	--: is(s, String)
	local value = 0
	for i = 1, 4 do value = value * 256 + (s:byte(i) or 32) end
	return value
end

local function tag_string(t)
	--: is(t, Number)
	return string.char(rshift(t, 24), band(rshift(t, 16), 255), band(rshift(t, 8), 255), band(t, 255))
end

-- hb_color_t is BGRA, blue in the high byte.
local function color(value, fg)
	return { r = band(rshift(value, 8), 255), g = band(rshift(value, 16), 255), b = rshift(value, 24),
		a = band(value, 255), fg = fg }
end
--: is_function(color, { Number, Boolean }, { Color })

local function point(x, y, kind) return { x, y, kind } end
--: is_function(point, { Number, Number, Number }, { Point })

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

	local function wrap_face(face)
		--: is(face, c.hb_face_t)
		return setmetatable({
			hb = face, upem = hb.hb_face_get_upem(face), glyph_count = hb.hb_face_get_glyph_count(face) or 0,
			color = { paint = hb.hb_ot_color_has_paint(face), layers = hb.hb_ot_color_has_layers(face),
				png = hb.hb_ot_color_has_png(face) },
		}, Face)
	end

	local function blob_of(data)
		--: is(data, View)
		return made(hb.hb_blob_create_HB_MEMORY_MODE_READONLY(data), "blob")
	end

	-- Face index (from 0) of the bytes of a font file, which are kept, not
	-- copied. Fields: upem (units per em), glyph_count, color (Colors).
	function M.face(data, index)
		--: is(data, View)
		local blob = blob_of(data)
		if index >= (hb.hb_face_count(blob) or 0) then error("no face " .. index .. " in font data", 2) end
		return wrap_face(made(hb.hb_face_create(blob, index), "face"))
	end

	-- A face made of tables: { [tag] = bytes }, e.g. the few a font file's
	-- directory points to that describe it, read without the rest of the file.
	function M.face_from_tables(tables)
		--: is(tables, Map(String, String))
		local face = made(hb.hb_face_builder_create(), "face")
		for t, bytes in pairs(tables) do
			if not hb.hb_face_builder_add_table(face, tag(t), blob_of(memory.view(bytes))) then
				error("HarfBuzz can't add a table")
			end
		end
		return wrap_face(face)
	end

	-- A blob's bytes, or nil when it has none. Ends it.
	local function take(blob)
		--: is(blob, Optional(c.hb_blob_t))
		if not blob then return nil end
		local data = hb.hb_blob_get_data(blob)
		local s = data and data:size() > 0 and data:text(0, data:size()) or nil
		hb.hb_blob_destroy(blob)
		return s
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
	--: local Name = font_names.Name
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
				out[#out + 1] = { id = id, language = hb.hb_language_to_string(language) or "", text = text:text(0, written or 0) }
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
	--: extends(Face, font_names.Face)

	local Font = {}
	Font.__index = Font

	-- A face at a scale (see Units), optionally at variation axis values in
	-- design-space coordinates, e.g. { wght = 700, wdth = 87.5 }.
	function M.font(face, scale, variations)
		--: is(face, Face)
		--: is(variations, Optional(Variations))
		local self = setmetatable({ hb = made(hb.hb_font_create(face.hb), "font"), face = face }, Font)
		self:set_scale(scale)
		if variations then self:set_variations(variations) end
		return self
	end

	function Font:set_scale(scale)
		hb.hb_font_set_scale(self.hb, scale, scale)
	end

	-- Axes left out take their default; {} resets all.
	function Font:set_variations(variations)
		--: is(variations, Variations)
		local tags = {}
		for t in pairs(variations) do tags[#tags + 1] = t end
		local list = new.hb_variation_t(#tags)
		for i, t in ipairs(tags) do
			list:set_tag(i - 1, tag(t))
			list:set_value(i - 1, variations[t] or 0)
		end
		hb.hb_font_set_variations(self.hb, list)
	end

	-- Line metrics for horizontal ("ltr") or vertical ("ttb") text, in scale
	-- units. Falls back to synthesized values when the font has none.
	function Font:extents(direction)
		local e = new.hb_font_extents_t(1)
		hb.hb_font_get_extents_for_direction(self.hb, direction == "ttb" and hb.HB_DIRECTION_TTB or hb.HB_DIRECTION_LTR, e)
		return { ascender = e:get_ascender(0), descender = e:get_descender(0), line_gap = e:get_line_gap(0) }
	end

	local function extents(e)
		return { x_bearing = e:get_x_bearing(0), y_bearing = e:get_y_bearing(0), width = e:get_width(0), height = e:get_height(0) }
	end
	--: is_function(extents, { c.hb_glyph_extents_t }, { Extents })

	-- Ink box of a glyph (Extents), in scale units. nil if the font has no
	-- extents for it.
	function Font:glyph_extents(glyph)
		local e = new.hb_glyph_extents_t(1)
		return hb.hb_font_get_glyph_extents(self.hb, glyph, e) and extents(e) or nil
	end

	-- The nominal glyph of code point cp, or nil when the font has none.
	function Font:glyph(cp) return hb.hb_font_get_nominal_glyph(self.hb, cp) end

	-- The value of a style attribute from the font's OS/2, fvar and STAT
	-- data at its variation coordinates: "wght" (100..900), "wdth" (percent
	-- of normal), "ital" (0 or 1), "slnt" (degrees), "opsz" (points).
	function Font:style(t) return hb.hb_style_get_value(self.hb, tag(t)) end

	local buffer = made(hb.hb_buffer_create(), "buffer")
	local scripts, languages = {}, {}
	--: is(scripts, Map(String, Number))
	--: is(languages, Map(String, c.hb_language_t))

	-- Shapes bytes [offset, offset + length) of the UTF-8 text (offset from
	-- 0); the rest of text is context for joining and reordering. rtl: the
	-- direction; script: ISO 15924 tag, or nil to guess it from the text;
	-- language: BCP 47 tag, or nil. Returns the glyphs in visual order (left to
	-- right in either direction), in scale units, y up.
	function Font:shape(text, offset, length, rtl, script, language)
		--: is(text, String)
		--: is(script, Optional(String))
		--: is(language, Optional(String))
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
		hb.hb_shape(self.hb, buffer, nil)
		if not hb.hb_buffer_allocation_successful(buffer) then error("harfbuzz: out of memory") end
		local infos, positions = hb.hb_buffer_get_glyph_infos(buffer), hb.hb_buffer_get_glyph_positions(buffer)
		local out = {}
		--: is(out, List(Glyph))
		if not infos or not positions then return out end
		for i = 0, infos:size() - 1 do
			out[i + 1] = { gid = infos:get_codepoint(i), cluster = infos:get_cluster(i), adv = positions:get_x_advance(i),
				dx = positions:get_x_offset(i), dy = positions:get_y_offset(i),
				unsafe = band(infos:get_mask(i), hb.HB_GLYPH_FLAG_UNSAFE_TO_BREAK) ~= 0 }
		end
		return out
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
		draw_funcs = draw_funcs or make_draw_funcs()
		contours, contour = {}, {}
		local ok = hb.hb_font_draw_glyph_or_fail(self.hb, glyph, draw_funcs)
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
		if face.color.png and take(hb.hb_ot_color_glyph_reference_png(self.hb, glyph)) then return "png" end
		return nil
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
	--: is_function(stops_of, { Optional(c.hb_color_line_t) }, { Stops })

	-- What has been painted so far.
	local painted = {}
	--: is(painted, List(Paint))
	local function add(op)
		--: is(op, Paint)
		painted[#painted + 1] = op
	end

	local function make_paint_funcs()
		local f = made(hb.hb_paint_funcs_create(), "paint_funcs")
		hb.hb_paint_funcs_set_push_transform_func(f, function(_, xx, yx, xy, yy, dx, dy)
			add({ kind = "push_transform", by = { a = xx, b = yx, c = xy, d = yy, e = dx, f = dy } })
		end)
		hb.hb_paint_funcs_set_pop_transform_func(f, function() add({ kind = "pop_transform" }) end)
		hb.hb_paint_funcs_set_push_clip_glyph_func(f, function(_, glyph) add({ kind = "push_clip_glyph", gid = glyph }) end)
		hb.hb_paint_funcs_set_push_clip_rectangle_func(f, function(_, x0, y0, x1, y1)
			add({ kind = "push_clip_box", x0 = x0, y0 = y0, x1 = x1, y1 = y1 })
		end)
		hb.hb_paint_funcs_set_pop_clip_func(f, function() add({ kind = "pop_clip" }) end)
		hb.hb_paint_funcs_set_color_func(f, function(_, fg, value) add({ kind = "color", color = color(value, fg) }) end)
		hb.hb_paint_funcs_set_image_func(f, function(_, blob, w, h, format, _, box)
			local data = blob and hb.hb_blob_get_data(blob)
			add({ kind = "image", data = data and data:text(0, data:size()) or "", w = w, h = h, format = tag_string(format),
				extents = box and extents(box) })
			return true
		end)
		hb.hb_paint_funcs_set_linear_gradient_func(f, function(_, line, x0, y0, x1, y1, x2, y2)
			add({ kind = "linear", stops = stops_of(line), x0 = x0, y0 = y0, x1 = x1, y1 = y1, x2 = x2, y2 = y2 })
		end)
		hb.hb_paint_funcs_set_radial_gradient_func(f, function(_, line, x0, y0, r0, x1, y1, r1)
			add({ kind = "radial", stops = stops_of(line), x0 = x0, y0 = y0, r0 = r0, x1 = x1, y1 = y1, r1 = r1 })
		end)
		hb.hb_paint_funcs_set_sweep_gradient_func(f, function(_, line, x, y, start, finish)
			add({ kind = "sweep", stops = stops_of(line), x = x, y = y, start = start, finish = finish })
		end)
		hb.hb_paint_funcs_set_push_group_func(f, function() add({ kind = "push_group" }) end)
		hb.hb_paint_funcs_set_pop_group_func(f, function(_, mode)
			add({ kind = "pop_group", mode = COMPOSITE_MODES[mode] or "src_over" })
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
		paint_funcs = paint_funcs or make_paint_funcs()
		painted = {}
		local ok = hb.hb_font_paint_glyph_or_fail(self.hb, glyph, paint_funcs, palette, 0x000000ff)
		return ok and painted or nil
	end

	return M
end
