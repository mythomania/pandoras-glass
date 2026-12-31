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

--: PlacedGlyphOutline = { glyph = readings.GlyphOutline, x = Number, y = Number }
--: Bounds = { x0 = Number, y0 = Number, x1 = Number, y1 = Number }

local Letters = {}
Letters.__index = Letters

-- SIZE: Pixels per em at which the letters are laid out. MAX_FILLED_RATIO: The largest part of the preview's width and height that they
-- fill.
local SIZE, MAX_FILLED_RATIO = 256, 0.7
M.PIXELS_PER_EM = SIZE
local LINE_WIDTH_PX = 2 ^ 14

local function new(positioned_glyphs, bounds, face, drawing_options)
	--: is(positioned_glyphs, List(PlacedGlyphOutline)); is(bounds, Bounds); is(face, faces.FaceDescription); is(drawing_options, way.Drawing)
	--: returns(Letters)
	local function draw(list, w, h, args)
		local bounds_width, bounds_height = bounds.x1 - bounds.x0, bounds.y1 - bounds.y0
		local thumbnail_scale = math.min(w * MAX_FILLED_RATIO / bounds_width, h * MAX_FILLED_RATIO / bounds_height)
		local left, top, scale = (w - bounds_width * thumbnail_scale) / 2 - bounds.x0 * thumbnail_scale, (h - bounds_height * thumbnail_scale) / 2 - bounds.y0 * thumbnail_scale, SIZE / face.units_per_em * thumbnail_scale
		for _, one in ipairs(positioned_glyphs) do
			local contours = one.glyph.contours
			if contours and #contours > 0 then
				local glyph_list = display.new()
				glyph_list:shape({ path = contours }, args[1] or 0)
				list:group(glyph_list, { transform = { a = scale, b = 0, c = 0, d = -scale, e = left + one.x * thumbnail_scale, f = top + one.y * thumbnail_scale } })
			end
		end
	end
	--: is(draw, elements.DrawFunction)
	local function make()
		--: returns(elements.Element)
		return { discriminator = "drawing", key = "letters", width = 0, height = drawing_options.height_px, draw = draw, draw_arguments = { drawing_options.get_theme().document.ink } }
	end
	return setmetatable({ scroll_bar_state = bars.new(), has_fixed_size = true, make = make }, Letters)
end

function Letters:create_element(key)
	--: is(key, String)
	--: returns(elements.Element)
	return elements.create_part(key, self.make)
end
--: extends(Letters, shown.DocumentView)

-- Calls callback(glyphs, bounds) with positions in pixels at PIXELS_PER_EM and y pointing down. If a glyph has colors, calls
-- callback(nil, nil, glyph_id) instead, and callback(nil, nil, nil) if there is nothing to draw.
function M.lay_out_sample_letters(font, face, callback)
	--: is(font, readings.OpenedFont); is(face, faces.FaceDescription); is(callback, Function({ Optional(List(PlacedGlyphOutline)), Optional(Bounds), Optional(Number) }, {}))
	--: returns()
	if face.sample_letters == "" then return callback(nil, nil, nil) end
	font.lay_out_text(face.sample_letters, SIZE, LINE_WIDTH_PX, function(laid_out_text)
		if not laid_out_text then return callback(nil, nil, nil) end
		local positioned_glyphs, bounds, scale = {}, { x0 = math.huge, y0 = math.huge, x1 = -math.huge, y1 = -math.huge }, SIZE / face.units_per_em --: is(positioned_glyphs, List(PlacedGlyphOutline)); is(bounds, Bounds)
		for i = 1, #laid_out_text.glyph_positions, 3 do
			local glyph_id, x, y = laid_out_text.glyph_positions[i] or 0, laid_out_text.glyph_positions[i + 1] or 0, laid_out_text.glyph_positions[i + 2] or 0
			local glyph = font.get_glyph_outline(glyph_id)
			if glyph and not glyph.contours then return callback(nil, nil, glyph_id) end
			if glyph then
				positioned_glyphs[#positioned_glyphs + 1] = { glyph = glyph, x = x, y = y }
				for _, contour in ipairs(glyph.contours or {}) do
					for _, point in ipairs(contour) do
						local at_x, at_y = x + point[1] * scale, y - point[2] * scale
						bounds.x0, bounds.x1, bounds.y0, bounds.y1 = math.min(bounds.x0, at_x), math.max(bounds.x1, at_x), math.min(bounds.y0, at_y), math.max(bounds.y1, at_y)
					end
				end
			end
		end
		if not (bounds.x1 > bounds.x0 and bounds.y1 > bounds.y0) then return callback(nil, nil, nil) end
		callback(positioned_glyphs, bounds, nil)
	end)
end

-- face: The selected face of the font. side: The side of a square image, in pixels. The font can be closed after the callback was called.
function M.create_thumbnail(font, face, side, callback)
	--: is(font, readings.OpenedFont); is(face, faces.FaceDescription); is(side, Number); is(callback, Function({ Optional(way.Thumbnail) }, {}))
	--: returns()
	M.lay_out_sample_letters(font, face, function(positioned_glyphs, bounds, colored_id)
		if colored_id then
			return font.draw_color_glyph(colored_id, math.max(1, math.min(1024, math.floor(side * MAX_FILLED_RATIO))), 0xFF000000, function(color_glyph) callback(color_glyph and { picture = color_glyph.image, is_shaped = true } or nil) end)
		end
		if not positioned_glyphs or not bounds then return callback(nil) end
		callback({ text = face.sample_letters, create_renderer = function(drawing_options) return new(positioned_glyphs, bounds, face, drawing_options) end })
	end)
end

return M
