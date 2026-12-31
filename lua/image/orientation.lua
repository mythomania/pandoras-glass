-- Where things are in a picture as it's stored and as it's seen, which can be turned.
--
--   spread(way, w, h) -> where the pixels of a picture of w x h go when it's turned: first, right, down: pixel x, y goes to
--     first + x * right + y * down. way: 1 to 8, as EXIF counts how it's stored
--   as_stored(way, w, h, part) -> where a part as it's seen is in the picture as it's stored, which has w x h
--   as_seen(way, w, h, part) -> the other way round. w, h: as it's stored
--   grid(way, w, h, step_x, step_y) -> x, y: where blocks of this size, counted from the stored picture's first pixel, begin in the picture as it's seen: each a Step
--     Step: every: how far apart they are; first: where the first one begins, less than `every`

-- For each way: whether x becomes y, and whether x and y begin at the other end.
local WAYS = { { false, false, false }, { false, true, false }, { false, true, true }, { false, false, true },
	{ true, false, false }, { true, false, true }, { true, true, true }, { true, true, false } }

local function spread(way, w, h)
	--: is(way, Number)
	--: is(w, Number)
	--: is(h, Number)
	--: returns(Number, Number, Number)
	local one = WAYS[way] or { false, false, false }
	local swaps, from_right, from_bottom = one[1], one[2], one[3]
	local right, down = swaps and h or 1, swaps and 1 or w
	local first = (from_right and (w - 1) * right or 0) + (from_bottom and (h - 1) * down or 0)
	return first, from_right and -right or right, from_bottom and -down or down
end

--: Area = { x = Number, y = Number, width = Number, height = Number }
--: Step = { every = Number, start_offset_px = Number }

local function as_stored(way, w, h, part)
	--: is(way, Number); is(w, Number); is(h, Number); is(part, Area)
	--: returns(Area)
	local _, right, down = spread(way, w, h)
	local x, y, width, height = part.x, part.y, part.width, part.height
	if way > 4 then x, y, width, height = y, x, height, width end
	return { x = right > 0 and x or w - x - width, y = down > 0 and y or h - y - height, width = width, height = height }
end

local function as_seen(way, w, h, part)
	--: is(way, Number); is(w, Number); is(h, Number); is(part, Area)
	--: returns(Area)
	local _, right, down = spread(way, w, h)
	local x, y = right > 0 and part.x or w - part.x - part.width, down > 0 and part.y or h - part.y - part.height
	if way > 4 then return { x = y, y = x, width = part.height, height = part.width } end
	return { x = x, y = y, width = part.width, height = part.height }
end

local function grid(way, w, h, step_x, step_y)
	--: is(way, Number); is(w, Number); is(h, Number); is(step_x, Number); is(step_y, Number)
	--: returns(Step, Step)
	local _, right, down = spread(way, w, h)
	local x, y = { every = step_x, start_offset_px = right > 0 and 0 or w % step_x }, { every = step_y, start_offset_px = down > 0 and 0 or h % step_y } --: is(x, Step); is(y, Step)
	if way > 4 then return y, x end
	return x, y
end

return { spread = spread, as_stored = as_stored, as_seen = as_seen, grid = grid }
