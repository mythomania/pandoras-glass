-- Shapes the texts of SVG files with the fonts of the system and returns their outlines. This runs in the program, because the sandboxed
-- process that renders the file has no fonts.
local choices = require("text.font_choice")
local fonts = require("text.fonts")
local layouts = require("text.layout")
local paths = require("svg.paths")
local text_layout = require("svg.text_layout")

local M = {}

--: local Face = fonts.Face
--: local Path = paths.SvgPath
local FontProvider = {} --: is_interface(FontProvider)
function FontProvider.family_face(family_name, weight, font_choice)
	--: is(family_name, String); is(weight, Optional(Number)); is(font_choice, Optional(choices.FontChoice))
	--: returns(Optional(Face))
end
function FontProvider.preferred_face(family_names, weight, font_choice)
	--: is(family_names, List(String)); is(weight, Optional(Number)); is(font_choice, Optional(choices.FontChoice))
	--: returns(Optional(Face))
end
function FontProvider.list(faces, font_list_options)
	--: is(faces, List(Face)); is(font_list_options, Optional(fonts.FontListOptions))
	--: returns(fonts.FontList)
end
--: extends(fonts.FontList, layouts.LayoutFonts)

local GENERIC_FONT_FAMILIES = { ["sans-serif"] = true, serif = true, monospace = true, ["system-ui"] = true, cursive = true, fantasy = true, math = true, emoji = true } --: is(GENERIC_FONT_FAMILIES, Set(String))
-- Only avoids very small numbers: the results are divided by it.
local LAYOUT_FONT_SIZE = 1000

