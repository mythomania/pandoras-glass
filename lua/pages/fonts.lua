-- Finds fonts by the CSS properties font-family, font-weight and font-style (CSS Fonts 4, 5), and gets their metrics.
local font_names = require("text.font_names")
local text_fonts = require("text.fonts")
local layouts = require("text.layout")

local M = {}

local floor = math.floor

--: local Face = text_fonts.Face
-- In CSS pixels. ascent and descent are rounded, as in browsers. zero_width, space_width: the advances of "0" and of the space.
--: Metrics = { ascent = Number, descent = Number, line_gap = Number, x_height = Number, zero_width = Number, space_width = Number }
-- primary_face: the first available font. has_synthetic_italic, has_synthetic_bold: the style was asked for and primary_face doesn't have
-- it.
--: Font = { font_list = layouts.LayoutFonts, primary_face = Face, has_synthetic_italic = Boolean, has_synthetic_bold = Boolean, get_metrics = Function({ Number }, { Metrics }) }
local Fonts = {} --: is_interface(Fonts)
function Fonts.find_font(families, weight, is_italic)
	--: is(families, List(String)); is(weight, Number); is(is_italic, Boolean)
	--: returns(Font)
end
--: extends(text_fonts.FontList, layouts.LayoutFonts)
-- generic_families: for "serif", "sans-serif", "monospace", "cursive", "fantasy" and "system-ui", the families to use, best first.
--: Options = { system_fonts = Optional(text_fonts.SystemFonts), generic_families = Map(String, List(String)), last_resort_face = Face }

local function round(value) return floor(value + 0.5) end

local function get_weight_distance(system_face, wanted_weight)
	--: is(system_face, text_fonts.SystemFace); is(wanted_weight, Number)
	--: returns(Number)
	for _, axis in ipairs(system_face.axes) do
		if axis.tag == "wght" and wanted_weight >= axis.min and wanted_weight <= axis.max then return 0 end
	end
	-- The order of preference in CSS Fonts 4, 5.2.
	local face_weight = system_face.weight
	if wanted_weight >= 400 and wanted_weight <= 500 then
		if face_weight >= wanted_weight and face_weight <= 500 then return face_weight - wanted_weight end
		return face_weight < wanted_weight and 200 + wanted_weight - face_weight or 1000 + face_weight - wanted_weight
	end
	if wanted_weight < 400 then return face_weight <= wanted_weight and wanted_weight - face_weight or 1000 + face_weight - wanted_weight end
	return face_weight >= wanted_weight and face_weight - wanted_weight or 1000 + wanted_weight - face_weight
end

local function create_metrics_getter(primary_face)
	--: is(primary_face, Face)
	--: returns(Function({ Number }, { Metrics }))
	local metrics_by_size = {}
	--: is(metrics_by_size, Map(Number, Metrics))
	local function get_character_width(code_point, size)
		--: is(code_point, Number); is(size, Number)
		--: returns(Optional(Number))
		local glyph_id = primary_face.harfbuzz_font:find_glyph(code_point)
		if not glyph_id then return nil end
		local width_in_font_units = nil
		--: is(width_in_font_units, Optional(Number))
		primary_face.harfbuzz_font:shape(string.char(code_point), 0, 1, false, "Latn", nil, function(_, _, glyph_advance) width_in_font_units = glyph_advance end)
		return width_in_font_units and width_in_font_units * size / primary_face.units_per_em or nil
	end
	return function(size)
		--: is(size, Number)
		local metrics = metrics_by_size[size]
		if metrics then return metrics end
		local scale = size / primary_face.units_per_em
		local x_glyph_id = primary_face.harfbuzz_font:find_glyph(0x78)
		local x_ink_box = x_glyph_id and layouts.get_glyph_ink_box(primary_face, x_glyph_id) or nil
		metrics = { ascent = round(primary_face.ascender * scale), descent = round(-primary_face.descender * scale), line_gap = primary_face.line_gap * scale, x_height = x_ink_box and x_ink_box.y1 > 0 and x_ink_box.y1 * scale or size / 2,
			zero_width = get_character_width(0x30, size) or size / 2, space_width = get_character_width(0x20, size) or size / 4 }
		--: is(metrics, Metrics)
		-- Like Chromium with subpixel positioning.
		if metrics.descent < -primary_face.descender * scale and metrics.ascent >= 1 then metrics.descent, metrics.ascent = metrics.descent + 1, metrics.ascent - 1 end
		metrics_by_size[size] = metrics
		return metrics
	end
end

