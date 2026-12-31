-- A picture in steps and tiles (image.mipmap_tiles) as what shows it knows it, wherever the tiles are from: what is there, what is wanted, and what stands in until that comes.
-- For windows, pages and the graphics card alike. I is what one tile is: pixels in a window, an address in a page. docs/media.md, "Pictures in steps", has the reasons.
--
--   stepped.new({ source, room, at_once }) -> Stepped. source: get(tile, done) begins to fetch one, and gives back what ends that: done(image, why) is called later, once,
--     or never if it was ended; finest: its first step, 0 if it's left out; let_go(image): it's forgotten; bytes(tile): what it takes. room: of stepped.room, for all pictures of a program. at_once: how many are fetched
--     at a time
--   stepped.room(most_bytes) -> a Room: beyond that, the tiles that weren't used for the longest are forgotten, but none that is wanted, and no picture's last step
--   Stepped:
--     last: the number of the last step; finest: of the first one; count: how many pictures it has, one after the other
--     tile(tile) -> its image, or nil: it never waits. The same one as long as it's there, and never changed. It counts as use
--     want(who, tiles, later): instead of what this one wanted before, the most urgent first. who: any table. later: tiles that will be needed soon, which are only fetched when nobody is
--       waiting for others. It ends with an empty list
--     changes: steps.name of a tile that has come is written there, and "" for anything new to draw: not for a tile that is only wanted for later, and for the later pictures of an
--       animation only once all tiles of one are there
--     why() -> what went wrong last, or nil. What went wrong once isn't tried again
--     stop(): all is forgotten, and nothing is fetched any more
--
--   stepped.viewer({ of, share, is_far }) -> a Viewer, for one place where it's seen. share() -> how many pixels a step needs for each place on the screen, 1: it's never
--     enlarged. is_far: what is fetched costs something, so only what is in sight is
--   Viewer:
--     look(seen, scale, number, is_moving, ahead) -> what to draw, and whether all of `number` is there. seen: a steps.Box in the original's pixels; scale: how many places on the
--       screen one of these gets; number: which picture: until all of it is there, the one before is seen. is_moving: somebody is zooming, so from afar nothing is fetched yet.
--       ahead: how many of the pictures after this one are fetched as well, 0 by default
--     stop()
--   Piece: tile: which one it is, whose image has the place `at`; and box: the part of the original that it's for, which can be less
local changes = require("object_store.change_tracking")
local mipmap_tiles = require("image.mipmap_tiles")

local M = {}

local floor, max, min = math.floor, math.max, math.min

-- What is there already is enough with this much less than what would be fetched: another step costs all of it again.
local REUSED_TILE_RESOLUTION_RATIO = 0.8
-- How much more than what is seen is wanted on each side if it's near, in parts of that.
local PREFETCH_MARGIN_RATIO = 0.5

