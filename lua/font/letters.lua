-- A few letters of a font, for tiles of folders and other previews: drawn from their outlines, in the color of the text around them. Glyphs with colors of their own are a picture.
--
--   letters.outlined(font, face, told): told(placed, bounds, nil); told(nil, nil, id): this glyph has colors of its own; told(nil, nil, nil): there is nothing to see. Both in pixels at SIZE per em, y down
--   letters.small(font, face, side, told): told(small), a Small of everything.way, or told(nil). face: of the font, which it's at. side: of a picture, in pixels. The font can be closed after that
local faces = require("font.face")
local bars = require("ui.bar")
local display = require("draw.list")
local elements = require("ui.elements")
local readings = require("font.reading")
local shown = require("ui.shown")
local way = require("everything.way")

local M = {}

--: Placed = { glyph = readings.Glyph, x = Number, y = Number }
--: Bounds = { x0 = Number, y0 = Number, x1 = Number, y1 = Number }

local Letters = {}
Letters.__index = Letters

-- Pixels per em at which the letters are laid out, and the part of the preview that they fill at most.
local SIZE, FILLED = 256, 0.7
M.SIZE = SIZE
local WIDE = 2 ^ 14

local function new(placed, bounds, face, o)
	--: is(placed, List(Placed)); is(bounds, Bounds); is(face, faces.Face); is(o, way.Drawing)
	local function draw(list, w, h, args)
		local wide, high = bounds.x1 - bounds.x0, bounds.y1 - bounds.y0
		local by = math.min(w * FILLED / wide, h * FILLED / high)
		local left, top, scale = (w - wide * by) / 2 - bounds.x0 * by, (h - high * by) / 2 - bounds.y0 * by, SIZE / face.units * by
		for _, one in ipairs(placed) do
			local contours = one.glyph.contours
			if contours and #contours > 0 then
				local own = display.new()
				own:shape({ path = contours }, args[1] or 0)
				list:group(own, { map = { scale, 0, 0, -scale, left + one.x * by, top + one.y * by } })
			end
		end
	end
	--: is(draw, elements.Draw)
	local function make() return { kind = "drawing", key = "letters", w = 0, h = o.high, draw = draw, args = { o.seen().document.ink } } end
	--: is_function(make, {}, { elements.Element })
	return setmetatable({ bar = bars.new(), is_still = true, make = make }, Letters)
end
--: is_function(new, { List(Placed), Bounds, faces.Face, way.Drawing }, { Letters })

function Letters:element(key)
	--: is(key, String)
	return elements.part(key, self.make)
end
--: is_function(Letters.element, { Letters, String, Boolean }, { elements.Element })
--: extends(Letters, shown.Shown)

function M.outlined(font, face, told)
	--: is(font, readings.Font); is(face, faces.Face); is(told, Function({ Optional(List(Placed)), Optional(Bounds), Optional(Number) }, {}))
	if face.letters == "" then return told(nil, nil, nil) end
	font.lay(face.letters, SIZE, WIDE, function(laid)
		if not laid then return told(nil, nil, nil) end
		local placed, bounds, scale = {}, { x0 = math.huge, y0 = math.huge, x1 = -math.huge, y1 = -math.huge }, SIZE / face.units --: is(placed, List(Placed)); is(bounds, Bounds)
		for i = 1, #laid.glyphs, 3 do
			local id, x, y = laid.glyphs[i] or 0, laid.glyphs[i + 1] or 0, laid.glyphs[i + 2] or 0
			local glyph = font.glyph(id)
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
--: is_function(M.outlined, { readings.Font, faces.Face, Function({ Optional(List(Placed)), Optional(Bounds), Optional(Number) }, {}) }, {})

function M.small(font, face, side, told)
	--: is(font, readings.Font); is(face, faces.Face); is(side, Number); is(told, Function({ Optional(way.Small) }, {}))
	M.outlined(font, face, function(placed, bounds, colored_id)
		if colored_id then
			return font.color(colored_id, math.max(1, math.min(1024, math.floor(side * FILLED))), 0xFF000000, function(colored) told(colored and { picture = colored.image, is_shaped = true } or nil) end)
		end
		if not placed or not bounds then return told(nil) end
		told({ text = face.letters, drawn = function(o) return new(placed, bounds, face, o) end })
	end)
end
--: is_function(M.small, { readings.Font, faces.Face, Number, Function({ Optional(way.Small) }, {}) }, {})

return M
