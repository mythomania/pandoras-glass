-- Saving pictures: the same tests for each impl of media.saving's PictureSaver. What was saved is read by ImageMagick, and by this repository's library. MAGICK and FFMPEG say where the
-- programs are.
local images = require("media.images")
local neighbors = require("neighbors")
local painting = require("media.painting")
local savers = require("media.picture_savers")
local workshops = require("media.workshop")
local support = ...
local memory, eq = support.memory, support.eq

local function shop(world, name, variable)
	local path, own = world.need(name, variable), world.directory()
	return workshops.new({ tools = world.tools, program = assert(world.shut_in_commands().open(path)), place = world.shut_in_commands().place(own.path, "write"), folder = world.folder(own.path), environment = {} })
end
local function finder(world) return require("media.own_finder")(world.tools, memory).pictures end
local IMPLS, CHECKS = {}, {}
function IMPLS.of_imagemagick(world) return savers.with_imagemagick(shop(world, "magick", "MAGICK"), memory, finder(world)) end
function IMPLS.of_ffmpeg(world) return savers.with_ffmpeg(shop(world, "ffmpeg", "FFMPEG"), memory, finder(world)) end

local function image_of(width, height, at)
	local image = images.new(memory, { left_px = 0, top_px = 0, width_px = width, height_px = height })
	for y = 0, height - 1 do
		for x = 0, width - 1 do for channel, value in ipairs({ at(x, y) }) do image.values:set((y * width + x) * 4 + channel - 1, value) end end
	end
	return image
end
-- Smooth, with some detail, in steps of 8 bits or finer.
local function photo(step, opacity)
	return image_of(120, 80, function(x, y)
		local function value(v) return math.floor(math.max(0, math.min(1, v)) * 65535 / step + 0.5) * step end
		local detail = 0.05 * math.sin(x * 1.3) * math.sin(y * 0.9)
		return value(0.5 + 0.4 * math.sin(x / 20) + detail), value(y / 80 + detail), value(0.6 - x / 300 + detail), opacity and value(opacity(x, y)) or 65535
	end)
end
local function format_of(saver, name) for _, one in ipairs(saver.formats) do if one.name == name then return one end end end
local function save(world, saver, image, name, quality, about) return world.value(function(told) return saver.save({ image = image, format = format_of(saver, name), quality = quality, about = about or {} }, told) end) end
local function read(world, content, ending)
	local own = world.directory()
	own.write("saved." .. ending, content)
	local file = world.value(function(told) return require("folders.folder").find(world.folder(own.path), "saved." .. ending, told) end).file
	local opened = world.value(function(told) return require("media.magick_opener")(shop(world, "magick", "MAGICK"), memory).open(file, told) end).value
	return world.value(function(told) return painting.paint({ tools = world.tools, memory = memory, painter = require("media.own_painter")(world.tools, memory, nil) }, { picture = opened.picture, scale = 1, at_seconds = 0 }, told) end), opened
end

