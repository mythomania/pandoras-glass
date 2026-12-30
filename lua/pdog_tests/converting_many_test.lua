-- Copies of many pictures in another format, by picture.converting. Its hand is in this process; FFmpeg runs in locked processes.
local converting = require("picture.converting")
local converting_here = require("picture.converting_here")
local picture_formats = require("pdog.picture_formats")
local pictures = require("picture.picture")
local png_files = require("draw.png_file")
local support = ...
local eq, memory, files = support.eq, support.memory, support.files
local T = {}

local function fail(why) error(why, 0) end
local sockets, _, pair = support.connections(fail)
local idle, other_end = pair()
local its = pictures({ files = files, memory = memory, root = support.root, socket = sockets, now_ms = support.now_ms, start = (support.locked(sockets, fail)) })
local function open(from, told) return its.open(from, told) end
local function new_hand(own_files)
	return converting_here({ image_files = own_files, memory = memory, now_ms = support.now_ms, wake = sockets.wake, unix_time = function() return 0 end, open_to_convert = open, image_writing = nil, new_jpeg_quality = function() return nil end })
end
local function new(start, own_files)
	return converting.new({ part_files = own_files or files, random_text = function(count) return ("r"):rep(count) end, log_converting = fail, new_converter = start or function() return new_hand(own_files or files) end, converting_room = function() return 2, 2 ^ 24 end })
end
local function wait_until(is_done)
	local give_up = support.now_ms() + 60000
	while not is_done() do
		assert(other_end.fd and support.now_ms() < give_up, "nothing happens")
		idle:recv(16, 20)
	end
end
local JPEG, PNG = assert(picture_formats.read("jpeg")), assert(picture_formats.read("png"))

