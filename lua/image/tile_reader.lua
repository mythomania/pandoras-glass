-- Implements the ImageTileReader of image.tiles for files on this computer.
local files = require("files.file")
local image_reader = require("image.image_reader")
local format_detection = require("media.format_detection")
local results = require("results")
local video_source = require("video.media_source")
local mipmap_tiles = require("image.mipmap_tiles")
local image_tiles = require("image.tiles")
local encoded_image_cache = require("image.encoded_image_cache")

local M = {}

-- The media types of the formats that all browsers support, by the format name of an OpenImage.
local BROWSER_MEDIA_TYPES = { mjpeg = "image/jpeg", png = "image/png", apng = "image/png", gif = "image/gif", webp = "image/webp", webp_anim = "image/webp", bmp = "image/bmp", av1 = "image/avif", svg = "image/svg+xml" } --: is(BROWSER_MEDIA_TYPES, Map(String, String))
-- A browser decodes the whole file, so files with more pixels are shown in tiles.
local MAX_DISPLAYED_FILE_PIXELS = 2 ^ 25
-- read_small returns the file itself unless the tile has less than this part of its bytes.
local MIN_SIZE_REDUCTION = 0.8
-- Clients may only know the names of files, so they can request any file. Files with an unrecognized format are opened up to this size,
-- because some image formats have no signature.
local MAX_UNRECOGNIZED_BYTES = 2 ^ 24
-- How long an image stays open for further requests, and how many do. Each may use one of the four decoder processes, which windows also
-- need.
local UNUSED_IMAGE_LIFETIME_MS, MAX_OPEN_IMAGES = 10000, 2

--: ImageTileReaderOptions = { event_loop = results.EventLoop, open_image = Function({ video_source.MediaSource, image_reader.ImageOpenedCallback }, { image_reader.Request }), encoded_image_cache = encoded_image_cache.EncodedImageCache }
--: is_data_type(ImageTileReaderOptions)
-- user_count: The number of current users. request_count: The number of requests so far.
--: CachedOpenImage = { file = files.File, open_image = Optional(image_reader.OpenImage), file_bytes = String, user_count = Number, request_count = Number, is_evicted = Boolean, waiting_callbacks = List(Function({ results.Result(CachedOpenImage) }, {})) }

