-- FFmpeg behind its bindings, in locked processes: nothing of it is ever loaded
-- into this one. tests/film/read.lua says what they do.
--
-- tests/film/small.mkv was made with FFmpeg and mkvmerge, from nothing that is
-- somebody's: 48 pictures of 64x48, 24000/1001 a second, a key frame every 12;
-- picture n has the brightness 16 + 4n. 16,016 samples at 8000 Hz, sample n is
-- n / 32768. Two subtitles, compressed with zlib. Two chapters.
local processes = require("locked.process")
local support = ...
local eq, memory, c = support.eq, support.memory, support.libc
local function read_file(path) return (support.files.read_file(path)) end

local function fail(why) error(why, 0) end
local sockets, _, pair = support.connections(fail)
local idle, other_end = pair()
local start = processes({ c = c, memory = memory, architecture = support.architecture, root = support.root, socket = sockets,
	read_file = read_file, now_ms = support.now_ms, log = fail })

local SMALL = support.root .. "/tests/film/small.mkv"

-- What a process answers about a film, or nil and why; and its shared memory
-- from the start.
local function ask(path, text, numbers, bytes)
	local film = assert(c.open(path, c.O_RDONLY + c.O_CLOEXEC))
	local process = assert(start({ directory = support.root .. "/tests/", module = "film/read", libraries = { "ffmpeg" }, film = film,
		limits = { memory = 2 ^ 30, file = 2 ^ 24 }, start_ms = 20000 }))
	c.close(film)
	local answer, why, is_done
	process:ask(numbers or {}, text, 20000, function(...)
		answer, why = ...
		is_done = true
	end)
	local give_up = support.now_ms() + 30000
	while not is_done do
		assert(other_end.fd and support.now_ms() < give_up, "nothing happens")
		idle:recv(16, 50)
	end
	local room = bytes and memory.Bytes(bytes)
	if answer and room then assert(process:read(0, room), answer.numbers[1] .. " are there") end
	process:close()
	return answer, why, room
end

local T = {}

T.what_is_in_a_film = function()
	local answer = assert(ask(SMALL, "about"))
	eq(answer.numbers[1], 3)
	eq(answer.numbers[2], 2)
	eq(math.floor(answer.numbers[3] / 1e5), 20)
	eq(answer.text, "matroska,webm|h264|flac|subrip")
	answer = assert(ask(SMALL, "names"))
	assert(answer.text:find("title=A small film", 1, true), answer.text)
	assert(answer.text:find("language=ger", 1, true), answer.text)
	assert(answer.text:find("title=Up|title=Down", 1, true), answer.text)
end

T.all_pictures = function()
	local answer = assert(ask(SMALL, "pictures"))
	eq(answer.numbers[1], 48)
	eq(answer.numbers[2], 0)
end

T.pictures_from_a_place = function()
	for _, from in ipairs({ 1, 12, 13, 35, 47 }) do
		local answer = assert(ask(SMALL, "pictures", { from }))
		eq(answer.numbers[1], 48)
		eq(answer.numbers[2], 0)
	end
end

T.colors_and_size = function()
	local answer, _, room = ask(SMALL, "colors", nil, 32 * 24 * 4)
	eq(assert(answer).numbers[1], 32 * 24 * 4)
	-- 16 is black.
	for i = 0, 32 * 24 - 1 do
		assert(room:get(i * 4) <= 1 and room:get(i * 4 + 1) <= 1 and room:get(i * 4 + 2) <= 1)
		eq(room:get(i * 4 + 3), 255)
	end
end

