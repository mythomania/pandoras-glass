-- What is live: the same tests for each impl of media.live's Live, with sources that are made up. FFMPEG says where the program is.
local ffmpeg = require("commands.made.ffmpeg")
local images = require("media.images")
local live = require("media.live")
local mixing = require("media.mixing")
local neighbors = require("neighbors")
local painting = require("media.painting")
local support = ...
local memory, eq = support.memory, support.eq
local command = ffmpeg.itself

local function painter(world) return require("media.own_painter")(world.tools, memory, nil) end
local function mixer(world) return require("media.own_mixer")(world.tools, memory) end
local function near(got, wanted, most, what) assert(got and math.abs(got - wanted) <= most, ("%s: %s and not %s"):format(what or "it is", tostring(got), wanted)) end
local WIDTH, HEIGHT = 40, 20

-- A picture that's red at the top left and green elsewhere; a tone of 500 Hz and half of 1. For so many seconds.
local IMPLS, CHECKS = {}, {}
function IMPLS.of_our_own(world)
	return function(seconds)
		local film = { seconds = seconds, sounds = { { sound = { is = "louder", sound = { is = "tone", hz = 500 }, times = 0.5 } } }, subtitles = {}, chapters = {}, about = {},
			picture = { is = "sequence", parts = { { seconds = 100, picture = { is = "laid", below = { is = "framed", picture = { is = "color", color = { red = 0, green = 1, blue = 0, opacity = 1 } }, left_px = 0, top_px = 0, width_px = WIDTH, height_px = HEIGHT },
				above = { is = "framed", picture = { is = "color", color = { red = 1, green = 0, blue = 0, opacity = 1 } }, left_px = 0, top_px = 0, width_px = WIDTH / 2, height_px = HEIGHT / 2 } } } } } }
		return assert(require("media.film_live")({ tools = world.tools, memory = memory, painter = painter(world), mixer = mixer(world) }, film, { pictures_per_second = 20, samples_per_second = 16000, channels = 2 }))
	end
end
function IMPLS.of_ffmpeg(world)
	local program, place = assert(world.shut_in_commands().open(world.need("ffmpeg", "FFMPEG"))), world.shut_in_commands().place(world.directory().path, "write")
	return function(seconds)
		return require("media.ffmpeg_live")({ tools = world.tools, memory = memory, program = program, place = place, environment = {} }, {
			{ gives = "pictures", arguments = { command.raw("-re"), command.f("lavfi"), command.i(("color=0x00ff00:s=%dx%d:r=20:d=%g,format=gbrp,drawbox=0:0:%d:%d:0xff0000:fill"):format(WIDTH, HEIGHT, seconds, WIDTH / 2, HEIGHT / 2)) } },
			{ gives = "sound", arguments = { command.raw("-re"), command.f("lavfi"), command.i(("aevalsrc=0.5*sin(2*PI*500*t):s=16000:d=%g"):format(seconds)) } } },
			{ pictures = { width_px = WIDTH, height_px = HEIGHT, pictures_per_second = 20 }, sound = { channels = 2, samples_per_second = 16000 } })
	end
end

function CHECKS.comes_as_it_happens(world, of)
	local source, count, next_sample, begun, most_ahead = of(1.5), 0, 0, support.now_ms(), 0
	local wrong
	world.value(function(told)
		return source.follow({ picture = function(now)
			local image, at = now.image, now.at_seconds
			count = count + 1
			most_ahead = math.max(most_ahead, at - (support.now_ms() - begun) / 1000)
			local function color(x, y) return image.values:get((y * WIDTH + x) * 4) / 65535, image.values:get((y * WIDTH + x) * 4 + 1) / 65535 end
			local red, green = color(2, 2)
			if red < 0.98 or green > 0.02 then wrong = ("top left: %g %g"):format(red, green) end
			red, green = color(2, HEIGHT - 3)
			if red > 0.02 or green < 0.98 then wrong = ("bottom left: %g %g"):format(red, green) end
		end, sound = function(now)
			local samples, at = now.samples, now.at_seconds
			near(at * 16000, next_sample, 0.01, "a gap")
			for i = 0, samples.count - 1, 5 do
				local value = 0.5 * math.sin(2 * math.pi * 500 * (next_sample + i) / 16000)
				if math.abs(samples.values:get(i * 2 + 1) - value) > 1e-3 then wrong = ("sample %d: %g and not %g"):format(next_sample + i, samples.values:get(i * 2 + 1), value) end
			end
			next_sample = next_sample + samples.count
		end, missed = function(one) if one.what == "pictures" then count = count + 1 end end }, told)
	end)
	eq(wrong, nil)
	near(count, 30, 2)
	near(next_sample, 24000, 1100)
	-- Not all at once, and not before it's time. (FFmpeg reads the first half of a second of a made-up source at once.)
	assert(support.now_ms() - begun > 800, "it came too soon")
	assert(most_ahead < 0.6, most_ahead)
