-- Encodes images for remote clients a few ms at a time, so that windows stay responsive, and caches the results.
local files = require("files.file")
local pixel_images = require("draw.pixel_image")
local results = require("results")

local M = {}

-- For all cached images together, which are some thousands.
local MAX_CACHED_BYTES = 64 * 1024 * 1024
-- How long encoding runs before other code can run.
local MAX_SLICE_MS = 4

--: EncodeImage = Function({ pixel_images.PixelImage, Optional(Function({}, {})) }, { String })
-- encode_jpeg(image, pause): Only gets opaque images.
--: EncodedImageCacheOptions = { event_loop = results.EventLoop, encode_jpeg = EncodeImage, encode_png = EncodeImage }
--: is_data_type(EncodedImageCacheOptions)
-- encode(image, callback): Encodes an opaque image as a JPEG and any other as a PNG.
-- encode_as_png(image, callback): Encodes without loss.
-- find_bytes(file, variant): Returns the bytes that were stored under this name for the file in its current state, or nil.
-- store_bytes(file, variant, bytes): Caches bytes.
--: EncodedImageCache = { encode = Function({ pixel_images.PixelImage, results.ResultCallback(String) }, { results.Operation }), encode_as_png = Function({ pixel_images.PixelImage, results.ResultCallback(String) }, { results.Operation }), find_bytes = Function({ files.File, String }, { Optional(String) }), store_bytes = Function({ files.File, String, String }, {}) }
--: CachedEncodedImage = { file = files.File, bytes = String }

function M.create_cache(options)
	--: is(options, EncodedImageCacheOptions)
	--: returns(EncodedImageCache)
	-- Two generations by cache key. When recent_images has half of the limit, it replaces older_images.
	local recent_images, older_images, recent_byte_count = {}, {}, 0
	--: is(recent_images, Map(String, CachedEncodedImage))
	--: is(older_images, Map(String, CachedEncodedImage))
	local function get_cache_key(file, variant)
		--: is(file, files.File)
		--: is(variant, String)
		--: returns(Optional(String))
		local size_bytes, changed_at_unix_seconds = file.size_bytes, file.changed_at_unix_seconds
		-- Without a size and a time, a changed file can't be detected.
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
	-- encode_image(pause): Returns the bytes.
	local function run_encoding(encode_image, callback)
		--: is(encode_image, Function({ Function({}, {}) }, { String }))
		--: is(callback, results.ResultCallback(String))
		--: returns(results.Operation)
		local bytes, has_ended = "", false
		local run_next_step = create_step_function(function(pause) bytes = encode_image(pause) end)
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
	local function encode(image, callback)
		--: is(image, pixel_images.PixelImage); is(callback, results.ResultCallback(String))
		--: returns(results.Operation)
		return run_encoding(function(pause)
			local is_opaque = true
			for i = 0, image.width * image.height - 1 do is_opaque = is_opaque and image.pixels:get(i) % 2 ^ 32 >= 0xFF000000 end
			return (is_opaque and options.encode_jpeg or options.encode_png)(image, pause)
		end, callback)
	end
	local function encode_as_png(image, callback)
		--: is(image, pixel_images.PixelImage); is(callback, results.ResultCallback(String))
		--: returns(results.Operation)
		return run_encoding(function(pause) return options.encode_png(image, pause) end, callback)
	end
	return { encode = encode, encode_as_png = encode_as_png, find_bytes = find_bytes, store_bytes = store_bytes }
end

return M
