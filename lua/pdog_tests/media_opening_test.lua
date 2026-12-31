-- Opening pictures and films: the same tests for each implementation of open_media.ImageOpener and open_media.VideoOpener. lua/pdog_tests/film_test.lua and lua/pdog_tests/picture_test.lua say what the files are.
local films_of = require("media.videos")
local images = require("media.pixel_buffer")
local mixing = require("media.audio_mixing")
local neighbors = require("pdog_tests.neighbors")
local painting = require("media.rendering")
local results = require("results")
local sounds = require("media.sounds")
local support = ...
local memory, eq = support.memory, support.eq

local PICTURES, FILMS, OF_PICTURES, OF_FILMS = {}, {}, {}, {}

local function library(world)
	local own = world.directory()
	return world.library_opener(own.path), own
end
function PICTURES.of_the_library(world) return library(world).image_opener end
function FILMS.of_the_library(world)
	local both, own = library(world)
	return both.video_opener, own
end
local function close_to(got, wanted, most, what) assert(got and math.abs(got - wanted) <= most, ("%s: %s and not %s"):format(what or "it is", tostring(got), wanted)) end
-- What was put there for a while goes soon.
local function empties(world, own)
	local last = support.now_ms() + 10000
	repeat
		local left = world.value(function(told) return results.list_all_ignoring_data_losses(world.folder(own.path).list, told) end)
		if #left == 0 then return end
	until support.now_ms() > last
	error("something was left there", 2)
end

local function file_of(world, path)
	local folder, name = path:match("^(.*)/([^/]+)$")
	return world.value(function(told) return require("folders.folder").get_entry_by_name(world.folder(folder), name, told) end).file
end
local function get_open_method(opener) return opener.open_image or opener.open_video end
local function open(world, opener, path) return world.value(function(told) return get_open_method(opener)(file_of(world, path), told) end) end
local function paint(world, picture, at)
	return world.value(function(told) return painting.render_image({ event_loop = world.tools, memory = memory, renderer = require("media.lua_renderer")(world.tools, memory, support.hb) }, { image = picture, scale = 1, position_seconds = at or 0 }, told) end)
end
local function near(image, x, y, wanted, most, what)
	for channel, value in ipairs(wanted) do
		local got = image.rgba_values:get((y * image.bounds.width_px + x) * 4 + channel - 1) / 257
		assert(math.abs(got - value) <= most, ("%s: %.2f and not %d at %d, %d (channel %d)"):format(what or "it", got, value, x, y, channel))
	end
end

function OF_PICTURES.colors_and_sizes(world, opener)
	for name, most in pairs({ ["four.jpg"] = 4, ["alpha.png"] = 0.6 }) do
		local opened = open(world, opener, support.root .. "/data/tests/picture/" .. name).value
		local image = paint(world, opened.image)
		eq(image.bounds.width_px, 48)
		eq(image.bounds.height_px, 32)
		near(image, 5, 5, { 200, 30, 40, 255 }, most, name)
		if name == "alpha.png" then
			-- The library's image is multiplied by its opacity, in 8 bits: half as exact.
			near(image, 40, 5, { 30, 180, 60, 128 }, 1.1, name)
			eq(image.rgba_values:get((25 * 48 + 5) * 4 + 3), 0)
		else near(image, 40, 5, { 30, 180, 60, 255 }, most, name) end
		eq(opened.image.source.duration_seconds, nil)
		opened.close()
	end
end
function OF_PICTURES.one_that_moves(world, opener)
	local opened = open(world, opener, support.root .. "/data/tests/picture/anim.gif").value
	close_to(opened.image.source.duration_seconds, 1.7, 1e-9)
	for at, color in pairs({ [0] = { 255, 0, 0, 255 }, [0.19] = { 255, 0, 0, 255 }, [0.21] = { 0, 255, 0, 255 }, [0.71] = { 0, 0, 255, 255 }, [5] = { 0, 0, 255, 255 } }) do near(paint(world, opened.image, at), 10, 5, color, 0, "at " .. at) end
	opened.close()
end
function OF_PICTURES.other_colors(world, opener)
	-- Display P3: either they are sRGB's, or it says that they aren't.
	local both = open(world, opener, support.root .. "/data/tests/picture/p3.avif")
	local image = paint(world, both.value.image)
	if #both.data_losses == 0 then near(image, 5, 5, { 218, 0, 33 }, 6) else near(image, 5, 5, { 200, 30, 40 }, 4) end
	both.value.close()
end

