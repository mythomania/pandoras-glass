-- What comes from other programs (loose.taking) and what other programs get (loose.handing, files.passing). No program is needed for that: each part is
-- handed what it uses.
local handing = require("loose.handing")
local passing = require("files.passing")
local taking = require("loose.taking")
local support = ...

local eq, memory = support.eq, support.memory

local T = {}

local function set(list)
	local out = {}
	for _, one in ipairs(list) do out[one] = true end
	return out
end

-- Something that another program offers: bytes by type.
local function given(all)
	local types, over = {}, { count = 0 }
	for mime in pairs(all) do types[mime] = true end
	return { types = types, read = function(mime, fn) fn(all[mime]) end, take = function() end, done = function() over.count = over.count + 1 end }, over
end

local function taken(all)
	local from, over = given(all)
	local out, why
	taking.take(from, { is_there = function(path) return path:find("^/there/") ~= nil end, later = function() end }, function(came, problem) out, why = came, problem end)
	eq(over.count, 1)
	return out, why
end

function T.a_file_goes_before_its_bytes_and_these_before_words()
	eq(taken({ ["text/uri-list"] = "#x\r\nfile:///there/a%20b.png\r\nfile://localhost/there/c\r\n", ["image/png"] = "P", ["text/plain"] = "a" })[2].path, "/there/c")
	eq(taken({ ["text/uri-list"] = "file:///there/a%20b.png" })[1].path, "/there/a b.png")
	-- A browser: the address of a picture beside the picture.
	local one = taken({ ["text/uri-list"] = "https://example.org/a.png", ["image/png"] = "P", ["image/jpeg"] = "J", ["text/plain"] = "https://example.org/a.png" })[1]
	eq(one.bytes, "P") eq(one.type, "image/png")
	eq(taken({ ["application/octet-stream"] = "?", ["text/plain"] = "https://example.org/a.png" })[1].bytes, "?")
	local two = taken({ ['application/octet-stream;name="a b.png"'] = "?", ["text/plain"] = "https://example.org/a.png" })[1]
	eq(two.bytes, "?") eq(two.name, "a b.png") eq(two.type, nil)
	-- An office program: words, and a picture of them.
	eq(taken({ ["text/rtf"] = "{", ["text/plain"] = "words", ["image/png"] = "P" })[1].text, "words")
	eq(taken({ ["text/uri-list"] = "https://example.org/" })[1].link, "https://example.org/")
	eq(taken({ STRING = "caf\233" })[1].text, "café")
	-- What is announced isn't always there.
	eq(taken({ ["image/png"] = "", ["text/plain"] = "words" })[1].text, "words")
	local none, why = taken({ ["text/uri-list"] = "file:///elsewhere/folder" })
	eq(#none, 0) assert(why:find("/elsewhere/folder", 1, true))
	eq(taking.type_of(set({ "application/x-something" })), nil)
end

function T.names_of_files_for_others()
	eq(passing.name_for("../../etc/passwd"), "etc passwd")
	eq(passing.name_for(" .hidden\n"), "hidden")
	eq(passing.name_for("..."), "Untitled")
	local long = passing.name_for(("é"):rep(200) .. ".png")
	assert(#long <= 200 and long:find("é%.png$"))
end

function T.a_place_for_others_is_used_again_and_tidied()
	local directory, now = support.directory(), support.files.stat(support.root).mtime
	local passed = passing.new({ files = support.files, unix_time = function() return now end, directory = directory.path .. "/handed" })
	local first = assert(passed.put("a.png", "1"))
	local second = assert(passed.put("a.png", "2"))
	assert(first ~= second and first:find("/a%.png$") and second:find("/a%.png$"))
	eq(support.files.read_file(first), "1")
	now = support.files.stat(first).mtime + 86401
	passed.tidy()
	local left = support.files.read_file(first)
	directory.remove()
	eq(left, nil)
end

function T.what_others_ask_for_is_made_once_and_only_then()
	local made, got = 0, {}
	local offered = handing.file({ type = "image/gif", log = error, read = function(path) return "bytes of " .. path end, more = { { type = "image/png", bytes = function(done) done("P") end } },
		path = function(done)
			made = made + 1
			done("/x/a b.gif")
		end })
	eq(made, 0)
	for _, mime in ipairs(offered.types) do offered.write(mime, function(bytes) got[mime] = bytes end) end
	eq(made, 1)
	eq(got["text/uri-list"], "file:///x/a%20b.gif\r\n") eq(got["x-special/gnome-copied-files"], "copy\nfile:///x/a%20b.gif")
	eq(got["image/gif"], "bytes of /x/a b.gif") eq(got["image/png"], "P")
end

function T.pictures_that_are_written_are_the_same_when_read()
	local write = require("draw.png_file")(memory)
	for _, alpha in ipairs({ true, false }) do
		local w, h = 37, 11
		local px = memory.UInt32s(w * h)
		for i = 0, w * h - 1 do
			local a = alpha and i % 5 * 51 + 51 or 255
			a = math.min(a, 255)
			px:set(i, a * 0x1000000 + math.floor(a * (i % 7) / 7) * 65536 + math.floor(a * (i % 3) / 3) * 256 + a)
		end
		local read = assert(support.png.decode(write({ px = px, w = w, h = h })))
		eq(read.w, w) eq(read.h, h)
		for i = 0, w * h - 1 do
			for shift = 0, 24, 8 do
				local one, other = math.floor(px:get(i) / 2 ^ shift) % 256, math.floor(read.px:get(i) / 2 ^ shift) % 256
				if math.abs(one - other) > 1 then error(("pixel %d: %x, %x"):format(i, px:get(i), read.px:get(i))) end
			end
		end
	end
end

return T