function M.create_tile_reader(options)
	--: is(options, ImageTileReaderOptions)
	--: returns(image_tiles.ImageTileReader)
	local image_cache, schedule, open_images = options.encoded_image_cache, options.event_loop.schedule, {}
	--: is(open_images, List(CachedOpenImage))

	local function evict(cached_image)
		--: is(cached_image, CachedOpenImage)
		--: returns()
		for i = #open_images, 1, -1 do if open_images[i] == cached_image then table.remove(open_images, i) end end
		cached_image.is_evicted = true
		local open_image = cached_image.open_image
		if open_image and cached_image.user_count == 0 then
			cached_image.open_image = nil
			open_image:close()
		end
	end
	local function release(cached_image)
		--: is(cached_image, CachedOpenImage)
		--: returns()
		cached_image.user_count = cached_image.user_count - 1
		if cached_image.is_evicted then return evict(cached_image) end
		local request_count = cached_image.request_count
		schedule(function() if cached_image.user_count == 0 and cached_image.request_count == request_count then evict(cached_image) end end, UNUSED_IMAGE_LIFETIME_MS)
	end
	-- Calls callback(result) with the CachedOpenImage, which the caller has to release.
	local function acquire_open_image(file, callback)
		--: is(file, files.File)
		--: is(callback, results.ResultCallback(CachedOpenImage))
		--: returns()
		local size_bytes, changed_at_unix_seconds = file.size_bytes, file.changed_at_unix_seconds
		for i, cached_image in ipairs(open_images) do
			local is_same_file = cached_image.file.is_same_as(file)
			if is_same_file and size_bytes and changed_at_unix_seconds and cached_image.file.size_bytes == size_bytes and cached_image.file.changed_at_unix_seconds == changed_at_unix_seconds then
				table.remove(open_images, i)
				open_images[#open_images + 1] = cached_image
				cached_image.request_count, cached_image.user_count = cached_image.request_count + 1, cached_image.user_count + 1
				if cached_image.open_image then
					schedule(function() callback(results.success(cached_image)) end, 0)
				else
					cached_image.waiting_callbacks[#cached_image.waiting_callbacks + 1] = callback
				end
				return
			end
		end
		local new_image = { file = file, open_image = nil, file_bytes = "", user_count = 1, request_count = 1, is_evicted = false, waiting_callbacks = { callback } }
		--: is(new_image, CachedOpenImage)
		open_images[#open_images + 1] = new_image
		if #open_images > MAX_OPEN_IMAGES and open_images[1] then evict(open_images[1]) end
		local function report_result(result)
			--: is(result, results.Result(CachedOpenImage))
			--: returns()
			local waiting_callbacks = new_image.waiting_callbacks
			new_image.waiting_callbacks = {}
			if result.discriminator == "done" then
				-- Each caller releases it.
			else
				new_image.user_count = 0
				evict(new_image)
			end
			for _, waiting_callback in ipairs(waiting_callbacks) do waiting_callback(result) end
		end
		file.read_part({ from_byte = 0, byte_count = format_detection.MAX_BYTES }, function(first_bytes)
			if first_bytes.discriminator ~= "done" then return report_result(first_bytes) end
			if not format_detection.detect_image_format(first_bytes.value) and (format_detection.detect_video_format(first_bytes.value) or (size_bytes or 0) > MAX_UNRECOGNIZED_BYTES) then return report_result(results.failed("This isn't an image.")) end
			file.read(function(file_content)
				if file_content.discriminator ~= "done" then return report_result(file_content) end
				new_image.file_bytes = file_content.value
				options.open_image({ bytes = file_content.value }, function(open_image, error_message)
					if not open_image then return report_result(results.failed(error_message or "The image can't be read.")) end
					new_image.open_image = open_image
					report_result(results.success(new_image))
				end)
			end)
		end)
	end
	-- Opens the image, runs run_operation, and releases the image. Canceling reports "stopped" at once, but keeps the image open for the
	-- next request.
	local function run_with_open_image(file, callback, run_operation)
		--: is(file, files.File)
		--: is(callback, results.ResultCallback(T))
		--: is(run_operation, Function({ image_reader.OpenImage, String, results.OperationSequence, results.ResultCallback(T) }, {}))
		--: returns(results.Operation)
		local operation_sequence, has_ended = results.create_operation_sequence(), false
		local function report_result(result)
			--: is(result, results.Result(T))
			--: returns()
			if has_ended then return end
			has_ended = true
			callback(result)
		end
		operation_sequence.set_current_operation({ cancel = function() schedule(function() report_result({ discriminator = "stopped" }) end, 0) end })
		acquire_open_image(file, function(acquired_image)
			if acquired_image.discriminator ~= "done" then return report_result(acquired_image) end
			local cached_image = acquired_image.value
			local open_image = cached_image.open_image
			if has_ended or not open_image then return release(cached_image) end
			run_operation(open_image, cached_image.file_bytes, operation_sequence, function(result)
				release(cached_image)
				report_result(result)
			end)
		end)
		return operation_sequence.operation
	end

	local function should_display_file(open_image, size_bytes)
		--: is(open_image, image_reader.OpenImage)
		--: is(size_bytes, Number)
		--: returns(Boolean)
		-- For an extracted image, the browser would get the outer file.
		if not BROWSER_MEDIA_TYPES[open_image.format] or open_image.is_extracted then return false end
		-- Browsers can play animations, and tiles of each frame would be much larger.
		return open_image.frame_count > 1 or size_bytes <= mipmap_tiles.MAX_DISPLAYED_FILE_BYTES and (open_image.finest_mipmap_level < 0 or open_image.width * open_image.height <= MAX_DISPLAYED_FILE_PIXELS)
	end

	local function read_info(file, callback)
		--: is(file, files.File)
		--: is(callback, results.ResultCallback(image_tiles.TiledImageInfo))
		--: returns(results.Operation)
		return run_with_open_image(file, callback, function(open_image, file_bytes, _, report_result)
			local display_warning = open_image.display_warning
			local tiled_image_info = { width = open_image.width, height = open_image.height, frame_count = open_image.frame_count, has_alpha = open_image.has_alpha, should_display_file = should_display_file(open_image, #file_bytes), media_type = BROWSER_MEDIA_TYPES[open_image.format] or "", finest_mipmap_level = open_image.finest_mipmap_level, display_warning = display_warning and display_warning:sub(1, 1):upper() .. display_warning:sub(2) .. "." or nil, shows_preview = open_image.shows_preview }
			--: is(tiled_image_info, image_tiles.TiledImageInfo)
			report_result(results.success(tiled_image_info))
		end)
	end

	-- tile: nil for the whole image as a single tile.
	local function read_encoded_tile(file, tile, cache_key, callback)
		--: is(file, files.File)
		--: is(tile, Optional(image_tiles.Tile))
		--: is(cache_key, String)
		--: is(callback, results.ResultCallback(results.Content(String)))
		--: returns(results.Operation)
		local cached_bytes = image_cache.find_bytes(file, cache_key)
		if cached_bytes then return results.deliver_later(options.event_loop, callback, results.success(cached_bytes)) end
		return run_with_open_image(file, callback, function(open_image, file_bytes, operation_sequence, report_result)
			local width, height = open_image.width, open_image.height
			local whole_image_tile = { mipmap_level = mipmap_tiles.get_coarsest_level(width, height), column = 0, row = 0, frame_number = 0 } --: is(whole_image_tile, image_tiles.Tile)
			-- Render vector images as sharply as fits into one tile.
			while whole_image_tile.mipmap_level > open_image.finest_mipmap_level and mipmap_tiles.get_side_length_at_level(math.max(width, height), whole_image_tile.mipmap_level - 1) <= mipmap_tiles.TILE_SIDE_PX do whole_image_tile.mipmap_level = whole_image_tile.mipmap_level - 1 end
			local requested_tile = tile or whole_image_tile
			local mipmap_level = requested_tile.mipmap_level
			local does_tile_exist = mipmap_level >= open_image.finest_mipmap_level and mipmap_level <= mipmap_tiles.get_coarsest_level(width, height) and mipmap_level % 1 == 0 and requested_tile.frame_number >= 0 and requested_tile.frame_number < open_image.frame_count and requested_tile.frame_number % 1 == 0
				and requested_tile.column >= 0 and requested_tile.row >= 0 and requested_tile.column % 1 == 0 and requested_tile.row % 1 == 0
				and requested_tile.column * mipmap_tiles.TILE_SIDE_PX < mipmap_tiles.get_side_length_at_level(width, mipmap_level) and requested_tile.row * mipmap_tiles.TILE_SIDE_PX < mipmap_tiles.get_side_length_at_level(height, mipmap_level)
			if not does_tile_exist then return report_result(results.failed("This tile doesn't exist.")) end
			local tile_placement, has_ended = mipmap_tiles.get_tile_placement(width, height, requested_tile), false
			local read_request = open_image:read({ frame_number = requested_tile.frame_number, crop_rectangle = { x = tile_placement.x, y = tile_placement.y, width = math.min(tile_placement.width, width - tile_placement.x), height = math.min(tile_placement.height, height - tile_placement.y) },
				output_size = { width = tile_placement.tile_width_px, height = tile_placement.tile_height_px }, should_average_pixels = true }, function(image, error_message)
				if has_ended then return end
				has_ended = true
				if not image then return report_result(results.failed(error_message or "The image can't be read.")) end
				operation_sequence.set_current_operation(image_cache.encode(image, function(encoding_result)
					if encoding_result.discriminator == "done" then
						local encoded_bytes = encoding_result.value
						if not tile and BROWSER_MEDIA_TYPES[open_image.format] and not open_image.is_extracted and open_image.finest_mipmap_level == 0 and open_image.frame_count == 1 and #encoded_bytes >= MIN_SIZE_REDUCTION * #file_bytes then encoded_bytes = file_bytes end
						image_cache.store_bytes(file, cache_key, encoded_bytes)
						return report_result(results.success(encoded_bytes))
					end
					report_result(encoding_result)
				end))
			end)
			operation_sequence.set_current_operation({ cancel = function()
				if has_ended then return end
				has_ended = true
				read_request:cancel()
				report_result({ discriminator = "stopped" })
			end })
		end)
	end

	return { read_info = read_info, read_small = function(file, callback) return read_encoded_tile(file, nil, "small", callback) end, read_tile = function(tile_request, callback)
		return read_encoded_tile(tile_request.file, tile_request.tile, mipmap_tiles.get_tile_key(tile_request.tile), callback)
	end }
end

return M