end
function CHECKS.is_stopped(world, of)
	eq(world.ask(function(told)
		local running
		running = of(100).follow({ picture = function() running.stop() end, sound = nil, missed = function() end }, told)
		return running
	end).is, "stopped")
end
-- What happens now can be changed as any picture.
function CHECKS.the_newest_picture(world, of)
	local source, ended = of(100), nil
	local newest = live.newest(world.tools, source, function(result) ended = result end)
	local picture = { is = "flipped", exchanged = "left and right", picture = { is = "given", source = newest.source } }
	local image = world.value(function(told) return painting.paint({ tools = world.tools, memory = memory, painter = painter(world) }, { picture = picture, scale = 1, at_seconds = 7 }, told) end)
	near(image.values:get(4 * (WIDTH - 3)) / 65535, 1, 0.02)
	near(image.values:get(4 * 3) / 65535, 0, 0.02)
	newest.running.stop()
	world.run(function() return ended end)
	eq(ended.is, "stopped")
	-- The last one stays.
	eq(world.ask(function(told) return newest.source.read(0, told) end).is, "done")
end
function CHECKS.is_kept(world, of)
	local source = of(100)
	local progressed = false
	local both = world.value(function(told)
		local keeping = live.keep({ tools = world.tools, memory = memory }, source, { seconds = 60, bytes = 2 ^ 28 }, told)
		keeping.follow_progress(function(progress)
			if progress.done >= 1 and not progressed then
				progressed = true
				keeping.finish()
			end
		end)
		return keeping
	end)
	local film = both.value
	assert(film.seconds >= 1 and film.seconds < 3, film.seconds)
	eq(film.pictures_per_second, 20)
	local samples = world.value(function(told) return mixing.mix({ tools = world.tools, memory = memory, mixer = mixer(world) }, { sound = film.sounds[1].sound, samples_per_second = 16000, channels = 1, first = 8, count = 8000 }, told) end)
	near(samples.values:get(0), 0.5 * math.sin(2 * math.pi * 500 * 8 / 16000), 1e-3)
	near(samples.values:get(7999), 0.5 * math.sin(2 * math.pi * 500 * 8007 / 16000), 1e-3)
	local image = world.value(function(told) return painting.paint({ tools = world.tools, memory = memory, painter = painter(world) }, { picture = film.picture, scale = 1, at_seconds = 0.5 }, told) end)
	near(image.values:get(0) / 65535, 1, 0.02)
	-- Only as much as there's room for.
	both = world.value(function(told) return live.keep({ tools = world.tools, memory = memory }, source, { seconds = 60, bytes = 50000 }, told) end)
	eq(both.losses[1].why, "there's no more room for it")
	both = world.value(function(told) return live.keep({ tools = world.tools, memory = memory }, source, { seconds = 0.5, bytes = 2 ^ 28 }, told) end)
	near(both.value.seconds, 0.5, 1e-6)
	eq(#both.losses <= 1, true)
end
local tests = neighbors.each(support, neighbors.watched(IMPLS, function(of, watcher) return function(seconds) return require("media.live_watched").Live(of(seconds), watcher) end end), CHECKS)
for name, test in pairs(neighbors.each(support, { with_ffmpeg = function() end }, { what_is_not_there = function(world)
	local program, place = assert(world.shut_in_commands().open(world.need("ffmpeg", "FFMPEG"))), world.shut_in_commands().place(world.directory().path, "write")
	local source = require("media.ffmpeg_live")({ tools = world.tools, memory = memory, program = program, place = place, environment = {} }, { { gives = "both", arguments = { command.i("nowhere.mp4") } } }, { pictures = { width_px = 10, height_px = 10, pictures_per_second = 5 }, sound = nil })
	eq(world.ask(function(told) return source.follow({ picture = function() end, sound = nil, missed = function() end }, told) end).is, "failed")
	eq(world.ask(function(told) return live.newest(world.tools, source, function() end).source.read(0, told) end).is, "failed")
end })) do tests[name] = test end
return tests
