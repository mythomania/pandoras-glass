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
local steps = require("image.mipmap_tiles")

local M = {}

local floor, max, min = math.floor, math.max, math.min

-- What is there already is enough with this much less than what would be fetched: another step costs all of it again.
local KEEPS = 0.8
-- How much more than what is seen is wanted on each side if it's near, in parts of that.
local BESIDE = 0.5

--: local Tile = steps.MipmapTile
--: local Box = steps.Box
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
--: function VisibleTile(I) return { tile = Tile, image = I, tile_placement = steps.TilePlacement, box = Box } end
--: function TiledImageView(I) return { select_tiles = Function({ Box, Number, Number, Boolean, Optional(Number) }, { List(VisibleTile(I)), Boolean }), release = Function({}, {}) } end
--: function TiledImageViewOptions(I) return { tiled_image = TiledImage(I), get_pixels_per_screen_pixel = Function({}, { Number }), is_remote = Boolean } end

function M.create_tile_cache(most_bytes)
	--: is(most_bytes, Number)
	--: returns(TileCache)
	local all = {} --: is(all, List(CachedTile))
	return { max_cached_bytes = most_bytes, cached_bytes = 0, use_count = 0, cached_tiles = all }
end

local function leave(room, held)
	--: is(room, TileCache)
	--: is(held, CachedTile)
	--: returns()
	for i = #room.cached_tiles, 1, -1 do
		if room.cached_tiles[i] == held then
			table.remove(room.cached_tiles, i)
			room.cached_bytes = room.cached_bytes - held.cached_byte_count
		end
	end
end

local function make_room(room)
	--: is(room, TileCache)
	--: returns()
	while room.cached_bytes > room.max_cached_bytes do
		local oldest = nil
		--: is(oldest, Optional(CachedTile))
		for _, held in ipairs(room.cached_tiles) do
			if (not oldest or held.last_use < oldest.last_use) and not held.is_requested() then oldest = held end
		end
		if not oldest then return end
		leave(room, oldest)
		oldest.evict()
	end
end