T.sound = function()
	local answer, _, room = ask(SMALL, "sound", nil, 16000 * 8)
	assert(assert(answer).numbers[1] >= 16000)
	eq(answer.numbers[2], 8000)
	-- As floats: a power of two in the divisor makes them exact, and two channels
	-- are made of one with 1 / sqrt(2) or with the same.
	local floats = memory.words(room:text(0, 16000 * 8))
	local one = floats:get(2 * 8192)
	eq(floats:get(2 * 8192 + 1), one)
	assert(one == 0x3E800000 or one == 0x3E3504F3 or one == 0x3E3504F4, ("%x"):format(one))
	eq(floats:get(0), 0)
	-- Twice the value is the next exponent.
	eq(floats:get(2 * 4096) + 0x00800000, one)
end

T.subtitles_that_are_compressed = function()
	local answer = assert(ask(SMALL, "texts"))
	eq(answer.numbers[1], 2)
	assert(answer.text:find("^500 .*First line, first line, first line, first line|1000 .*Second$"), answer.text)
end

T.what_is_refused = function()
	eq(assert(ask(SMALL, "refused")).text, "")
end

-- A PNG and a WAV, made here: FFmpeg has more than what is in the film.
local function big(value) return string.char(math.floor(value / 2 ^ 24) % 256, math.floor(value / 2 ^ 16) % 256, math.floor(value / 256) % 256, value % 256) end

T.a_picture_that_needs_zlib = function()
	local directory = support.directory()
	-- One row of gray for each of 48, stored and not compressed. FFmpeg doesn't look at the sums of the chunks.
	local rows = {}
	for _ = 1, 48 do rows[#rows + 1] = "\0" .. ("\128"):rep(64) end
	local data = table.concat(rows)
	local low, high = 1, 0
	for i = 1, #data do
		low = (low + data:byte(i)) % 65521
		high = (high + low) % 65521
	end
	local function chunk(name, bytes) return big(#bytes) .. name .. bytes .. "\0\0\0\0" end
	local size = string.char(#data % 256, math.floor(#data / 256), 255 - #data % 256, 255 - math.floor(#data / 256))
	directory.write("gray.png", "\137PNG\r\n\26\n" .. chunk("IHDR", big(64) .. big(48) .. "\8\0\0\0\0")
		.. chunk("IDAT", "\120\1\1" .. size .. data .. big(high * 65536 + low)) .. chunk("IEND", ""))
	local answer, why = ask(directory.path .. "/gray.png", "about")
	eq(assert(answer, why).text:match("^[^|]*|[^|]*"), "png_pipe|png")
	local _, _, room = ask(directory.path .. "/gray.png", "colors", nil, 4)
	eq(room:get(0), 128)
	directory.remove()
end

T.what_is_no_film = function()
	local directory = support.directory()
	directory.write("text", ("not a film "):rep(500))
	local answer, why = ask(directory.path .. "/text", "about")
	eq(answer, nil)
	eq(why, "open: Invalid data found when processing input")
	directory.write("empty", "")
	answer, why = ask(directory.path .. "/empty", "about")
	eq(answer, nil)
	assert(why)
	-- Names of other files in it lead nowhere: only descriptor 0 can be read.
	directory.write("names", "#EXTM3U\n#EXT-X-TARGETDURATION:9\n#EXTINF:9,\nfile://" .. SMALL .. "\n#EXT-X-ENDLIST\n")
	answer, why = ask(directory.path .. "/names", "about")
	eq(answer, nil)
	assert(why)
	directory.remove()
end

T.damaged_films = function()
	local directory = support.directory()
	local whole = support.files.read_file(SMALL)
	for seed = 1, 12 do
		local state = seed * 7919
		local parts, at = {}, 1
		while at <= #whole do
			state = state * 48271 % 2147483647
			local length = state % 1500 + 1
			parts[#parts + 1] = whole:sub(at, at + length - 1) .. string.char(state % 256)
			at = at + length + 1
		end
		directory.write("damaged" .. seed, table.concat(parts))
		-- Whatever it is, it's an answer or an error of FFmpeg.
		local answer, why = ask(directory.path .. "/damaged" .. seed, "pictures")
		assert(answer or why:find("^%a+: "), why)
	end
	directory.remove()
end

return T