--: local Tile = mipmap_tiles.MipmapTile
--: local Box = mipmap_tiles.Box
--: CachedTile = { cached_byte_count = Number, last_use = Number, is_requested = Function({}, { Boolean }), evict = Function({}, {}) }
--: TileCache = { max_cached_bytes = Number, cached_bytes = Number, use_count = Number, cached_tiles = List(CachedTile) }
--: function TileSource(I) return { width = Number, height = Number, frame_count = Number, has_alpha = Boolean, finest_mipmap_level = Optional(Number), fetch_tile = Function({ Tile, Function({ Optional(I), Optional(String) }, {}) }, { Function({}, {}) }), release_image = Function({ I }, {}), get_tile_byte_count = Function({ Tile }, { Number }) } end
--: function TiledImage(I) return { width = Number, height = Number, coarsest_mipmap_level = Number, finest_mipmap_level = Number, frame_count = Number, has_alpha = Boolean, find_tile = Function({ Tile }, { Optional(I) }), request_tiles = Function({ TileRequester, List(Tile), Optional(List(Tile)) }, {}), changes = changes.Changes, get_last_error_message = Function({}, { Optional(String) }), release = Function({}, {}) } end
--: function TiledImageOptions(I) return { source = TileSource(I), tile_cache = TileCache, max_concurrent_fetches = Number } end
-- Whoever wants something is told apart by which table it is.
--: TileRequester = {}
--: function TileEntry(I) return { image = I, cached_tile = CachedTile } end
--: RequestedTiles = { requester = TileRequester, visible_tiles = List(Tile), upcoming_tiles = List(Tile) }
--: TileFetch = { tile_key = String, cancel_fetch = Function({}, {}), is_fetch_finished = Boolean }
--: function VisibleTile(I) return { tile = Tile, image = I, tile_placement = mipmap_tiles.TilePlacement, box = Box } end
--: function TiledImageView(I) return { select_tiles = Function({ Box, Number, Number, Boolean, Optional(Number) }, { List(VisibleTile(I)), Boolean }), release = Function({}, {}) } end
--: function TiledImageViewOptions(I) return { tiled_image = TiledImage(I), get_pixels_per_screen_pixel = Function({}, { Number }), is_remote = Boolean } end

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
	local source, tile_cache, image_changes = options.source, options.tile_cache, changes.new()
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
	-- Whether something can be drawn now that couldn't be before this tile came.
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
		--: is(upcoming_tiles, Optional(List(Tile)))
		--: returns()
		local new_requests = {}
		--: is(new_requests, List(RequestedTiles))
		if #visible_tiles > 0 then new_requests[1] = { requester = requester, visible_tiles = visible_tiles, upcoming_tiles = upcoming_tiles or {} } end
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
	return { width = source.width, height = source.height, coarsest_mipmap_level = coarsest_level, finest_mipmap_level = source.finest_mipmap_level or 0, frame_count = source.frame_count, has_alpha = source.has_alpha, find_tile = find_tile, request_tiles = request_tiles, changes = image_changes,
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
		--: is(mipmap_level, Number); is(visible_box, Box); is(frame_number, Number)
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
		--: is(box, Box)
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
		--: returns(Box)
		local tile_placement = mipmap_tiles.get_tile_placement(width, height, tile)
		return { x = tile_placement.x, y = tile_placement.y, w = min(tile_placement.w, width - tile_placement.x), h = min(tile_placement.h, height - tile_placement.y) }
	end
	-- The tile, or the four of the next finer step, or a part of the finest coarser one that is there.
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
		--: is(visible_box, Box)
		--: is(scale, Number)
		--: is(frame_number, Number)
		--: returns(Number)
		local pixels_per_screen_pixel = options.get_pixels_per_screen_pixel()
		local sufficient_level = mipmap_tiles.find_sufficient_level(coarsest_level, scale, pixels_per_screen_pixel, finest_level)
		if not options.is_remote or has_all_tiles(list_visible_tiles(sufficient_level, visible_box, frame_number)) then return sufficient_level end
		-- What is there already costs nothing.
		if sufficient_level > finest_level and has_all_tiles(list_visible_tiles(sufficient_level - 1, visible_box, frame_number)) then return sufficient_level - 1 end
		local coarser_level = pixels_per_screen_pixel < 1 and mipmap_tiles.find_sufficient_level(coarsest_level, scale, pixels_per_screen_pixel * REUSED_TILE_RESOLUTION_RATIO, finest_level) or sufficient_level
		return coarser_level > sufficient_level and has_all_tiles(list_visible_tiles(coarser_level, visible_box, frame_number)) and coarser_level or sufficient_level
	end

	local function select_tiles(visible_box, scale, frame_number, is_moving, upcoming_frame_count)
		--: is(upcoming_frame_count, Optional(Number))
		--: is(visible_box, Box)
		--: is(scale, Number)
		--: is(frame_number, Number)
		--: is(is_moving, Boolean)
		--: returns(List(VisibleTile(I)), Boolean)
		local mipmap_level = choose_level(visible_box, scale, frame_number)
		local tiles, requested_tiles = list_visible_tiles(mipmap_level, visible_box, frame_number), {}
		--: is(requested_tiles, List(Tile))
		local is_complete = has_all_tiles(tiles)
		-- Something to see comes first.
		local whole_image_tile = { mipmap_level = coarsest_level, column = 0, row = 0, frame_number = frame_number }
		--: is(whole_image_tile, Tile)
		if mipmap_level ~= coarsest_level and #tiles > 0 and (tiled_image.frame_count == 1 or displayed_frame == nil) then requested_tiles[1] = whole_image_tile end
		for _, tile in ipairs(tiles) do requested_tiles[#requested_tiles + 1] = tile end
		local upcoming_tiles = {} --: is(upcoming_tiles, List(Tile))
		if #tiles > 0 then
			for i = 1, min(upcoming_frame_count or 0, tiled_image.frame_count - 1) do
				for _, tile in ipairs(list_visible_tiles(mipmap_level, visible_box, (frame_number + i) % tiled_image.frame_count)) do upcoming_tiles[#upcoming_tiles + 1] = tile end
			end
		end
		-- What is beside the current picture of an animation is out of date before anybody gets there.
		if not options.is_remote and tiled_image.frame_count == 1 and #tiles > 0 then
			local margin_x, margin_y = visible_box.w * PREFETCH_MARGIN_RATIO, visible_box.h * PREFETCH_MARGIN_RATIO
			local extended_box = { x = visible_box.x - margin_x, y = visible_box.y - margin_y, w = visible_box.w + 2 * margin_x, h = visible_box.h + 2 * margin_y }
			--: is(extended_box, Box)
			local extended_tiles = list_visible_tiles(mipmap_level, extended_box, frame_number)
			for _, tile in ipairs(extended_tiles) do requested_tiles[#requested_tiles + 1] = tile end
			if is_complete and mipmap_level > finest_level and has_all_tiles(extended_tiles) then
				local middle_box = { x = visible_box.x + margin_x / 2, y = visible_box.y + margin_y / 2, w = max(1, visible_box.w - margin_x), h = max(1, visible_box.h - margin_y) }
				--: is(middle_box, Box)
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
	return { select_tiles = select_tiles, release = function() tiled_image.request_tiles(requester, {}) end }
end

return M
