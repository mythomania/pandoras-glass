-- Recording what is live: the same tests for each impl of media.recording's Recorder, with sources that are made up. FFMPEG and FFPROBE say where the programs are.
-- With RECORD_INTO in the environment it's what one of these tests runs: it records into this folder, with the impl that RECORD_WITH names, and kills itself in the middle.
local images = require("media.images")
local mixing = require("media.mixing")
local neighbors = require("neighbors")
local painting = require("media.painting")
local pieces = require("media.pieces")
local recording = require("media.recording")
local results = require("results")
local wav = require("media.wav")
local workshops = require("media.workshop")
local support = ...
local memory, eq = support.memory, support.eq

local RATE, PICTURES = 16000, 20
local function painter(world) return require("media.own_painter")(world.tools, memory, nil) end
local function mixer(world) return require("media.own_mixer")(world.tools, memory) end
local function near(got, wanted, most, what) assert(got and math.abs(got - wanted) <= most, ("%s: %s and not %s"):format(what or "it is", tostring(got), wanted)) end
local function shop(world, name, variable, own)
	return workshops.new({ tools = world.tools, program = assert(world.shut_in_commands().open(world.need(name, variable))), place = world.shut_in_commands().place(own.path, "write"), folder = world.folder(own.path), environment = {} })
end

-- Red says which picture of ten it is; a tone of 500 Hz and half of 1.
local function live(world, seconds)
	local parts = {}
	-- It changes in the middle between two pictures, so that rounding doesn't matter.
	for i = 0, seconds * PICTURES do parts[i + 1] = { seconds = (i == 0 and 0.5 or 1) / PICTURES, picture = { is = "framed", picture = { is = "color", color = { red = i % 10 / 10, green = 1, blue = 0, opacity = 1 } }, left_px = 0, top_px = 0, width_px = 40, height_px = 20 } } end
	local film = { seconds = seconds, picture = { is = "sequence", parts = parts }, sounds = { { sound = { is = "louder", sound = { is = "tone", hz = 500 }, times = 0.5 } } }, subtitles = {}, chapters = {}, about = {} }
	return assert(require("media.film_live")({ tools = world.tools, memory = memory, painter = painter(world), mixer = mixer(world) }, film, { pictures_per_second = PICTURES, samples_per_second = RATE, channels = 2 }))
end

-- They leave what else a check needs in world.with: a cutter for its files, and how they end.
local IMPLS, CHECKS = {}, {}
function IMPLS.of_our_own(world)
	world.with = { cutter = wav.cutter(world.tools), ending = "wav" }
	return wav.recorder(world.tools, memory)
end
function IMPLS.of_ffmpeg(world)
	local own = world.directory()
	local workshop = shop(world, "ffmpeg", "FFMPEG", own)
	world.with = { cutter = require("media.ffmpeg_cutter")({ workshop = workshop, looking = shop(world, "ffprobe", "FFPROBE", own) }), ending = "mkv" }
	return require("media.ffmpeg_recorder")(workshop, memory)
end

local function wanted(source, folder, more)
	local all = { live = source, folder = folder, seconds_per_piece = 0.4, quality = { is = "exact" } }
	for name, value in pairs(more or {}) do all[name] = value end
	return all
end
local function open(world, file)
	local own = world.directory()
	local opener = require("media.ffmpeg_opener")({ tools = world.tools, memory = memory, ffmpeg = assert(world.shut_in_commands().open(world.need("ffmpeg", "FFMPEG"))), ffprobe = assert(world.shut_in_commands().open(world.need("ffprobe", "FFPROBE"))),
		place = world.shut_in_commands().place(own.path, "write"), folder = world.folder(own.path), environment = {} })
	return world.value(function(told) return opener.open(file, told) end).value.film
end
-- All pieces as one film, opened.
local function whole(world, folder)
	local all = world.value(function(told) return recording.list_pieces(folder, told) end)
	local joined = world.value(function(told) return world.with.cutter.join({ files = all, to = pieces.in_folder({ folder = world.folder(world.directory().path), name = "whole" }) }, told) end)
	return open(world, joined.value), #all
