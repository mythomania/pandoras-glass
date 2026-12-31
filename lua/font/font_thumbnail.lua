-- Draws a few letters of a font for thumbnails and previews. Outlines get the color of the surrounding text. Glyphs with colors become an
-- image.
local faces = require("font.font_face")
local bars = require("ui.bar")
local display = require("draw.display_list")
local elements = require("ui.elements")
local readings = require("font.font_reader")
local shown = require("ui.window_renderer")
local way = require("pdog.viewer")

local M = {}

--: PositionedGlyph = { glyph = readings.GlyphOutline, x = Number, y = Number }
--: Bounds = { x0 = Number, y0 = Number, x1 = Number, y1 = Number }

local Letters = {}
Letters.__index = Letters

-- SIZE: Pixels per em at which the letters are laid out. FILLED: The largest part of the preview's width and height that they fill.
local SIZE, FILLED = 256, 0.7
M.PIXELS_PER_EM = SIZE
local WIDE = 2 ^ 14

local function new(placed, bounds, face, o)
	--: is(placed, List(PositionedGlyph)); is(bounds, Bounds); is(face, faces.FaceDescription); is(o, way.Drawing)
	--: returns(Letters)
	local function draw(list, w, h, args)
		local wide, high = bounds.x1 - bounds.x0, bounds.y1 - bounds.y0
		local by = math.min(w * FILLED / wide, h * FILLED / high)
		local left, top, scale = (w - wide * by) / 2 - bounds.x0 * by, (h - high * by) / 2 - bounds.y0 * by, SIZE / face.units_per_em * by
		for _, one in ipairs(placed) do
			local contours = one.glyph.contours
			if contours and #contours > 0 then
				local own = display.new()
				own:shape({ path = contours }, args[1] or 0)
				list:group(own, { transform = { a = scale, b = 0, c = 0, d = -scale, e = left + one.x * by, f = top + one.y * by } })
			end
		end
	end
	--: is(draw, elements.Draw)
	local function make()
		--: returns(elements.Element)
		return { discriminator = "drawing", key = "letters", w = 0, h = o.height_px, draw = draw, args = { o.get_theme().document.ink } }
	end
	return setmetatable({ bar = bars.new(), has_fixed_size = true, make = make }, Letters)
end

function Letters:element(key)
	--: is(key, String)
	--: returns(elements.Element)
	return elements.create_part(key, self.make)
end
--: extends(Letters, shown.DocumentView)

-- Calls callback(glyphs, bounds) with positions in pixels at PIXELS_PER_EM and y pointing down. If a glyph has colors, calls
-- callback(nil, nil, glyph_id) instead, and callback(nil, nil, nil) if there is nothing to draw.
function M.lay_out_sample_letters(font, face, told)
	--: is(font, readings.OpenedFont); is(face, faces.FaceDescription); is(told, Function({ Optional(List(PositionedGlyph)), Optional(Bounds), Optional(Number) }, {}))
	--: returns()
	if face.sample_letters == "" then return told(nil, nil, nil) end
	font.lay_out_text(face.sample_letters, SIZE, WIDE, function(laid)
		if not laid then return told(nil, nil, nil) end
		local placed, bounds, scale = {}, { x0 = math.huge, y0 = math.huge, x1 = -math.huge, y1 = -math.huge }, SIZE / face.units_per_em --: is(placed, List(PositionedGlyph)); is(bounds, Bounds)
		for i = 1, #laid.glyph_positions, 3 do
			local id, x, y = laid.glyph_positions[i] or 0, laid.glyph_positions[i + 1] or 0, laid.glyph_positions[i + 2] or 0
			local glyph = font.get_glyph_outline(id)
			if glyph and not glyph.contours then return told(nil, nil, id) end
			if glyph then
				placed[#placed + 1] = { glyph = glyph, x = x, y = y }
				for _, contour in ipairs(glyph.contours or {}) do
					for _, point in ipairs(contour) do
						local at_x, at_y = x + point[1] * scale, y - point[2] * scale
						bounds.x0, bounds.x1, bounds.y0, bounds.y1 = math.min(bounds.x0, at_x), math.max(bounds.x1, at_x), math.min(bounds.y0, at_y), math.max(bounds.y1, at_y)
					end
				end
			end
		end
		if not (bounds.x1 > bounds.x0 and bounds.y1 > bounds.y0) then return told(nil, nil, nil) end
		told(placed, bounds, nil)
	end)
end

-- face: The selected face of the font. side: The side of a square image, in pixels. The font can be closed after the callback was called.
function M.create_thumbnail(font, face, side, told)
	--: is(font, readings.OpenedFont); is(face, faces.FaceDescription); is(side, Number); is(told, Function({ Optional(way.Thumbnail) }, {}))
	--: returns()
	M.lay_out_sample_letters(font, face, function(placed, bounds, colored_id)
		if colored_id then
			return font.draw_color_glyph(colored_id, math.max(1, math.min(1024, math.floor(side * FILLED))), 0xFF000000, function(colored) told(colored and { picture = colored.image, is_shaped = true } or nil) end)
		end
		if not placed or not bounds then return told(nil) end
		told({ text = face.sample_letters, create_renderer = function(o) return new(placed, bounds, face, o) end })
	end)
end

return M
