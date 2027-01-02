-- Pictures of files far away (image.tiles) for a page: a small look for a list, and all of one for a plane, as the file itself or in tiles. The file itself is loaded by the browser from its address (browser_client.file_urls).
--
--   pictures.new({ browser, tiles, bytes, side }) -> a Pictures. bytes: as in browser_client.resource_requests
--     pictures.small(file, told) -> stop(). told(address), which is the caller's to revoke, or told(nil, why)
--     pictures.open(file, told) -> stop(). told(an Opened), or told(nil, why). opened.close(): nobody shows it any more. problem, shows_preview: as image.tiles' Look has them
--     pictures.fitting(file, wide, told) -> stop(): one image of it that isn't smaller than it's seen: for pictures between text. wide: in device pixels, at most. told({ address, width }): width: of the original. The address is the caller's to revoke
--   pictures.give(shown) -> the Large of ui.window_renderer for what a page shows; given back, pictures.of(large) is that again. What is seen of it is a Shown: exactly one of the two: picture: as ui.markup takes it. large: as browser_client.image_tiles takes it
--   pictures.load(browser, address, told): told(the <img>), once it can be drawn, or told(nil, why)
local asking = require("browser_client.resource_requests")
local browsers = require("web.browser")
local carried = require("web.codec")
local changes = require("object_store.change_tracking")
local contents = require("browser_client.file_urls")
local controls = require("ui.control")
local display = require("draw.display_list")
local files = require("files.file")
local pixel_images = require("draw.pixel_image")
local results = require("results")
local shown = require("ui.window_renderer")
local stepped = require("image.tiled_image")
local steps = require("image.mipmap_tiles")
local tiled = require("browser_client.image_tiles")
local tiles_of = require("image.tiles")
local weak = require("web.weak_map")

local M = {}

--: local File = files.File
--: local Tile = steps.MipmapTile
--: local Stop = Function({}, {})
-- Exactly one of the two: address: of all of it. tiles: it comes in these.
--: Opened = { width = Number, height = Number, count = Number, has_alpha = Boolean, finest = Number, address = Optional(String), tiles = Optional(stepped.TiledImage(String)), close = Stop, problem = Optional(String), shows_preview = Optional(Boolean) }
--: is_data_type(Opened)
--: Found = { address = String, width = Number }
--: Shown = { picture = Optional(pixel_images.PixelImage), large = Optional(tiled.Large) }
--: Options = { browser = browsers.Window, tiles = tiles_of.ImageTileReader, bytes = asking.Bytes, side = carried.Endpoint }
--: local ToldAddress = Function({ Optional(String), Optional(String) }, {})
--: Pictures = { small = Function({ File, ToldAddress }, { Stop }), open = Function({ File, Function({ Optional(Opened), Optional(String) }, {}) }, { Stop }), fitting = Function({ File, Number, Function({ Optional(Found), Optional(String) }, {}) }, { Stop }) }

-- For the tiles of all pictures: what 96 of them are when they're decoded (bytes).
local MOST = 96 * 4 * steps.TILE_SIDE_PX * steps.TILE_SIDE_PX
-- What a browser fetches at once from a server without HTTP/2 is 6, and something else may be wanted, too.
local AT_ONCE = 4
-- Of an image that is put together from tiles.
local MOST_PIXELS = 2 ^ 24
local AGAIN_MS, AGAIN_AT_MOST_MS = 2000, 30000
-- So often a file is loaded that doesn't come. A browser doesn't say whether that was the connection.
local TRIES = 5

local larges = weak.create() --: is(larges, weak.WeakTable(shown.LargeImage, Shown))
-- Without what a window needs, as the browser draws it.
local Given = {}
Given.__index = Given
function Given:draw(list, w, h, seen, scale)
	--: is(list, display.DisplayList); is(w, Number); is(h, Number); is(seen, controls.Box); is(scale, Number)
	--: returns()
	error("the browser draws it", 0)
end
--: extends(Given, shown.LargeImage)

function M.give(own)
	--: is(own, Shown)
	--: returns(shown.LargeImage)
	local large = own.large
	local new = setmetatable({ changes = large and large.changes or changes.create_change_log() }, Given)
	larges.set(new, own)
	return new
