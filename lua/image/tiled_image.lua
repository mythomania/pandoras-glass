-- Loads the tiles of an image (image.mipmap_tiles) from any source, caches them, and selects what to draw until all of them are loaded.
-- Used by windows, pages and the GPU renderer alike. The type parameter I is the content of a tile: pixels in a window, an address in a
-- page. docs/media.md, "Pictures in steps", explains the design.
local changes = require("object_store.change_tracking")
local image_orientation = require("image.orientation")
local mipmap_tiles = require("image.mipmap_tiles")

local M = {}

local floor, max, min = math.floor, math.max, math.min

-- A loaded coarser level is used if it has at least this part of the required resolution, because another level would have to be fetched
-- completely.
local REUSED_TILE_RESOLUTION_RATIO = 0.8
-- For local images, tiles around the visible box are loaded in advance: this part of its size on each side.
local PREFETCH_MARGIN_RATIO = 0.5

--: local Tile = mipmap_tiles.MipmapTile
--: local ImageRectangle = image_orientation.ImageRectangle
-- last_use: The value of use_count when the tile was used last.
--: CachedTile = { cached_byte_count = Number, last_use = Number, is_requested = Function({}, { Boolean }), evict = Function({}, {}) }
--: TileCache = { max_cached_bytes = Number, cached_bytes = Number, use_count = Number, cached_tiles = List(CachedTile) }
-- fetch_tile(tile, callback): Starts to fetch a tile and returns a function that cancels this. Calls callback(image, error_message) later
-- and once, or never if it was canceled.
-- release_image(image): Called when a tile is removed from the cache.
--: function TileSource(I) return { width = Number, height = Number, frame_count = Number, has_alpha = Boolean, finest_mipmap_level = Number, fetch_tile = Function({ Tile, Function({ Optional(I), Optional(String) }, {}) }, { Function({}, {}) }), release_image = Function({ I }, {}), get_tile_byte_count = Function({ Tile }, { Number }) } end
-- find_tile(tile): Returns the image of a loaded tile, or nil. Returns the same image as long as the tile is loaded. Counts as use.
-- request_tiles(requester, visible_tiles, upcoming_tiles): Replaces the previous request of this requester. The most urgent tiles come
-- first. Upcoming tiles are only fetched if no visible ones are missing. The request ends if there are no visible tiles.
-- changes: Records the key of each tile that is loaded, and "" when there is something new to draw. This excludes upcoming tiles. For later
-- frames of an animation, "" is only recorded when all visible tiles of a frame are loaded.
-- get_last_error_message(): Returns the error of the last fetch, or nil. Tiles that failed aren't fetched again.
-- release(): Discards all tiles and cancels all fetches.
--: function TiledImage(I) return { width = Number, height = Number, coarsest_mipmap_level = Number, finest_mipmap_level = Number, frame_count = Number, has_alpha = Boolean, find_tile = Function({ Tile }, { Optional(I) }), request_tiles = Function({ TileRequester, List(Tile), List(Tile) }, {}), changes = changes.ChangeLog, get_last_error_message = Function({}, { Optional(String) }), release = Function({}, {}) } end
--: function TiledImageOptions(I) return { source = TileSource(I), tile_cache = TileCache, max_concurrent_fetches = Number } end
-- Requesters are distinguished by the identity of this table.
--: TileRequester = {}
--: function TileEntry(I) return { image = I, cached_tile = CachedTile } end
--: RequestedTiles = { requester = TileRequester, visible_tiles = List(Tile), upcoming_tiles = List(Tile) }
--: TileFetch = { tile_key = String, cancel_fetch = Function({}, {}), is_fetch_finished = Boolean }
-- tile: The tile that the image is from. It can be a substitute from another level.
-- tile_placement: The area of that tile.
-- box: The part of the original for which it's drawn, which can be smaller.
--: function VisibleTile(I) return { tile = Tile, image = I, tile_placement = mipmap_tiles.TilePlacement, box = ImageRectangle } end
-- select_tiles(visible_box, scale, frame_number, is_moving, upcoming_frame_count): Returns what to draw, and whether all visible tiles of
-- the frame are loaded. Until they are, returns tiles of the previous frame. Also requests the missing tiles.
--   visible_box: In pixels of the original.
--   scale: Screen pixels per pixel of the original.
--   is_moving: The user is zooming, so nothing is fetched for remote images yet.
--   upcoming_frame_count: How many of the next frames to fetch as well.
--: function TiledImageView(I) return { select_tiles = Function({ ImageRectangle, Number, Number, Boolean, Number }, { List(VisibleTile(I)), Boolean }), release = Function({}, {}) } end
-- get_pixels_per_screen_pixel(): Returns how many pixels a level needs per screen pixel. With 1, it's never enlarged.
-- is_remote: Fetching is expensive, so only visible tiles are fetched.
--: function TiledImageViewOptions(I) return { tiled_image = TiledImage(I), get_pixels_per_screen_pixel = Function({}, { Number }), is_remote = Boolean } end