local function parse_font_families(text)
	--: is(text, String)
	--: returns(List(String))
	local families = {} --: is(families, List(String))
	for family_text in text:gmatch("[^,]+") do
		local name = family_text:gsub("^%s*[\"']?%s*", ""):gsub("%s*[\"']?%s*$", ""):gsub("%s+", " ")
		if name ~= "" and #families < 16 then families[#families + 1] = GENERIC_FONT_FAMILIES[name:lower()] and name:lower() or name end
	end
	if not GENERIC_FONT_FAMILIES[families[#families] or ""] then families[#families + 1] = "sans-serif" end
	return families
end

-- Returns the outline at font size 1, with y pointing down.
local function create_glyph_path(face, gid)
	--: is(face, Face); is(gid, Number)
	--: returns(Path)
	local path, scale = {}, 1 / face.units_per_em --: is(path, Path)
	local function append(value)
		--: is(value, Number)
		--: returns()
		path[#path + 1] = value
	end
	for _, contour in ipairs(face.harfbuzz_font:get_outline(gid) or {}) do
		local first_point, point_count = contour[1], #contour
		if first_point then
			local x, y, point_index = first_point[1], first_point[2], 2
			append(paths.MOVE_TO) append(x * scale) append(-y * scale)
			while point_index <= point_count + 1 do
				local point, next_point = contour[point_index] or first_point, contour[point_index + 1] or first_point
				if point[3] == 2 then
					local end_point = contour[point_index + 2] or first_point
					append(paths.CURVE_TO) append(point[1] * scale) append(-point[2] * scale) append(next_point[1] * scale) append(-next_point[2] * scale) append(end_point[1] * scale) append(-end_point[2] * scale)
					x, y, point_index = end_point[1], end_point[2], point_index + 3
				elseif point[3] == 0 then
					append(paths.CURVE_TO) append((x + 2 * point[1]) / 3 * scale) append(-(y + 2 * point[2]) / 3 * scale) append((next_point[1] + 2 * point[1]) / 3 * scale) append(-(next_point[2] + 2 * point[2]) / 3 * scale) append(next_point[1] * scale) append(-next_point[2] * scale)
					x, y, point_index = next_point[1], next_point[2], point_index + 2
				else
					append(paths.LINE_TO) append(point[1] * scale) append(-point[2] * scale)
					x, y, point_index = point[1], point[2], point_index + 1
				end
			end
			append(paths.CLOSE_PATH)
		end
	end
	return path
end

-- Returns a function that shapes a request encoded by svg.text_layout. It returns nil if the text is empty or no font is found. Glyphs
-- without an outline, such as most emoji, get an empty path.
function M.create_text_shaper(font_provider)
	--: is(font_provider, FontProvider)
	--: returns(Function({ String }, { Optional(text_layout.ShapedSvgText) }))
	local cached_font_lists, cached_glyph_paths = {}, {} --: is(cached_font_lists, Map(String, layouts.LayoutFonts)); is(cached_glyph_paths, Map(String, Path))
	local function find_font_list(families, weight, is_italic)
		--: is(families, String); is(weight, Number); is(is_italic, Boolean)
		--: returns(Optional(layouts.LayoutFonts))
		local cache_key = weight .. (is_italic and "i " or " ") .. families
		local cached_list = cached_font_lists[cache_key]
		if cached_list then return cached_list end
		local names, faces, added_faces = parse_font_families(families), {}, {} --: is(faces, List(Face)); is(added_faces, Set(Face))
		-- `emphasized` picks the bold face, or makes the regular one bold if the family has none.
		local is_bold = weight >= 600
		local regular_weight = is_bold and 400 or weight
		for _, name in ipairs(names) do
			local face = GENERIC_FONT_FAMILIES[name] and font_provider.preferred_face({ name }, regular_weight) or not GENERIC_FONT_FAMILIES[name] and font_provider.family_face(name, regular_weight) or nil
			if face and not added_faces[face] then faces[#faces + 1], added_faces[face] = face, true end
		end
		-- If the first family isn't installed, the system may have a replacement with the same metrics.
		if not font_provider.family_face(names[1] or "", regular_weight) then
			local face = font_provider.preferred_face(names, regular_weight)
			if face and faces[1] ~= face then table.insert(faces, 1, face) end
		end
		if #faces == 0 then return nil end
		local font_list = font_provider.list(faces, { uses_system_fonts = true, weight = regular_weight, preferred_family_names = names })
		if is_bold or is_italic then font_list = font_list:get_emphasized_list(is_bold and is_italic and "bold italic" or is_bold and "bold" or "italic") end
		cached_font_lists[cache_key] = font_list
		return font_list
	end

	local function shape_text(shaping_request)
		--: is(shaping_request, String)
		--: returns(Optional(text_layout.ShapedSvgText))
		local families, weight, is_italic, language, text = text_layout.decode_shaping_request(shaping_request)
		local font_list = find_font_list(families, weight, is_italic)
		if not font_list or text == "" then return nil end
		local primary = font_list.primary
		local scale, x_glyph = 1 / primary.units_per_em, primary.harfbuzz_font:find_glyph(0x78)
		local x_ink_box = x_glyph and layouts.get_glyph_ink_box(primary, x_glyph)
		local shaped_text = { glyphs = {}, ascent = primary.ascender * scale, descent = -primary.descender * scale, x_height = x_ink_box and x_ink_box.y1 > 0 and x_ink_box.y1 * scale or 0.5 } --: is(shaped_text, text_layout.ShapedSvgText)
		local layout = layouts.create_layout(text, { fonts = font_list, size = LAYOUT_FONT_SIZE, language = language ~= "" and language or nil })
		local line = layout.lines[1]
		if not line then return shaped_text end
		local character_positions, character_count = {}, 0 --: is(character_positions, List(Number))
		for position in text:gmatch("()[^\128-\191]") do
			character_count = character_count + 1
			character_positions[character_count] = tonumber(position) or 1
		end
		for _, run in ipairs(line.glyph_runs) do
			for _, glyph in ipairs(run.glyphs) do
				local cache_key = run.face.id .. " " .. glyph.glyph_id
				local path = cached_glyph_paths[cache_key]
				if not path then
					path = create_glyph_path(run.face, glyph.glyph_id)
					cached_glyph_paths[cache_key] = path
				end
				local drawing_offset = glyph.drawing_offset
				shaped_text.glyphs[#shaped_text.glyphs + 1] = { text_position = character_positions[run.cluster_base_offset + glyph.cluster_offset + 1] or 1, advance = glyph.advance / LAYOUT_FONT_SIZE, x_offset = drawing_offset and drawing_offset.x / LAYOUT_FONT_SIZE or 0, y_offset = drawing_offset and drawing_offset.y / LAYOUT_FONT_SIZE or 0, outline = path }
			end
		end
		return shaped_text
	end
	return shape_text
end

M.FontProvider = FontProvider

return M
