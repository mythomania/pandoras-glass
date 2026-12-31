-- Makes the tiles of image.tiles.
--
--   making_tiles.new({ tools, open_picture (linux.system's), written (image.encoded_image_cache) }) -> a Tiles
local files = require("files.file")
local picture = require("image.image")
local recognizing = require("media.format_detection")
local results = require("results")
local source = require("video.video_source")
local steps = require("image.mipmap_tiles")
local tiles = require("image.tiles")
local writtens = require("image.encoded_image_cache")

local M = {}

-- What every browser shows, by what a Picture calls it, and its media type.
local SHOWN = { mjpeg = "image/jpeg", png = "image/png", apng = "image/png", gif = "image/gif", webp = "image/webp", webp_anim = "image/webp", bmp = "image/bmp", av1 = "image/avif", svg = "image/svg+xml" } --: is(SHOWN, Map(String, String))
-- Up to so many pixels, a file of steps.SMALL is shown itself, as a browser decodes all of it.
local SMALL_PIXELS = 2 ^ 25
-- A small look is taken where it has less than this part of the bytes of the file.
local CLEARLY = 0.8
-- Bytes. Anything can be asked for, as whoever asks may only know names. What doesn't begin like a picture is tried nevertheless, as some formats have nothing that says so, but only up to this size.
local MOST_UNKNOWN = 2 ^ 24
-- For how long a picture stays open for its next tile (ms), and how many do. Each can have one of the four processes that the windows also need.
local STAYS_MS, MOST_OPEN = 10000, 2

--: Tools = { event_loop = results.EventLoop, open_picture = Function({ source.MediaSource, picture.ImageOpenedCallback }, { picture.Request }), encoded_image_cache = writtens.EncodedImageCache }
-- users: how many use it now; asked: how often it was asked for
--: Open = { file = files.File, picture = Optional(picture.Picture), content = String, users = Number, asked = Number, is_gone = Boolean, waiting = List(Function({ results.Result(Open) }, {})) }

function M.new(o)
	--: is(o, Tools)
	--: returns(tiles.Tiles)
	local written, wake, all = o.encoded_image_cache, o.event_loop.schedule, {}
	--: is(all, List(Open))

	local function let_go(one)
		--: is(one, Open)
		--: returns()
		for i = #all, 1, -1 do if all[i] == one then table.remove(all, i) end end
		one.is_gone = true
		local opened = one.picture
		if opened and one.users == 0 then
			one.picture = nil
			opened:close()
		end
	end
	local function done_with(one)
		--: is(one, Open)
		--: returns()
		one.users = one.users - 1
		if one.is_gone then return let_go(one) end
		local asked = one.asked
		wake(function() if one.users == 0 and one.asked == asked then let_go(one) end end, STAYS_MS)
	end
	-- told gets the open one, which is to be given back with done_with.
	local function open(file, callback)
		--: is(file, files.File)
		--: is(callback, results.ResultCallback(Open))
		--: returns()
		local size, changed_at = file.size_bytes, file.changed_at_unix_seconds
		for i, one in ipairs(all) do
			local is_same = one.file.is_same_as(file)
			if is_same and size and changed_at and one.file.size_bytes == size and one.file.changed_at_unix_seconds == changed_at then
				table.remove(all, i)
				all[#all + 1] = one
				one.asked, one.users = one.asked + 1, one.users + 1
				if one.picture then
					wake(function() callback(results.success(one)) end, 0)
				else
					one.waiting[#one.waiting + 1] = callback
				end
				return
			end
		end
		local new = { file = file, picture = nil, content = "", users = 1, asked = 1, is_gone = false, waiting = { callback } }
		--: is(new, Open)
		all[#all + 1] = new
		if #all > MOST_OPEN and all[1] then let_go(all[1]) end
		local function tell(result)
			--: is(result, results.Result(Open))
			--: returns()
			local waiting = new.waiting
			new.waiting = {}
			if result.discriminator == "done" then
				-- Whoever asked gives it back.
			else
				new.users = 0
				let_go(new)
			end
			for _, one in ipairs(waiting) do one(result) end
		end
		file.read_part({ from_byte = 0, count_bytes = recognizing.MOST_BYTES }, function(begins)
			if begins.discriminator ~= "done" then return tell(begins) end
			if not recognizing.picture(begins.value) and (recognizing.film(begins.value) or (size or 0) > MOST_UNKNOWN) then return tell(results.failed("This isn't an image.")) end
			file.read(function(got)
				if got.discriminator ~= "done" then return tell(got) end
				new.content = got.value
				o.open_picture({ bytes = got.value }, function(opened, error_message)
					if not opened then return tell(results.failed(error_message or "The image can't be read.")) end
					new.picture = opened
					tell(results.success(new))
				end)
			end)
		end)
	end
	-- Whoever stops it hears so at once, and what was opened for it can still be good for the next.
	local function with(file, callback, run)
		--: is(file, files.File)
		--: is(callback, results.ResultCallback(T))
		--: is(run, Function({ picture.Picture, String, results.OperationSequence, results.ResultCallback(T) }, {}))
		--: returns(results.Operation)
		local operation_sequence, is_over = results.create_operation_sequence(), false
		local function tell(result)
			--: is(result, results.Result(T))
			--: returns()
			if is_over then return end
			is_over = true
			callback(result)
		end
		operation_sequence.set_current_operation({ cancel = function() wake(function() tell({ discriminator = "stopped" }) end, 0) end })
		open(file, function(got)
			if got.discriminator ~= "done" then return tell(got) end
			local one = got.value
			local opened = one.picture
			if is_over or not opened then return done_with(one) end
			run(opened, one.content, operation_sequence, function(result)
				done_with(one)
				tell(result)
			end)
		end)
		return operation_sequence.operation
	end

	local function is_shown(opened, size)
		--: is(opened, picture.Picture)
		--: is(size, Number)
		--: returns(Boolean)
		-- Of an image inside another file, a browser would get that file.
		if not SHOWN[opened.format] or opened.is_extracted then return false end
		-- A browser plays what moves, and a tile of each of its pictures would be far more.
		return opened.frame_count > 1 or size <= steps.MAX_DISPLAYED_FILE_BYTES and (opened.finest_mipmap_level < 0 or opened.width * opened.height <= SMALL_PIXELS)
	end

	local function look(file, callback)
		--: is(file, files.File)
		--: is(callback, results.ResultCallback(tiles.TiledImageInfo))
		--: returns(results.Operation)
		return with(file, callback, function(opened, content, _, tell)
			local problem = opened.display_warning
			local seen = { width = opened.width, height = opened.height, frame_count = opened.frame_count, has_alpha = opened.has_alpha, should_display_file = is_shown(opened, #content), media_type = SHOWN[opened.format] or "", finest_mipmap_level = opened.finest_mipmap_level, display_warning = problem and problem:sub(1, 1):upper() .. problem:sub(2) .. "." or nil, shows_preview = opened.shows_preview }
			--: is(seen, tiles.TiledImageInfo)
			tell(results.success(seen))
		end)
	end

	-- keeps: what it's kept as.
	local function read(file, tile, keeps, callback)
		--: is(file, files.File)
		--: is(tile, Optional(tiles.Tile))
		--: is(keeps, String)
		--: is(callback, results.ResultCallback(results.Content(String)))
		--: returns(results.Operation)
		local there = written.find_bytes(file, keeps)
		if there then return results.deliver_later(o.event_loop, callback, results.success(there)) end
		return with(file, callback, function(opened, content, operation_sequence, tell)
			local w, h = opened.width, opened.height
			local all_of_it = { mipmap_level = steps.get_coarsest_level(w, h), column = 0, row = 0, frame_number = 0 } --: is(all_of_it, tiles.Tile)
			-- Without pixels, it's as sharp in a list as that needs.
			while all_of_it.mipmap_level > opened.finest_mipmap_level and steps.get_side_length_at_level(math.max(w, h), all_of_it.mipmap_level - 1) <= steps.TILE_SIDE_PX do all_of_it.mipmap_level = all_of_it.mipmap_level - 1 end
			local one = tile or all_of_it
			local step = one.mipmap_level
			local is_there = step >= opened.finest_mipmap_level and step <= steps.get_coarsest_level(w, h) and step % 1 == 0 and one.frame_number >= 0 and one.frame_number < opened.frame_count and one.frame_number % 1 == 0
				and one.column >= 0 and one.row >= 0 and one.column % 1 == 0 and one.row % 1 == 0
				and one.column * steps.TILE_SIDE_PX < steps.get_side_length_at_level(w, step) and one.row * steps.TILE_SIDE_PX < steps.get_side_length_at_level(h, step)
			if not is_there then return tell(results.failed("This tile doesn't exist.")) end
			local at, is_over = steps.get_tile_placement(w, h, one), false
			local request = opened:read({ frame_number = one.frame_number, crop_rectangle = { x = at.x, y = at.y, width = math.min(at.w, w - at.x), height = math.min(at.h, h - at.y) },
				output_size = { width = at.tile_width_px, height = at.tile_height_px }, should_average_pixels = true }, function(image, error_message)
				if is_over then return end
				is_over = true
				if not image then return tell(results.failed(error_message or "The image can't be read.")) end
				operation_sequence.set_current_operation(written.write(image, function(made)
					if made.discriminator == "done" then
						local bytes = made.value
						if not tile and SHOWN[opened.format] and not opened.is_extracted and opened.finest_mipmap_level == 0 and opened.frame_count == 1 and #bytes >= CLEARLY * #content then bytes = content end
						written.store_bytes(file, keeps, bytes)
						return tell(results.success(bytes))
					end
					tell(made)
				end))
			end)
			operation_sequence.set_current_operation({ cancel = function()
				if is_over then return end
				is_over = true
				request:cancel()
				tell({ discriminator = "stopped" })
			end })
		end)
	end

	return { read_info = look, read_small = function(file, callback) return read(file, nil, "small", callback) end, read_tile = function(tile_request, callback)
		return read(tile_request.file, tile_request.tile, steps.get_tile_key(tile_request.tile), callback)
	end }
end

return M