end
local function samples(world, sound, rate, channels, count)
	return world.value(function(told) return mixing.mix({ tools = world.tools, memory = memory, mixer = mixer(world) }, { sound = sound, samples_per_second = rate, channels = channels, first = 0, count = count }, told) end).values
end
local function red(world, picture, at) return world.value(function(told) return painting.paint({ tools = world.tools, memory = memory, painter = painter(world) }, { picture = picture, scale = 1, at_seconds = at }, told) end).values:get(0) / 65535 end
-- That it's what live(…) gave, from its beginning.
local function check(world, recorder, own, seconds)
	near(own.seconds, seconds, 0.06, "seconds")
	-- Where it was stopped, one of both can be a little ahead.
	local count = math.floor((seconds - 0.1) * RATE)
	local got = samples(world, own.sounds[1].sound, RATE, 2, count)
	for i = 0, count - 1 do
		local value = 0.5 * math.sin(2 * math.pi * 500 * i / RATE)
		if math.abs(got:get(i * 2 + 1) - value) > 1e-3 then error(("sample %d is %g and not %g"):format(i, got:get(i * 2 + 1), value)) end
	end
	if not recorder.has_pictures then return end
	local late, seen = 0, {}
	for i = 0, math.floor(seconds * PICTURES + 0.5) - 1 do seen[#seen + 1] = ("%.2f"):format(red(world, own.picture, (i + 0.5) / PICTURES)) end
	for i = 0, math.floor(seconds * PICTURES + 0.5) - 1 do if math.abs(red(world, own.picture, (i + 0.5) / PICTURES) - i % 10 / 10) > 0.01 then late = late + 1 end end
	-- Those that weren't painted in time, on a busy computer.
	assert(late <= seconds * PICTURES / 4, late .. " pictures aren't what they were: " .. table.concat(seen, " "))
end

function CHECKS.pieces_are_one_film_again(world, recorder)
	local folder, progress = world.folder(world.directory().path), 0
	local both = world.value(function(told)
		local running = recorder.record(wanted(live(world, 1.5), folder), told)
		running.follow_progress(function(now) progress = now.done end)
		return running
	end)
	near(both.value.seconds, 1.5, 0.06)
	eq(both.value.count_pieces, 4)
	near(progress, 1.5, 0.06)
	if not recorder.has_pictures then eq(both.losses[1].what, "the pictures") end
	local own, count = whole(world, folder)
	eq(count, 4)
	check(world, recorder, own, 1.5)
end

function CHECKS.stopping_is_how_it_ends(world, recorder)
	local folder = world.folder(world.directory().path)
	local both = world.value(function(told)
		local running
		running = recorder.record(wanted(live(world, 60), folder, { seconds_per_piece = 10 }), told)
		running.follow_progress(function(now) if now.done > 0.7 then running.stop() end end)
		return running
	end)
	assert(both.value.seconds > 0.7 and both.value.seconds < 5, both.value.seconds)
	eq(both.value.count_pieces, 1)
	check(world, recorder, (whole(world, folder)), both.value.seconds)
end

-- A source that says all at once. what: a list of { picture = red } or { samples = count, value }, with at_seconds
local function scripted(world, what, ends_with)
	return { pictures = { width_px = 4, height_px = 2, pictures_per_second = 10 }, sound = { channels = 1, samples_per_second = 1000 }, follow = function(on, told)
		return results.later(world.tools, function(result)
			for _, one in ipairs(what) do
				if one.samples then
					local all = mixing.new(memory, 1000, 1, one.samples)
					for i = 0, one.samples - 1 do all.values:set(i, one.value) end
					if on.sound then on.sound({ samples = all, at_seconds = one.at_seconds }) end
				elseif on.picture then
					local image = images.new(memory, { left_px = 0, top_px = 0, width_px = 4, height_px = 2 })
					for i = 0, 7 do
						image.values:set(i * 4, one.picture * 65535)
						image.values:set(i * 4 + 3, 65535)
					end
					on.picture({ image = image, at_seconds = one.at_seconds })
				end
			end
			told(result)
		end, ends_with)
	end }
end
local SCRIPT = { { at_seconds = 0, samples = 300, value = 0.25 }, { at_seconds = 0, picture = 0.2 }, { at_seconds = 0.2, picture = 0.4 }, { at_seconds = 0.9, picture = 0.6 }, { at_seconds = 0.8, samples = 400, value = 0.5 } }

function CHECKS.what_did_not_come(world, recorder)
	local folder = world.folder(world.directory().path)
	local both = world.value(function(told) return recorder.record(wanted(scripted(world, SCRIPT, results.nothing), folder, { seconds_per_piece = 0.5 }), told) end)
	near(both.value.seconds, 1.2, 1e-6)
	eq(both.value.count_pieces, 3)
	local own = whole(world, folder)
	local got = samples(world, own.sounds[1].sound, 1000, 1, 1200)
	for i = 0, 1199 do near(got:get(i), i < 300 and 0.25 or i < 800 and 0 or 0.5, 1e-6, "sample " .. i) end
	-- The one before stays, also from one piece to the next.
	if recorder.has_pictures then for i, value in ipairs({ 0.2, 0.2, 0.4, 0.4, 0.4, 0.4, 0.4, 0.4, 0.4, 0.6, 0.6, 0.6 }) do near(red(world, own.picture, (i - 0.5) / 10), value, 0.001, "picture " .. i) end end
end

function CHECKS.what_breaks_in_the_middle(world, recorder)
	local folder = world.folder(world.directory().path)
	local both = world.value(function(told) return recorder.record(wanted(scripted(world, SCRIPT, results.failed("the cable")), folder), told) end)
	near(both.value.seconds, 1.2, 1e-6)
	local why
	for _, loss in ipairs(both.losses) do if loss.what:find("^what came after") then why = loss.why end end
	eq(why, "the cable")
	near((whole(world, folder)).seconds, 1.2, 0.06)
	-- What is there already isn't replaced.
	eq(world.ask(function(told) return recorder.record(wanted(scripted(world, SCRIPT, results.nothing), folder), told) end).is, "failed")
	eq(world.ask(function(told) return recorder.record(wanted(scripted(world, {}, results.nothing), world.folder(world.directory().path)), told) end).is, "failed")
	-- With one missing, only those before it belong together.
	for _, one in ipairs(world.value(function(told) return results.list_all(folder.list, told) end)) do if one.name:find("^000002") then world.value(one.remove) end end
	eq(#world.value(function(told) return recording.list_pieces(folder, told) end), 1)
end

function CHECKS.killed_in_the_middle(world, recorder)
	local own = world.directory()
	local ok, printed = support.run(100, "env", "RECORD_INTO=" .. own.path, "RECORD_WITH=" .. (world.with.ending == "wav" and "of_our_own" or "of_ffmpeg"), support.root .. "/bin/luajit", support.root .. "/tests/run.lua", "media_recording: until_killed")
	-- Not even a line about its test: it had no time.
	assert(not ok and not printed:find("FAIL") and not printed:find("passed"), printed)
	local film, count = whole(world, world.folder(own.path))
	assert(count >= 3, count)
	check(world, recorder, film, count * 0.4)
end

local into = support.program("RECORD_INTO")
if into then return neighbors.each(support, { here = IMPLS[support.program("RECORD_WITH")] }, { until_killed = function(world, recorder)
	local c = support.libc
	world.value(function(told)
		local running = recorder.record(wanted(live(world, 60), world.folder(into)), told)
		running.follow_progress(function() if support.files.read_file(into .. "/000003." .. world.with.ending) then c.kill(c.getpid(), c.SIGKILL) end end)
		return running
	end)
end }) end

local tests = neighbors.each(support, neighbors.watched(IMPLS, require("media.recording_watched").Recorder), CHECKS)
-- H.264: about what they were.
for name, test in pairs(neighbors.each(support, { with_ffmpeg = IMPLS.of_ffmpeg }, { smaller_pictures = function(world, recorder)
	local folder = world.folder(world.directory().path)
	local both = world.value(function(told) return recorder.record(wanted(live(world, 1), folder, { quality = { is = "bits per second", pictures = 500000 } }), told) end)
	eq(both.value.count_pieces, 3)
	local own = whole(world, folder)
	near(own.seconds, 1, 0.06)
	near(red(world, own.picture, 0.225), 0.4, 0.15)
end })) do tests[name] = test end
return tests
