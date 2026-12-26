-- Files from strangers: what a program is given gets at nothing else, whatever it says, and it can't take all of the memory or go on for ever. MAGICK, FFMPEG, FFPROBE and BWRAP say where the
-- programs are.
local ffmpeg = require("commands.made.ffmpeg")
local magick = require("commands.made.magick")
local neighbors = require("neighbors")
local painting = require("media.painting")
local pieces = require("media.pieces")
local results = require("results")
local workshops = require("media.workshop")
local support = ...
local memory, eq = support.memory, support.eq

local function shop(world, name, variable, own)
	own = own or world.directory()
	return workshops.new({ tools = world.tools, program = assert(world.shut_in_commands().open(world.need(name, variable))), place = world.shut_in_commands().place(own.path, "write"), folder = world.folder(own.path), environment = {} })
end
local function opener(world)
	local own = world.directory()
	return require("media.ffmpeg_opener")({ tools = world.tools, memory = memory, ffmpeg = assert(world.shut_in_commands().open(world.need("ffmpeg", "FFMPEG"))), ffprobe = assert(world.shut_in_commands().open(world.need("ffprobe", "FFPROBE"))),
		place = world.shut_in_commands().place(own.path, "write"), folder = world.folder(own.path), environment = {} })
end
local function cutter(world)
	local own = world.directory()
	return require("media.ffmpeg_cutter")({ workshop = shop(world, "ffmpeg", "FFMPEG", own), looking = shop(world, "ffprobe", "FFPROBE", own) })
