-- Small looks of what is on a disk, such as pictures and films, kept there, so that they aren't made again after each start. How a system keeps them is its own: image.thumbnails has
-- what the file managers of Linux share.
--
--   Looks: find(path, side, told): told(Found), as the file is now. side: how large it's shown at most (device pixels). forget(path): the file is gone for good, and so are its small
--     looks, whoever made them
--   Found: bytes: a file with a picture, at least 3/4 as large as asked for, or as the picture itself; any program may have written it. nil: there is none. known: what of the picture itself was known when
--     it was made, for image.image's open; nil: nobody noted it. has_failed: it's known that none can be made.
--     side: how large one should be that is kept. keep(image, known, told): this is one, of the file as it was when it was found; nil: none can be made. told(bytes): as they are kept, also if they
--     couldn't be. keep is nil where nothing may be left behind, such as of what is only open or plugged in for now
--
--   looks.around(looks, path, small) -> a function like small, which has what is kept, and keeps what small makes. small(begins, read, side, told): of content that begins so
--     and that read gets. It gets what is kept as such content too, so foreign bytes are only read where all others are
--   looks.first(looks, path, read_picture, told): what is kept already, to be seen until the picture itself is there (image.large_image's say_first): told(image or nil). It makes none, and has the
--     Known beside it if there is one: told(image, known).
--     read_picture: linux.system's
local image_reader = require("image.image")
local raster = require("draw.raster")
local results = require("results")
local video_source = require("video.video_source")

local M = {}

--: local Image = raster.Image
--: StorePreview = Function({ Optional(Image), Optional(image_reader.ImageInfo), Function({ Optional(String) }, {}) }, {})
--: CachedPreview = { bytes = Optional(String), image_info = Optional(image_reader.ImageInfo), has_failed = Boolean, requested_side_px = Number, store_preview = Optional(StorePreview) }
--: PreviewCache = { find_preview = Function({ String, Number, Function({ CachedPreview }, {}) }, {}), forget_previews = Function({ String }, {}) }
-- known: of the picture itself, as image.image's Image has it in `of`.
--: CreatedPreview = { preview_image = Optional(Image), preview_text = Optional(String), image_info = Optional(image_reader.ImageInfo) }
--: CreatePreview = Function({ String, Function({ results.ResultCallback(String) }, {}), Number, Function({ Optional(CreatedPreview) }, {}) }, {})

--: ReadImage = Function({ video_source.MediaSource, image_reader.ImageReadOptions, image_reader.ImageReadCallback }, { image_reader.Request })

-- So much is told as the beginning.
local FIRST_BYTES = 4096

function M.wrap_with_cache(preview_cache, path, create_preview)
	--: is(preview_cache, PreviewCache)
	--: is(path, String)
	--: is(create_preview, CreatePreview)
	--: returns(CreatePreview)
	local function create_cached_preview(first_bytes, read_content, side_px, callback)
		--: is(first_bytes, String)
		--: is(read_content, Function({ results.ResultCallback(String) }, {}))
		--: is(side_px, Number)
		--: is(callback, Function({ Optional(CreatedPreview) }, {}))
		local function create_preview_from_cached(bytes, preview_callback)
			--: is(bytes, String)
			--: is(preview_callback, Function({ Optional(CreatedPreview) }, {}))
			--: returns()
			local content = results.success(bytes) --: is(content, results.Result(String))
			create_preview(bytes:sub(1, FIRST_BYTES), function(content_callback) content_callback(content) end, side_px, preview_callback)
		end
		preview_cache.find_preview(path, side_px, function(cached_preview)
			local store_preview = cached_preview.store_preview
			local function create_and_store_preview()
				if not store_preview then return create_preview(first_bytes, read_content, side_px, callback) end
				-- What small doesn't even want to read is only of another kind, and what couldn't be read now perhaps can be later.
				local has_read_content = false
				create_preview(first_bytes, function(content_callback)
					read_content(function(content_result)
						has_read_content = content_result.discriminator == "done"
						content_callback(content_result)
					end)
				end, cached_preview.requested_side_px, function(file_preview)
					local preview_image = file_preview and file_preview.preview_image
					if not file_preview and has_read_content then return store_preview(nil, nil, function() callback(nil) end) end
					if not preview_image then return callback(file_preview) end
					-- It wasn't made smaller, so making it again costs no more than reading what would be kept.
					if preview_image.w < cached_preview.requested_side_px and preview_image.h < cached_preview.requested_side_px then
						if preview_image.w <= side_px and preview_image.h <= side_px then return callback(file_preview) end
						return create_preview(first_bytes, read_content, side_px, callback)
					end
					store_preview(preview_image, file_preview and file_preview.image_info, function(bytes)
						if not bytes then return create_preview(first_bytes, read_content, side_px, callback) end
						create_preview_from_cached(bytes, callback)
					end)
				end)
			end
			local bytes = cached_preview.bytes
			if cached_preview.has_failed then return callback(nil) end
			if not bytes then return create_and_store_preview() end
			create_preview_from_cached(bytes, function(file_preview)
				-- It's damaged, or what small is for isn't a picture.
				if file_preview and file_preview.preview_image then callback(file_preview) else create_and_store_preview() end
			end)
		end)
	end
	--: is(create_cached_preview, CreatePreview)
	return create_cached_preview
end

-- As large as a list shows them, so that what was kept for one is found; and more than any that is kept.
local REQUESTED_SIDE_PX, MAX_PREVIEW_SIDE_PX = 320, 1024

function M.read_cached_preview(preview_cache, path, read_image, callback)
	--: is(preview_cache, PreviewCache)
	--: is(path, String)
	--: is(read_image, ReadImage)
	--: is(callback, Function({ Optional(Image), Optional(image_reader.ImageInfo) }, {}))
	--: returns()
	preview_cache.find_preview(path, REQUESTED_SIDE_PX, function(cached_preview)
		local bytes = cached_preview.bytes
		if not bytes then return callback(nil, nil) end
		read_image({ bytes = bytes }, { max_output_size = { width = MAX_PREVIEW_SIDE_PX, height = MAX_PREVIEW_SIDE_PX } }, function(image) callback(image, image and cached_preview.image_info) end)
	end)
end

return M