-- For an app that has a font list for each family that it uses. get_font_list(families): the list for the first of the families that has
-- one.
function M.from_font_lists(get_font_list)
	--: is(get_font_list, Function({ List(String) }, { layouts.LayoutFonts }))
	--: returns(Fonts)
	local fonts_by_list = {} --: is(fonts_by_list, Map(layouts.LayoutFonts, Font))
	return { find_font = function(families, weight, is_italic)
		local font_list, is_bold = get_font_list(families), weight >= 600
		if is_bold or is_italic then font_list = font_list:get_emphasized_list(is_bold and (is_italic and "bold italic" or "bold") or "italic") end
		local font = fonts_by_list[font_list]
		if not font then
			font = { font_list = font_list, primary_face = font_list.primary, has_synthetic_italic = false, has_synthetic_bold = false, get_metrics = create_metrics_getter(font_list.primary) }
			--: is(font, Font)
			fonts_by_list[font_list] = font
		end
		return font
	end }
end

function M.create(font_loader, options)
	--: is(font_loader, text_fonts.Fonts); is(options, Options)
	--: returns(Fonts)
	local fonts_by_key, system_faces_by_family = {}, {}
	--: is(fonts_by_key, Map(String, Font)); is(system_faces_by_family, Map(String, List(text_fonts.SystemFace)))

	local function list_family_faces(name)
		--: is(name, String)
		--: returns(List(text_fonts.SystemFace))
		local key = font_names.get_family_key(name)
		local system_faces = system_faces_by_family[key]
		if not system_faces then
			local system_fonts = options.system_fonts
			system_faces = system_fonts and system_fonts.get_database().faces_by_family_key[key] or {}
			system_faces_by_family[key] = system_faces
		end
		return system_faces
	end

	local function find_best_face(system_faces, weight, is_italic)
		--: is(system_faces, List(text_fonts.SystemFace)); is(weight, Number); is(is_italic, Boolean)
		--: returns(Optional(text_fonts.SystemFace))
		local best_face, lowest_cost = nil, math.huge
		--: is(best_face, Optional(text_fonts.SystemFace))
		for _, system_face in ipairs(system_faces) do
			local cost = math.abs(system_face.width - 100) * 100000 + (system_face.is_italic ~= is_italic and 10000 or 0) + get_weight_distance(system_face, weight)
			if cost < lowest_cost then best_face, lowest_cost = system_face, cost end
		end
		return best_face
	end

	local function create_font(families, weight, is_italic)
		--: is(families, List(String)); is(weight, Number); is(is_italic, Boolean)
		--: returns(Font)
		local font_faces, is_face_added = {}, {}
		--: is(font_faces, List(Face)); is(is_face_added, Set(Number))
		local has_synthetic_italic, has_synthetic_bold = is_italic, weight >= 600
		local function add_family(name)
			--: is(name, String)
			--: returns()
			local system_face = find_best_face(list_family_faces(name), weight, is_italic)
			local face = system_face and font_loader.load_system_face(system_face, weight) or nil
			if system_face and face and not is_face_added[face.id] then
				if #font_faces == 0 then
					local has_bold_axis = false
					for _, axis in ipairs(system_face.axes) do has_bold_axis = has_bold_axis or axis.tag == "wght" and axis.max >= 600 end
					has_synthetic_italic, has_synthetic_bold = is_italic and not system_face.is_italic, weight >= 600 and system_face.weight < 600 and not has_bold_axis
				end
				is_face_added[face.id] = true
				font_faces[#font_faces + 1] = face
			end
		end
		for _, name in ipairs(families) do
			local generic_families = options.generic_families[name]
			if generic_families then for _, generic_family in ipairs(generic_families) do add_family(generic_family) end else add_family(name) end
		end
		for _, serif_family in ipairs(options.generic_families.serif or {}) do add_family(serif_family) end
		if #font_faces == 0 then font_faces[1] = options.last_resort_face end
		local primary_face = font_faces[1] or options.last_resort_face
		return { font_list = font_loader.create_font_list(font_faces, { uses_system_fonts = true, last_resort_face = options.last_resort_face, weight = weight }), primary_face = primary_face, has_synthetic_italic = has_synthetic_italic, has_synthetic_bold = has_synthetic_bold, get_metrics = create_metrics_getter(primary_face) }
	end

	local function find_font(families, weight, is_italic)
		--: is(families, List(String)); is(weight, Number); is(is_italic, Boolean)
		--: returns(Font)
		local key = table.concat(families, "\0") .. "\0" .. weight .. (is_italic and "i" or "")
		local font = fonts_by_key[key]
		if not font then
			font = create_font(families, weight, is_italic)
			fonts_by_key[key] = font
		end
		return font
	end
	return { find_font = find_font }
end

M.Fonts = Fonts

return M
