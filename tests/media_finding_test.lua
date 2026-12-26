-- The finders: the same tests for each impl of media.finding's SoundFinder, PictureFinder and SceneFinder. MAGICK and FFMPEG say where the programs are.
local images = require("media.images")
local mixing = require("media.mixing")
local neighbors = require("neighbors")
local painting = require("media.painting")
local results = require("results")
local sounds = require("media.sounds")
local workshops = require("media.workshop")
local support = ...
local memory, eq = support.memory, support.eq

local function shop(world, name, variable)
	local path, own = world.need(name, variable), world.directory()
	return workshops.new({ tools = world.tools, program = assert(world.shut_in_commands().open(path)), place = world.shut_in_commands().place(own.path, "write"), folder = world.folder(own.path), environment = {} })
end
local function own(world) return require("media.own_finder")(world.tools, memory) end
local function ffmpeg(world) return require("media.ffmpeg_finder")(shop(world, "ffmpeg", "FFMPEG"), memory) end
local SOUND = { of_our_own = function(world) return own(world).sounds end, of_ffmpeg = function(world) return ffmpeg(world).sounds end }
local PICTURE = { of_our_own = function(world) return own(world).pictures end, of_imagemagick = function(world) return require("media.magick_finder")(shop(world, "magick", "MAGICK"), memory) end }
local SCENE = { of_our_own = function(world) return own(world).scenes end, of_ffmpeg = function(world) return ffmpeg(world).scenes end }
local ON_SOUND, ON_PICTURE, ON_SCENE = {}, {}, {}

local function source(world, sound, rate, channels) return mixing.source({ tools = world.tools, memory = memory, mixer = require("media.own_mixer")(world.tools, memory) }, sound, rate, channels) end
local function near(got, wanted, most, what) assert(got and math.abs(got - wanted) <= most, ("%s: %s and not %s"):format(what or "it is", tostring(got), wanted)) end
-- Tones of so many seconds, each with its largest value in decibels below 1.
local function tones(list)
	local parts = {}
	for i, one in ipairs(list) do parts[i] = { sound = { is = "louder", sound = { is = "tone", hz = 1000 }, times = sounds.of_decibels(one[2]) }, seconds = one[1] } end
	return { is = "sequence", parts = parts }
end

