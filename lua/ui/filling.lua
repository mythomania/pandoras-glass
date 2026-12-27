-- How a picture fills a box that isn't of its own size. The same for a window, a background, a frame around something, and small pictures in lists.
--
--   filling.MODES: the ids, in the order in which people see them
--     fit: as large as it can be with all of it visible. cover: as small as it can be without empty space; what sticks out isn't seen. stretch: as large as the box, whatever its shape was
--     center: at its own size. tile: at its own size, again and again from the top left. mirrored_tile: the same, and every second one is mirrored, so that their edges fit each other
--     nine_patch: cut into nine parts. The corners stay as they are, the edges are stretched along the box, and the middle in both directions. tiled_nine_patch: edges and middle are repeated instead
--   filling.is_mode(id), filling.is_nine(mode), filling.is_tiled(mode)
--   filling.place(mode, w, h, box_w, box_h, scale) -> x, y, wide, high: where a picture of w by h is in the box, or the first one of its tiles. scale: of its own size, for the modes that have that
--   filling.css(mode, wide) -> position, size, repeat: the same in CSS, where wide is how wide the picture is at that scale, as CSS has it. Not for nine parts, which are a border-image
--   filling.insets(given, w, h) -> how wide the edges of nine parts are (top, right, bottom, left), in whole pixels of the picture, with a middle between them. given: nil: a third of its shorter side
--   filling.along(mode, size, room, scale, first, last, repeats) -> f(at) -> which place of the picture is seen there: in one direction, for stretch, tiles and nine parts. size: of the picture, not mirrored. room: of the box
--     first, last: the insets in this direction. repeats: how much larger than in the picture a repeated middle is, before it's made to fit a whole number of times
--
-- Whoever hands over a picture for mirrored_tile makes it of two by two (picture.filled), as CSS can't mirror one.
local M = {}

local floor, max, min = math.floor, math.max, math.min

M.MODES = { "fit", "cover", "stretch", "center", "tile", "mirrored_tile", "nine_patch", "tiled_nine_patch" }
--: is(M.MODES, List(String))
local KNOWN = {} --: is(KNOWN, Set(String))
for _, one in ipairs(M.MODES) do KNOWN[one] = true end

function M.is_mode(id)
	--: is(id, String)
	return KNOWN[id] == true
end
--: is_function(M.is_mode, { String }, { Boolean })

function M.is_nine(mode)
	--: is(mode, String)
	return mode == "nine_patch" or mode == "tiled_nine_patch"
end
--: is_function(M.is_nine, { String }, { Boolean })

function M.is_tiled(mode)
	--: is(mode, String)
	return mode == "tile" or mode == "mirrored_tile"
end
--: is_function(M.is_tiled, { String }, { Boolean })

function M.place(mode, w, h, box_w, box_h, scale)
	--: is(mode, String); is(w, Number); is(h, Number); is(box_w, Number); is(box_h, Number); is(scale, Number)
	if mode == "stretch" or M.is_nine(mode) then return 0, 0, box_w, box_h end
	if M.is_tiled(mode) then return 0, 0, w * scale, h * scale end
	local by = mode == "fit" and min(box_w / w, box_h / h) or mode == "cover" and max(box_w / w, box_h / h) or scale
	local wide, high = w * by, h * by
	return (box_w - wide) / 2, (box_h - high) / 2, wide, high
end
--: is_function(M.place, { String, Number, Number, Number, Number, Number }, { Number, Number, Number, Number })

function M.css(mode, wide)
	--: is(mode, String); is(wide, Optional(String))
	if mode == "fit" then return "center", "contain", "no-repeat" elseif mode == "cover" then return "center", "cover", "no-repeat" elseif mode == "stretch" then return "0 0", "100% 100%", "no-repeat" end
	return M.is_tiled(mode) and "0 0" or "center", wide or "auto", M.is_tiled(mode) and "repeat" or "no-repeat"
end
--: is_function(M.css, { String, Optional(String) }, { String, String, String })

function M.insets(given, w, h)
	--: is(given, Optional(List(Number))); is(w, Number); is(h, Number)
	local third = floor(min(w, h) / 3)
	local all = given or { third, third, third, third }
	local top, right, bottom, left = all[1] or 0, all[2] or 0, all[3] or 0, all[4] or 0
	local function both(one, other, size)
		--: is(one, Number); is(other, Number); is(size, Number)
		one = max(0, min(size - 1, floor(one + 0.5)))
		return one, max(0, min(size - 1 - one, floor(other + 0.5)))
	end
	--: is_function(both, { Number, Number, Number }, { Number, Number })
	left, right = both(left, right, w)
	top, bottom = both(top, bottom, h)
	return { top, right, bottom, left }
end
--: is_function(M.insets, { Optional(List(Number)), Number, Number }, { List(Number) })

function M.along(mode, size, room, scale, first, last, repeats)
	--: is(mode, String); is(size, Number); is(room, Number); is(scale, Number); is(first, Number); is(last, Number); is(repeats, Number)
	if M.is_tiled(mode) then
		return function(at)
			local place = at / scale
			local number = floor(place / size)
			place = place - number * size
			return mode == "mirrored_tile" and number % 2 == 1 and size - place or place
		end
	elseif not M.is_nine(mode) then return function(at) return at * size / room end end
	-- As draw.paint has it: edges that don't fit are made smaller together.
	local fit = (first + last) * scale > room and room / ((first + last) * scale) or 1
	local from, to, middle = first * scale * fit, room - last * scale * fit, size - first - last
	local times = mode == "tiled_nine_patch" and max(1, floor((to - from) / (middle * repeats) + 0.5)) or 1
	return function(at)
		if at < from then return at / (scale * fit) elseif at >= to then return size - (room - at) / (scale * fit) end
		return first + (at - from) / (to - from) * times % 1 * middle
	end
end
--: is_function(M.along, { String, Number, Number, Number, Number, Number, Number }, { Function({ Number }, { Number }) })

return M
