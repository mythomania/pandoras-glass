-- Opening pictures and films: the same tests for each impl of media.opening's PictureOpener and FilmOpener. tests/film_test.lua and tests/picture_test.lua say what the files are.
-- MAGICK, FFMPEG and FFPROBE say where the programs are.
local copies = require("media.copies")
local films_of = require("media.films")
local images = require("media.images")
local library_opener = require("media.library_opener")
local mixing = require("media.mixing")
local neighbors = require("neighbors")
local painting = require("media.painting")
local processes = require("locked.process")
local results = require("results")
local sounds = require("media.sounds")
local workshops = require("media.workshop")
local support = ...
local memory, eq = support.memory, support.eq

local PICTURES, FILMS, OF_PICTURES, OF_FILMS = {}, {}, {}, {}

local function library(world)
	local own = world.directory()
	local start = processes({ c = support.libc, memory = memory, architecture = support.architecture, root = support.root, socket = world.sockets, read_file = function(path) return (support.files.read_file(path)) end, now_ms = support.now_ms, log = function(why) error(why, 0) end })
	local options = { files = support.files, memory = memory, root = support.root, socket = world.sockets, now_ms = support.now_ms, start = start }
	return library_opener({ tools = world.tools, memory = memory, copies = copies.new({ tools = world.tools, place = world.shut_in_commands().place(own.path, "write"), folder = world.folder(own.path) }),
		open_picture = require("picture.picture")(options).open, open_film = require("film.film")(options) }), own
end
function PICTURES.of_the_library(world) return library(world).pictures end
function FILMS.of_the_library(world)
	local both, own = library(world)
	return both.films, own
end
function PICTURES.of_imagemagick(world)
	local path, own = world.need("magick", "MAGICK"), world.directory()
	return require("media.magick_opener")(workshops.new({ tools = world.tools, program = assert(world.shut_in_commands().open(path)), place = world.shut_in_commands().place(own.path, "write"), folder = world.folder(own.path), environment = {} }), memory)
end
function FILMS.of_ffmpeg(world)
	local own = world.directory()
	return require("media.ffmpeg_opener")({ tools = world.tools, memory = memory, ffmpeg = assert(world.shut_in_commands().open(world.need("ffmpeg", "FFMPEG"))), ffprobe = assert(world.shut_in_commands().open(world.need("ffprobe", "FFPROBE"))),
		place = world.shut_in_commands().place(own.path, "write"), folder = world.folder(own.path), environment = {} }), own
end

local function close_to(got, wanted, most, what) assert(got and math.abs(got - wanted) <= most, ("%s: %s and not %s"):format(what or "it is", tostring(got), wanted)) end
-- What was put there for a while goes soon.
local function empties(world, own)
	local last = support.now_ms() + 10000
	repeat
		local left = world.value(function(told) return results.list_all(world.folder(own.path).list, told) end)
		if #left == 0 then return end
	until support.now_ms() > last
	error("something was left there", 2)
end

local function file_of(world, path)
	local folder, name = path:match("^(.*)/([^/]+)$")
	return world.value(function(told) return require("folders.folder").find(world.folder(folder), name, told) end).file
end
local function open(world, opener, path) return world.value(function(told) return opener.open(file_of(world, path), told) end) end
local function paint(world, picture, at)
	return world.value(function(told) return painting.paint({ tools = world.tools, memory = memory, painter = require("media.own_painter")(world.tools, memory, support.hb) }, { picture = picture, scale = 1, at_seconds = at or 0 }, told) end)
end
local function near(image, x, y, wanted, most, what)
	for channel, value in ipairs(wanted) do
		local got = image.values:get((y * image.frame.width_px + x) * 4 + channel - 1) / 257
		assert(math.abs(got - value) <= most, ("%s: %.2f and not %d at %d, %d (channel %d)"):format(what or "it", got, value, x, y, channel))
	end
end

