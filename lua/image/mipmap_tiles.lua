-- Calculates which tiles of which mipmap level of an image are needed. Used by windows, pages and the GPU renderer alike. docs/media.md,
-- "Pictures in steps", explains the design.
--
-- Mipmap level n is the image reduced by 2^n, so 0 is the original. A pixel of it covers 2^n pixels of the original in each direction. This
-- includes the last one in a row or column, which can therefore extend beyond the edge. The coarsest level is the first one that fits into
-- one tile. An image without pixels, such as an SVG, also has negative levels, each twice as large as the next one. Its finest level is -9
-- at least, so that a tile always covers whole pixels of the original.
local image_orientation = require("image.orientation")

local M = {}

local TILE_SIDE = 512
M.TILE_SIDE_PX = TILE_SIDE
-- Files up to this size are sent to a browser as they are, if it supports the format. Opening a photo in a window of 1200 x 800 and zooming
-- in once takes about as much in tiles.
M.MAX_DISPLAYED_FILE_BYTES = 500000
M.MAX_ENLARGED_PIXELS = 2 ^ 26

local ceil, floor, max, min = math.ceil, math.floor, math.max, math.min

-- column, row: From 0 at the top left.
--: MipmapTile = { mipmap_level = Number, column = Number, row = Number, frame_number = Number }
-- x, y, width, height: The area that the tile covers in the original, which can extend beyond the edge. tile_width_px, tile_height_px: The
-- size of the tile.
--: extends(TilePlacement, image_orientation.ImageRectangle)
--: TilePlacement = { x = Number, y = Number, width = Number, height = Number, tile_width_px = Number, tile_height_px = Number }

-- get_side_length_at_level(length, mipmap_level): Returns the length of a side of the original in this level.
function M.get_side_length_at_level(length, mipmap_level)
	--: is(length, Number); is(mipmap_level, Number)
	--: returns(Number)
	return ceil(length / 2 ^ mipmap_level)
end

function M.get_coarsest_level(width, height)
	--: is(width, Number)
	--: is(height, Number)
	--: returns(Number)
	local mipmap_level = 0
	while M.get_side_length_at_level(max(width, height), mipmap_level) > TILE_SIDE do mipmap_level = mipmap_level + 1 end
	return mipmap_level
end

-- find_sufficient_level(coarsest_level, scale, min_pixels_per_screen_pixel, finest_level): Returns the coarsest level that is sharp enough.
--   scale: Screen pixels per pixel of the original.
--   min_pixels_per_screen_pixel: How many pixels the level needs per screen pixel. With 1, it's never enlarged.
function M.find_sufficient_level(coarsest_level, scale, min_pixels_per_screen_pixel, finest_level)
	--: is(coarsest_level, Number)
	--: is(scale, Number)
	--: is(min_pixels_per_screen_pixel, Number)
	--: is(finest_level, Number)
	--: returns(Number)
	local mipmap_level = finest_level
	-- Tolerate a small difference, because displayed sizes are rounded to whole screen pixels.
	while mipmap_level < coarsest_level and 0.5 ^ (mipmap_level + 1) >= scale * min_pixels_per_screen_pixel * 0.995 do mipmap_level = mipmap_level + 1 end
	return mipmap_level
end

function M.get_tile_placement(width, height, tile)
	--: is(width, Number)
	--: is(height, Number)
	--: is(tile, MipmapTile)
	--: returns(TilePlacement)
	local scale, left, top = 2 ^ tile.mipmap_level, tile.column * TILE_SIDE, tile.row * TILE_SIDE
	local tile_width, tile_height = min(TILE_SIDE, M.get_side_length_at_level(width, tile.mipmap_level) - left), min(TILE_SIDE, M.get_side_length_at_level(height, tile.mipmap_level) - top)
	return { x = left * scale, y = top * scale, width = tile_width * scale, height = tile_height * scale, tile_width_px = tile_width, tile_height_px = tile_height }
end

-- list_visible_tiles(width, height, mipmap_level, visible_box, frame_number): Returns the tiles that overlap the visible box, which is in
-- pixels of the original. Those closest to its center come first.
function M.list_visible_tiles(width, height, mipmap_level, visible_box, frame_number)
	--: is(width, Number)
	--: is(height, Number)
	--: is(mipmap_level, Number)
	--: is(visible_box, image_orientation.ImageRectangle)
	--: is(frame_number, Number)
	--: returns(List(MipmapTile))
	local source_side, tiles_with_distance = TILE_SIDE * 2 ^ mipmap_level, {}
	--: is(tiles_with_distance, List({ tile = MipmapTile, squared_distance = Number }))
	local left, top, right, bottom = max(0, visible_box.x), max(0, visible_box.y), min(width, visible_box.x + visible_box.width), min(height, visible_box.y + visible_box.height)
	if right <= left or bottom <= top then return {} end
	local middle_column, middle_row = (left + right) / 2 / source_side - 0.5, (top + bottom) / 2 / source_side - 0.5
	for row = floor(top / source_side), ceil(bottom / source_side) - 1 do
		for column = floor(left / source_side), ceil(right / source_side) - 1 do
			tiles_with_distance[#tiles_with_distance + 1] = { tile = { mipmap_level = mipmap_level, column = column, row = row, frame_number = frame_number }, squared_distance = (column - middle_column) ^ 2 + (row - middle_row) ^ 2 + (row * 4096 + column) * 1e-9 }
		end
	end
	table.sort(tiles_with_distance, function(a, b) return a.squared_distance < b.squared_distance end)
	local tiles = {}
	--: is(tiles, List(MipmapTile))
	for i, tile_with_distance in ipairs(tiles_with_distance) do tiles[i] = tile_with_distance.tile end
	return tiles
end

-- get_enlargement_factor(finest_level, scale, rectangle, width, height): Returns by how much a copy of this part of an image is enlarged.
-- Returns 1 if the image has pixels. Otherwise returns the displayed scale, but at least 1, and at most what gives MAX_ENLARGED_PIXELS.
function M.get_enlargement_factor(finest_level, scale, rectangle, width, height)
	--: is(finest_level, Number); is(scale, Number); is(rectangle, image_orientation.ImageRectangle); is(width, Number); is(height, Number)
	--: returns(Number)
	if finest_level >= 0 then return 1 end
	return max(1, min(scale, 2 ^ -finest_level, (M.MAX_ENLARGED_PIXELS / (rectangle.width * rectangle.height)) ^ 0.5, 2 ^ 20 / max(width, height)))
end

-- enlarge_rectangle(rectangle, enlargement_factor, width, height): Returns the rectangle in the enlarged image, whose size is width x
-- height.
function M.enlarge_rectangle(rectangle, enlargement_factor, width, height)
	--: is(rectangle, image_orientation.ImageRectangle); is(enlargement_factor, Number); is(width, Number); is(height, Number)
	--: returns(image_orientation.ImageRectangle)
	local function enlarge_and_round(value) return floor(value * enlargement_factor + 0.5) end
	local x, y = min(enlarge_and_round(rectangle.x), width - 1), min(enlarge_and_round(rectangle.y), height - 1)
	return { x = x, y = y, width = max(1, min(enlarge_and_round(rectangle.x + rectangle.width), width) - x), height = max(1, min(enlarge_and_round(rectangle.y + rectangle.height), height) - y) }
end

-- get_tile_key(tile): Returns a string that is unique among the tiles of an image.
function M.get_tile_key(tile)
	--: is(tile, MipmapTile)
	--: returns(String)
	return ("%d %d %d %d"):format(tile.frame_number, tile.mipmap_level, tile.column, tile.row)
end

return M
