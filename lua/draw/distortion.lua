-- How a distorted group is drawn: where each point of it is in the content, and at which sizes the content has to be drawn for that. For draw.list; the painters do the rest.
--
--   bend(at, content, x0, y0, x1, y1, is_coarse) -> Bend, or nil if nothing is visible
--     at(x, y) -> u, v: the point of the content that is shown at x, y. Continuous, except for reflections and folds
--     content: x0, y0, x1, y1, the bounds of the content; x0 to y1: what is drawn, in whole pixels. is_coarse: half as sharp
--
-- `at` is only evaluated at the corners of cells of CELL pixels, and interpolated linearly between them. The content is drawn once per level, each twice as large as the one before. Each cell uses the one that fits how
-- much it magnifies, so that text is sharp where it's large and doesn't alias where it's small.
--
-- All in device pixels.
local abs, ceil, floor, huge, log, max, min = math.abs, math.ceil, math.floor, math.huge, math.log, math.max, math.min

-- by: how many times larger than the content it's drawn. x, y: which of its own pixels is the first; w, h: how many it has. left to bottom: where the cells that use it are
--: DistortionLevel = { scale = Number, x = Number, y = Number, width = Number, height = Number, left = Number, top = Number, right = Number, bottom = Number }
-- x, y: the top left of the first cell. across, down: how many cells there are. us, vs: the points of the content at their corners, row by row, across + 1 each. which: the index of the level of each cell; 0: it shows nothing
--: Distortion = { x = Number, y = Number, cell_size = Number, column_count = Number, row_count = Number, corner_us = List(Number), corner_vs = List(Number), level_index_by_cell = List(Number), levels = List(DistortionLevel) }
--: Box = { x0 = Number, y0 = Number, x1 = Number, y1 = Number }

local CELL_SIZE = 4
-- The levels are 2 to the power of these.
local MIN_LEVEL_EXPONENT, MAX_LEVEL_EXPONENT = -3, 4
-- A level is used up to so much more than its own size (as a power of 2), before the next one is.
local MAX_ENLARGING_EXPONENT = 0.25
-- The pixels of one level at most, for each one that is drawn. Where a narrow ring is magnified a lot, the box around what it shows is still large, and it uses the next lower level.
local MAX_LEVEL_PIXELS_PER_DRAWN_PIXEL = 2
-- For interpolating between pixels, and so that the edges of the content are smooth.
local MARGIN = 2