-- create_tile_cache(max_cached_bytes): Returns a cache that several images can share. Above the limit, it removes the least recently used
-- tiles, except requested ones and the coarsest level of each image.
function M.create_tile_cache(max_cached_bytes)
	--: is(max_cached_bytes, Number)
	--: returns(TileCache)
	local cached_tiles = {} --: is(cached_tiles, List(CachedTile))
	return { max_cached_bytes = max_cached_bytes, cached_bytes = 0, use_count = 0, cached_tiles = cached_tiles }
end

local function remove_from_cache(tile_cache, cached_tile)
	--: is(tile_cache, TileCache)
	--: is(cached_tile, CachedTile)
	--: returns()
	for i = #tile_cache.cached_tiles, 1, -1 do
		if tile_cache.cached_tiles[i] == cached_tile then
			table.remove(tile_cache.cached_tiles, i)
			tile_cache.cached_bytes = tile_cache.cached_bytes - cached_tile.cached_byte_count
		end
	end
end

local function evict_unused_tiles(tile_cache)
	--: is(tile_cache, TileCache)
	--: returns()
	while tile_cache.cached_bytes > tile_cache.max_cached_bytes do
		local least_recently_used = nil
		--: is(least_recently_used, Optional(CachedTile))
		for _, cached_tile in ipairs(tile_cache.cached_tiles) do
			if (not least_recently_used or cached_tile.last_use < least_recently_used.last_use) and not cached_tile.is_requested() then least_recently_used = cached_tile end
		end
		if not least_recently_used then return end
		remove_from_cache(tile_cache, least_recently_used)
		least_recently_used.evict()
	end
end

