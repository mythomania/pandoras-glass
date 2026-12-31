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

local TILE = 512
M.TILE_SIDE_PX = TILE
M.MAX_DISPLAYED_FILE_BYTES = 500000
M.MAX_ENLARGED_PIXELS = 2 ^ 26

local ceil, floor, max, min = math.ceil, math.floor, math.max, math.min

--: MipmapTile = { mipmap_level = Number, column = Number, row = Number, frame_number = Number }
--: Box = { x = Number, y = Number, w = Number, h = Number }
--: ImageRectangle = { x = Number, y = Number, width = Number, height = Number }
--: TilePlacement = { x = Number, y = Number, w = Number, h = Number, tile_width_px = Number, tile_height_px = Number }

function M.get_side_length_at_level(length, step)
	--: is(length, Number); is(step, Number)
	--: returns(Number)
	return ceil(length / 2 ^ step)
end

function M.get_coarsest_level(width, height)
	--: is(width, Number)
	--: is(height, Number)
	--: returns(Number)
	local step = 0
	while M.get_side_length_at_level(max(width, height), step) > TILE do step = step + 1 end
	return step
end

function M.find_sufficient_level(last, scale, share, finest)
	--: is(last, Number)
	--: is(scale, Number)
	--: is(share, Number)
	--: is(finest, Optional(Number))
	--: returns(Number)
	local step = finest or 0
	-- What is as good as enough is: sides are whole numbers of places.
	while step < last and 0.5 ^ (step + 1) >= scale * share * 0.995 do step = step + 1 end
	return step
end

function M.get_tile_placement(width, height, tile)
	--: is(width, Number)
	--: is(height, Number)
	--: is(tile, MipmapTile)
	--: returns(TilePlacement)
	local by, left, top = 2 ^ tile.mipmap_level, tile.column * TILE, tile.row * TILE
	local across, down = min(TILE, M.get_side_length_at_level(width, tile.mipmap_level) - left), min(TILE, M.get_side_length_at_level(height, tile.mipmap_level) - top)
	return { x = left * by, y = top * by, w = across * by, h = down * by, tile_width_px = across, tile_height_px = down }
end

function M.list_visible_tiles(width, height, step, visible_box, number)
	--: is(width, Number)
	--: is(height, Number)
	--: is(step, Number)
	--: is(visible_box, Box)
	--: is(number, Number)
	--: returns(List(MipmapTile))
	local side, all = TILE * 2 ^ step, {}
	--: is(all, List({ tile = MipmapTile, far = Number }))
	local x0, y0, x1, y1 = max(0, visible_box.x), max(0, visible_box.y), min(width, visible_box.x + visible_box.w), min(height, visible_box.y + visible_box.h)
	if x1 <= x0 or y1 <= y0 then return {} end
	local middle_x, middle_y = (x0 + x1) / 2 / side - 0.5, (y0 + y1) / 2 / side - 0.5
	for row = floor(y0 / side), ceil(y1 / side) - 1 do
		for column = floor(x0 / side), ceil(x1 / side) - 1 do
			all[#all + 1] = { tile = { mipmap_level = step, column = column, row = row, frame_number = number }, far = (column - middle_x) ^ 2 + (row - middle_y) ^ 2 + (row * 4096 + column) * 1e-9 }
		end
	end
	table.sort(all, function(a, b) return a.far < b.far end)
	local tiles = {}
	--: is(tiles, List(MipmapTile))
	for i, one in ipairs(all) do tiles[i] = one.tile end
	return tiles
end

function M.get_enlargement_factor(finest, shows, part, width, height)
	--: is(finest, Number); is(shows, Number); is(part, ImageRectangle); is(width, Number); is(height, Number)
	--: returns(Number)
	if finest >= 0 then return 1 end
	return max(1, min(shows, 2 ^ -finest, (M.MAX_ENLARGED_PIXELS / (part.width * part.height)) ^ 0.5, 2 ^ 20 / max(width, height)))
end

function M.enlarge_rectangle(part, by, width, height)
	--: is(part, ImageRectangle); is(by, Number); is(width, Number); is(height, Number)
	--: returns(ImageRectangle)
	local function whole(v) return floor(v * by + 0.5) end
	local x, y = min(whole(part.x), width - 1), min(whole(part.y), height - 1)
	return { x = x, y = y, width = max(1, min(whole(part.x + part.width), width) - x), height = max(1, min(whole(part.y + part.height), height) - y) }
end

function M.get_tile_key(tile)
	--: is(tile, MipmapTile)
	--: returns(String)
	return ("%d %d %d %d"):format(tile.frame_number, tile.mipmap_level, tile.column, tile.row)
end

return M