function OF_PICTURES.colors_and_sizes(world, opener)
	for name, most in pairs({ ["four.jpg"] = 4, ["alpha.png"] = 0.6 }) do
		local opened = open(world, opener, support.root .. "/tests/picture/" .. name).value
		local image = paint(world, opened.picture)
		eq(image.frame.width_px, 48)
		eq(image.frame.height_px, 32)
		near(image, 5, 5, { 200, 30, 40, 255 }, most, name)
		if name == "alpha.png" then
			-- The library's image is multiplied by its opacity, in 8 bits: half as exact.
			near(image, 40, 5, { 30, 180, 60, 128 }, 1.1, name)
			eq(image.values:get((25 * 48 + 5) * 4 + 3), 0)
		else near(image, 40, 5, { 30, 180, 60, 255 }, most, name) end
		eq(opened.picture.source.seconds, nil)
		opened.close()
	end
end
function OF_PICTURES.one_that_moves(world, opener)
	local opened = open(world, opener, support.root .. "/tests/picture/anim.gif").value
	close_to(opened.picture.source.seconds, 1.7, 1e-9)
	for at, color in pairs({ [0] = { 255, 0, 0, 255 }, [0.19] = { 255, 0, 0, 255 }, [0.21] = { 0, 255, 0, 255 }, [0.71] = { 0, 0, 255, 255 }, [5] = { 0, 0, 255, 255 } }) do near(paint(world, opened.picture, at), 10, 5, color, 0, "at " .. at) end
	opened.close()
end
function OF_PICTURES.other_colors(world, opener)
	-- Display P3: either they are sRGB's, or it says that they aren't.
	local both = open(world, opener, support.root .. "/tests/picture/p3.avif")
	local image = paint(world, both.value.picture)
	if #both.losses == 0 then near(image, 5, 5, { 218, 0, 33 }, 6) else near(image, 5, 5, { 200, 30, 40 }, 4) end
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
	own.write("turned.jpg", with_exif(support.read(support.root .. "/tests/picture/four.jpg")))
	local opened = open(world, opener, own.path .. "/turned.jpg").value
	local image = paint(world, opened.picture)
	eq(image.frame.width_px, 32)
	-- What was at the upper left is at the upper right now.
	near(image, 27, 5, { 200, 30, 40 }, 4)
	near(image, 27, 40, { 30, 180, 60 }, 4)
	if opened.about then eq(opened.about.model, "Pinhole") end
	opened.close()
end
-- Saved by ImageMagick with what LCMS makes of it, and read by each in its own way.
function OF_PICTURES.colors_of_a_profile(world, opener)
	local own, profile = world.directory(), require("p3")
	local saver = require("media.picture_savers").with_imagemagick(workshops.new({ tools = world.tools, program = assert(world.shut_in_commands().open(world.need("magick", "MAGICK"))), place = world.shut_in_commands().place(own.path, "write"), folder = world.folder(own.path), environment = {} }), memory, require("media.own_finder")(world.tools, memory).pictures)
	local image = images.new(memory, { left_px = 0, top_px = 0, width_px = 16, height_px = 16 })
	for i = 0, 255 do for channel, value in ipairs({ 200 * 257, i * 257, 40 * 257, 65535 }) do image.values:set(i * 4 + channel - 1, value) end end
	local function saved(with)
		local both = world.value(function(told) return saver.save({ image = image, format = saver.formats[1], quality = { is = "exact" }, about = {}, icc_profile = with }, told) end)
		own.write("saved.png", both.value)
		local opened = open(world, opener, own.path .. "/saved.png").value
		eq(opened.icc_profile, with)
		return paint(world, opened.picture)
	end
	assert(images.difference(saved(nil), image).largest < 0.002)
	-- Two steps of 8 bits, which the library has.
	assert(images.difference(saved(profile), image).largest <= 2.01 / 255)
end
function OF_PICTURES.broken_ones(world, opener)
	local own = world.directory()
	own.write("no.png", "this is no picture")
	eq(world.ask(function(told) return opener.open(file_of(world, own.path .. "/no.png"), told) end).is, "failed")
	own.write("empty.png", "")
	eq(world.ask(function(told) return opener.open(file_of(world, own.path .. "/empty.png"), told) end).is, "failed")
	own.write("a.svg", '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 20 10"><rect width="20" height="10" fill="#f00"/></svg>')
	local result = world.ask(function(told) return opener.open(file_of(world, own.path .. "/a.svg"), told) end)
	-- Drawn, and not pixels.
	if result.is == "done" then eq(result.value.value.picture.is, "SVG") else eq(result.is, "failed") end
end

