-- Which tiles of which step of a picture are needed, for windows, pages and the graphics card alike. docs/media.md, "Pictures in steps", has the reasons.
--
--   Step s is the picture made smaller by 2^s, so 0 is the original; the last is the first that fits into one tile. A pixel of it covers 2^s pixels of the original in
--   each direction, also the last one in a row or column, which then goes beyond the edge.
--   A picture without pixels, such as a drawing, also has steps below 0, each twice as large as the one after it. The first one is its `finest`: 0 with pixels, and -9 at least, so that a tile is always
--   made of whole pixels of the original.
--   Tile: step; column, row: from 0 at the upper left; number: which picture, of several
--
--   steps.SMALL: a file with no more bytes is shown itself, if a browser can: opening a photograph or a screenshot in a window of 1200x800 and zooming in once takes about
--     that much in tiles
--
--   steps.last(width, height) -> the last step
--   steps.size(length, step) -> how many pixels a side of the original has in that step
--   steps.enough(last, scale, share, finest) -> the coarsest step that is enough. scale: how many places on the screen a pixel of the original gets. share: how many pixels a
--     step needs for each of these: 1: it's never enlarged. finest: 0 if it's left out
--   steps.place(width, height, tile) -> a Place: its upper left corner and its size in the original, which can go beyond the edge, and its size in its own pixels
--   steps.in_sight(width, height, step, seen, number) -> the tiles that have a part of `seen`, a Box in the original; those in the middle first
--   steps.enlargement(finest, shows, part, width, height) -> how many times as large a copy of this part is: 1 if the picture has pixels, otherwise as large as it's shown (shows: as scale), but not
--     smaller than it is, and with at most MOST_ENLARGED pixels
--   steps.enlarged(part, by, width, height) -> the part in the pixels of the picture so many times as large, which has this width and height
--   steps.name(tile) -> a text that no other tile of the picture has
local M = {}

local TILE_SIDE = 512
M.TILE_SIDE_PX = TILE_SIDE
M.MAX_DISPLAYED_FILE_BYTES = 500000
M.MAX_ENLARGED_PIXELS = 2 ^ 26

local ceil, floor, max, min = math.ceil, math.floor, math.max, math.min

--: MipmapTile = { mipmap_level = Number, column = Number, row = Number, frame_number = Number }
--: Box = { x = Number, y = Number, w = Number, h = Number }
--: ImageRectangle = { x = Number, y = Number, width = Number, height = Number }
--: TilePlacement = { x = Number, y = Number, w = Number, h = Number, tile_width_px = Number, tile_height_px = Number }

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

function M.find_sufficient_level(coarsest_level, scale, min_pixels_per_screen_pixel, finest_level)
	--: is(coarsest_level, Number)
	--: is(scale, Number)
	--: is(min_pixels_per_screen_pixel, Number)
	--: is(finest_level, Optional(Number))
	--: returns(Number)
	local mipmap_level = finest_level or 0
	-- What is as good as enough is: sides are whole numbers of places.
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
	return { x = left * scale, y = top * scale, w = tile_width * scale, h = tile_height * scale, tile_width_px = tile_width, tile_height_px = tile_height }
end

function M.list_visible_tiles(width, height, mipmap_level, visible_box, frame_number)
	--: is(width, Number)
	--: is(height, Number)
	--: is(mipmap_level, Number)
	--: is(visible_box, Box)
	--: is(frame_number, Number)
	--: returns(List(MipmapTile))
	local source_side, tiles_with_distance = TILE_SIDE * 2 ^ mipmap_level, {}
	--: is(tiles_with_distance, List({ tile = MipmapTile, far = Number }))
	local left, top, right, bottom = max(0, visible_box.x), max(0, visible_box.y), min(width, visible_box.x + visible_box.w), min(height, visible_box.y + visible_box.h)
	if right <= left or bottom <= top then return {} end
	local middle_column, middle_row = (left + right) / 2 / source_side - 0.5, (top + bottom) / 2 / source_side - 0.5
	for row = floor(top / source_side), ceil(bottom / source_side) - 1 do
		for column = floor(left / source_side), ceil(right / source_side) - 1 do
			tiles_with_distance[#tiles_with_distance + 1] = { tile = { mipmap_level = mipmap_level, column = column, row = row, frame_number = frame_number }, far = (column - middle_column) ^ 2 + (row - middle_row) ^ 2 + (row * 4096 + column) * 1e-9 }
		end
	end
	table.sort(tiles_with_distance, function(a, b) return a.far < b.far end)
	local tiles = {}
	--: is(tiles, List(MipmapTile))
	for i, tile_with_distance in ipairs(tiles_with_distance) do tiles[i] = tile_with_distance.tile end
	return tiles
end

function M.get_enlargement_factor(finest_level, scale, rectangle, width, height)
	--: is(finest_level, Number); is(scale, Number); is(rectangle, ImageRectangle); is(width, Number); is(height, Number)
	--: returns(Number)
	if finest_level >= 0 then return 1 end
	return max(1, min(scale, 2 ^ -finest_level, (M.MAX_ENLARGED_PIXELS / (rectangle.width * rectangle.height)) ^ 0.5, 2 ^ 20 / max(width, height)))
end

function M.enlarge_rectangle(rectangle, enlargement_factor, width, height)
	--: is(rectangle, ImageRectangle); is(enlargement_factor, Number); is(width, Number); is(height, Number)
	--: returns(ImageRectangle)
	local function enlarge_and_round(value) return floor(value * enlargement_factor + 0.5) end
	local x, y = min(enlarge_and_round(rectangle.x), width - 1), min(enlarge_and_round(rectangle.y), height - 1)
	return { x = x, y = y, width = max(1, min(enlarge_and_round(rectangle.x + rectangle.width), width) - x), height = max(1, min(enlarge_and_round(rectangle.y + rectangle.height), height) - y) }
end

function M.get_tile_key(tile)
	--: is(tile, MipmapTile)
	--: returns(String)
	return ("%d %d %d %d"):format(tile.frame_number, tile.mipmap_level, tile.column, tile.row)
end

return M