function CHECKS.exactly(world, saver)
	local fine = photo(1, function(x) return x / 119 end)
	for _, format in ipairs(saver.formats) do
		if format.can_be_exact then
			local image = format.bits == 16 and fine or photo(257, function(x) return math.floor(x / 119 * 255 + 0.5) / 255 end)
			local both = save(world, saver, image, format.name, { is = "exact" })
			eq(#both.losses, 0, format.name)
			eq(images.difference(read(world, both.value, format.ending), image).largest, 0, saver.name .. ", " .. format.name)
			-- What it can't have is told.
			if format.bits == 8 then
				both = save(world, saver, fine, format.name, { is = "exact" })
				eq(#both.losses, 1)
				-- Half a step of a color, and half a step of the opacity.
				assert(images.difference(read(world, both.value, format.ending), fine).largest <= 1.01 / 255)
			end
		else eq(world.ask(function(told) return saver.save({ image = fine, format = format, quality = { is = "exact" }, about = {} }, told) end).is, "failed") end
	end
end
function CHECKS.as_small_or_as_alike(world, saver)
	local image = photo(257)
	local is_any = false
	for _, format in ipairs(saver.formats) do
		if format.can_be_smaller and format.name ~= "AVIF" then
			is_any = true
			local good = save(world, saver, image, format.name, { is = "alike", similarity = 0.98 }).value
			local bad = save(world, saver, image, format.name, { is = "alike", similarity = 0.9 }).value
			assert(#bad < #good, ("%s, %s: %d bytes for less, and %d for more"):format(saver.name, format.name, #bad, #good))
			local alike = world.value(function(told) return finder(world).measure_similarity({ one = image, other = (read(world, good, format.ending)) }, told) end)
			assert(alike >= 0.98 - 1e-3, alike)
			-- Whatever reads it: this repository's library, too.
			local small = save(world, saver, image, format.name, { is = "at most", bytes = 2500 }).value
			assert(#small <= 2500 and #small > 1200, saver.name .. ": " .. #small)
			eq(world.ask(function(told) return saver.save({ image = image, format = format, quality = { is = "at most", bytes = 50 }, about = {} }, told) end).is, "failed")
		end
	end
	assert(is_any)
	eq(world.ask(function(told) return saver.save({ image = image, format = format_of(saver, "PNG"), quality = { is = "at most", bytes = 50 }, about = {} }, told) end).is, "failed")
end
function CHECKS.what_is_lost(world, saver)
	local clear = image_of(16, 16, function() return 65535, 65535, 65535, 32768 end)
	local both = save(world, saver, clear, "JPEG", { is = "at most", bytes = 5000 }, { model = "Pinhole" })
	eq(#both.losses, 2)
	-- Half of the light of white, on black.
	local wanted = images.stored(32768 / 65535) * 255
	local got = read(world, both.value, "jpg").values:get(4 * 40) / 257
	assert(math.abs(got - wanted) < 3, got)
	both = save(world, saver, clear, "PNG", { is = "exact" }, { title = "100% H\195\164\n@home" })
	local _, opened = read(world, both.value, "png")
	eq(opened.about.title, #both.losses == 0 and "100% H\195\164\n@home" or nil)
	eq(world.ask(function(told) return saver.save({ image = clear, format = { name = "JPEG 2000", ending = "jp2", bits = 16, has_opacity = true, can_be_exact = true, can_be_smaller = true }, quality = { is = "exact" }, about = {} }, told) end).is, "failed")
	eq(world.ask(function(told)
		local running = saver.save({ image = photo(1), format = format_of(saver, "WebP"), quality = { is = "alike", similarity = 0.95 }, about = {} }, told)
		world.tools.wake(running.stop, world.tools.now_ms() + 60)
	end).is, "stopped")
end
local p3 = require("p3")
-- One entry of EXIF: a Model.
local EXIF = "MM\0*\0\0\0\8\0\1\1\16\0\2\0\0\0\8\0\0\0\26\0\0\0\0Pinhole\0"
function CHECKS.what_files_say_of_themselves(world, saver)
	local image, profile = photo(257), p3
	for _, format in ipairs(saver.formats) do
		local quality = format.can_be_exact and { is = "exact" } or { is = "alike", similarity = format.name == "AVIF" and 0.9 or 0.97 }
		local both = world.value(function(told) return saver.save({ image = image, format = format, quality = quality, about = {}, exif = EXIF, icc_profile = profile }, told) end)
		local lost = {}
		for _, one in ipairs(both.losses) do lost[one.what] = true end
		local got, opened = read(world, both.value, format.ending)
		eq(opened.exif, not lost["its EXIF"] and EXIF or nil, format.name)
		if not lost["its EXIF"] then eq(opened.about.model, "Pinhole") end
		eq(opened.icc_profile, not lost["its ICC profile"] and profile or nil, format.name)
		local most = format.can_be_exact and 1.5 / 255 or 0.03
		assert(images.difference(got, image).mean <= most, ("%s, %s: %g"):format(saver.name, format.name, images.difference(got, image).mean))
	end
	eq(world.ask(function(told) return saver.save({ image = image, format = format_of(saver, "PNG"), quality = { is = "exact" }, about = {}, icc_profile = "no" }, told) end).is, "failed")
end
return neighbors.each(support, neighbors.watched(IMPLS, require("media.saving_watched").PictureSaver), CHECKS)
