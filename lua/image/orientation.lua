-- Converts between positions in an image as it's stored and as it's displayed. All orientations are EXIF orientations from 1 to 8.

-- For each orientation: whether x and y are swapped, whether x is mirrored, and whether y is mirrored.
local TRANSFORMS = { { false, false, false }, { false, true, false }, { false, true, true }, { false, false, true },
	{ true, false, false }, { true, false, true }, { true, true, true }, { true, true, false } }

-- get_pixel_steps(orientation, w, h): Returns where the pixels of a stored image of w x h go in the displayed image: first_offset,
-- column_step and row_step. The stored pixel x, y goes to first_offset + x * column_step + y * row_step.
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

-- In pixels. x and y are from 0 at the top left.
--: ImageRectangle = { x = Number, y = Number, width = Number, height = Number }
-- start_offset_px: Where the first whole block starts. Less than block_size_px.
--: BlockGridAxis = { block_size_px = Number, start_offset_px = Number }

-- stored_from_displayed_rectangle(orientation, w, h, displayed_rectangle): Returns the part of the stored image, which has the size w x h,
-- that is displayed in this rectangle.
local function stored_from_displayed_rectangle(orientation, w, h, displayed_rectangle)
	--: is(orientation, Number); is(w, Number); is(h, Number); is(displayed_rectangle, ImageRectangle)
	--: returns(ImageRectangle)
	local _, column_step, row_step = get_pixel_steps(orientation, w, h)
	local x, y, width, height = displayed_rectangle.x, displayed_rectangle.y, displayed_rectangle.width, displayed_rectangle.height
	if orientation > 4 then x, y, width, height = y, x, height, width end
	return { x = column_step > 0 and x or w - x - width, y = row_step > 0 and y or h - y - height, width = width, height = height }
end

-- displayed_from_stored_rectangle(orientation, w, h, stored_rectangle): Returns where this part of the stored image, which has the size w x
-- h, is displayed.
local function displayed_from_stored_rectangle(orientation, w, h, stored_rectangle)
	--: is(orientation, Number); is(w, Number); is(h, Number); is(stored_rectangle, ImageRectangle)
	--: returns(ImageRectangle)
	local _, column_step, row_step = get_pixel_steps(orientation, w, h)
	local x, y = column_step > 0 and stored_rectangle.x or w - stored_rectangle.x - stored_rectangle.width, row_step > 0 and stored_rectangle.y or h - stored_rectangle.y - stored_rectangle.height
	if orientation > 4 then return { x = y, y = x, width = stored_rectangle.height, height = stored_rectangle.width } end
	return { x = x, y = y, width = stored_rectangle.width, height = stored_rectangle.height }
end

-- get_displayed_block_grid(orientation, w, h, block_width, block_height): Returns the horizontal and the vertical axis of the grid that
-- blocks of this size form in the displayed image. In the stored image, which has the size w x h, the blocks start at the top left pixel.
local function get_displayed_block_grid(orientation, w, h, block_width, block_height)
	--: is(orientation, Number); is(w, Number); is(h, Number); is(block_width, Number); is(block_height, Number)
	--: returns(BlockGridAxis, BlockGridAxis)
	local _, column_step, row_step = get_pixel_steps(orientation, w, h)
	local horizontal_axis, vertical_axis = { block_size_px = block_width, start_offset_px = column_step > 0 and 0 or w % block_width }, { block_size_px = block_height, start_offset_px = row_step > 0 and 0 or h % block_height } --: is(horizontal_axis, BlockGridAxis); is(vertical_axis, BlockGridAxis)
	if orientation > 4 then return vertical_axis, horizontal_axis end
	return horizontal_axis, vertical_axis
end

return { get_pixel_steps = get_pixel_steps, stored_from_displayed_rectangle = stored_from_displayed_rectangle, displayed_from_stored_rectangle = displayed_from_stored_rectangle, get_displayed_block_grid = get_displayed_block_grid }
