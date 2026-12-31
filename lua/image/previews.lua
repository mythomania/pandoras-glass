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
local pictures = require("image.image")
local raster = require("draw.raster")
local results = require("results")
local source = require("video.video_source")

local M = {}

--: local Image = raster.Image
--: Keep = Function({ Optional(Image), Optional(pictures.ImageInfo), Function({ Optional(String) }, {}) }, {})
--: Found = { bytes = Optional(String), known = Optional(pictures.ImageInfo), has_failed = Boolean, side = Number, keep = Optional(Keep) }
--: PreviewCache = { find = Function({ String, Number, Function({ Found }, {}) }, {}), forget = Function({ String }, {}) }
-- known: of the picture itself, as image.image's Image has it in `of`.
--: Look = { picture = Optional(Image), text = Optional(String), image_info = Optional(pictures.ImageInfo) }
--: Small = Function({ String, Function({ results.ResultCallback(String) }, {}), Number, Function({ Optional(Look) }, {}) }, {})

--: Read = Function({ source.MediaSource, pictures.ImageReadOptions, pictures.ImageReadCallback }, { pictures.Request })

-- So much is told as the beginning.
local BEGINS = 4096

function M.wrap_with_cache(looks, path, small)
	--: is(looks, PreviewCache)
	--: is(path, String)
	--: is(small, Small)
	--: returns(Small)
	local function around(begins, read, side, callback)
		--: is(begins, String)
		--: is(read, Function({ results.ResultCallback(String) }, {}))
		--: is(side, Number)
		--: is(callback, Function({ Optional(Look) }, {}))
		local function of_kept(bytes, hear)
			--: is(bytes, String)
			--: is(hear, Function({ Optional(Look) }, {}))
			--: returns()
			local content = results.success(bytes) --: is(content, results.Result(String))
			small(bytes:sub(1, BEGINS), function(got) got(content) end, side, hear)
		end
		looks.find(path, side, function(found)
			local keep = found.keep
			local function make()
				if not keep then return small(begins, read, side, callback) end
				-- What small doesn't even want to read is only of another kind, and what couldn't be read now perhaps can be later.
				local was_read = false
				small(begins, function(hear)
					read(function(got)
						was_read = got.discriminator == "done"
						hear(got)
					end)
				end, found.side, function(look)
					local image = look and look.picture
					if not look and was_read then return keep(nil, nil, function() callback(nil) end) end
					if not image then return callback(look) end
					-- It wasn't made smaller, so making it again costs no more than reading what would be kept.
					if image.w < found.side and image.h < found.side then
						if image.w <= side and image.h <= side then return callback(look) end
						return small(begins, read, side, callback)
					end
					keep(image, look and look.image_info, function(bytes)
						if not bytes then return small(begins, read, side, callback) end
						of_kept(bytes, callback)
					end)
				end)
			end
			local bytes = found.bytes
			if found.has_failed then return callback(nil) end
			if not bytes then return make() end
			of_kept(bytes, function(look)
				-- It's damaged, or what small is for isn't a picture.
				if look and look.picture then callback(look) else make() end
			end)
		end)
	end
	--: is(around, Small)
	return around
end

-- As large as a list shows them, so that what was kept for one is found; and more than any that is kept.
local ASKED, MOST = 320, 1024

function M.read_cached_preview(looks, path, read_picture, callback)
	--: is(looks, PreviewCache)
	--: is(path, String)
	--: is(read_picture, Read)
	--: is(callback, Function({ Optional(Image), Optional(pictures.ImageInfo) }, {}))
	--: returns()
	looks.find(path, ASKED, function(found)
		local bytes = found.bytes
		if not bytes then return callback(nil, nil) end
		read_picture({ bytes = bytes }, { max_output_size = { width = MOST, height = MOST } }, function(image) callback(image, image and found.known) end)
	end)
end

return M