end
local function file_of(world, own, name) return world.value(function(told) return require("folders.folder").find(world.folder(own.path), name, told) end).file end
-- With all of the user's rights, as it would be without what is tested here -> what it wrote, or nil
local function run_freely(world, itself, own, path, words)
	local list, output, ending = {}, {}, nil
	for i, one in ipairs(words) do list[i] = itself.raw(one) end
	local run = assert(assert(world.commands.open(path)):run(itself.call(list), { directory = world.commands.place(own.path, "write") }, { output = function(bytes) output[#output + 1] = bytes end, said = function() end, ended = function(how) ending = how end }))
	return function()
		world.run(function() return ending end)
		return ending.code == 0 and table.concat(output) or nil
	end, function() return ending ~= nil end, run
end

local T = {}

function T.a_drawing_that_names_other_files(world)
	local own, path = world.directory(), world.need("magick", "MAGICK")
	assert(run_freely(world, magick.itself, own, path, { "-size", "8x8", "xc:#ff0000", "secret.png" })())
	local drawing = '<svg xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink" width="8" height="8"><rect width="8" height="8" fill="#00f"/><image width="8" height="8" xlink:href="secret.png"/><image width="8" height="8" href="' .. own.path .. '/secret.png"/></svg>'
	own.write("a.svg", drawing)
	-- ImageMagick draws with librsvg, which doesn't follow these, or by itself where it's built without that, and then it does.
	local words = { "msvg:a.svg", "-depth", "8", "rgb:-" }
	eq(assert(run_freely(world, magick.itself, own, path, words)()):sub(1, 3), "\255\0\0", "this drawing isn't what this test is about")
	local shown = world.ask(function(told)
		return workshops.work(shop(world, "magick", "MAGICK"), { { ending = "svg", content = drawing } }, function(bench)
			words[1] = "msvg:" .. bench.names[1]
			local list = {}
			for i, one in ipairs(words) do list[i] = magick.itself.raw(one) end
			bench.run(magick.itself.call(list), nil, function(output) bench.tell(results.done(output)) end)
		end, told)
	end)
	assert(shown.is == "failed" or shown.value:sub(1, 3) == "\0\0\255", "it shows another file")
	local opened = world.value(function(told) return require("media.magick_opener")(shop(world, "magick", "MAGICK"), memory).open(file_of(world, own, "a.svg"), told) end).value
	local image = world.value(function(told)
		return painting.paint({ tools = world.tools, memory = memory, painter = require("media.magick_painter")(shop(world, "magick", "MAGICK"), memory) }, { picture = opened.picture, scale = 1, at_seconds = 0 }, told)
	end)
	for i = 0, 63 do
		eq(image.values:get(i * 4), 0, "it shows another file")
		eq(image.values:get(i * 4 + 2), 65535)
	end
end

function T.pictures_that_are_scripts(world)
	local own = world.directory()
	own.write("secret.txt", "a secret")
	local one = require("media.magick_opener")(shop(world, "magick", "MAGICK"), memory)
	for name, content in pairs({ mvg = "push graphic-context\nviewbox 0 0 8 8\nimage over 0,0 8,8 'text:" .. own.path .. "/secret.txt'\npop graphic-context\n", msl = '<?xml version="1.0"?>\n<image><read filename="' .. own.path .. '/secret.txt"/></image>', ps = "%!PS\n(secret.txt) run\n" }) do
		own.write("a." .. name, content)
		local result = world.ask(function(told) return one.open(file_of(world, own, "a." .. name), told) end)
		eq(result.is, "failed", name)
		assert(result.why:find("no picture", 1, true), result.why)
	end
end

local FILM = support.root .. "/tests/film/small.mkv"
function T.a_film_that_names_others(world)
	local own, path = world.directory(), world.need("ffmpeg", "FFMPEG")
	own.write("other.mkv", support.read(FILM))
	-- FFmpeg serves a film once, and ends then.
	local port = world.port()
	assert(run_freely(world, ffmpeg.itself, own, path, { "-i", "other.mkv", "-c:v", "mpeg2video", "-f", "mpegts", "part.ts" })())
	local _, has_served, serving = run_freely(world, ffmpeg.itself, own, path, { "-re", "-i", "part.ts", "-c", "copy", "-listen", "1", "-f", "mpegts", ("http://127.0.0.1:%d/part.ts"):format(port) })
	own.write("list.ffconcat", "ffconcat version 1.0\nfile other.mkv\n")
	own.write("here.m3u8", "#EXTM3U\n#EXT-X-TARGETDURATION:3\n#EXTINF:2,\npart.ts\n#EXT-X-ENDLIST\n")
	own.write("there.m3u8", ("#EXTM3U\n#EXT-X-TARGETDURATION:3\n#EXTINF:2,\nhttp://127.0.0.1:%d/part.ts\n#EXT-X-ENDLIST\n"):format(port))
	for _, name in ipairs({ "list.ffconcat", "here.m3u8" }) do assert(run_freely(world, ffmpeg.itself, own, path, { "-i", name, "-f", "null", "-" })(), name .. " isn't what this test is about") end
	for _, name in ipairs({ "list.ffconcat", "here.m3u8", "there.m3u8" }) do
		eq(world.ask(function(told) return opener(world).open(file_of(world, own, name), told) end).is, "failed", name)
		eq(world.ask(function(told) return cutter(world).cut({ file = file_of(world, own, name), from_seconds = 0, to_seconds = 1, to = pieces.in_folder({ folder = world.folder(own.path), name = "cut" }) }, told) end).is, "failed", name)
	end
	eq(has_served(), false, "somebody asked for it")
	assert(run_freely(world, ffmpeg.itself, own, path, { "-protocol_whitelist", "file,http,tcp", "-i", "there.m3u8", "-f", "null", "-" })(), "nobody would have got it")
	serving:stop()
	world.run(has_served)
end

function T.one_that_is_too_large(world)
	local own = world.directory()
	-- 65535 x 65535 px in 43 bytes
	own.write("large.gif", "GIF89a\255\255\255\255\128\0\0\0\0\0\255\255\255,\0\0\0\0\255\255\255\255\0\2\2D\1\0;")
	local began = world.tools.now_ms()
	eq(world.ask(function(told) return require("media.magick_opener")(shop(world, "magick", "MAGICK"), memory).open(file_of(world, own, "large.gif"), told) end).is, "failed")
	assert(world.tools.now_ms() - began < 15000)
end

function T.nothing_runs_that_is_not_shut_in(world)
	local own = world.directory()
	local free = workshops.new({ tools = world.tools, program = assert(world.commands.open(world.need("magick", "MAGICK"))), place = world.commands.place(own.path, "write"), folder = world.folder(own.path), environment = {} })
	local result = world.ask(function(told) return require("media.magick_opener")(free, memory).open(file_of(world, { path = support.root .. "/tests/picture" }, "alpha.png"), told) end)
	eq(result.is, "failed")
	assert(result.why:find("isn't shut in", 1, true), result.why)
	eq(#world.value(function(told) return results.list_all(world.folder(own.path).list, told) end), 0)
end

function T.one_that_stands_still(world)
	local own = shop(world, "cat", "CAT")
	own.most_seconds = 0.3
	local result = world.ask(function(told) return workshops.work(own, {}, function(bench) bench.run({ program = "cat", words = { "-", "/dev/zero" }, places = {} }, nil, function() end) end, told) end)
	eq(result.is, "failed")
	assert(result.why:find("took longer than", 1, true), result.why)
end

return neighbors.each(support, { shut_in = function() end }, T)
