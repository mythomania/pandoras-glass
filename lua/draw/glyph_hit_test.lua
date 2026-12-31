-- Finds the character that a display list shows at a point.
local affines = require("draw.affine")
local display_lists = require("draw.display_list")
local fonts = require("text.fonts")
local layouts = require("text.layout")

-- fonts, language: those of the text that contains the character.
--: DrawnCharacter = { code_point = Number, face = fonts.Face, fonts = layouts.LayoutFonts, language = Optional(String) }

local M = {}

-- x: relative to the start of the line.
local function find_character_in_line(line, x)
	--: is(line, layouts.DrawableLine); is(x, Number)
	--: returns(Optional(DrawnCharacter))
	for _, run in ipairs(line.glyph_runs) do
		local pen_x = run.x
		for _, glyph in ipairs(run.glyphs) do
			local code_point = line.code_points[line.first_code_point_index + run.cluster_base_offset + glyph.cluster_offset]
			if code_point and x >= pen_x and x < pen_x + glyph.advance then return { code_point = code_point, face = run.face, fonts = line.fonts, language = line.language } end
			pen_x = pen_x + glyph.advance
		end
	end
	return nil
end

-- x, y: in logical pixels. If several texts overlap there, the one that was drawn last is searched first.
function M.find_character_at(contents, x, y)
	--: is(contents, display_lists.DisplayListContent); is(x, Number); is(y, Number)
	--: returns(Optional(DrawnCharacter))
	for index = #contents.operations, 1, -1 do
		local operation = contents.operations[index]
		if operation and x >= operation.x0 and x < operation.x1 and y >= operation.y0 and y < operation.y1 then
			local character = nil --: is(character, Optional(DrawnCharacter))
			if operation.discriminator == "text" then
				for _, line in ipairs(operation.layout.lines) do
					if y - operation.y >= line.top and y - operation.y < line.top + line.height then character = character or find_character_in_line(line, x - operation.x - line.x) end
				end
			elseif operation.discriminator == "text_line" then character = find_character_in_line(operation.line, x - operation.x)
			elseif operation.discriminator == "distorted_group" then
				local u, v = operation.map_to_source(x, y)
				character = M.find_character_at(operation.contents, u, v)
			elseif operation.discriminator == "filtered_group" then character = M.find_character_at(operation.contents, x, y)
			elseif operation.discriminator == "group" then
				local own_x, own_y, movable, transform = x - operation.translation_x, y - operation.translation_y, operation.movable, operation.transform
				local to_contents = affines.invert(movable and movable.affine or transform or { a = 1, b = 0, c = 0, d = 1, e = 0, f = 0 })
				if to_contents then character = M.find_character_at(operation.contents, to_contents.a * own_x + to_contents.c * own_y + to_contents.e, to_contents.b * own_x + to_contents.d * own_y + to_contents.f) end
			else character = nil end
			if character then return character end
		end
	end
	return nil
end

return M
