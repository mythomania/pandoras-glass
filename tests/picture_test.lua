-- Pictures by picture.picture, as a program sees them. FFmpeg runs in locked processes.
--
-- The files in tests/picture/ were made with ImageMagick and avifenc from nothing that is somebody's. four.jpg, alpha.* and p3.avif have 48x32
-- pixels: red 200 30 40 at the upper left, green 30 180 60 at the upper right, blue 40 60 210 at the lower left, and light gray
-- 240 240 230. In alpha.*, green is half transparent (128 of 255) and blue wholly. p3.avif says that these numbers mean the colors of
-- Display P3. anim.*: 20x10, red, green and blue, for 0.2, 0.5 and 1 second. grid.avif is made of four tiles. bits.bmp: 9x7, one bit
-- for a pixel, all white but 3, 2.
local colors = require("picture.colors")
local pictures = require("picture.picture")
local processes = require("locked.process")
local support = ...
local eq, memory, c = support.eq, support.memory, support.libc

local function fail(why) error(why, 0) end
local sockets, _, pair = support.connections(fail)
local idle, other_end = pair()
local function read_file(path) return (support.files.read_file(path)) end
local start = processes({ c = c, memory = memory, architecture = support.architecture, root = support.root, socket = sockets,
	read_file = read_file, now_ms = support.now_ms, log = fail })
