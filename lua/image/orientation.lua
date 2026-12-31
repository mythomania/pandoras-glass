-- Where things are in a picture as it's stored and as it's seen, which can be turned.
--
--   spread(way, w, h) -> where the pixels of a picture of w x h go when it's turned: first, right, down: pixel x, y goes to
--     first + x * right + y * down. way: 1 to 8, as EXIF counts how it's stored
--   as_stored(way, w, h, part) -> where a part as it's seen is in the picture as it's stored, which has w x h
--   as_seen(way, w, h, part) -> the other way round. w, h: as it's stored
--   grid(way, w, h, step_x, step_y) -> x, y: where blocks of this size, counted from the stored picture's first pixel, begin in the picture as it's seen: each a Step
--     Step: every: how far apart they are; first: where the first one begins, less than `every`

-- For each way: whether x becomes y, and whether x and y begin at the other end.
local TRANSFORMS = { { false, false, false }, { false, true, false }, { false, true, true }, { false, false, true },
	{ true, false, false }, { true, false, true }, { true, true, true }, { true, true, false } }

local function get_pixel_steps(orientation, w, h)
	--: is(orientation, Number)
	--: is(w, Number)
	--: is(h, Number)
	--: returns(Number, Number, Number)
	local transform = TRANSFORMS[orientation] or { false, false, false }
	local swaps_axes, from_right, from_bottom = transform[1], transform[2], transform[3]
	local column_step, row_step = swaps_axes and h or 1, swaps_axes and 1 or w
	local first_offset = (from_right and (w - 1) * column_step or 0) + (from_bottom and (h - 1) * row_step or 0)
	return first_offset, from_right and -column_step or column_step, from_bottom and -row_step or row_step
end

--: Area = { x = Number, y = Number, width = Number, height = Number }
--: BlockGridAxis = { block_size_px = Number, start_offset_px = Number }

local function stored_from_displayed_rectangle(orientation, w, h, displayed_rectangle)
	--: is(orientation, Number); is(w, Number); is(h, Number); is(displayed_rectangle, Area)
	--: returns(Area)
	local _, column_step, row_step = get_pixel_steps(orientation, w, h)
	local x, y, width, height = displayed_rectangle.x, displayed_rectangle.y, displayed_rectangle.width, displayed_rectangle.height
	if orientation > 4 then x, y, width, height = y, x, height, width end
	return { x = column_step > 0 and x or w - x - width, y = row_step > 0 and y or h - y - height, width = width, height = height }
end

local function displayed_from_stored_rectangle(orientation, w, h, stored_rectangle)
	--: is(orientation, Number); is(w, Number); is(h, Number); is(stored_rectangle, Area)
	--: returns(Area)
	local _, column_step, row_step = get_pixel_steps(orientation, w, h)
	local x, y = column_step > 0 and stored_rectangle.x or w - stored_rectangle.x - stored_rectangle.width, row_step > 0 and stored_rectangle.y or h - stored_rectangle.y - stored_rectangle.height
	if orientation > 4 then return { x = y, y = x, width = stored_rectangle.height, height = stored_rectangle.width } end
	return { x = x, y = y, width = stored_rectangle.width, height = stored_rectangle.height }
end

local function get_displayed_block_grid(orientation, w, h, block_width, block_height)
	--: is(orientation, Number); is(w, Number); is(h, Number); is(block_width, Number); is(block_height, Number)
	--: returns(BlockGridAxis, BlockGridAxis)
	local _, column_step, row_step = get_pixel_steps(orientation, w, h)
	local horizontal_axis, vertical_axis = { block_size_px = block_width, start_offset_px = column_step > 0 and 0 or w % block_width }, { block_size_px = block_height, start_offset_px = row_step > 0 and 0 or h % block_height } --: is(horizontal_axis, BlockGridAxis); is(vertical_axis, BlockGridAxis)
	if orientation > 4 then return vertical_axis, horizontal_axis end
	return horizontal_axis, vertical_axis
end

return { spread = get_pixel_steps, as_stored = stored_from_displayed_rectangle, as_seen = displayed_from_stored_rectangle, grid = get_displayed_block_grid }