function M.create_tiled_image(options)
	--: is(options, TiledImageOptions(I))
	--: returns(TiledImage(I))
	local source, tile_cache, image_changes = options.source, options.tile_cache, changes.create_change_log()
	local coarsest_level = mipmap_tiles.get_coarsest_level(source.width, source.height)
	local entries, has_failed, requests, fetches, last_error_message = {}, {}, {}, {}, nil
	--: is(entries, Map(String, TileEntry(I)))
	--: is(has_failed, Map(String, Boolean))
	--: is(requests, List(RequestedTiles))
	--: is(fetches, List(TileFetch))
	--: is(last_error_message, Optional(String))
	local function is_requested(tile_key)
		--: is(tile_key, String)
		--: returns(Boolean)
		for _, request in ipairs(requests) do
			for _, tile in ipairs(request.visible_tiles) do if mipmap_tiles.get_tile_key(tile) == tile_key then return true end end
			for _, tile in ipairs(request.upcoming_tiles) do if mipmap_tiles.get_tile_key(tile) == tile_key then return true end end
		end
		return false
	end
	-- Returns whether something can be drawn now that couldn't be drawn before this tile was loaded.
	local function completes_visible_image(tile)
		--: is(tile, Tile)
		--: returns(Boolean)
		local tile_key = mipmap_tiles.get_tile_key(tile)
		for _, request in ipairs(requests) do
			local is_visible, is_complete = false, true
			for _, other_tile in ipairs(request.visible_tiles) do
				local other_tile_key = mipmap_tiles.get_tile_key(other_tile)
				if other_tile_key == tile_key then is_visible = true end
				if not entries[other_tile_key] and not has_failed[other_tile_key] then is_complete = false end
			end
			if is_visible and (is_complete or tile.frame_number == 0) then return true end
		end
		return false
	end
	local function is_being_fetched(tile_key)
		--: is(tile_key, String)
		--: returns(Boolean)
		for _, fetch in ipairs(fetches) do if fetch.tile_key == tile_key then return true end end
		return false
	end
	local start_fetches
	local function fetch_tile(tile)
		--: is(tile, Tile)
		--: returns()
		local tile_key = mipmap_tiles.get_tile_key(tile)
		local cancel_source_fetch = function() end
		--: is_function(cancel_source_fetch, {}, {})
		local fetch = { tile_key = tile_key, cancel_fetch = function() cancel_source_fetch() end, is_fetch_finished = false }
		--: is(fetch, TileFetch)
		fetches[#fetches + 1] = fetch
		cancel_source_fetch = source.fetch_tile(tile, function(image, error_message)
			if fetch.is_fetch_finished then return end
			fetch.is_fetch_finished = true
			for i = #fetches, 1, -1 do if fetches[i] == fetch then table.remove(fetches, i) end end
			last_error_message = error_message
			if image then
				tile_cache.use_count = tile_cache.use_count + 1
				local cached_tile = { cached_byte_count = source.get_tile_byte_count(tile), last_use = tile_cache.use_count, is_requested = function() return tile.mipmap_level == coarsest_level and tile.frame_number == 0 or is_requested(tile_key) end, evict = function()
					entries[tile_key] = nil
					source.release_image(image)
				end }
				--: is(cached_tile, CachedTile)
				local entry = { image = image, cached_tile = cached_tile }
				--: is(entry, TileEntry(I))
				entries[tile_key] = entry
				tile_cache.cached_tiles[#tile_cache.cached_tiles + 1] = cached_tile
				tile_cache.cached_bytes = tile_cache.cached_bytes + cached_tile.cached_byte_count
				evict_unused_tiles(tile_cache)
			else
				has_failed[tile_key] = true
			end
			start_fetches()
			image_changes:record_change(tile_key)
			if completes_visible_image(tile) then image_changes:record_change("") end
		end)
	end
	local function fetch_tiles(tiles)
		--: is(tiles, List(Tile))
		--: returns()
		for _, tile in ipairs(tiles) do
			if #fetches >= options.max_concurrent_fetches then return end
			local tile_key = mipmap_tiles.get_tile_key(tile)
			if not entries[tile_key] and not has_failed[tile_key] and not is_being_fetched(tile_key) then fetch_tile(tile) end
		end
	end
	function start_fetches()
		--: returns()
		for _, request in ipairs(requests) do fetch_tiles(request.visible_tiles) end
		for _, request in ipairs(requests) do fetch_tiles(request.upcoming_tiles) end
	end
	local function request_tiles(requester, visible_tiles, upcoming_tiles)
		--: is(requester, TileRequester)
		--: is(visible_tiles, List(Tile))
		--: is(upcoming_tiles, List(Tile))
		--: returns()
		local new_requests = {}
		--: is(new_requests, List(RequestedTiles))
		if #visible_tiles > 0 then new_requests[1] = { requester = requester, visible_tiles = visible_tiles, upcoming_tiles = upcoming_tiles } end
		for _, request in ipairs(requests) do if request.requester ~= requester then new_requests[#new_requests + 1] = request end end
		requests = new_requests
		for i = #fetches, 1, -1 do
			local fetch = fetches[i]
			if fetch and not is_requested(fetch.tile_key) then
				table.remove(fetches, i)
				fetch.is_fetch_finished = true
				fetch.cancel_fetch()
			end
		end
		start_fetches()
	end
	local function find_tile(tile)
		--: is(tile, Tile)
		--: returns(Optional(I))
		local entry = entries[mipmap_tiles.get_tile_key(tile)]
		if not entry then return nil end
		tile_cache.use_count = tile_cache.use_count + 1
		entry.cached_tile.last_use = tile_cache.use_count
		return entry.image
	end
	local function release()
		requests, has_failed = {}, {}
		for _, fetch in ipairs(fetches) do
			fetch.is_fetch_finished = true
			fetch.cancel_fetch()
		end
		fetches = {}
		local old_entries = entries
		entries = {}
		for _, entry in pairs(old_entries) do
			remove_from_cache(tile_cache, entry.cached_tile)
			source.release_image(entry.image)
		end
	end
	return { width = source.width, height = source.height, coarsest_mipmap_level = coarsest_level, finest_mipmap_level = source.finest_mipmap_level, frame_count = source.frame_count, has_alpha = source.has_alpha, find_tile = find_tile, request_tiles = request_tiles, changes = image_changes,
		get_last_error_message = function() return last_error_message end, release = release }
end

function M.create_view(options)
	--: is(options, TiledImageViewOptions(I))
	--: returns(TiledImageView(I))
	local tiled_image, requester, displayed_frame = options.tiled_image, {}, nil
	--: is(requester, TileRequester)
	--: is(displayed_frame, Optional(Number))
	local width, height, coarsest_level, finest_level = tiled_image.width, tiled_image.height, tiled_image.coarsest_mipmap_level, tiled_image.finest_mipmap_level
	local function list_visible_tiles(mipmap_level, visible_box, frame_number)
		--: is(mipmap_level, Number); is(visible_box, ImageRectangle); is(frame_number, Number)
		--: returns(List(Tile))
		return mipmap_tiles.list_visible_tiles(width, height, mipmap_level, visible_box, frame_number)
	end
	local function has_all_tiles(tiles)
		--: is(tiles, List(Tile))
		--: returns(Boolean)
		for _, tile in ipairs(tiles) do
			local image = tiled_image.find_tile(tile)
			if not image then return false end
		end
		return #tiles > 0
	end
	local function add_visible_tile(visible_tiles, tile, box)
		--: is(visible_tiles, List(VisibleTile(I)))
		--: is(tile, Tile)
		--: is(box, ImageRectangle)
		--: returns(Boolean)
		local image = tiled_image.find_tile(tile)
		if not image then return false end
		local visible_tile = { tile = tile, image = image, tile_placement = mipmap_tiles.get_tile_placement(width, height, tile), box = box }
		--: is(visible_tile, VisibleTile(I))
		visible_tiles[#visible_tiles + 1] = visible_tile
		return true
	end
	local function get_tile_box(tile)
		--: is(tile, Tile)
		--: returns(ImageRectangle)
		local tile_placement = mipmap_tiles.get_tile_placement(width, height, tile)
		return { x = tile_placement.x, y = tile_placement.y, width = min(tile_placement.width, width - tile_placement.x), height = min(tile_placement.height, height - tile_placement.y) }
	end
	-- Adds the tile, or the four tiles of the next finer level, or a part of the next coarser tile that is loaded.
	local function add_tile_or_substitutes(visible_tiles, tile)
		--: is(visible_tiles, List(VisibleTile(I)))
		--: is(tile, Tile)
		--: returns()
		local box = get_tile_box(tile)
		if add_visible_tile(visible_tiles, tile, box) then return end
		if tile.mipmap_level > finest_level then
			local finer_tiles = list_visible_tiles(tile.mipmap_level - 1, box, tile.frame_number)
			if has_all_tiles(finer_tiles) then
				for _, finer_tile in ipairs(finer_tiles) do add_visible_tile(visible_tiles, finer_tile, get_tile_box(finer_tile)) end
				return
			end
		end
		for coarser_level = tile.mipmap_level + 1, coarsest_level do
			local tiles_per_side = 2 ^ (coarser_level - tile.mipmap_level)
			local coarser_tile = { mipmap_level = coarser_level, column = floor(tile.column / tiles_per_side), row = floor(tile.row / tiles_per_side), frame_number = tile.frame_number }
			--: is(coarser_tile, Tile)
			if add_visible_tile(visible_tiles, coarser_tile, box) then return end
		end
	end
	local function choose_level(visible_box, scale, frame_number)
		--: is(visible_box, ImageRectangle)
		--: is(scale, Number)
		--: is(frame_number, Number)
		--: returns(Number)
		local pixels_per_screen_pixel = options.get_pixels_per_screen_pixel()
		local sufficient_level = mipmap_tiles.find_sufficient_level(coarsest_level, scale, pixels_per_screen_pixel, finest_level)
		if not options.is_remote or has_all_tiles(list_visible_tiles(sufficient_level, visible_box, frame_number)) then return sufficient_level end
		-- Use a finer level that is already loaded.
		if sufficient_level > finest_level and has_all_tiles(list_visible_tiles(sufficient_level - 1, visible_box, frame_number)) then return sufficient_level - 1 end
		local coarser_level = pixels_per_screen_pixel < 1 and mipmap_tiles.find_sufficient_level(coarsest_level, scale, pixels_per_screen_pixel * REUSED_TILE_RESOLUTION_RATIO, finest_level) or sufficient_level
		return coarser_level > sufficient_level and has_all_tiles(list_visible_tiles(coarser_level, visible_box, frame_number)) and coarser_level or sufficient_level
	end

	local function select_tiles(visible_box, scale, frame_number, is_moving, upcoming_frame_count)
		--: is(upcoming_frame_count, Number)
		--: is(visible_box, ImageRectangle)
		--: is(scale, Number)
		--: is(frame_number, Number)
		--: is(is_moving, Boolean)
		--: returns(List(VisibleTile(I)), Boolean)
		local mipmap_level = choose_level(visible_box, scale, frame_number)
		local tiles, requested_tiles = list_visible_tiles(mipmap_level, visible_box, frame_number), {}
		--: is(requested_tiles, List(Tile))
		local is_complete = has_all_tiles(tiles)
		-- Load the coarsest level first, so that there is something to see.
		local whole_image_tile = { mipmap_level = coarsest_level, column = 0, row = 0, frame_number = frame_number }
		--: is(whole_image_tile, Tile)
		if mipmap_level ~= coarsest_level and #tiles > 0 and (tiled_image.frame_count == 1 or displayed_frame == nil) then requested_tiles[1] = whole_image_tile end
		for _, tile in ipairs(tiles) do requested_tiles[#requested_tiles + 1] = tile end
		local upcoming_tiles = {} --: is(upcoming_tiles, List(Tile))
		if #tiles > 0 then
			for i = 1, min(upcoming_frame_count, tiled_image.frame_count - 1) do
				for _, tile in ipairs(list_visible_tiles(mipmap_level, visible_box, (frame_number + i) % tiled_image.frame_count)) do upcoming_tiles[#upcoming_tiles + 1] = tile end
			end
		end
		-- Not for animations: the frame is over before the user gets there.
		if not options.is_remote and tiled_image.frame_count == 1 and #tiles > 0 then
			local margin_x, margin_y = visible_box.width * PREFETCH_MARGIN_RATIO, visible_box.height * PREFETCH_MARGIN_RATIO
			local extended_box = { x = visible_box.x - margin_x, y = visible_box.y - margin_y, width = visible_box.width + 2 * margin_x, height = visible_box.height + 2 * margin_y }
			--: is(extended_box, ImageRectangle)
			local extended_tiles = list_visible_tiles(mipmap_level, extended_box, frame_number)
			for _, tile in ipairs(extended_tiles) do requested_tiles[#requested_tiles + 1] = tile end
			if is_complete and mipmap_level > finest_level and has_all_tiles(extended_tiles) then
				local middle_box = { x = visible_box.x + margin_x / 2, y = visible_box.y + margin_y / 2, width = max(1, visible_box.width - margin_x), height = max(1, visible_box.height - margin_y) }
				--: is(middle_box, ImageRectangle)
				for _, tile in ipairs(list_visible_tiles(mipmap_level - 1, middle_box, frame_number)) do requested_tiles[#requested_tiles + 1] = tile end
			end
		end
		if not (options.is_remote and is_moving) then tiled_image.request_tiles(requester, requested_tiles, upcoming_tiles) end
		if is_complete or displayed_frame == nil or tiled_image.frame_count == 1 then displayed_frame = frame_number end
		local displayed_tiles = {}
		--: is(displayed_tiles, List(VisibleTile(I)))
		for _, tile in ipairs(list_visible_tiles(mipmap_level, visible_box, displayed_frame or frame_number)) do add_tile_or_substitutes(displayed_tiles, tile) end
		return displayed_tiles, is_complete
	end
	return { select_tiles = select_tiles, release = function() tiled_image.request_tiles(requester, {}, {}) end }
end

return M