local started = {}
local its = pictures({ files = support.files, memory = memory, root = support.root, socket = sockets, now_ms = support.now_ms, start = function(work)
	local process, why = start(work)
	started[#started + 1] = process
	return process, why
end })

local function wait_until(is_done)
	local give_up = support.now_ms() + 60000
	while not is_done() do
		assert(other_end.fd and support.now_ms() < give_up, "nothing happens")
		idle:recv(16, 20)
	end
end
-- What ask(done) gives to done.
local function wait(ask)
	local value, why, is_done
	ask(function(...)
		value, why = ...
		is_done = true
	end)
	assert(not is_done, "it was there before the request")
	wait_until(function() return is_done end)
	return value, why
end
local function path_of(name) return support.root .. "/tests/picture/" .. name end
local function open(from) return assert(wait(function(done) its.open(type(from) == "string" and { path = path_of(from) } or from, done) end)) end
local function read(picture, options) return assert(wait(function(done) picture:read(options or {}, done) end)) end

-- Alpha, red, green and blue of a pixel.
local function at(image, x, y)
	local v = image.px:get(y * image.w + x)
	return { math.floor(v / 2 ^ 24), math.floor(v / 65536) % 256, math.floor(v / 256) % 256, v % 256 }
end
local function is_near(got, wanted, most, what)
	for i = 1, 4 do
		if math.abs(got[i] - wanted[i]) > most then error(("%s: %s, not %s"):format(what, table.concat(got, " "), table.concat(wanted, " ")), 2) end
	end
end
local COLORS = { R = { 255, 200, 30, 40 }, G = { 255, 30, 180, 60 }, B = { 255, 40, 60, 210 }, W = { 255, 240, 240, 230 } }
-- The four colors in the middle of the quarters, as in "RGBW": upper left, upper right, lower left, lower right.
local function has(image, wanted, what)
	local w, h = image.w, image.h
	for i, place in ipairs({ { 1, 1 }, { 3, 1 }, { 1, 3 }, { 3, 3 } }) do
		local x, y = math.floor(w * place[1] / 4), math.floor(h * place[2] / 4)
		is_near(at(image, x, y), COLORS[wanted:sub(i, i)], 3, what .. ", color " .. i)
	end
end

local function big(n, count)
	local out = {}
	for i = count, 1, -1 do out[i], n = string.char(n % 256), math.floor(n / 256) end
	return table.concat(out)
end
-- four.jpg with another segment behind its first two bytes.
local function with_segment(marker, bytes)
	local jpeg = assert(read_file(path_of("four.jpg")))
	return { bytes = jpeg:sub(1, 2) .. "\255" .. marker .. big(#bytes + 2, 2) .. bytes .. jpeg:sub(3) }
end
local function turned(way)
	return with_segment("\225", "Exif\0\0MM\0\42" .. big(8, 4) .. big(1, 2) .. big(0x112, 2) .. big(3, 2) .. big(1, 4) .. big(way, 2) .. "\0\0" .. big(0, 4))
end

-- An ICC profile for RGB. curve: a tag's bytes; the colors as X, Y and Z of red, green and blue.
local SRGB = { { 0.43607, 0.22249, 0.01392 }, { 0.38515, 0.71687, 0.09708 }, { 0.14307, 0.06061, 0.71410 } }
local function profile(curve, wanted)
	local tags, data = {}, {}
	local offset = 132 + 6 * 12
	for i, name in ipairs({ "r", "g", "b" }) do
		local xyz = "XYZ \0\0\0\0"
		for k = 1, 3 do xyz = xyz .. big(math.floor(wanted[i][k] * 65536 + 0.5), 4) end
		for _, one in ipairs({ { "XYZ", xyz }, { "TRC", curve } }) do
			tags[#tags + 1] = name .. one[1] .. big(offset, 4) .. big(#one[2], 4)
			data[#data + 1] = one[2]
			offset = offset + #one[2]
		end
	end
	return ("\0"):rep(16) .. "RGB XYZ " .. ("\0"):rep(12) .. "acsp" .. ("\0"):rep(88) .. big(6, 4) .. table.concat(tags) .. table.concat(data)
end
local function with_profile(bytes) return with_segment("\226", "ICC_PROFILE\0\1\1" .. bytes) end
local LINEAR = "curv\0\0\0\0" .. big(0, 4)

local T = {}

function T.each_way_that_a_picture_can_be_turned()
	-- How the four colors stand if one turns or mirrors them by hand: Exif 2.32, 4.6.4, Orientation.
	for way, wanted in ipairs({ "RGBW", "GRWB", "WBGR", "BWRG", "RBGW", "BRWG", "WGBR", "GWRB" }) do
		local picture = open(turned(way))
		local is_on_side = way > 4
		eq(picture.width, is_on_side and 32 or 48)
		eq(picture.height, is_on_side and 48 or 32)
		local all = read(picture)
		eq(all.w, picture.width)
		eq(all.h, picture.height)
		has(all, wanted, "way " .. way)
		has(read(picture, { fit = { width = 16, height = 16 } }), wanted, "small, way " .. way)
		-- Any part has the pixels of the whole.
		local part = { x = 5, y = 9, width = 23, height = 11 }
		local some = read(picture, { part = part })
		for y = 0, 10 do
			for x = 0, 22 do is_near(at(some, x, y), at(all, x + 5, y + 9), 0, "way " .. way .. " at " .. x .. " " .. y) end
		end
		picture:close()
	end
end

function T.sizes()
	local picture = open("four.jpg")
	eq(picture.format, "mjpeg")
	eq(picture.count, 1)
	eq(picture.lengths, nil)
	eq(picture.problem, nil)
	eq(picture.has_alpha, false)
	local small = read(picture, { fit = { width = 12, height = 100 } })
	eq(("%d %d %d %d"):format(small.w, small.h, small.width, small.height), "12 8 48 32")
	small = read(picture, { fit = { width = 1000, height = 1000 } })
	eq(small.w .. " " .. small.h, "48 32")
	local large = read(picture, { size = { width = 96, height = 96 } })
	eq(large.w .. " " .. large.h, "96 96")
	has(large, "RGBW", "larger")
	local function refused(options, wanted)
		local image, why = wait(function(done) picture:read(options, done) end)
		eq(image, nil)
		assert(why:find(wanted, 1, true), why)
	end
	refused({ number = 1 }, "the number of a picture can't be 1")
	refused({ part = { x = 40, y = 0, width = 9, height = 1 } }, "the width of a part can't be 9")
	refused({ part = { x = 0.5, y = 0, width = 9, height = 1 } }, "the left of a part can't be 0.5")
	refused({ size = { width = 2 ^ 20, height = 2 ^ 20 } }, "an image can't have 1048576x1048576 pixels")
	refused({ size = { width = 0, height = 5 } }, "the width of an image can't be 0")
	has(read(picture), "RGBW", "after what was refused")
	picture:close()
end

function T.colors_by_a_profile()
	local function light(v)
		v = v / 255
		return math.floor((v <= 0.0031308 and 12.92 * v or 1.055 * v ^ (1 / 2.4) - 0.055) * 255 + 0.5)
	end
	local picture = open(with_profile(profile(LINEAR, SRGB)))
	eq(picture.problem, nil)
	is_near(at(read(picture), 12, 8), { 255, light(200), light(30), light(40) }, 8, "without a curve")
	is_near(at(read(picture, { fit = { width = 12, height = 8 } }), 3, 2), { 255, light(200), light(30), light(40) }, 8, "and small")
	has(read(picture, { is_stored = true }), "RGBW", "as stored")
	picture:close()

	-- Its red is the green of sRGB, and the other way round.
	local gamma = "para\0\0\0\0" .. big(3, 2) .. "\0\0" .. big(157286, 4) .. big(62119, 4) .. big(3417, 4) .. big(5072, 4) .. big(2651, 4)
	picture = open(with_profile(profile(gamma, { SRGB[2], SRGB[1], SRGB[3] })))
	is_near(at(read(picture), 12, 8), { 255, 30, 200, 40 }, 4, "red and green swapped")
	picture:close()

	-- One that says nothing else than sRGB, and one that nobody understands.
	eq(colors.colors(profile(gamma, SRGB), memory), nil)
	picture = open(with_profile(profile("what\0\0\0\0", SRGB)))
	assert(picture.problem:find("its colors aren't exact", 1, true), picture.problem)
	has(read(picture), "RGBW", "with a profile that can't be read")
	picture:close()
end

function T.broken_profiles_are_a_reason_and_no_error()
	local whole = profile(LINEAR, SRGB)
	for size = 0, #whole - 1, 7 do
		local change, why = colors.colors(whole:sub(1, size), memory)
		eq(change, nil)
		assert(why and why ~= "", "of the first " .. size .. " bytes")
	end
end

function T.colors_by_tags()
	local picture = open("p3.avif")
	-- By the matrices of Display P3 and sRGB. What sRGB can't show is cut off.
	is_near(at(read(picture), 12, 8), { 255, 217, 0, 25 }, 8, "red of Display P3")
	is_near(at(read(picture), 36, 24), { 255, 240, 240, 230 }, 4, "gray stays gray")
	picture:close()
end

function T.transparency()
	for _, name in ipairs({ "alpha.png", "alpha.avif" }) do
		local picture = open(name)
		eq(picture.has_alpha, true)
		local all = read(picture)
		is_near(at(all, 12, 8), COLORS.R, 1, name)
		is_near(at(all, 36, 8), { 128, 15, 90, 30 }, 2, name .. ", half")
		is_near(at(all, 12, 24), { 0, 0, 0, 0 }, 0, name .. ", nothing")
		is_near(at(read(picture, { is_stored = true }), 36, 8), { 128, 30, 180, 60 }, 2, name .. ", as stored")
		-- Each pixel in the middle has one column of red and two of green at half: no color comes from where nothing is seen.
		local small = read(picture, { size = { width = 1, height = 2 } })
		is_near(at(small, 0, 0), { 192, math.floor((200 + 15) / 2), 60, 35 }, 2, name .. ", the mean")
		is_near(at(small, 0, 1), { 128, 120, 120, 115 }, 2, name .. ", the mean with nothing")
		picture:close()
	end
end

function T.several_pictures_in_a_file()
	for _, name in ipairs({ "anim.gif", "anim.webp" }) do
		local picture = open(name)
		eq(picture.count, 3)
		eq(table.concat(picture.lengths, " "), "0.2 0.5 1")
		local wanted = { [0] = { 255, 255, 0, 0 }, { 255, 0, 255, 0 }, { 255, 0, 0, 255 } }
		for _, number in ipairs({ 0, 1, 2, 1, 0, 2 }) do
			local image = read(picture, { number = number })
			eq(image.number, number)
			eq(image.length, picture.lengths[number + 1])
			is_near(at(image, 10, 5), wanted[number], 1, name .. " " .. number)
		end
		picture:close()
	end
end

function T.pixels_of_one_bit()
	local picture = open("bits.bmp")
	local some = read(picture, { part = { x = 3, y = 1, width = 5, height = 4 } })
	for y = 0, 3 do
		for x = 0, 4 do eq(at(some, x, y)[2], x == 0 and y == 1 and 0 or 255) end
	end
	picture:close()
end

function T.what_cant_be_read()
	local function refused(from, wanted)
		local picture, why = wait(function(done) its.open(from, done) end)
		eq(picture, nil)
		assert(why:find(wanted, 1, true), why)
		picture, why = wait(function(done) its.read(from, {}, done) end)
		eq(picture, nil)
		assert(why:find(wanted, 1, true), why)
	end
	refused({ path = path_of("grid.avif") }, "it's made of tiles, which can't be put together yet")
	refused({ path = path_of("nothing.png") }, "nothing.png")
	refused({ bytes = "" }, "there is nothing in it")
	refused({ bytes = ("no picture at all, "):rep(1000) }, "this isn't a file that can be read")
	refused({ path = support.root .. "/tests/film/long.ogg" }, "there is no picture in it")
end

function T.half_a_file_shows_what_is_there()
	local jpeg = assert(read_file(path_of("four.jpg")))
	local image, why = wait(function(done) its.read({ bytes = jpeg:sub(1, #jpeg - 20) }, {}, done) end)
	assert(image, why)
	is_near(at(image, 12, 8), COLORS.R, 4, "what is there")
	local picture = open({ bytes = jpeg:sub(1, #jpeg - 20) })
	eq(picture.problem, "a part of it may be broken")
	picture:close()
end

function T.many_at_once()
	started = {}
	local count, most = 0, 0
	local requests = {}
	for i = 1, 14 do
		requests[i] = its.read({ path = path_of("four.jpg") }, { fit = { width = 24, height = 24 } }, function(image, why)
			assert(image, why)
			assert(i ~= 13, "it was cancelled")
			count = count + 1
		end)
	end
	requests[13]:cancel()
	wait_until(function()
		local running = 0
		for _, process in ipairs(started) do
			if not process:problem() then running = running + 1 end
		end
		most = math.max(most, running)
		return count == 13
	end)
	assert(most <= 4, most .. " processes at once")
	eq(#started, 13)
end

function T.more_that_are_open_than_processes()
	local open_ones = {}
	for i = 1, 6 do open_ones[i] = open("four.jpg") end
	for _ = 1, 2 do
		for _, picture in ipairs(open_ones) do has(read(picture), "RGBW", "each in turn") end
	end
	-- Whoever closes one that is being read lets the others go on.
	local is_there = false
	for i = 1, 4 do open_ones[i]:read({}, function() error("it was closed") end) end
	open_ones[5]:read({}, function(image, why) is_there = assert(image, why) ~= nil end)
	idle:recv(16, 5)
	for i = 1, 4 do open_ones[i]:close() end
	wait_until(function() return is_there end)
	open_ones[5]:close()
	open_ones[6]:close()
end

function T.a_process_that_ends_is_an_error_and_then_there_is_a_new_one()
	started = {}
	local picture = open("four.jpg")
	c.kill(started[1].pid, c.SIGKILL)
	local image = wait(function(done) picture:read({}, done) end)
	-- If its end was known by then, a new one was asked at once.
	if not image then image = read(picture) end
	has(image, "RGBW", "by the new one")
	eq(#started, 2)
	picture:close()
end

return T
