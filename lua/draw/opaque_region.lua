-- Finds the visible area of a drawn surface as rectangles, for a window that lets the pointer through elsewhere.
--
--   filled(surface, scale, most) -> Rects. surface: a Surface of draw.raster, or anything else with these fields. `scale`: surface pixels per logical pixel. nil: the surface is empty or completely filled
--     In whole logical pixels, at most `most` of them. Shapes that need more get a coarser grid: 2 pixels, 4 and so on
--
-- Areas much fainter than the rest, such as soft shadows, count as transparent. Anything thinner than THIN is extended by LEEWAY pixels on both sides, since it would be too hard to hit otherwise.
local memories = require("bind.memory")
local popups = require("window.popup")
local raster = require("draw.raster")

--: local Rect = popups.Rect
--: local Bytes = memories.Bytes
--: PixelBuffer = { pixels = memories.UInt32s, width = Number, height = Number, stride = Number, memory = memories.Memory }
--: extends(raster.Surface, PixelBuffer)

local ceil, floor, max, min = math.ceil, math.floor, math.max, math.min

local THIN, LEEWAY = 6, 4
-- Alpha threshold, as a fraction of the highest alpha in the surface. LEAST: minimum threshold, of 255.
local PART, LEAST = 1 / 4, 8

-- Extends thin runs along one direction, rows (step 1) or columns.
local function widen(from, to, count, along, length, step)
	--: is(from, Bytes); is(to, Bytes); is(count, Number); is(along, Number); is(length, Number); is(step, Number)
	--: returns()
	for row = 0, count - 1 do
		local first, at = row * along, 0
		while at < length do
			if from:get(first + at * step) == 0 then at = at + 1 continue end
			local begins = at
			while at < length and from:get(first + at * step) ~= 0 do at = at + 1 end
			if at - begins < THIN then
				for i = max(0, begins - LEEWAY), min(length, at + LEEWAY) - 1 do to:set(first + i * step, 1) end
			end
		end
	end
end

-- cell: grid size, in entries of `cells`. nil: more than `most` rectangles.
local function rects_of(cells, w, h, cell, most)
	--: is(cells, Bytes); is(w, Number); is(h, Number); is(cell, Number); is(most, Number)
	--: returns(Optional(List(Rect)))
	local rects, above = {}, {} --: is(rects, List(Rect)); is(above, Map(Number, Rect))
	local across = ceil(w / cell)
	local function is_filled(column, top)
		--: is(column, Number); is(top, Number)
		--: returns(Boolean)
		for y = top, min(h, top + cell) - 1 do
			for x = column * cell, min(w, (column + 1) * cell) - 1 do if cells:get(y * w + x) ~= 0 then return true end end
		end
		return false
	end
	for top = 0, h - 1, cell do
		local here, column = {}, 0 --: is(here, Map(Number, Rect))
		while column < across do
			if not is_filled(column, top) then column = column + 1 continue end
			local first = column
			while column < across and is_filled(column, top) do column = column + 1 end
			local left, right, bottom = first * cell, min(w, column * cell), min(h, top + cell)
			-- Merge with the rectangle above if it has the same left and right edge.
			local key = left * 65536 + right
			local rect = above[key]
			if rect then rect.h = bottom - rect.y else
				if #rects == most then return nil end
				local new = { x = left, y = top, w = right - left, h = bottom - top } --: is(new, Rect)
				rect, rects[#rects + 1] = new, new
			end
			here[key] = rect
		end
		above = here
	end
	return rects
end

local function filled(surface, scale, most)
	--: is(surface, PixelBuffer); is(scale, Number); is(most, Number)
	--: returns(Optional(List(Rect)))
	local px, stride = surface.pixels, surface.stride
	local strongest = 0
	for y = 0, surface.height - 1 do
		for x = 0, surface.width - 1 do strongest = max(strongest, px:get(y * stride + x)) end
		if strongest >= 255 * 2 ^ 24 then break end
	end
	if strongest < LEAST * 2 ^ 24 then return nil end
	local limit = max(LEAST, floor(floor(strongest / 2 ^ 24) * PART)) * 2 ^ 24
	local w, h = max(1, floor(surface.width / scale + 0.5)), max(1, floor(surface.height / scale + 0.5))
	local seen, cells = surface.memory.Bytes(w * h), surface.memory.Bytes(w * h)
	local is_all = true
	for y = 0, h - 1 do
		local top, bottom = floor(y * scale), min(surface.height, ceil((y + 1) * scale)) - 1
		for x = 0, w - 1 do
			local is_there = false
			for down = top, bottom do
				for across = floor(x * scale), min(surface.width, ceil((x + 1) * scale)) - 1 do if px:get(down * stride + across) >= limit then is_there = true end end
			end
			if is_there then
				seen:set(y * w + x, 1)
				cells:set(y * w + x, 1)
			else is_all = false end
		end
	end
	if is_all then return nil end
	widen(seen, cells, h, w, w, 1)
	widen(seen, cells, w, 1, h, w)
	local cell = 1
	while true do
		local rects = rects_of(cells, w, h, cell, most)
		if rects then return rects end
		cell = cell * 2
	end
end

return filled
