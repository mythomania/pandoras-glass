-- Shows a window's content fainter in some places, down to nothing: where another window lies over it that has to be read (everything.window_states).
--
--   faded.new() -> Faded, for one window
--   faded:put(holes) -> whether anything is other than before. holes: the places in logical pixels, and how much is taken away in each, 0 to 1
--   faded:wrap(list, changed, w, h, scale) -> the list with that, and what has to be drawn again; changed: of the list alone, in device pixels
local display = require("draw.list")
local regions = require("draw.region")

local ceil, floor, max, min = math.ceil, math.floor, math.max, math.min

--: local Rect = regions.Rect
--: Hole = { x = Number, y = Number, w = Number, h = Number, fade = Number }

local M = {}

local Faded = {}
Faded.__index = Faded

function M.new()
	local known, gone = {}, {} --: is(known, List(Hole)); is(gone, List(Hole))
	return setmetatable({ known = known, gone = gone, key = "", is_new = false }, Faded)
end

function Faded:put(holes)
	--: is(holes, List(Hole))
	local now, parts = {}, {} --: is(now, List(Hole)); is(parts, List(String))
	for _, one in ipairs(holes) do
		if one.fade > 0 and one.w > 0 and one.h > 0 then
			now[#now + 1] = one
			parts[#parts + 1] = ("%g %g %g %g %g"):format(one.x, one.y, one.w, one.h, one.fade)
		end
	end
	local key = table.concat(parts, ";")
	if key == self.key then return false end
	for _, one in ipairs(self.known) do self.gone[#self.gone + 1] = one end
	self.known, self.key, self.is_new = now, key, true
	return true
end
--: is_function(Faded.put, { Faded, List(Hole) }, { Boolean })

function Faded:wrap(list, changed, w, h, scale)
	--: is(list, display.DisplayList); is(changed, List(Rect)); is(w, Number); is(h, Number); is(scale, Number)
	if not self.is_new and #self.known == 0 then return list, changed end
	local out = {} --: is(out, List(Rect))
	for i, one in ipairs(changed) do out[i] = one end
	local function add(hole)
		--: is(hole, Hole)
		local x0, y0, x1, y1 = max(0, floor(hole.x * scale) - 1), max(0, floor(hole.y * scale) - 1), min(w * scale, ceil((hole.x + hole.w) * scale) + 1), min(h * scale, ceil((hole.y + hole.h) * scale) + 1)
		if x0 < x1 and y0 < y1 then out[#out + 1] = { x0, y0, x1, y1 } end
	end
	--: is_function(add, { Hole }, {})
	if self.is_new then
		for _, one in ipairs(self.gone) do add(one) end
		for _, one in ipairs(self.known) do add(one) end
	end
	self.gone, self.is_new = {}, false
	-- Each hole from what the ones before have left, so that where two meet, both count.
	local whole = list
	for _, hole in ipairs(self.known) do
		local new = display.new()
		new:group(whole, { cut = { x = 0, y = 0, w = w, h = h, hole = { x = hole.x, y = hole.y, w = hole.w, h = hole.h } } })
		if hole.fade < 1 then new:group(whole, { cut = { x = hole.x, y = hole.y, w = hole.w, h = hole.h }, solid = 1 - hole.fade }) end
		whole = new
	end
	return whole, out
end
--: is_function(Faded.wrap, { Faded, display.DisplayList, List(Rect), Number, Number, Number }, { display.DisplayList, List(Rect) })

M.Faded = Faded

return M
