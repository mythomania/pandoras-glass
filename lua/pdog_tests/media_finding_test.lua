-- The analyzers: the same tests for each implementation of media_analysis.SoundAnalyzer, ImageAnalyzer and SceneAnalyzer.
local images = require("media.pixel_buffer")
local mixing = require("media.audio_mixing")
local neighbors = require("pdog_tests.neighbors")
local painting = require("media.rendering")
local sounds = require("media.sounds")
local support = ...
local memory, eq = support.memory, support.eq

local function own(world) return require("media.lua_analyzer")(world.tools, memory) end
local SOUND = { of_our_own = function(world) return own(world).sound_analyzer end }
local PICTURE = { of_our_own = function(world) return own(world).image_analyzer end }
local SCENE = { of_our_own = function(world) return own(world).scene_analyzer end }
local ON_SOUND, ON_PICTURE, ON_SCENE = {}, {}, {}

local function source(world, sound, rate, channels) return mixing.create_sound_source({ event_loop = world.tools, memory = memory, mixer = require("media.lua_mixer")(world.tools, memory) }, sound, rate, channels) end
local function near(got, wanted, most, what) assert(got and math.abs(got - wanted) <= most, ("%s: %s and not %s"):format(what or "it is", tostring(got), wanted)) end
-- Tones of so many seconds, each with its largest value in decibels below 1.
local function tones(list)
	local parts = {}
	for i, one in ipairs(list) do parts[i] = { input = { discriminator = "amplified", input = { discriminator = "tone", frequency_hz = 1000 }, gain = sounds.gain_from_decibels(one[2]) }, duration_seconds = one[1] } end
	return { discriminator = "sequence", parts = parts }
end

