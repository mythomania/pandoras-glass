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
--: Drawn = { px = memories.UInt32s, w = Number, h = Number, stride = Number, new = memories.Memory }
--: extends(raster.Surface, Drawn)

local ceil, floor, max, min = math.ceil, math.floor, math.max, math.min

local THIN, LEEWAY = 6, 4
-- Alpha threshold, as a fraction of the highest alpha in the surface. LEAST: minimum threshold, of 255.
local PART, LEAST = 1 / 4, 8

-- Extends thin runs along one direction, rows (step 1) or columns.
local function widen(from, to, count, along, length, step)
	--: is(from, Bytes); is(to, Bytes); is(count, Number); is(along, Number); is(length, Number); is(step, Number)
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
--: is_function(widen, { Bytes, Bytes, Number, Number, Number, Number }, {})

-- cell: grid size, in entries of `cells`. nil: more than `most` rectangles.
local function rects_of(cells, w, h, cell, most)
	--: is(cells, Bytes); is(w, Number); is(h, Number); is(cell, Number); is(most, Number)
	local out, above = {}, {} --: is(out, List(Rect)); is(above, Map(Number, Rect))
	local across = ceil(w / cell)
	local function is_filled(column, top)
		--: is(column, Number); is(top, Number)
		for y = top, min(h, top + cell) - 1 do
			for x = column * cell, min(w, (column + 1) * cell) - 1 do if cells:get(y * w + x) ~= 0 then return true end end
		end
		return false
	end
	--: is_function(is_filled, { Number, Number }, { Boolean })
	for top = 0, h - 1, cell do
		local here, column = {}, 0 --: is(here, Map(Number, Rect))
		while column < across do
			if not is_filled(column, top) then column = column + 1 continue end
			local first = column
			while column < across and is_filled(column, top) do column = column + 1 end
			local left, right, bottom = first * cell, min(w, column * cell), min(h, top + cell)
			-- Merge with the rectangle above if it has the same left and right edge.
			local key = left * 65536 + right
			local one = above[key]
			if one then one.h = bottom - one.y else
				if #out == most then return nil end
				local new = { x = left, y = top, w = right - left, h = bottom - top } --: is(new, Rect)
				one, out[#out + 1] = new, new
			end
			here[key] = one
		end
		above = here
	end
	return out
end
--: is_function(rects_of, { Bytes, Number, Number, Number, Number }, { Optional(List(Rect)) })

local function filled(surface, scale, most)
	--: is(surface, Drawn); is(scale, Number); is(most, Number)
	local px, stride = surface.px, surface.stride
	local strongest = 0
	for y = 0, surface.h - 1 do
		for x = 0, surface.w - 1 do strongest = max(strongest, px:get(y * stride + x)) end
		if strongest >= 255 * 2 ^ 24 then break end
	end
	if strongest < LEAST * 2 ^ 24 then return nil end
	local limit = max(LEAST, floor(floor(strongest / 2 ^ 24) * PART)) * 2 ^ 24
	local w, h = max(1, floor(surface.w / scale + 0.5)), max(1, floor(surface.h / scale + 0.5))
	local seen, cells = surface.new.Bytes(w * h), surface.new.Bytes(w * h)
	local is_all = true
	for y = 0, h - 1 do
		local top, bottom = floor(y * scale), min(surface.h, ceil((y + 1) * scale)) - 1
		for x = 0, w - 1 do
			local is_there = false
			for down = top, bottom do
				for across = floor(x * scale), min(surface.w, ceil((x + 1) * scale)) - 1 do if px:get(down * stride + across) >= limit then is_there = true end end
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
--: is_function(filled, { Drawn, Number, Number }, { Optional(List(Rect)) })

return filled