-- A JPEG that says something of itself, as EXIF 2.3 has it: a Model, and that it has to be turned right to be seen (6).
local function with_exif(content)
	local model = "Pinhole\0"
	local function short(n) return string.char(math.floor(n / 256), n % 256) end
	local function long(n) return "\0\0" .. short(n) end
	local tiff = "MM\0*" .. long(8) .. short(2) .. short(0x0110) .. short(2) .. long(#model) .. long(8 + 2 + 24 + 4) .. short(0x0112) .. short(3) .. long(1) .. short(6) .. short(0) .. long(0) .. model
	local body = "Exif\0\0" .. tiff
	return content:sub(1, 2) .. "\255\225" .. short(#body + 2) .. body .. content:sub(3)
end
function OF_PICTURES.turned_and_what_it_says(world, opener)
	local own = world.directory()
	own.write("turned.jpg", with_exif(support.read(support.root .. "/data/tests/picture/four.jpg")))
	local opened = open(world, opener, own.path .. "/turned.jpg").value
	local image = paint(world, opened.image)
	eq(image.bounds.width_px, 32)
	-- What was at the upper left is at the upper right now.
	near(image, 27, 5, { 200, 30, 40 }, 4)
	near(image, 27, 40, { 30, 180, 60 }, 4)
	if opened.metadata_tags then eq(opened.metadata_tags.model, "Pinhole") end
	opened.close()
end
function OF_PICTURES.broken_ones(world, opener)
	local own = world.directory()
	own.write("no.png", "this is no picture")
	eq(world.ask(function(told) return get_open_method(opener)(file_of(world, own.path .. "/no.png"), told) end).discriminator, "failed")
	own.write("empty.png", "")
	eq(world.ask(function(told) return get_open_method(opener)(file_of(world, own.path .. "/empty.png"), told) end).discriminator, "failed")
	own.write("a.svg", '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 20 10"><rect width="20" height="10" fill="#f00"/></svg>')
	local result = world.ask(function(told) return get_open_method(opener)(file_of(world, own.path .. "/a.svg"), told) end)
	-- Drawn, and not pixels.
	if result.discriminator == "done" then eq(result.value.value.image.discriminator, "SVG") else eq(result.discriminator, "failed") end
end

local FOLDER = support.root .. "/data/tests/film/"
local function samples(world, sound, first, count, rate)
	return world.value(function(told) return mixing.mix_sound({ event_loop = world.tools, memory = memory, mixer = require("media.lua_mixer")(world.tools, memory) }, { sound = sound, samples_per_second = rate, channels = 1, first_sample = first, sample_count = count }, told) end)
end
local function lines(world, texts, from, to) return world.value(function(told) return films_of.read_subtitle_lines(world.tools, texts, from, to, told) end) end

function OF_FILMS.what_belongs_to_it(world, opener, own)
	local both = open(world, opener, FOLDER .. "small.mkv")
	local film = both.value.video
	eq(#both.data_losses, 0)
	close_to(film.duration_seconds, 2.002, 1e-6)
	close_to(film.frames_per_second, 24000 / 1001, 1e-6)
	eq(#film.sound_tracks, 1)
	eq(film.sound_tracks[1].language, "ger")
	eq(sounds.get_channels(film.sound_tracks[1].sound), 1)
	eq(film.chapters[1].title .. film.chapters[2].title, "UpDown")
	eq(film.metadata_tags.title, "A small film")
	eq(film.metadata_tags.artist, "nobody; really=")
	eq(#film.subtitle_tracks, 1)
	eq(film.cover_image, nil)
	eq(films_of.find_video_error(film), nil)
	both.value.close()
	-- Nothing is left of it once it's closed.
	empties(world, own)
end
function OF_FILMS.its_pictures(world, opener)
	-- Picture n is seen from n / 24 on, and has the brightness 16 + 4n, of which 16 is black and 235 white.
	for name, rate in pairs({ ["small.mkv"] = 24000 / 1001, ["late.ts"] = 24 }) do
		local opened = open(world, opener, FOLDER .. name).value
		-- The sound of late.ts begins 11 ms before its pictures.
		local shift = name == "late.ts" and 0.010022 or 0
		for _, n in ipairs({ 0, 1, 7, 30, 47 }) do
			local gray = math.min(255, 4 * n * 255 / 219)
			for _, within in ipairs({ 0.001, 1 / rate - 0.002 }) do
				near(paint(world, opened.video.image, shift + n / rate + within), 30, 20, { gray, gray, gray, 255 }, 1.5, ("%s, picture %d"):format(name, n))
			end
		end
		opened.close()
	end
	local turned = open(world, opener, FOLDER .. "turned.mp4").value
	local image = paint(world, turned.video.image)
	eq(image.bounds.width_px, 32)
	eq(image.bounds.height_px, 64)
	turned.close()
end
function OF_FILMS.its_sound(world, opener)
	-- long.ogg and cover.flac have a tone that rises. Read in pieces from anywhere it's the same as at once.
	for _, name in ipairs({ "cover.flac", "long.ogg", "small.mkv" }) do
		local opened = open(world, opener, FOLDER .. name).value
		local sound = opened.video.sound_tracks[1].sound
		local all = samples(world, sound, 0, 16000, 8000)
		local loudest = 0
		for n = 0, 15999 do loudest = math.max(loudest, math.abs(all.interleaved_samples:get(n))) end
		assert(loudest > 0.05 and loudest <= 1.01, "it's silent, or too loud: " .. loudest)
		local part = samples(world, sound, 5003, 777, 8000)
		for n = 0, 776 do close_to(part.interleaved_samples:get(n), all.interleaved_samples:get(5003 + n), 1e-6, name .. ", sample " .. n) end
		local after = samples(world, sound, math.ceil(opened.video.duration_seconds * 8000) + 800, 100, 8000)
		for n = 0, 99 do eq(after.interleaved_samples:get(n), 0) end
		opened.close()
	end
end
function OF_FILMS.its_cover(world, opener)
	local opened = open(world, opener, FOLDER .. "cover.flac").value
	eq(opened.video.image, nil)
	eq(opened.video.metadata_tags.artist, "nobody")
	local image = paint(world, opened.video.cover_image)
	eq(image.bounds.width_px, 16)
	near(image, 8, 4, { 255, 0, 0, 255 }, 1)
	opened.close()
end
function OF_FILMS.its_subtitles(world, opener)
	local opened = open(world, opener, FOLDER .. "texts.mkv").value
	eq(#opened.video.subtitle_tracks, 2)
	eq(opened.video.subtitle_tracks[1].language, "ger")
	eq(opened.video.subtitle_tracks[2].title, "Styled")
	-- Line n from 5n + 1 for 2 seconds, or for 8 if it ends with 0.
	local some = lines(world, opened.video.subtitle_tracks[1].subtitles, 52, 62)
	eq(#some, 3)
	close_to(some[1].start_seconds, 51, 1e-3)
	close_to(some[1].duration_seconds, 8, 1e-3)
	assert(some[1].text:find("10", 1, true) and some[3].text:find("12", 1, true), some[1].text)
	for _, line in ipairs(lines(world, opened.video.subtitle_tracks[2].subtitles, 0, 200)) do assert(not line.text:find("{\\", 1, true) and not line.text:find("<", 1, true), line.text) end
	-- Those that are cut and joined.
	local film = films_of.concatenate_videos({ films_of.trim_video(opened.video, 52, 58), films_of.trim_video(opened.video, 0, 10) }, 0)
	local cut = lines(world, film.subtitle_tracks[1].subtitles, 0, 100)
	eq(#cut, 4)
	close_to(cut[1].start_seconds, 0, 1e-3)
	close_to(cut[1].duration_seconds, 6, 1e-3)
	close_to(cut[3].start_seconds, 7, 1e-3)
	opened.close()
	local drawn = open(world, opener, FOLDER .. "drawn.mkv")
	eq(#drawn.value.video.subtitle_tracks, 0)
	eq(#drawn.data_losses, 2)
	drawn.value.close()
end
function OF_FILMS.cut_together(world, opener)
	local opened = open(world, opener, FOLDER .. "small.mkv").value
	local film = films_of.concatenate_videos({ films_of.trim_video(opened.video, 1, 2), films_of.trim_video(opened.video, 0, 0.5) }, 0.25)
	close_to(film.duration_seconds, 1.25, 1e-9)
	local rate = 24000 / 1001
	local function gray(n) return 4 * n * 255 / 219 end
	near(paint(world, film.image, 0.5), 30, 20, { gray(math.floor(1.5 * rate)) }, 1.5)
	near(paint(world, film.image, 1.2), 30, 20, { gray(math.floor(0.45 * rate)) }, 1.5)
	-- In the middle of the fade, half of the light of each.
	local a, b = images.linear_from_srgb(gray(math.floor(1.875 * rate)) / 255), images.linear_from_srgb(gray(math.floor(0.125 * rate)) / 255)
	near(paint(world, film.image, 0.875), 30, 20, { 255 * images.srgb_from_linear((a + b) / 2) }, 1.5)
	opened.close()
end
function OF_FILMS.broken_ones(world, opener, own)
	local dir = world.directory()
	dir.write("no.mkv", "this is no film")
	eq(world.ask(function(told) return get_open_method(opener)(file_of(world, dir.path .. "/no.mkv"), told) end).discriminator, "failed")
	empties(world, own)
	-- Stopped while it's opened.
	local running
	local result = world.ask(function(told)
		running = get_open_method(opener)(file_of(world, FOLDER .. "small.mkv"), told)
		world.tools.schedule(function() running.cancel() end, world.tools.now_ms() + 2)
	end)
	eq(result.discriminator, "stopped")
	empties(world, own)
end

-- Both of a make's values, as the folder is looked at, too.
local function each(impls, checks)
	local seconds, made = {}, {}
	for name, make in pairs(impls) do made[name] = function(world)
		local opener, own = make(world)
		seconds[opener] = own
		return opener
	end end
	local wrapped = {}
	for name, check in pairs(checks) do wrapped[name] = function(world, opener) return check(world, opener, seconds[opener]) end end
	return neighbors.each(support, made, wrapped)
end

local open_media_observer = require("media.open_media_observer")
local tests = each(neighbors.watched(PICTURES, open_media_observer.ImageOpener), OF_PICTURES)
for name, test in pairs(each(neighbors.watched(FILMS, open_media_observer.VideoOpener), OF_FILMS)) do tests["film_" .. name] = test end
return tests