function ON_SOUND.silence(world, finder)
	local quiet = { is = "silence" }
	-- At its beginning and end, in the middle, across what is read at once (5 s), and one that is too short. The first sample of a tone is 0, and so is every 4th.
	local tone = { is = "louder", sound = { is = "tone", hz = 12000 }, times = 0.5 }
	local sound = { is = "sequence", parts = { { sound = quiet, seconds = 1 }, { sound = tone, seconds = 3 }, { sound = quiet, seconds = 2 }, { sound = tone, seconds = 1 }, { sound = quiet, seconds = 0.4 }, { sound = tone, seconds = 1 }, { sound = quiet, seconds = 0.5 } } }
	local found = world.value(function(told) return finder.find_silence({ source = source(world, sound, 48000, 2), quieter_than = 0.01, at_least_seconds = 0.5 }, told) end)
	eq(#found, 3, finder.name)
	-- A tone begins and ends with a sample of 0, or the other way round.
	local sample = 1.01 / 48000
	for i, wanted in ipairs({ { 0, 1 }, { 4, 2 }, { 8.4, 0.5 } }) do
		near(found[i].from_seconds, wanted[1], sample + finder.most_off_seconds, finder.name)
		near(found[i].seconds, wanted[2], 2 * sample + finder.most_off_seconds, finder.name)
	end
	-- One channel that isn't silent is enough.
	local left = { is = "rearranged", sound = { is = "tone", hz = 100 }, channels = { { 1 }, { 0 } } }
	eq(#world.value(function(told) return finder.find_silence({ source = source(world, { is = "sequence", parts = { { sound = left, seconds = 2 } } }, 8000, 2), quieter_than = 0.5, at_least_seconds = 0.5 }, told) end), 0)
	eq(world.ask(function(told) return finder.find_silence({ source = source(world, quiet, 8000, 1), quieter_than = 0.5, at_least_seconds = 0.5 }, told) end).is, "failed")
end
function ON_SOUND.loudness(world, finder)
	local function measured(sound, channels) return world.value(function(told) return finder.measure_loudness(source(world, sound, 48000, channels), told) end) end
	-- EBU Tech 3341, table 1, tests 1 to 4: 0.1 LU may be missing or too much. For the others the times are a fourth.
	for i, one in ipairs({ { { { 20, -23 } }, -23 }, { { { 20, -33 } }, -33 }, { { { 2.5, -36 }, { 15, -23 }, { 2.5, -36 } }, -23 }, { { { 2.5, -72 }, { 2.5, -36 }, { 15, -23 }, { 2.5, -36 }, { 2.5, -72 } }, -23 } }) do
		local loud = measured(tones(one[1]), 2)
		near(loud.integrated_lufs, one[2], 0.1 + finder.most_off_decibels, finder.name .. ", test " .. i)
		near(20 * math.log10(loud.largest), one[2], 0.01, finder.name)
	end
	-- One channel is half of two.
	near(measured(tones({ { 5, -20 } }), 1).integrated_lufs, -20 - 10 * math.log10(2), 0.1, finder.name)
	local quiet = measured({ is = "sequence", parts = { { sound = { is = "silence" }, seconds = 3 } } }, 2)
	eq(quiet.integrated_lufs, nil)
	eq(quiet.largest, 0)
	eq(world.ask(function(told) return finder.measure_loudness(source(world, tones({ { 1, -20 } }), 44100, 2), told) end).is, "failed")
end
-- What both find in something without a rule: noise that gets louder and quieter.
function ON_SOUND.the_same_loudness(world, finder)
	local points = {}
	for i = 0, 10 do points[i + 1] = { at_seconds = i, value = 0.02 + 0.03 * (i * 7 % 5), to_next = "smooth" } end
	local sound = { is = "sequence", parts = { { sound = { is = "filtered", sound = { is = "louder", sound = { is = "noise", seed = 3, standard_deviation = 1 }, times = { is = "moving", points = points } }, kept = "lower", hz = 900 }, seconds = 10 } } }
	local one = world.value(function(told) return finder.measure_loudness(source(world, sound, 48000, 2), told) end)
	local other = world.value(function(told) return own(world).sounds.measure_loudness(source(world, sound, 48000, 2), told) end)
	near(one.integrated_lufs, other.integrated_lufs, finder.most_off_decibels, finder.name)
	near(one.largest, other.largest, 1e-4, finder.name)
	eq(world.ask(function(told)
		local running = finder.measure_loudness(source(world, sound, 48000, 2), told)
		world.tools.wake(running.stop, world.tools.now_ms() + 30)
	end).is, "stopped")
end

local function image_of(width, height, at)
	local image = images.new(memory, { left_px = 0, top_px = 0, width_px = width, height_px = height })
	for y = 0, height - 1 do
		for x = 0, width - 1 do for channel, value in ipairs({ at(x, y) }) do image.values:set((y * width + x) * 4 + channel - 1, math.floor(value * 65535 + 0.5)) end end
	end
	return image
end
function ON_PICTURE.borders(world, finder)
	-- Dust of 0.02 on a gray border, and a letter that isn't a rectangle.
	local image = image_of(30, 20, function(x, y)
		if x == 7 and y >= 3 and y < 9 or y == 5 and x >= 6 and x < 21 then return 1, 0, 0, 1 end
		return 0.5 + (x * 7 + y) % 3 * 0.01, 0.5, 0.5, 1
	end)
	local function inside(border, of) return world.value(function(told) return finder.find_inside({ image = of or image, color = border.color, tolerance = border.tolerance }, told) end).frame end
	local frame = inside({ color = nil, tolerance = 0.05 })
	eq(table.concat({ frame.left_px, frame.top_px, frame.width_px, frame.height_px }, " "), "6 3 15 6")
	frame = inside({ color = nil, tolerance = 0.005 })
	assert(frame.width_px > 25, "dust is something, too, if it's wanted")
	eq(inside({ color = { red = 1, green = 1, blue = 1, opacity = 1 }, tolerance = 0.1 }).width_px, 30)
	eq(inside({ color = nil, tolerance = 0.1 }, image_of(9, 5, function() return 0, 0, 1, 1 end)), nil)
	-- What can't be seen has no color.
	local clear = image_of(12, 9, function(x, y) if x > 3 and y > 2 and x < 8 then return 0, 1, 0, 0.5 end return x / 11, y / 8, 0, 0 end)
	frame = inside({ color = nil, tolerance = 0.01 }, clear)
	eq(table.concat({ frame.left_px, frame.top_px, frame.width_px, frame.height_px }, " "), "4 3 4 6")
end
function ON_PICTURE.how_alike(world, finder)
	local function at(x, y) return 0.5 + 0.4 * math.sin(x * 0.7) * math.cos(y * 0.4), (x + y) % 9 / 8, y / 40, 1 end
	local one = image_of(40, 40, at)
	local function alike(a, b) return world.value(function(told) return finder.measure_similarity({ one = a, other = b }, told) end) end
	near(alike(one, one), 1, finder.most_off, finder.name)
	-- Other colors aren't alike, and neither is what can be seen through, also if it's black. The mean of gray numbers is the same in all of these.
	local flat = 0.5 / 0.7152
	local gray = image_of(40, 40, function(x, y) local light = (x + y) % 9 / 9 return 0.5 * light, 0.5 * light, 0.5 * light, 1 end)
	local green = image_of(40, 40, function(x, y) return 0, flat * ((x + y) % 9 / 9), 0, 1 end)
	assert(alike(gray, green) < 0.2, alike(gray, green))
	assert(alike(image_of(20, 20, function() return 0, 0, 0, 1 end), image_of(20, 20, function() return 0, 0, 0, 0.2 end)) < 0.5)
	-- Two that are the same everywhere: only the first part of the index is left.
	local dark, light = image_of(20, 20, function() return 0.3, 0.3, 0.3, 1 end), image_of(20, 20, function() return 0.6, 0.6, 0.6, 1 end)
	near(alike(dark, light), (2 * 0.3 * 0.6 + 1e-4) / (0.09 + 0.36 + 1e-4), finder.most_off + 1e-4, finder.name)
	-- Worse and worse, and the same as with ours.
	local before = 1
	for _, by in ipairs({ 0.05, 0.1, 0.3 }) do
		local other = image_of(40, 40, function(x, y)
			local r, g, b = at(x, y)
			local noise = by * ((x * 13 + y * 29) % 17 / 8 - 1)
			return math.max(0, math.min(1, r + noise)), math.max(0, math.min(1, g + noise)), b, 1
		end)
		local value = alike(one, other)
		assert(value < before - 0.005, ("worse isn't less: %f after %f"):format(value, before))
		near(value, world.value(function(told) return own(world).pictures.measure_similarity({ one = one, other = other }, told) end), finder.most_off, finder.name)
		before = value
	end
	eq(world.ask(function(told) return finder.measure_similarity({ one = one, other = dark }, told) end).is, "failed")
end

function ON_SCENE.scene_changes(world, finder)
	-- A bar moves over a gray that gets lighter, cut at 1.2 s to something else, and back at 2 s.
	local function framed(picture) return { is = "framed", picture = picture, left_px = 0, top_px = 0, width_px = 32, height_px = 18 } end
	local function gray(value) return { is = "color", color = { red = value, green = value, blue = value, opacity = 1 } } end
	local bar = { is = "moved", right_px = { is = "moving", points = { { at_seconds = 0, value = 0, to_next = "straight" }, { at_seconds = 3, value = 24, to_next = "straight" } } }, down_px = 0, mixing = "sRGB", picture = { is = "framed", picture = gray(1), left_px = 0, top_px = 0, width_px = 4, height_px = 18 } }
	local first = framed({ is = "laid", below = framed(gray(0.2)), above = bar })
	local film = { is = "sequence", parts = { { picture = first, seconds = 1.2 }, { picture = framed({ is = "gradient", shape = "linear", from_x_px = 0, from_y_px = 0, to_x_px = 32, to_y_px = 0, stops = { { at = 0, color = { red = 1, green = 0, blue = 0, opacity = 1 } }, { at = 1, color = { red = 1, green = 1, blue = 0, opacity = 1 } } } }), seconds = 0.8 }, { picture = first, seconds = 1 } } }
	local its = painting.source({ tools = world.tools, memory = memory, painter = require("media.own_painter")(world.tools, memory, nil) }, film, 1, 3)
	local found = world.value(function(told) return finder.find_scene_changes({ source = its, least = 0.1, pictures_per_second = 10 }, told) end)
	eq(#found, 2, finder.name)
	near(found[1].at_seconds, 1.2, 1e-9)
	near(found[2].at_seconds, 2, 1e-9)
	local other = world.value(function(told) return own(world).scenes.find_scene_changes({ source = its, least = 0.1, pictures_per_second = 10 }, told) end)
	for i = 1, 2 do near(found[i].difference, other[i].difference, finder.most_off + 1e-5, finder.name) end
	eq(#world.value(function(told) return finder.find_scene_changes({ source = its, least = 0.9, pictures_per_second = 10 }, told) end), 0)
end

local finding_watched = require("media.finding_watched")
SOUND, PICTURE, SCENE = neighbors.watched(SOUND, finding_watched.SoundFinder), neighbors.watched(PICTURE, finding_watched.PictureFinder), neighbors.watched(SCENE, finding_watched.SceneFinder)
local tests = {}
for _, one in ipairs({ { SOUND, ON_SOUND }, { PICTURE, ON_PICTURE }, { SCENE, ON_SCENE } }) do for name, test in pairs(neighbors.each(support, one[1], one[2])) do tests[name] = test end end
return tests