local FOLDER = support.root .. "/tests/film/"
local function samples(world, sound, first, count, rate)
	return world.value(function(told) return mixing.mix({ tools = world.tools, memory = memory, mixer = require("media.own_mixer")(world.tools, memory) }, { sound = sound, samples_per_second = rate, channels = 1, first = first, count = count }, told) end)
end
local function lines(world, texts, from, to) return world.value(function(told) return films_of.lines_between(world.tools, texts, from, to, told) end) end

function OF_FILMS.what_belongs_to_it(world, opener, own)
	local both = open(world, opener, FOLDER .. "small.mkv")
	local film = both.value.film
	eq(#both.losses, 0)
	close_to(film.seconds, 2.002, 1e-6)
	close_to(film.pictures_per_second, 24000 / 1001, 1e-6)
	eq(#film.sounds, 1)
	eq(film.sounds[1].language, "ger")
	eq(sounds.channels_of(film.sounds[1].sound), 1)
	eq(film.chapters[1].title .. film.chapters[2].title, "UpDown")
	eq(film.about.title, "A small film")
	eq(film.about.artist, "nobody; really=")
	eq(#film.subtitles, 1)
	eq(film.cover, nil)
	eq(films_of.problem_of(film), nil)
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
				near(paint(world, opened.film.picture, shift + n / rate + within), 30, 20, { gray, gray, gray, 255 }, 1.5, ("%s, picture %d"):format(name, n))
			end
		end
		opened.close()
	end
	local turned = open(world, opener, FOLDER .. "turned.mp4").value
	local image = paint(world, turned.film.picture)
	eq(image.frame.width_px, 32)
	eq(image.frame.height_px, 64)
	turned.close()
end
function OF_FILMS.its_sound(world, opener)
	-- long.ogg and cover.flac have a tone that rises. Read in pieces from anywhere it's the same as at once.
	for _, name in ipairs({ "cover.flac", "long.ogg", "small.mkv" }) do
		local opened = open(world, opener, FOLDER .. name).value
		local sound = opened.film.sounds[1].sound
		local all = samples(world, sound, 0, 16000, 8000)
		local loudest = 0
		for n = 0, 15999 do loudest = math.max(loudest, math.abs(all.values:get(n))) end
		assert(loudest > 0.05 and loudest <= 1.01, "it's silent, or too loud: " .. loudest)
		local part = samples(world, sound, 5003, 777, 8000)
		for n = 0, 776 do close_to(part.values:get(n), all.values:get(5003 + n), 1e-6, name .. ", sample " .. n) end
		local after = samples(world, sound, math.ceil(opened.film.seconds * 8000) + 800, 100, 8000)
		for n = 0, 99 do eq(after.values:get(n), 0) end
		opened.close()
	end
end
function OF_FILMS.its_cover(world, opener)
	local opened = open(world, opener, FOLDER .. "cover.flac").value
	eq(opened.film.picture, nil)
	eq(opened.film.about.artist, "nobody")
	local image = paint(world, opened.film.cover)
	eq(image.frame.width_px, 16)
	near(image, 8, 4, { 255, 0, 0, 255 }, 1)
	opened.close()
end
function OF_FILMS.its_subtitles(world, opener)
	local opened = open(world, opener, FOLDER .. "texts.mkv").value
	eq(#opened.film.subtitles, 2)
	eq(opened.film.subtitles[1].language, "ger")
	eq(opened.film.subtitles[2].title, "Styled")
	-- Line n from 5n + 1 for 2 seconds, or for 8 if it ends with 0.
	local some = lines(world, opened.film.subtitles[1].texts, 52, 62)
	eq(#some, 3)
	close_to(some[1].at_seconds, 51, 1e-3)
	close_to(some[1].seconds, 8, 1e-3)
	assert(some[1].text:find("10", 1, true) and some[3].text:find("12", 1, true), some[1].text)
	for _, line in ipairs(lines(world, opened.film.subtitles[2].texts, 0, 200)) do assert(not line.text:find("{\\", 1, true) and not line.text:find("<", 1, true), line.text) end
	-- Those that are cut and joined.
	local film = films_of.joined({ films_of.part(opened.film, 52, 58), films_of.part(opened.film, 0, 10) }, 0)
	local cut = lines(world, film.subtitles[1].texts, 0, 100)
	eq(#cut, 4)
	close_to(cut[1].at_seconds, 0, 1e-3)
	close_to(cut[1].seconds, 6, 1e-3)
	close_to(cut[3].at_seconds, 7, 1e-3)
	opened.close()
	local drawn = open(world, opener, FOLDER .. "drawn.mkv")
	eq(#drawn.value.film.subtitles, 0)
	eq(#drawn.losses, 2)
	drawn.value.close()
end
function OF_FILMS.cut_together(world, opener)
	local opened = open(world, opener, FOLDER .. "small.mkv").value
	local film = films_of.joined({ films_of.part(opened.film, 1, 2), films_of.part(opened.film, 0, 0.5) }, 0.25)
	close_to(film.seconds, 1.25, 1e-9)
	local rate = 24000 / 1001
	local function gray(n) return 4 * n * 255 / 219 end
	near(paint(world, film.picture, 0.5), 30, 20, { gray(math.floor(1.5 * rate)) }, 1.5)
	near(paint(world, film.picture, 1.2), 30, 20, { gray(math.floor(0.45 * rate)) }, 1.5)
	-- In the middle of the fade, half of the light of each.
	local a, b = images.light(gray(math.floor(1.875 * rate)) / 255), images.light(gray(math.floor(0.125 * rate)) / 255)
	near(paint(world, film.picture, 0.875), 30, 20, { 255 * images.stored((a + b) / 2) }, 1.5)
	opened.close()
end
function OF_FILMS.broken_ones(world, opener, own)
	local dir = world.directory()
	dir.write("no.mkv", "this is no film")
	eq(world.ask(function(told) return opener.open(file_of(world, dir.path .. "/no.mkv"), told) end).is, "failed")
	empties(world, own)
	-- Stopped while it's opened.
	local running
	local result = world.ask(function(told)
		running = opener.open(file_of(world, FOLDER .. "small.mkv"), told)
		world.tools.wake(function() running.stop() end, world.tools.now_ms() + 2)
	end)
	eq(result.is, "stopped")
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
-- A film of 64x32 that is blue, with a red corner at the top left, and says that it's to be turned by 90 degrees counterclockwise: then the corner is at the bottom left.
local function with_a_corner(world)
	local ffmpeg = require("commands.made.ffmpeg")
	local command, own, path = ffmpeg.itself, world.directory(), world.need("ffmpeg", "FFMPEG")
	local function run(...)
		local list, ending, said = { command.hide_banner(), command.loglevel("error") }, nil, {}
		for _, one in ipairs({ ... }) do list[#list + 1] = command.raw(one) end
		assert(assert(world.shut_in_commands().open(path)):run(command.call(list), { directory = world.shut_in_commands().place(own.path, "write") }, { said = function(bytes) said[#said + 1] = bytes end, ended = function(how) ending = how end }))
		world.run(function() return ending end)
		assert(ending.code == 0, table.concat(said))
	end
	run("-f", "lavfi", "-i", "color=0x0000ff:s=64x32:r=10:d=1,format=gbrp,drawbox=0:0:16:16:0xff0000:fill", "-c:v", "libx264", "-pix_fmt", "yuv420p", "plain.mp4")
	run("-display_rotation", "90", "-i", "plain.mp4", "-c", "copy", "corner.mp4")
	return own.path .. "/corner.mp4"
end
function OF_FILMS.turned_the_right_way(world, opener)
	local opened = open(world, opener, with_a_corner(world)).value
	local image = paint(world, opened.film.picture)
	eq(image.frame.width_px, 32)
	near(image, 4, 4, { 0, 0, 255, 255 }, 6)
	near(image, 28, 4, { 0, 0, 255, 255 }, 6)
	near(image, 28, 60, { 0, 0, 255, 255 }, 6)
	near(image, 4, 60, { 255, 0, 0, 255 }, 6)
	opened.close()
end
local opening_watched = require("media.opening_watched")
local tests = each(neighbors.watched(PICTURES, opening_watched.PictureOpener), OF_PICTURES)
for name, test in pairs(each(neighbors.watched(FILMS, opening_watched.FilmOpener), OF_FILMS)) do tests["film_" .. name] = test end
return tests
