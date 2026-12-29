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

-- The whole window as parts that don't lie over each other, in device pixels, with how much the holes take away in each: where two holes meet, both count. Their edges are on whole pixels, as
-- neighbors would show a line between them otherwise.
local function parts_of(holes, w, h, scale)
	--: is(holes, List(Hole)); is(w, Number); is(h, Number); is(scale, Number)
	local function whole(at) return floor(at * scale + 0.5) end
	--: is_function(whole, { Number }, { Number })
	local parts = { { x = 0, y = 0, w = ceil(w * scale), h = ceil(h * scale), fade = 0 } } --: is(parts, List(Hole))
	for _, hole in ipairs(holes) do
		local left = {} --: is(left, List(Hole))
		local function add(x0, y0, x1, y1, fade)
			--: is(x0, Number); is(y0, Number); is(x1, Number); is(y1, Number); is(fade, Number)
			if x0 < x1 and y0 < y1 and fade < 1 then left[#left + 1] = { x = x0, y = y0, w = x1 - x0, h = y1 - y0, fade = fade } end
		end
		--: is_function(add, { Number, Number, Number, Number, Number }, {})
		for _, one in ipairs(parts) do
			local right, bottom = one.x + one.w, one.y + one.h
			local x0, y0, x1, y1 = max(one.x, whole(hole.x)), max(one.y, whole(hole.y)), min(right, whole(hole.x + hole.w)), min(bottom, whole(hole.y + hole.h))
			if x0 < x1 and y0 < y1 then
				add(one.x, one.y, right, y0, one.fade)
				add(one.x, y0, x0, y1, one.fade)
				add(x0, y0, x1, y1, 1 - (1 - one.fade) * (1 - hole.fade))
				add(x1, y0, right, y1, one.fade)
				add(one.x, y1, right, bottom, one.fade)
			else
				left[#left + 1] = one
			end
		end
		parts = left
	end
	return parts
end
--: is_function(parts_of, { List(Hole), Number, Number, Number }, { List(Hole) })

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
	if #self.known == 0 then return list, out end
	local new = display.new()
	for _, one in ipairs(parts_of(self.known, w, h, scale)) do
		new:group(list, { cut = { x = one.x / scale, y = one.y / scale, w = one.w / scale, h = one.h / scale }, solid = 1 - one.fade })
	end
	return new, out
end
--: is_function(Faded.wrap, { Faded, display.DisplayList, List(Rect), Number, Number, Number }, { display.DisplayList, List(Rect) })

M.Faded = Faded

return M
