-- Finds the character that a display list shows at a point.
local affine = require("draw.affine")
local display = require("draw.list")
local fonts = require("text.fonts")
local layouts = require("text.layout")

-- fonts, language: Those of the text that contains the character.
--: DrawnCharacter = { code_point = Number, face = fonts.Face, fonts = layouts.Fonts, language = Optional(String) }

local M = {}

-- x: Relative to the start of the line.
local function find_character_in_line(line, x)
	--: is(line, layouts.DrawableLine); is(x, Number)
	--: returns(Optional(DrawnCharacter))
	for _, run in ipairs(line.glyph_runs) do
		local pen = run.x
		for _, glyph in ipairs(run.glyphs) do
			local cp = line.cps[line.first_code_point_index + run.base + glyph.cp]
			if cp and x >= pen and x < pen + glyph.adv then return { code_point = cp, face = run.face, fonts = line.fonts, language = line.language } end
			pen = pen + glyph.adv
		end
	end
	return nil
end

-- x, y: In logical pixels. If several texts overlap there, the one that was drawn last is searched first.
function M.find_character_at(contents, x, y)
	--: is(contents, display.DisplayListContent); is(x, Number); is(y, Number)
	--: returns(Optional(DrawnCharacter))
	for i = #contents.operations, 1, -1 do
		local op = contents.operations[i]
		if op and x >= op.x0 and x < op.x1 and y >= op.y0 and y < op.y1 then
			local character = nil --: is(character, Optional(DrawnCharacter))
			if op.discriminator == "text" then
				for _, line in ipairs(op.layout.lines) do
					if y - op.y >= line.top and y - op.y < line.top + line.height then character = character or find_character_in_line(line, x - op.x - line.x) end
				end
			elseif op.discriminator == "text_line" then character = find_character_in_line(op.line, x - op.x)
			elseif op.discriminator == "distorted_group" then
				local u, v = op.map_to_source(x, y)
				character = M.find_character_at(op.contents, u, v)
			elseif op.discriminator == "filtered_group" then character = M.find_character_at(op.contents, x, y)
			elseif op.discriminator == "group" then
				local own_x, own_y, movable, map = x - op.translation_x, y - op.translation_y, op.movable, op.transform
				local back = affine.invert(movable and movable.affine or map or { a = 1, b = 0, c = 0, d = 1, e = 0, f = 0 })
				if back then character = M.find_character_at(op.contents, back.a * own_x + back.c * own_y + back.e, back.b * own_x + back.d * own_y + back.f) end
			else character = nil end
			if character then return character end
		end
	end
	return nil
end

return M
