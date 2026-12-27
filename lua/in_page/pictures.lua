-- Pictures of files far away (picture.tiles) for a page: a small look for a list, and all of one for a plane, as the file itself or in tiles. The file itself is loaded by the browser from its address (in_page.contents).
--
--   pictures.new({ browser, tiles, bytes, side }) -> a Pictures. bytes: as in in_page.asking
--     pictures.small(file, told) -> stop(). told(address), which is the caller's to revoke, or told(nil, why)
--     pictures.open(file, told) -> stop(). told(an Opened), or told(nil, why). opened.close(): nobody shows it any more. problem, shows_preview: as picture.tiles' Look has them
--     pictures.fitting(file, wide, told) -> stop(): one image of it that isn't smaller than it's seen: for pictures between text. wide: in device pixels, at most. told({ address, width }): width: of the original. The address is the caller's to revoke
--   pictures.give(shown) -> the Large of ui.shown for what a page shows; given back, pictures.of(large) is that again. What is seen of it is a Shown: exactly one of the two: picture: as ui.markup takes it. large: as in_page.tiles takes it
--   pictures.load(browser, address, told): told(the <img>), once it can be drawn, or told(nil, why)
local asking = require("in_page.asking")
local browsers = require("web.browser")
local carried = require("web.carried")
local changes = require("things.changes")
local contents = require("in_page.contents")
local controls = require("ui.control")
local display = require("draw.list")
local files = require("files.file")
local paints = require("draw.paint")
local results = require("results")
local shown = require("ui.shown")
local stepped = require("picture.stepped")
local steps = require("picture.steps")
local tiled = require("in_page.tiles")
local tiles_of = require("picture.tiles")
local weak = require("web.weak")

local M = {}

--: local File = files.File
--: local Tile = steps.Tile
--: local Stop = Function({}, {})
-- Exactly one of the two: address: of all of it. tiles: it comes in these.
--: Opened = { width = Number, height = Number, count = Number, has_alpha = Boolean, finest = Number, address = Optional(String), tiles = Optional(stepped.Stepped(String)), close = Stop, problem = Optional(String), shows_preview = Optional(Boolean) }
--: Found = { address = String, width = Number }
--: Shown = { picture = Optional(paints.Image), large = Optional(tiled.Large) }
--: Options = { browser = browsers.Window, tiles = tiles_of.Tiles, bytes = asking.Bytes, side = carried.Side }
--: local ToldAddress = Function({ Optional(String), Optional(String) }, {})
--: Pictures = { small = Function({ File, ToldAddress }, { Stop }), open = Function({ File, Function({ Optional(Opened), Optional(String) }, {}) }, { Stop }), fitting = Function({ File, Number, Function({ Optional(Found), Optional(String) }, {}) }, { Stop }) }

-- For the tiles of all pictures: what 96 of them are when they're decoded (bytes).
local MOST = 96 * 4 * steps.TILE * steps.TILE
-- What a browser fetches at once from a server without HTTP/2 is 6, and something else may be wanted, too.
local AT_ONCE = 4
-- Of an image that is put together from tiles.
local MOST_PIXELS = 2 ^ 24
local AGAIN_MS, AGAIN_AT_MOST_MS = 2000, 30000
-- So often a file is loaded that doesn't come. A browser doesn't say whether that was the connection.
local TRIES = 5

local larges = weak.create() --: is(larges, weak.Weak(shown.Large, Shown))
-- Without what a window needs, as the browser draws it.
local Given = {}
Given.__index = Given
function Given:draw(list, w, h, seen, scale)
	--: is(list, display.DisplayList); is(w, Number); is(h, Number); is(seen, controls.Box); is(scale, Number)
	error("the browser draws it", 0)
end
--: extends(Given, shown.Large)

function M.give(own)
	--: is(own, Shown)
	local large = own.large
	local new = setmetatable({ changes = large and large.changes or changes.new() }, Given)
	larges.set(new, own)
	return new
end
--: is_function(M.give, { Shown }, { shown.Large })
function M.of(large)
	--: is(large, Optional(shown.Large))
	return large and larges.get(large) or nil
end
--: is_function(M.of, { Optional(shown.Large) }, { Optional(Shown) })

function M.load(browser, address, told)
	--: is(browser, browsers.Window); is(address, String); is(told, Function({ Optional(browsers.HTMLImageElement), Optional(String) }, {}))
	local image = browser.HTMLImageElement.of(browser.document.createElement("img"))
	if not image then return end
	image.src = address
	image.decode()["then"](function() told(image, nil) end, function(trouble) told(nil, trouble.message) end)
end
--: is_function(M.load, { browsers.Window, String, Function({ Optional(browsers.HTMLImageElement), Optional(String) }, {}) }, {})

