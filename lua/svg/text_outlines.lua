-- Texts of an SVG file as outlines, in the fonts of the system, by the same choice as all other text here. It runs in the program: the process that reads the file has no fonts and no HarfBuzz.
--
--   letters(all) -> shape(key) -> svg.text_layout' Shaped, or nil if there is no font. all: text.fonts'. key: of svg.text_layout
--
-- Glyphs with colors of their own, such as most emoji, have no outline and stay empty.
local choices = require("text.font_choice")
local fonts = require("text.fonts")
local layouts = require("text.layout")
local paths = require("svg.paths")
local texts = require("svg.text_layout")

--: local Face = fonts.Face
--: local Path = paths.Path
--: Listed = Function({ List(Face), Optional(fonts.FontListOptions) }, { fonts.FontList })
--: FontProvider = { family_face = Function({ String, Optional(Number), Optional(choices.FontChoice) }, { Optional(Face) }), preferred_face = Function({ List(String), Optional(Number), Optional(choices.FontChoice) }, { Optional(Face) }), list = Listed }
--: extends(fonts.FontList, layouts.LayoutFonts)

local GENERIC = { ["sans-serif"] = true, serif = true, monospace = true, ["system-ui"] = true, cursive = true, fantasy = true, math = true, emoji = true } --: is(GENERIC, Set(String))
-- What letters are laid out at. Nothing is rounded to it.
local SIZE = 1000

local function families_of(text)
	--: is(text, String)
	--: returns(List(String))
	local out = {} --: is(out, List(String))
	for one in text:gmatch("[^,]+") do
		local name = one:gsub("^%s*[\"']?%s*", ""):gsub("%s*[\"']?%s*$", ""):gsub("%s+", " ")
		if name ~= "" and #out < 16 then out[#out + 1] = GENERIC[name:lower()] and name:lower() or name end
	end
	if not GENERIC[out[#out] or ""] then out[#out + 1] = "sans-serif" end
	return out
end

-- The outline of a glyph as svg.paths has it, 1 high and with y downwards.
local function path_of(face, gid)
	--: is(face, Face); is(gid, Number)
	--: returns(Path)
	local out, by = {}, 1 / face.units_per_em --: is(out, Path)
	local function put(value)
		--: is(value, Number)
		--: returns()
		out[#out + 1] = value
	end
	for _, contour in ipairs(face.harfbuzz_font:get_outline(gid) or {}) do
		local first, count = contour[1], #contour
		if first then
			local x, y, i = first[1], first[2], 2
			put(paths.MOVE) put(x * by) put(-y * by)
			while i <= count + 1 do
				local p, q = contour[i] or first, contour[i + 1] or first
				if p[3] == 2 then
					local r = contour[i + 2] or first
					put(paths.CURVE) put(p[1] * by) put(-p[2] * by) put(q[1] * by) put(-q[2] * by) put(r[1] * by) put(-r[2] * by)
					x, y, i = r[1], r[2], i + 3
				elseif p[3] == 0 then
					put(paths.CURVE) put((x + 2 * p[1]) / 3 * by) put(-(y + 2 * p[2]) / 3 * by) put((q[1] + 2 * p[1]) / 3 * by) put(-(q[2] + 2 * p[2]) / 3 * by) put(q[1] * by) put(-q[2] * by)
					x, y, i = q[1], q[2], i + 2
				else
					put(paths.LINE) put(p[1] * by) put(-p[2] * by)
					x, y, i = p[1], p[2], i + 1
				end
			end
			put(paths.CLOSE)
		end
	end
	return out
end

return function(all)
	--: is(all, FontProvider)
	local lists, outlines = {}, {} --: is(lists, Map(String, layouts.LayoutFonts)); is(outlines, Map(String, Path))
	local function fonts_of(families, weight, is_italic)
		--: is(families, String); is(weight, Number); is(is_italic, Boolean)
		--: returns(Optional(layouts.LayoutFonts))
		local key = weight .. (is_italic and "i " or " ") .. families
		local known = lists[key]
		if known then return known end
		local names, faces, has = families_of(families), {}, {} --: is(faces, List(Face)); is(has, Set(Face))
		-- What makes letters bold where a family has no such face is in `emphasized`.
		local is_bold = weight >= 600
		local usual = is_bold and 400 or weight
		for _, name in ipairs(names) do
			local face = GENERIC[name] and all.preferred_face({ name }, usual) or not GENERIC[name] and all.family_face(name, usual) or nil
			if face and not has[face] then faces[#faces + 1], has[face] = face, true end
		end
		-- The system can name another font for one that isn't installed, with the same widths.
		if not all.family_face(names[1] or "", usual) then
			local face = all.preferred_face(names, usual)
			if face and faces[1] ~= face then table.insert(faces, 1, face) end
		end
		if #faces == 0 then return nil end
		local list = all.list(faces, { uses_system_fonts = true, weight = usual, preferred_family_names = names })
		if is_bold or is_italic then list = list:get_emphasized_list(is_bold and is_italic and "bold italic" or is_bold and "bold" or "italic") end
		lists[key] = list
		return list
	end

	local function shape(key)
		--: is(key, String)
		--: returns(Optional(texts.Shaped))
		local families, weight, is_italic, language, text = texts.unkey(key)
		local list = fonts_of(families, weight, is_italic)
		if not list or text == "" then return nil end
		local primary = list.primary
		local by, x = 1 / primary.units_per_em, primary.harfbuzz_font:find_glyph(0x78)
		local box = x and layouts.get_glyph_ink_box(primary, x)
		local out = { glyphs = {}, ascent = primary.ascender * by, descent = -primary.descender * by, x_height = box and box.y1 > 0 and box.y1 * by or 0.5 } --: is(out, texts.Shaped)
		local layout = layouts.create_layout(text, { fonts = list, size = SIZE, language = language ~= "" and language or nil })
		local line = layout.lines[1]
		if not line then return out end
		-- Where each character begins.
		local at, count = {}, 0 --: is(at, List(Number))
		for from in text:gmatch("()[^\128-\191]") do
			count = count + 1
			at[count] = tonumber(from) or 1
		end
		for _, run in ipairs(line.glyph_runs) do
			for _, glyph in ipairs(run.glyphs) do
				local name = run.face.id .. " " .. glyph.glyph_id
				local path = outlines[name]
				if not path then
					path = path_of(run.face, glyph.glyph_id)
					outlines[name] = path
				end
				local shift = glyph.drawing_offset
				out.glyphs[#out.glyphs + 1] = { at = at[run.cluster_base_offset + glyph.cluster_offset + 1] or 1, advance = glyph.advance / SIZE, x = shift and shift.x / SIZE or 0, y = shift and shift.y / SIZE or 0, path = path }
			end
		end
		return out
	end
	return shape
end
