-- Pictures as files for who is far away, written a few ms at a time, as windows would stand still for it; and those written last, so that one that is asked for again
-- isn't made again.
--
--   written.new({ tools, write_jpeg, write_png }) -> Written. write_jpeg, write_png: as image.jpeg_file and draw.png_file make them; only what is opaque gets to
--     write_jpeg
--   write(image, told, is_exact) -> a Running: told(bytes), later. is_exact: as a PNG, also if it's opaque
--   find(file, what) -> the bytes that were kept as `what` of this file, or nil. keep(file, what, bytes)
local files = require("files.file")
local raster = require("draw.raster")
local results = require("results")

local M = {}

-- Of all that are kept (bytes): some thousands.
local MAX_CACHED_BYTES = 64 * 1024 * 1024
-- For how long it writes until the program can do something else (ms).
local MAX_SLICE_MS = 4

--: EncodeImage = Function({ raster.Image, Optional(Function({}, {})) }, { String })
--: EncodedImageCacheOptions = { event_loop = results.EventLoop, encode_jpeg = EncodeImage, encode_png = EncodeImage }
--: EncodedImageCache = { encode = Function({ raster.Image, results.ResultCallback(String), Optional(Boolean) }, { results.Operation }), find_bytes = Function({ files.File, String }, { Optional(String) }), store_bytes = Function({ files.File, String, String }, {}) }
--: CachedEncodedImage = { file = files.File, bytes = String }

function M.create_cache(options)
	--: is(options, EncodedImageCacheOptions)
	--: returns(EncodedImageCache)
	-- By size and time of the file, and by what of it; those in `before` are forgotten when `now` is half full.
	local recent_images, older_images, recent_byte_count = {}, {}, 0
	--: is(recent_images, Map(String, CachedEncodedImage))
	--: is(older_images, Map(String, CachedEncodedImage))
	local function get_cache_key(file, variant)
		--: is(file, files.File)
		--: is(variant, String)
		--: returns(Optional(String))
		local size_bytes, changed_at_unix_seconds = file.size_bytes, file.changed_at_unix_seconds
		-- Otherwise nobody knows whether it's still what it was made from.
		return size_bytes and changed_at_unix_seconds and ("%d %.17g %s"):format(size_bytes, changed_at_unix_seconds, variant) or nil
	end
	local function add_recent_image(cache_key, cached_image)
		--: is(cache_key, String)
		--: is(cached_image, CachedEncodedImage)
		--: returns()
		if recent_byte_count + #cached_image.bytes > MAX_CACHED_BYTES / 2 then older_images, recent_images, recent_byte_count = recent_images, {}, 0 end
		recent_images[cache_key], recent_byte_count = cached_image, recent_byte_count + #cached_image.bytes
	end
	local function find_bytes(file, variant)
		--: is(file, files.File)
		--: is(variant, String)
		--: returns(Optional(String))
		local cache_key = get_cache_key(file, variant)
		local cached_image = cache_key and (recent_images[cache_key] or older_images[cache_key])
		if not cache_key or not cached_image then return nil end
		local is_same_file = cached_image.file.is_same_as(file)
		if not is_same_file then return nil end
		if not recent_images[cache_key] then add_recent_image(cache_key, cached_image) end
		return cached_image.bytes
	end
	local function store_bytes(file, variant, bytes)
		--: is(file, files.File)
		--: is(variant, String)
		--: is(bytes, String)
		--: returns()
		local cache_key = get_cache_key(file, variant)
		if cache_key then add_recent_image(cache_key, { file = file, bytes = bytes }) end
	end
	local function encode(image, callback, is_exact)
		--: is(is_exact, Optional(Boolean))
		--: is(image, raster.Image)
		--: is(callback, results.ResultCallback(String))
		--: returns(results.Operation)
		local bytes, has_ended = "", false
		local run_next_step = create_step_function(function(pause)
			local is_opaque = not is_exact
			for i = 0, image.w * image.h - 1 do is_opaque = is_opaque and image.px:get(i) % 2 ^ 32 >= 0xFF000000 end
			bytes = (is_opaque and options.encode_jpeg or options.encode_png)(image, pause)
		end)
		local function run_slice()
			if has_ended then return end
			local slice_end_ms = options.event_loop.now_ms() + MAX_SLICE_MS
			while not run_next_step() do
				if options.event_loop.now_ms() >= slice_end_ms then return options.event_loop.schedule(run_slice, 0) end
			end
			has_ended = true
			callback(results.success(bytes))
		end
		options.event_loop.schedule(run_slice, 0)
		return { cancel = function()
			if has_ended then return end
			has_ended = true
			options.event_loop.schedule(function() callback({ discriminator = "stopped" }) end, 0)
		end }
	end
	return { encode = encode, find_bytes = find_bytes, store_bytes = store_bytes }
end

return M