local function looked(paths, how, is_deep)
	local out, is_over = { found = {}, left = {}, others = 0, below = 0, folders = 0 }, false
	new().look_for_images({ picked_paths = paths, has_subfolders = is_deep or false, copy_format = how }, { to_convert = function(one) out.found[#out.found + 1] = one end, not_convertible = function(path, why) out.left[path:match("[^/]*$")] = why end,
		not_images = function(count) out.others = out.others + count end, all_found = function() end, in_subfolders = function(count, folders) out.below, out.folders = count, folders end, look_ended = function(why)
			eq(why, nil)
			is_over = true
		end })
	wait_until(function() return is_over end)
	table.sort(out.found, function(a, b) return a.original_path < b.original_path end)
	return out
end
local function converted(its_converting, all, how)
	local out, is_over = {}, false
	its_converting.convert_images(all, how, function(one) out[one.converted_image.original_path:match("[^/]*$")] = one.converted_copy end, function() is_over = true end)
	wait_until(function() return is_over end)
	return out
end
-- A folder with these files; the end of the test takes it away.
local function with(all, run)
	local directory = support.directory()
	for name, bytes in pairs(all) do
		local folder = name:match("^(.*)/")
		if folder then files.make_dir(directory.path .. "/" .. folder) end
		assert(files.replace_file(directory.path .. "/" .. name, bytes))
	end
	local ok, why = pcall(run, directory.path)
	directory.remove()
	if not ok then error(why, 0) end
end
local function names(folder)
	local out = {}
	for _, one in ipairs(assert(files.list(folder))) do out[#out + 1] = one.name end
	table.sort(out)
	return table.concat(out, ", ")
end
local function test_picture(name) return assert(files.read_file(support.root .. "/data/tests/picture/" .. name)) end
local function small_png(value)
	local pixels = memory.UInt32s(16)
	for i = 0, 15 do pixels:set(i, value) end
	return png_files(memory)({ px = pixels, w = 4, h = 4 })
end
local RED = 0xffff0000

function T.what_is_found_and_what_is_left_out()
	with({ ["sea.png"] = small_png(RED), ["sea.jpg"] = test_picture("four.jpg"), ["notes.txt"] = "words", ["below/one.png"] = small_png(RED), ["below/two.txt"] = "words", [".hidden.png"] = small_png(RED) }, function(folder)
		local out = looked({ folder }, JPEG)
		eq(#out.found, 1)
		eq(out.found[1].copy_name, "sea 2.jpg")
		eq(out.found[1].is_copy_numbered, true)
		eq(out.found[1].image_pixels, 16)
		eq(out.left["sea.jpg"], "Already JPEG.")
		eq(out.others, 1)
		eq(out.below, 1)
		eq(out.folders, 1)
		out = looked({ folder }, JPEG, true)
		eq(#out.found, 2)
		eq(out.found[1].copy_folder, folder .. "/below")
		eq(out.others, 2)
		eq(looked({ folder .. "/notes.txt" }, JPEG).left["notes.txt"], "Not a picture.")
	end)
end

function T.two_originals_of_one_name_get_two_copies()
	with({ ["a.png"] = small_png(RED), ["a.bmp"] = test_picture("bits.bmp") }, function(folder)
		local all = looked({ folder }, JPEG).found
		local out = converted(new(), all, JPEG)
		eq(out["a.png"].failed_why, nil)
		eq(out["a.bmp"].failed_why, nil)
		eq(names(folder), "a 2.jpg, a.bmp, a.jpg, a.png")
	end)
end

function T.a_broken_one_does_not_stop_the_others()
	local whole = small_png(RED)
	with({ ["1.png"] = whole, ["2.png"] = "nothing", ["3.png"] = whole:sub(1, 40), ["4.png"] = whole }, function(folder)
		local out = converted(new(), looked({ folder }, JPEG).found, JPEG)
		eq(out["1.png"].written_name, "1.jpg")
		eq(out["4.png"].written_name, "4.jpg")
		assert(out["2.png"].failed_why and out["3.png"].failed_why)
		eq(names(folder), "1.jpg, 1.png, 2.png, 3.png, 4.jpg, 4.png")
		eq(files.read_file(folder .. "/1.png"), whole)
	end)
end

function T.a_name_taken_since_is_not_overwritten()
	with({ ["sea.png"] = small_png(RED) }, function(folder)
		local all = looked({ folder }, JPEG).found
		assert(files.replace_file(folder .. "/sea.jpg", "somebody's"))
		eq(converted(new(), all, JPEG)["sea.png"].written_name, "sea 2.jpg")
		eq(files.read_file(folder .. "/sea.jpg"), "somebody's")
	end)
end

function T.what_a_jpeg_loses_is_told()
	with({ ["half.png"] = small_png(0x80ff0000) }, function(folder)
		local one = converted(new(), looked({ folder }, JPEG).found, JPEG)["half.png"]
		assert(one.copy_lacks and one.copy_lacks:find("white", 1, true), one.copy_lacks)
	end)
end

-- As with a full disk: nothing unfinished stays, and the others of that folder aren't tried.
function T.a_folder_that_takes_nothing_is_given_up()
	local tries, own = 0, setmetatable({}, { __index = files })
	own.create = function(path)
		local file = assert(files.create(path))
		return { write = function()
			tries = tries + 1
			return nil, "No space left on device"
		end, sync = function() return true end, close = function() file:close() end }
	end
	with({ ["1.png"] = small_png(RED), ["2.png"] = small_png(RED), ["3.png"] = small_png(RED), ["4.png"] = small_png(RED), ["5.png"] = small_png(RED) }, function(folder)
		local out = converted(new(nil, own), looked({ folder }, JPEG).found, JPEG)
		for i = 1, 5 do eq(out[i .. ".png"].failed_why, "The copy can't be saved: No space left on device.") end
		assert(tries <= 2, "tried again and again")
		eq(names(folder), "1.png, 2.png, 3.png, 4.png, 5.png")
	end)
end

function T.stopping_keeps_what_is_finished_and_nothing_else()
	local all = {}
	for i = 1, 8 do all[i .. ".png"] = small_png(RED) end
	with(all, function(folder)
		local count, is_over, stop = 0, false, nil
		stop = new().convert_images(looked({ folder }, JPEG).found, JPEG, function(one)
			eq(one.converted_copy.failed_why, nil)
			count = count + 1
			if count == 3 then stop() end
		end, function() is_over = true end)
		wait_until(function() return is_over end)
		assert(count >= 3 and count < 8, count)
		eq(#assert(files.list(folder)), 8 + count)
		assert(not names(folder):find("part", 1, true))
	end)
end

-- A hand that is gone while it writes: what it left is removed, and its picture is tried once more.
function T.a_converter_that_ends_is_replaced_once()
	local starts = 0
	local function start()
		starts = starts + 1
		if starts > 1 then return new_hand(files) end
		local hand = { look_through = function() end, stop_image = function(told) told() end, close_converter = function() end }
		hand.convert_image = function(found, _, part)
			assert(files.replace_file(found.copy_folder .. "/" .. part, "half"))
			sockets.wake(function() hand.converter_lost("killed") end, 0)
		end
		return hand
	end
	with({ ["1.png"] = small_png(RED) }, function(folder)
		local all = looked({ folder }, JPEG).found
		eq(converted(new(start), all, JPEG)["1.png"].written_name, "1.jpg")
		eq(starts, 2)
		eq(names(folder), "1.jpg, 1.png")
	end)
end

-- The same over the connection to another process, though both sides are in this one.
function T.what_is_told_over_a_connection()
	local apart, c = require("picture.converting_apart"), support.libc
	local connect = require("linux.connections")(c, memory, sockets)
	local sides = {}
	local function start()
		return apart.start(function()
			local one, other = c.socketpair(c.AF_UNIX, c.SOCK_STREAM + c.SOCK_NONBLOCK + c.SOCK_CLOEXEC, 0)
			sides[#sides + 1] = apart.serve(connect(other), new_hand(files))
			return connect(assert(one))
		end)
	end
	with({ ["1.png"] = small_png(0x80ff0000), ["2.png"] = "nothing" }, function(folder)
		local out = converted(new(start), looked({ folder }, JPEG).found, JPEG)
		eq(out["1.png"].written_name, "1.jpg")
		assert(out["1.png"].copy_byte_count > 0 and out["1.png"].copy_lacks:find("white", 1, true))
		assert(out["2.png"].failed_why:find("Can't be read", 1, true))
		-- The size of the broken one isn't known, so nothing is converted beside it.
		eq(#sides, 1)
		wait_until(function() return sides[1]() end)
	end)
end

function T.to_png_and_nothing_twice()
	with({ ["four.jpg"] = test_picture("four.jpg") }, function(folder)
		eq(converted(new(), looked({ folder }, PNG).found, PNG)["four.jpg"].written_name, "four.png")
		local out = looked({ folder }, PNG)
		eq(out.left["four.png"], "Already PNG.")
		eq(out.found[1].copy_name, "four 2.png")
	end)
end

return T