function ON_SOUND.silence(world, finder)
	local quiet = { discriminator = "silence" }
	-- At its beginning and end, in the middle, across what is read at once (5 s), and one that is too short. The first sample of a tone is 0, and so is every 4th.
	local tone = { discriminator = "amplified", input = { discriminator = "tone", frequency_hz = 12000 }, gain = 0.5 }
	local sound = { discriminator = "sequence", parts = { { input = quiet, duration_seconds = 1 }, { input = tone, duration_seconds = 3 }, { input = quiet, duration_seconds = 2 }, { input = tone, duration_seconds = 1 }, { input = quiet, duration_seconds = 0.4 }, { input = tone, duration_seconds = 1 }, { input = quiet, duration_seconds = 0.5 } } }
	local found = world.value(function(told) return finder.find_silence({ source = source(world, sound, 48000, 2), max_amplitude = 0.01, min_duration_seconds = 0.5 }, told) end)
	eq(#found, 3, finder.name)
	-- A tone begins and ends with a sample of 0, or the other way round.
	local sample = 1.01 / 48000
	for i, wanted in ipairs({ { 0, 1 }, { 4, 2 }, { 8.4, 0.5 } }) do
		near(found[i].start_seconds, wanted[1], sample + finder.max_error_seconds, finder.name)
		near(found[i].duration_seconds, wanted[2], 2 * sample + finder.max_error_seconds, finder.name)
	end
	-- One channel that isn't silent is enough.
	local left = { discriminator = "channels mapped", input = { discriminator = "tone", frequency_hz = 100 }, channel_gains = { { 1 }, { 0 } } }
	eq(#world.value(function(told) return finder.find_silence({ source = source(world, { discriminator = "sequence", parts = { { input = left, duration_seconds = 2 } } }, 8000, 2), max_amplitude = 0.5, min_duration_seconds = 0.5 }, told) end), 0)
	eq(world.ask(function(told) return finder.find_silence({ source = source(world, quiet, 8000, 1), max_amplitude = 0.5, min_duration_seconds = 0.5 }, told) end).discriminator, "failed")
end
function ON_SOUND.loudness(world, finder)
	local function measured(sound, channels) return world.value(function(told) return finder.measure_loudness(source(world, sound, 48000, channels), told) end) end
	-- EBU Tech 3341, table 1, tests 1 to 4: 0.1 LU may be missing or too much. For the others the times are a fourth.
	for i, one in ipairs({ { { { 20, -23 } }, -23 }, { { { 20, -33 } }, -33 }, { { { 2.5, -36 }, { 15, -23 }, { 2.5, -36 } }, -23 }, { { { 2.5, -72 }, { 2.5, -36 }, { 15, -23 }, { 2.5, -36 }, { 2.5, -72 } }, -23 } }) do
		local loud = measured(tones(one[1]), 2)
		near(loud.integrated_lufs, one[2], 0.1 + finder.max_error_decibels, finder.name .. ", test " .. i)
		near(20 * math.log10(loud.peak_amplitude), one[2], 0.01, finder.name)
	end
	-- One channel is half of two.
	near(measured(tones({ { 5, -20 } }), 1).integrated_lufs, -20 - 10 * math.log10(2), 0.1, finder.name)
	local quiet = measured({ discriminator = "sequence", parts = { { input = { discriminator = "silence" }, duration_seconds = 3 } } }, 2)
	eq(quiet.integrated_lufs, nil)
	eq(quiet.peak_amplitude, 0)
	eq(world.ask(function(told) return finder.measure_loudness(source(world, tones({ { 1, -20 } }), 44100, 2), told) end).discriminator, "failed")
end
local function image_of(width, height, at)
	local image = images.create_image(memory, { left_px = 0, top_px = 0, width_px = width, height_px = height })
	for y = 0, height - 1 do
		for x = 0, width - 1 do for channel, value in ipairs({ at(x, y) }) do image.rgba_values:set((y * width + x) * 4 + channel - 1, math.floor(value * 65535 + 0.5)) end end
	end
	return image
end
function ON_PICTURE.borders(world, finder)
	-- Dust of 0.02 on a gray border, and a letter that isn't a rectangle.
	local image = image_of(30, 20, function(x, y)
		if x == 7 and y >= 3 and y < 9 or y == 5 and x >= 6 and x < 21 then return 1, 0, 0, 1 end
		return 0.5 + (x * 7 + y) % 3 * 0.01, 0.5, 0.5, 1
	end)
	local function inside(border, of) return world.value(function(told) return finder.find_content_bounds({ image = of or image, border_color = border.color, tolerance = border.tolerance }, told) end).content_bounds end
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
	local function alike(a, b) return world.value(function(told) return finder.measure_similarity({ first_image = a, second_image = b }, told) end) end
	near(alike(one, one), 1, finder.max_error, finder.name)
	-- Other colors aren't alike, and neither is what can be seen through, also if it's black. The mean of gray numbers is the same in all of these.
	local flat = 0.5 / 0.7152
	local gray = image_of(40, 40, function(x, y) local light = (x + y) % 9 / 9 return 0.5 * light, 0.5 * light, 0.5 * light, 1 end)
	local green = image_of(40, 40, function(x, y) return 0, flat * ((x + y) % 9 / 9), 0, 1 end)
	assert(alike(gray, green) < 0.2, alike(gray, green))
	assert(alike(image_of(20, 20, function() return 0, 0, 0, 1 end), image_of(20, 20, function() return 0, 0, 0, 0.2 end)) < 0.5)
	-- Two that are the same everywhere: only the first part of the index is left.
	local dark, light = image_of(20, 20, function() return 0.3, 0.3, 0.3, 1 end), image_of(20, 20, function() return 0.6, 0.6, 0.6, 1 end)
	near(alike(dark, light), (2 * 0.3 * 0.6 + 1e-4) / (0.09 + 0.36 + 1e-4), finder.max_error + 1e-4, finder.name)
	-- Worse and worse.
	local before = 1
	for _, by in ipairs({ 0.05, 0.1, 0.3 }) do
		local other = image_of(40, 40, function(x, y)
			local r, g, b = at(x, y)
			local noise = by * ((x * 13 + y * 29) % 17 / 8 - 1)
			return math.max(0, math.min(1, r + noise)), math.max(0, math.min(1, g + noise)), b, 1
		end)
		local value = alike(one, other)
		assert(value < before - 0.005, ("worse isn't less: %f after %f"):format(value, before))
		before = value
	end
	eq(world.ask(function(told) return finder.measure_similarity({ first_image = one, second_image = dark }, told) end).discriminator, "failed")
end

function ON_SCENE.scene_changes(world, finder)
	-- A bar moves over a gray that gets lighter, cut at 1.2 s to something else, and back at 2 s.
	local function framed(picture) return { discriminator = "cropped", input = picture, left_px = 0, top_px = 0, width_px = 32, height_px = 18 } end
	local function gray(value) return { discriminator = "color", color = { red = value, green = value, blue = value, opacity = 1 } } end
	local bar = { discriminator = "translated", x_offset_px = { discriminator = "keyframes", keyframes = { { at_seconds = 0, value = 0, interpolation = "linear" }, { at_seconds = 3, value = 24, interpolation = "linear" } } }, y_offset_px = 0, mixing_space = "sRGB", input = { discriminator = "cropped", input = gray(1), left_px = 0, top_px = 0, width_px = 4, height_px = 18 } }
	local first = framed({ discriminator = "overlaid", below = framed(gray(0.2)), above = bar })
	local film = { discriminator = "sequence", parts = { { input = first, duration_seconds = 1.2 }, { input = framed({ discriminator = "gradient", shape = "linear", start_x_px = 0, start_y_px = 0, end_x_px = 32, end_y_px = 0, stops = { { offset = 0, color = { red = 1, green = 0, blue = 0, opacity = 1 } }, { offset = 1, color = { red = 1, green = 1, blue = 0, opacity = 1 } } } }), duration_seconds = 0.8 }, { input = first, duration_seconds = 1 } } }
	local its = painting.create_image_source({ event_loop = world.tools, memory = memory, renderer = require("media.lua_renderer")(world.tools, memory, nil) }, film, 1, 3)
	local found = world.value(function(told) return finder.find_scene_changes({ source = its, min_difference = 0.1, frames_per_second = 10 }, told) end)
	eq(#found, 2, finder.name)
	near(found[1].at_seconds, 1.2, 1e-9)
	near(found[2].at_seconds, 2, 1e-9)
	eq(#world.value(function(told) return finder.find_scene_changes({ source = its, min_difference = 0.9, frames_per_second = 10 }, told) end), 0)
end

local media_analysis_observer = require("media.media_analysis_observer")
SOUND, PICTURE, SCENE = neighbors.watched(SOUND, media_analysis_observer.SoundAnalyzer), neighbors.watched(PICTURE, media_analysis_observer.ImageAnalyzer), neighbors.watched(SCENE, media_analysis_observer.SceneAnalyzer)
local tests = {}
for _, one in ipairs({ { SOUND, ON_SOUND }, { PICTURE, ON_PICTURE }, { SCENE, ON_SCENE } }) do for name, test in pairs(neighbors.each(support, one[1], one[2])) do tests[name] = test end end
return tests
