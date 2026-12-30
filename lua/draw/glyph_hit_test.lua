-- Which letter was drawn at a point of a display list, for tools that explain a text.
--
--   letter_at(contents, x, y) -> Letter, or nil. contents: DisplayList.contents. x, y: logical pixels. What was drawn last counts first
--     cp: the code point. style, language: of its text
local affine = require("draw.affine")
local display = require("draw.list")
local fonts = require("text.fonts")
local layouts = require("text.layout")

--: Letter = { cp = Number, face = fonts.Face, fonts = layouts.Fonts, language = Optional(String) }

local function in_line(line, x)
	--: is(line, layouts.DrawableLine); is(x, Number)
	--: returns(Optional(Letter))
	for _, run in ipairs(line.glyph_runs) do
		local pen = run.x
		for _, glyph in ipairs(run.glyphs) do
			local cp = line.cps[line.first_code_point_index + run.base + glyph.cp]
			if cp and x >= pen and x < pen + glyph.adv then return { cp = cp, face = run.face, fonts = line.fonts, language = line.language } end
			pen = pen + glyph.adv
		end
	end
	return nil
end

local function letter_at(contents, x, y)
	--: is(contents, display.Contents); is(x, Number); is(y, Number)
	--: returns(Optional(Letter))
	for i = #contents.ops, 1, -1 do
		local op = contents.ops[i]
		if op and x >= op.x0 and x < op.x1 and y >= op.y0 and y < op.y1 then
			local found = nil --: is(found, Optional(Letter))
			if op.discriminator == "text" then
				for _, line in ipairs(op.layout.lines) do
					if y - op.y >= line.top and y - op.y < line.top + line.height then found = found or in_line(line, x - op.x - line.x) end
				end
			elseif op.discriminator == "line" then found = in_line(op.line, x - op.x)
			elseif op.discriminator == "bent" then
				local u, v = op.map_to_source(x, y)
				found = letter_at(op.contents, u, v)
			elseif op.discriminator == "filtered" then found = letter_at(op.contents, x, y)
			elseif op.discriminator == "group" then
				local own_x, own_y, movable, map = x - op.x, y - op.y, op.movable, op.map
				local back = affine.inverse(movable and movable.map or map or { a = 1, b = 0, c = 0, d = 1, e = 0, f = 0 })
				if back then found = letter_at(op.contents, back.a * own_x + back.c * own_y + back.e, back.b * own_x + back.d * own_y + back.f) end
			else found = nil end
			if found then return found end
		end
	end
	return nil
end

return letter_at