end
function M.find_displayed_image(large)
	--: is(large, Optional(shown.LargeImage))
	--: returns(Optional(Shown))
	return large and larges.get(large) or nil
end

function M.load(browser, address, told)
	--: is(browser, browsers.Window); is(address, String); is(told, Function({ Optional(browsers.HTMLImageElement), Optional(String) }, {}))
	--: returns()
	local image = browser.HTMLImageElement.of(browser.document.createElement("img"))
	if not image then return end
	image.src = address
	image.decode()["then"](function() told(image, nil) end, function(trouble) told(nil, trouble.message) end)
end

function M.new(o)
	--: is(o, Options)
	--: returns(Pictures)
	local browser, tiles, bytes, side = o.browser, o.tiles, o.bytes, o.side
	local room = stepped.create_tile_cache(MOST)

	local function blob_of(content)
		--: is(content, String)
		--: returns(browsers.Blob)
		return browser.Blob.new({ bytes.bytes_of(content) })
	end
	local function address_of(content)
		--: is(content, String)
		--: returns(String)
		return browser.URL.createObjectURL(blob_of(content))
	end
	local function address_at(file, look)
		--: is(file, File); is(look, tiles_of.TiledImageInfo)
		--: returns(String)
		return contents.address_of(browser, side, file, look.media_type)
	end

	-- What can't be reached now is tried again, until it's stopped.
	local function patiently(call, told)
		--: is(call, Function({ results.ResultCallback(T) }, { results.Operation })); is(told, Function({ Optional(T), Optional(String) }, {}))
		--: returns(Stop)
		local wait, is_over, timer, running = AGAIN_MS, false, nil, nil --: is(timer, Optional(browsers.Timer)); is(running, Optional(results.Operation))
		local go = function() end --: is(go, Function({}, {}))
		go = function()
			running = call(function(result)
				if is_over or result.discriminator == "stopped" then return end
				if result.discriminator == "done" then return told(result.value, nil) end
				if result.discriminator ~= "not now" then return told(nil, results.error_message_from_result(result)) end
				timer = browser.setTimeout(function() go() end, result.retry_after_ms or wait)
				wait = math.min(2 * wait, AGAIN_AT_MOST_MS)
			end)
		end
		go()
		return function()
			is_over = true
			browser.clearTimeout(timer)
			if running then running.cancel() end
		end
	end

	local function small(file, told)
		--: is(file, File); is(told, ToldAddress)
		--: returns(Stop)
		return patiently(function(hear) return tiles.read_small(file, hear) end, function(content, why)
			if content then told(address_of(content), nil) else told(nil, why) end
		end)
	end

	local function read_tile(file, tile, told)
		--: is(file, File); is(tile, Tile); is(told, Function({ Optional(String), Optional(String) }, {}))
		--: returns(Stop)
		local wanted = { file = file, tile = { mipmap_level = tile.mipmap_level, column = tile.column, row = tile.row, frame_number = tile.frame_number } } --: is(wanted, tiles_of.TileRequest)
		return patiently(function(hear) return tiles.read_tile(wanted, hear) end, told)
	end

	local function whole(file, look, told)
		--: is(file, File); is(look, tiles_of.TiledImageInfo); is(told, ToldAddress)
		--: returns(Stop)
		local address, wait, left, is_over, timer = address_at(file, look), AGAIN_MS, TRIES, false, nil --: is(timer, Optional(browsers.Timer))
		local go = function() end --: is(go, Function({}, {}))
		go = function()
			M.load(browser, address, function(image, why)
				if is_over then return end
				if image then return told(address, nil) end
				left = left - 1
				if left == 0 then return told(nil, why) end
				timer = browser.setTimeout(function() go() end, wait)
				wait = math.min(2 * wait, AGAIN_AT_MOST_MS)
			end)
		end
		go()
		return function()
			is_over = true
			browser.clearTimeout(timer)
		end
	end

	return { small = small, open = function(file, told)
		local stop = function() end --: is(stop, Stop)
		stop = patiently(function(hear) return tiles.read_info(file, hear) end, function(look, why)
			--: is(look, Optional(tiles_of.TiledImageInfo))
			if not look then return told(nil, why) end
			local width, height, count, has_alpha = look.width, look.height, look.frame_count, look.has_alpha
			if look.should_display_file then
				stop = whole(file, look, function(address, trouble)
					if not address then return told(nil, trouble) end
					told({ width = width, height = height, count = count, has_alpha = has_alpha, finest = look.finest_mipmap_level, address = address, tiles = nil, close = function() end, problem = look.display_warning, shows_preview = look.shows_preview }, nil)
				end)
				return
			end
			local last = steps.get_coarsest_level(width, height)
			local of = stepped.create_tiled_image({ tile_cache = room, max_concurrent_fetches = AT_ONCE, source = { width = width, height = height, frame_count = count, has_alpha = has_alpha, finest_mipmap_level = look.finest_mipmap_level, fetch_tile = function(tile, done)
				-- The one that lists have, too.
				if tile.mipmap_level == last and tile.frame_number == 0 then return small(file, done) end
				return read_tile(file, tile, function(content, trouble)
					if content then done(address_of(content), nil) else done(nil, trouble) end
				end)
			end, release_image = function(address) browser.URL.revokeObjectURL(address) end, get_tile_byte_count = function(tile)
				local at = steps.get_tile_placement(width, height, tile)
				return at.tile_width_px * at.tile_height_px * 4
			end } }) --: is(of, stepped.TiledImage(String))
			told({ width = width, height = height, count = count, has_alpha = has_alpha, finest = look.finest_mipmap_level, address = nil, tiles = of, close = function() of.release() end, problem = look.display_warning, shows_preview = look.shows_preview }, nil)
		end)
		return function() stop() end
	end, fitting = function(file, wide, told)
		local is_over, stops = false, {} --: is(stops, List(Stop))
		stops[1] = patiently(function(hear) return tiles.read_info(file, hear) end, function(look, why)
			--: is(look, Optional(tiles_of.TiledImageInfo))
			if not look then return told(nil, why) end
			local width, height = look.width, look.height
			if look.should_display_file then return told({ address = address_at(file, look), width = width }, nil) end
			local last = steps.get_coarsest_level(width, height)
			local step = steps.find_sufficient_level(last, math.min(1, wide / width), 1, 0)
			while step < last and steps.get_side_length_at_level(width, step) * steps.get_side_length_at_level(height, step) > MOST_PIXELS do step = step + 1 end
			if step == last then
				stops[#stops + 1] = small(file, function(address, trouble)
					if address then told({ address = address, width = width }, nil) else told(nil, trouble) end
				end)
				return
			end
			local canvas = browser.OffscreenCanvas.new(steps.get_side_length_at_level(width, step), steps.get_side_length_at_level(height, step))
			local pen, wanted = canvas.getContext("2d"), steps.list_visible_tiles(width, height, step, { x = 0, y = 0, width = width, height = height }, 0)
			local left, at = #wanted, 0
			local function failed(trouble)
				--: is(trouble, Optional(String))
				--: returns()
				if is_over then return end
				is_over = true
				told(nil, trouble)
			end
			local next_one = function() end --: is(next_one, Function({}, {}))
			next_one = function()
				at = at + 1
				local tile = wanted[at]
				if not tile or is_over then return end
				stops[#stops + 1] = read_tile(file, tile, function(content, trouble)
					if not content then return failed(trouble) end
					browser.createImageBitmap(blob_of(content))["then"](function(bitmap)
						if pen then pen.drawImage(bitmap, tile.column * steps.TILE_SIDE_PX, tile.row * steps.TILE_SIDE_PX) end
						bitmap.close()
						left = left - 1
						if left > 0 then return next_one() end
						canvas.convertToBlob()["then"](function(blob) if not is_over then told({ address = browser.URL.createObjectURL(blob), width = width }, nil) end end, function(wrong) failed(wrong.message) end)
					end, function(wrong) failed(wrong.message) end)
				end)
			end
			for _ = 1, AT_ONCE do next_one() end
		end)
		return function()
			is_over = true
			for _, stop in ipairs(stops) do stop() end
		end
	end }
end

return M