return function(at, content, x0, y0, x1, y1, is_coarse)
	--: is(at, Function({ Number, Number }, { Number, Number })); is(content, Box); is(x0, Number); is(y0, Number); is(x1, Number); is(y1, Number); is(is_coarse, Boolean)
	-- From the same grid for each part of it that is drawn.
	x0, y0 = floor(x0 / CELL_SIZE) * CELL_SIZE, floor(y0 / CELL_SIZE) * CELL_SIZE
	local across, down = ceil((x1 - x0) / CELL_SIZE), ceil((y1 - y0) / CELL_SIZE)
	if across <= 0 or down <= 0 then return nil end
	local us, vs, which, points_per_row = {}, {}, {}, across + 1
	--: is(us, List(Number)); is(vs, List(Number)); is(which, List(Number))
	for j = 0, down do
		for i = 0, across do us[#us + 1], vs[#vs + 1] = at(x0 + i * CELL_SIZE, y0 + j * CELL_SIZE) end
	end

	-- For each level: the box around what its cells show, u and v, and the box around those cells.
	local boxes = {} --: is(boxes, Map(Number, List(Number)))
	local function add(k, a, b, c, d, e, f, g, h)
		--: is(k, Number); is(a, Number); is(b, Number); is(c, Number); is(d, Number); is(e, Number); is(f, Number); is(g, Number); is(h, Number)
		--: returns()
		local box = boxes[k]
		if not box then
			boxes[k] = { a, b, c, d, e, f, g, h }
			return
		end
		box[1], box[2], box[3], box[4] = min(box[1] or a, a), min(box[2] or b, b), max(box[3] or c, c), max(box[4] or d, d)
		box[5], box[6], box[7], box[8] = min(box[5] or e, e), min(box[6] or f, f), max(box[7] or g, g), max(box[8] or h, h)
	end
	for j = 0, down - 1 do
		for i = 0, across - 1 do
			local p = j * points_per_row + i + 1
			local u0, u1, u2, u3 = us[p] or 0, us[p + 1] or 0, us[p + points_per_row] or 0, us[p + points_per_row + 1] or 0
			local v0, v1, v2, v3 = vs[p] or 0, vs[p + 1] or 0, vs[p + points_per_row] or 0, vs[p + points_per_row + 1] or 0
			local a, b, c, d = min(u0, u1, u2, u3), min(v0, v1, v2, v3), max(u0, u1, u2, u3), max(v0, v1, v2, v3)
			local k = -huge
			if a < content.x1 and b < content.y1 and c > content.x0 and d > content.y0 then
				-- The area that the cell shows, from its diagonals.
				local area = abs((u3 - u0) * (v2 - v1) - (u2 - u1) * (v3 - v0)) / 2
				k = max(MIN_LEVEL_EXPONENT, min(MAX_LEVEL_EXPONENT, ceil(log(CELL_SIZE * CELL_SIZE / max(area, 1e-6)) / log(2) / 2 - MAX_ENLARGING_EXPONENT)))
				if is_coarse then k = max(MIN_LEVEL_EXPONENT, k - 1) end
				add(k, max(a, content.x0), max(b, content.y0), min(c, content.x1), min(d, content.y1), i, j, i + 1, j + 1)
			end
			which[#which + 1] = k
		end
	end

	local most, lower = MAX_LEVEL_PIXELS_PER_DRAWN_PIXEL * across * down * CELL_SIZE * CELL_SIZE, {} --: is(lower, Map(Number, Number))
	for k = MAX_LEVEL_EXPONENT, MIN_LEVEL_EXPONENT + 1, -1 do
		local box = boxes[k]
		if box and ((box[3] or 0) - (box[1] or 0)) * ((box[4] or 0) - (box[2] or 0)) * 4 ^ k > most then
			boxes[k], lower[k] = nil, k - 1
			add(k - 1, box[1] or 0, box[2] or 0, box[3] or 0, box[4] or 0, box[5] or 0, box[6] or 0, box[7] or 0, box[8] or 0)
		end
	end
	local levels, numbers = {}, {} --: is(levels, List(DistortionLevel)); is(numbers, Map(Number, Number))
	for k = MIN_LEVEL_EXPONENT, MAX_LEVEL_EXPONENT do
		local box, by = boxes[k], 2 ^ k
		if box then
			local x, y = floor((box[1] or 0) * by) - MARGIN, floor((box[2] or 0) * by) - MARGIN
			levels[#levels + 1] = { scale = by, x = x, y = y, width = ceil((box[3] or 0) * by) + MARGIN - x, height = ceil((box[4] or 0) * by) + MARGIN - y,
				left = x0 + (box[5] or 0) * CELL_SIZE, top = y0 + (box[6] or 0) * CELL_SIZE, right = x0 + (box[7] or 0) * CELL_SIZE, bottom = y0 + (box[8] or 0) * CELL_SIZE }
			numbers[k] = #levels
		end
	end
	if #levels == 0 then return nil end
	for index, k in ipairs(which) do
		local now = k --: is(now, Optional(Number))
		while now and lower[now] do now = lower[now] end
		which[index] = now and numbers[now] or 0
	end
	local bend = { x = x0, y = y0, cell_size = CELL_SIZE, column_count = across, row_count = down, corner_us = us, corner_vs = vs, level_index_by_cell = which, levels = levels }
	--: is(bend, Distortion)
	return bend
end