function M.new(o)
	--: is(o, TiledImageOptions(I))
	--: returns(TiledImage(I))
	local source, room, noted = o.source, o.tile_cache, changes.new()
	local last = steps.get_coarsest_level(source.width, source.height)
	local kept, failed, wanted, getting, why = {}, {}, {}, {}, nil
	--: is(kept, Map(String, TileEntry(I)))
	--: is(failed, Map(String, Boolean))
	--: is(wanted, List(RequestedTiles))
	--: is(getting, List(TileFetch))
	--: is(why, Optional(String))
	local function is_wanted(name)
		--: is(name, String)
		--: returns(Boolean)
		for _, one in ipairs(wanted) do
			for _, tile in ipairs(one.visible_tiles) do if steps.get_tile_key(tile) == name then return true end end
			for _, tile in ipairs(one.upcoming_tiles) do if steps.get_tile_key(tile) == name then return true end end
		end
		return false
	end
	-- Whether something can be drawn now that couldn't be before this tile came.
	local function is_new(tile)
		--: is(tile, Tile)
		--: returns(Boolean)
		local name = steps.get_tile_key(tile)
		for _, one in ipairs(wanted) do
			local is_its, is_all = false, true
			for _, other_tile in ipairs(one.visible_tiles) do
				local its_name = steps.get_tile_key(other_tile)
				if its_name == name then is_its = true end
				if not kept[its_name] and not failed[its_name] then is_all = false end
			end
			if is_its and (is_all or tile.frame_number == 0) then return true end
		end
		return false
	end
	local function is_getting(name)
		--: is(name, String)
		--: returns(Boolean)
		for _, one in ipairs(getting) do if one.tile_key == name then return true end end
		return false
	end
	local go_on
	local function get(tile)
		--: is(tile, Tile)
		--: returns()
		local name = steps.get_tile_key(tile)
		local stop_it = function() end
		--: is_function(stop_it, {}, {})
		local one = { tile_key = name, cancel_fetch = function() stop_it() end, is_fetch_finished = false }
		--: is(one, TileFetch)
		getting[#getting + 1] = one
		stop_it = source.fetch_tile(tile, function(image, error_message)
			if one.is_fetch_finished then return end
			one.is_fetch_finished = true
			for i = #getting, 1, -1 do if getting[i] == one then table.remove(getting, i) end end
			why = error_message
			if image then
				room.use_count = room.use_count + 1
				local held = { cached_byte_count = source.get_tile_byte_count(tile), last_use = room.use_count, is_requested = function() return tile.mipmap_level == last and tile.frame_number == 0 or is_wanted(name) end, evict = function()
					kept[name] = nil
					source.release_image(image)
				end }
				--: is(held, CachedTile)
				local new = { image = image, cached_tile = held }
				--: is(new, TileEntry(I))
				kept[name] = new
				room.cached_tiles[#room.cached_tiles + 1] = held
				room.cached_bytes = room.cached_bytes + held.cached_byte_count
				make_room(room)
			else
				failed[name] = true
			end
			go_on()
			noted:record_change(name)
			if is_new(tile) then noted:record_change("") end
		end)
	end
	local function get_all(tiles)
		--: is(tiles, List(Tile))
		--: returns()
		for _, tile in ipairs(tiles) do
			if #getting >= o.max_concurrent_fetches then return end
			local name = steps.get_tile_key(tile)
			if not kept[name] and not failed[name] and not is_getting(name) then get(tile) end
		end
	end
	function go_on()
		--: returns()
		for _, one in ipairs(wanted) do get_all(one.visible_tiles) end
		for _, one in ipairs(wanted) do get_all(one.upcoming_tiles) end
	end
	local function want(who, tiles, later)
		--: is(who, TileRequester)
		--: is(tiles, List(Tile))
		--: is(later, Optional(List(Tile)))
		--: returns()
		local others = {}
		--: is(others, List(RequestedTiles))
		if #tiles > 0 then others[1] = { requester = who, visible_tiles = tiles, upcoming_tiles = later or {} } end
		for _, one in ipairs(wanted) do if one.requester ~= who then others[#others + 1] = one end end
		wanted = others
		for i = #getting, 1, -1 do
			local one = getting[i]
			if one and not is_wanted(one.tile_key) then
				table.remove(getting, i)
				one.is_fetch_finished = true
				one.cancel_fetch()
			end
		end
		go_on()
	end
	local function tile_of(tile)
		--: is(tile, Tile)
		--: returns(Optional(I))
		local one = kept[steps.get_tile_key(tile)]
		if not one then return nil end
		room.use_count = room.use_count + 1
		one.cached_tile.last_use = room.use_count
		return one.image
	end
	local function stop()
		wanted, failed = {}, {}
		for _, one in ipairs(getting) do
			one.is_fetch_finished = true
			one.cancel_fetch()
		end
		getting = {}
		local all = kept
		kept = {}
		for _, one in pairs(all) do
			leave(room, one.cached_tile)
			source.release_image(one.image)
		end
	end
	return { width = source.width, height = source.height, coarsest_mipmap_level = last, finest_mipmap_level = source.finest_mipmap_level or 0, frame_count = source.frame_count, has_alpha = source.has_alpha, find_tile = tile_of, request_tiles = want, changes = noted,
		get_last_error_message = function() return why end, release = stop }
end

function M.create_view(o)
	--: is(o, TiledImageViewOptions(I))
	--: returns(TiledImageView(I))
	local of, who, shown = o.tiled_image, {}, nil
	--: is(who, TileRequester)
	--: is(shown, Optional(Number))
	local w, h, last, finest = of.width, of.height, of.coarsest_mipmap_level, of.finest_mipmap_level
	local function in_sight(step, visible_box, number)
		--: is(step, Number); is(visible_box, Box); is(number, Number)
		--: returns(List(Tile))
		return steps.list_visible_tiles(w, h, step, visible_box, number)
	end
	local function has_all(tiles)
		--: is(tiles, List(Tile))
		--: returns(Boolean)
		for _, tile in ipairs(tiles) do
			local image = of.find_tile(tile)
			if not image then return false end
		end
		return #tiles > 0
	end
	local function add(pieces, tile, box)
		--: is(pieces, List(VisibleTile(I)))
		--: is(tile, Tile)
		--: is(box, Box)
		--: returns(Boolean)
		local image = of.find_tile(tile)
		if not image then return false end
		local piece = { tile = tile, image = image, tile_placement = steps.get_tile_placement(w, h, tile), box = box }
		--: is(piece, VisibleTile(I))
		pieces[#pieces + 1] = piece
		return true
	end
	local function box_of(tile)
		--: is(tile, Tile)
		--: returns(Box)
		local at = steps.get_tile_placement(w, h, tile)
		return { x = at.x, y = at.y, w = min(at.w, w - at.x), h = min(at.h, h - at.y) }
	end
	-- The tile, or the four of the next finer step, or a part of the finest coarser one that is there.
	local function put(pieces, tile)
		--: is(pieces, List(VisibleTile(I)))
		--: is(tile, Tile)
		--: returns()
		local box = box_of(tile)
		if add(pieces, tile, box) then return end
		if tile.mipmap_level > finest then
			local finer = in_sight(tile.mipmap_level - 1, box, tile.frame_number)
			if has_all(finer) then
				for _, one in ipairs(finer) do add(pieces, one, box_of(one)) end
				return
			end
		end
		for step = tile.mipmap_level + 1, last do
			local by = 2 ^ (step - tile.mipmap_level)
			local coarser = { mipmap_level = step, column = floor(tile.column / by), row = floor(tile.row / by), frame_number = tile.frame_number }
			--: is(coarser, Tile)
			if add(pieces, coarser, box) then return end
		end
	end
	local function step_for(visible_box, scale, number)
		--: is(visible_box, Box)
		--: is(scale, Number)
		--: is(number, Number)
		--: returns(Number)
		local share = o.get_pixels_per_screen_pixel()
		local step = steps.find_sufficient_level(last, scale, share, finest)
		if not o.is_remote or has_all(in_sight(step, visible_box, number)) then return step end
		-- What is there already costs nothing.
		if step > finest and has_all(in_sight(step - 1, visible_box, number)) then return step - 1 end
		local coarser = share < 1 and steps.find_sufficient_level(last, scale, share * KEEPS, finest) or step
		return coarser > step and has_all(in_sight(coarser, visible_box, number)) and coarser or step
	end

	local function look(visible_box, scale, number, is_moving, ahead)
		--: is(ahead, Optional(Number))
		--: is(visible_box, Box)
		--: is(scale, Number)
		--: is(number, Number)
		--: is(is_moving, Boolean)
		--: returns(List(VisibleTile(I)), Boolean)
		local step = step_for(visible_box, scale, number)
		local tiles, wanted = in_sight(step, visible_box, number), {}
		--: is(wanted, List(Tile))
		local is_all = has_all(tiles)
		-- Something to see comes first.
		local whole = { mipmap_level = last, column = 0, row = 0, frame_number = number }
		--: is(whole, Tile)
		if step ~= last and #tiles > 0 and (of.frame_count == 1 or shown == nil) then wanted[1] = whole end
		for _, tile in ipairs(tiles) do wanted[#wanted + 1] = tile end
		local later = {} --: is(later, List(Tile))
		if #tiles > 0 then
			for i = 1, min(ahead or 0, of.frame_count - 1) do
				for _, tile in ipairs(in_sight(step, visible_box, (number + i) % of.frame_count)) do later[#later + 1] = tile end
			end
		end
		-- What is beside the current picture of an animation is out of date before anybody gets there.
		if not o.is_remote and of.frame_count == 1 and #tiles > 0 then
			local x, y = visible_box.w * BESIDE, visible_box.h * BESIDE
			local more = { x = visible_box.x - x, y = visible_box.y - y, w = visible_box.w + 2 * x, h = visible_box.h + 2 * y }
			--: is(more, Box)
			local around = in_sight(step, more, number)
			for _, tile in ipairs(around) do wanted[#wanted + 1] = tile end
			if is_all and step > finest and has_all(around) then
				local middle = { x = visible_box.x + x / 2, y = visible_box.y + y / 2, w = max(1, visible_box.w - x), h = max(1, visible_box.h - y) }
				--: is(middle, Box)
				for _, tile in ipairs(in_sight(step - 1, middle, number)) do wanted[#wanted + 1] = tile end
			end
		end
		if not (o.is_remote and is_moving) then of.request_tiles(who, wanted, later) end
		if is_all or shown == nil or of.frame_count == 1 then shown = number end
		local pieces = {}
		--: is(pieces, List(VisibleTile(I)))
		for _, tile in ipairs(in_sight(step, visible_box, shown or number)) do put(pieces, tile) end
		return pieces, is_all
	end
	return { select_tiles = look, release = function() of.request_tiles(who, {}) end }
end

return M