function M.new(o)
	--: is(o, Options)
	local browser, tiles, bytes, side = o.browser, o.tiles, o.bytes, o.side
	local room = stepped.room(MOST)

	local function blob_of(content)
		--: is(content, String)
		return browser.Blob.new({ bytes.bytes_of(content) })
	end
	--: is_function(blob_of, { String }, { browsers.Blob })
	local function address_of(content)
		--: is(content, String)
		return browser.URL.createObjectURL(blob_of(content))
	end
	--: is_function(address_of, { String }, { String })
	local function address_at(file, look)
		--: is(file, File); is(look, tiles_of.Look)
		return contents.address_of(browser, side, file, look.media_type)
	end
	--: is_function(address_at, { File, tiles_of.Look }, { String })

	-- What can't be reached now is tried again, until it's stopped.
	local function patiently(call, told)
		--: is(call, Function({ results.Told(T) }, { results.Running })); is(told, Function({ Optional(T), Optional(String) }, {}))
		local wait, is_over, timer, running = AGAIN_MS, false, nil, nil --: is(timer, Optional(browsers.Timer)); is(running, Optional(results.Running))
		local go = function() end --: is(go, Function({}, {}))
		go = function()
			running = call(function(result)
				if is_over or result.is == "stopped" then return end
				if result.is == "done" then return told(result.value, nil) end
				if result.is ~= "not now" then return told(nil, results.why(result)) end
				timer = browser.setTimeout(function() go() end, result.again_in_ms or wait)
				wait = math.min(2 * wait, AGAIN_AT_MOST_MS)
			end)
		end
		go()
		return function()
			is_over = true
			browser.clearTimeout(timer)
			if running then running.stop() end
		end
	end
	--: is_function(patiently, { Function({ results.Told(T) }, { results.Running }), Function({ Optional(T), Optional(String) }, {}) }, { Stop })

	local function small(file, told)
		--: is(file, File); is(told, ToldAddress)
		return patiently(function(hear) return tiles.read_small(file, hear) end, function(content, why)
			if content then told(address_of(content), nil) else told(nil, why) end
		end)
	end
	--: is_function(small, { File, ToldAddress }, { Stop })

	local function read_tile(file, tile, told)
		--: is(file, File); is(tile, Tile); is(told, Function({ Optional(String), Optional(String) }, {}))
		local wanted = { file = file, tile = { step = tile.step, column = tile.column, row = tile.row, number = tile.number } } --: is(wanted, tiles_of.Wanted)
		return patiently(function(hear) return tiles.read_tile(wanted, hear) end, told)
	end
	--: is_function(read_tile, { File, Tile, Function({ Optional(String), Optional(String) }, {}) }, { Stop })

	local function whole(file, look, told)
		--: is(file, File); is(look, tiles_of.Look); is(told, ToldAddress)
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
	--: is_function(whole, { File, tiles_of.Look, ToldAddress }, { Stop })

	return { small = small, open = function(file, told)
		local stop = function() end --: is(stop, Stop)
		stop = patiently(function(hear) return tiles.look(file, hear) end, function(look, why)
			--: is(look, Optional(tiles_of.Look))
			if not look then return told(nil, why) end
			local width, height, count, has_alpha = look.width, look.height, look.count, look.has_alpha
			if look.is_small then
				stop = whole(file, look, function(address, trouble)
					if not address then return told(nil, trouble) end
					told({ width = width, height = height, count = count, has_alpha = has_alpha, finest = look.finest, address = address, tiles = nil, close = function() end, problem = look.problem, shows_preview = look.shows_preview }, nil)
				end)
				return
			end
			local last = steps.last(width, height)
			local of = stepped.new({ room = room, at_once = AT_ONCE, source = { width = width, height = height, count = count, has_alpha = has_alpha, finest = look.finest, get = function(tile, done)
				-- The one that lists have, too.
				if tile.step == last and tile.number == 0 then return small(file, done) end
				return read_tile(file, tile, function(content, trouble)
					if content then done(address_of(content), nil) else done(nil, trouble) end
				end)
			end, let_go = function(address) browser.URL.revokeObjectURL(address) end, bytes = function(tile)
				local at = steps.place(width, height, tile)
				return at.across * at.down * 4
			end } }) --: is(of, stepped.Stepped(String))
			told({ width = width, height = height, count = count, has_alpha = has_alpha, finest = look.finest, address = nil, tiles = of, close = function() of.stop() end, problem = look.problem, shows_preview = look.shows_preview }, nil)
		end)
		return function() stop() end
	end, fitting = function(file, wide, told)
		local is_over, stops = false, {} --: is(stops, List(Stop))
		stops[1] = patiently(function(hear) return tiles.look(file, hear) end, function(look, why)
			--: is(look, Optional(tiles_of.Look))
			if not look then return told(nil, why) end
			local width, height = look.width, look.height
			if look.is_small then return told({ address = address_at(file, look), width = width }, nil) end
			local last = steps.last(width, height)
			local step = steps.enough(last, math.min(1, wide / width), 1)
			while step < last and steps.size(width, step) * steps.size(height, step) > MOST_PIXELS do step = step + 1 end
			if step == last then
				stops[#stops + 1] = small(file, function(address, trouble)
					if address then told({ address = address, width = width }, nil) else told(nil, trouble) end
				end)
				return
			end
			local canvas = browser.OffscreenCanvas.new(steps.size(width, step), steps.size(height, step))
			local pen, wanted = canvas.getContext("2d"), steps.in_sight(width, height, step, { x = 0, y = 0, w = width, h = height }, 0)
			local left, at = #wanted, 0
			local function failed(trouble)
				--: is(trouble, Optional(String))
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
						if pen then pen.drawImage(bitmap, tile.column * steps.TILE, tile.row * steps.TILE) end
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
--: is_function(M.new, { Options }, { Pictures })

return M
