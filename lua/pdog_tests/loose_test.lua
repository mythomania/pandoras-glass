-- What comes from other programs (data_transfer.received_data) and what other programs get (data_transfer.offered_data, files.temporary_files). No program is needed for that: each part is
-- handed what it uses.
local handed = require("pdog_tests.handed")
local handing = require("data_transfer.offered_data")
local passing = require("files.temporary_files")
local selections = require("window.data_exchange")
local taking = require("data_transfer.received_data")
local support = ... or error("lua/pdog_tests/run.lua runs this", 0)
--: is(support, handed.Support)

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
	local from = { media_types = types, read = function(mime, fn) fn(all[mime]) end, set_accepted_type = function() end, finish_reading = function() over.count = over.count + 1 end }
	--: is(from, selections.DataOffer)
	return from, over
end

local function taken(all)
	local from, over = given(all)
	local out, why = nil, nil --: is(out, Optional(List(taking.ReceivedItem))); is(why, Optional(String))
	taking.read_items(from, { path_exists = function(path) return path:find("^/there/") ~= nil end, schedule_timeout = function() end }, function(came, problem) out, why = came, problem end)
	eq(over.count, 1)
	return assert(out), why
end
local function first(all) return (assert(taken(all)[1])) end

function T.a_file_goes_before_its_bytes_and_these_before_words()
	eq(assert(taken({ ["text/uri-list"] = "#x\r\nfile:///there/a%20b.png\r\nfile://localhost/there/c\r\n", ["image/png"] = "P", ["text/plain"] = "a" })[2]).path, "/there/c")
	eq(first({ ["text/uri-list"] = "file:///there/a%20b.png" }).path, "/there/a b.png")
	-- A browser: the address of a picture beside the picture.
	local one = first({ ["text/uri-list"] = "https://example.org/a.png", ["image/png"] = "P", ["image/jpeg"] = "J", ["text/plain"] = "https://example.org/a.png" })
	eq(one.bytes, "P") eq(one.media_type, "image/png")
	eq(first({ ["application/octet-stream"] = "?", ["text/plain"] = "https://example.org/a.png" }).bytes, "?")
	local two = first({ ['application/octet-stream;name="a b.png"'] = "?", ["text/plain"] = "https://example.org/a.png" })
	eq(two.bytes, "?") eq(two.name, "a b.png") eq(two.media_type, nil)
	-- An office program: words, and a picture of them.
	eq(first({ ["text/rtf"] = "{", ["text/plain"] = "words", ["image/png"] = "P" }).text, "words")
	eq(first({ ["text/uri-list"] = "https://example.org/" }).link, "https://example.org/")
	eq(first({ STRING = "caf\233" }).text, "café")
	-- What is announced isn't always there.
	eq(first({ ["image/png"] = "", ["text/plain"] = "words" }).text, "words")
	local none, why = taken({ ["text/uri-list"] = "file:///elsewhere/folder" })
	eq(#none, 0) assert(why and why:find("/elsewhere/folder", 1, true))
	eq(taking.type_of(set({ "application/x-something" })), nil)
end

function T.names_of_files_for_others()
	eq(passing.sanitize_file_name("../../etc/passwd"), "etc passwd")
	eq(passing.sanitize_file_name(" .hidden\n"), "hidden")
	eq(passing.sanitize_file_name("..."), "Untitled")
	local long = passing.sanitize_file_name(("é"):rep(200) .. ".png")
	assert(#long <= 200 and long:find("é%.png$"))
end

function T.a_place_for_others_is_used_again_and_tidied()
	local directory, now = support.directory(), assert((support.files.stat(support.root))).mtime
	local passed = passing.create_temporary_files({ files = support.files.get_file_system(), now_unix_seconds = function() return now end, directory = directory.path .. "/handed" })
	local first = assert((passed.create_file("a.png", "1")))
	local second = assert((passed.create_file("a.png", "2")))
	assert(first ~= second and first:find("/a%.png$") and second:find("/a%.png$"))
	eq(support.files.read_file(first), "1")
	now = assert((support.files.stat(first))).mtime + 86401
	passed.delete_old_files()
	local left = support.files.read_file(first)
	directory.remove()
	eq(left, nil)
end

function T.what_others_ask_for_is_made_once_and_only_then()
	local made, got = 0, {}
	local offered = handing.file({ type = "image/gif", log = function(text) error(text) end, read = function(path) return "bytes of " .. path, nil end, more = { { type = "image/png", bytes = function(done) done("P") end } },
		path = function(done)
			made = made + 1
			done("/x/a b.gif")
		end })
	eq(made, 0)
	for _, mime in ipairs(offered.media_types) do offered.provide_data(mime, function(bytes) got[mime] = bytes end) end
	eq(made, 1)
	eq(got["text/uri-list"], "file:///x/a%20b.gif\r\n") eq(got["x-special/gnome-copied-files"], "copy\nfile:///x/a%20b.gif")
	eq(got["image/gif"], "bytes of /x/a b.gif") eq(got["image/png"], "P")
end

function T.pictures_that_are_written_are_the_same_when_read()
	local encoder = require("draw.png_encoder")(memory)
	for _, alpha in ipairs({ true, false }) do
		local w, h = 37, 11
		local px = memory.UInt32s(w * h)
		for i = 0, w * h - 1 do
			local a = alpha and i % 5 * 51 + 51 or 255
			a = math.min(a, 255)
			px:set(i, a * 0x1000000 + math.floor(a * (i % 7) / 7) * 65536 + math.floor(a * (i % 3) / 3) * 256 + a)
		end
		local read = assert((support.png.decode(encoder.encode_image({ pixels = px, width = w, height = h }, {}))))
		eq(read.width, w) eq(read.height, h)
		for i = 0, w * h - 1 do
			for shift = 0, 24, 8 do
				local one, other = math.floor(px:get(i) / 2 ^ shift) % 256, math.floor(read.pixels:get(i) / 2 ^ shift) % 256
				if math.abs(one - other) > 1 then error(("pixel %d: %x, %x"):format(i, px:get(i), read.pixels:get(i))) end
			end
		end
	end
end

return T
