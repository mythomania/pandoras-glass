-- What is what: a placed one is in a folder and has a name, and its `file` is what is there.
-- The folders: the same tests for each impl of lua/folders/folder.lua, against real servers. SFTP_SERVER, RCLONE and VERSITYGW say where these programs are.
local files = require("files.file")
local folders = require("folders.folder")
local insides = require("files.inside")
local neighbors = require("neighbors")
local results = require("results")
local support = ...
local text_of = function(name) return support.read(support.root .. "/data/net/" .. name) end

local IMPLS, CHECKS = {}, {}

-- things.zip in this directory, as a folder
local function inside(world, own, name, file_name)
	local outer = world.folder(own.path)
	local found = world.value(function(told) return folders.find(outer, file_name, told) end)
	return world.value(function(told) return world.format(name).look_inside(found.file, told) end)
end

-- make(world) -> { folder, has_no_times: whether it doesn't say when something was changed, put(name, content): puts a file there past the interface, as somebody else would; leave(): the server, if there is one;
--   has: what only some folders can do and this one can. An archive that somebody else has changed has to be looked into again, so `folder` is another one after `put` }
local ALL = "add_file_in_pieces add_link add_same_file follow_changes move_to rename replace_in_pieces set_is_program"
function IMPLS.over_sftp(world)
	local own, sftp = world.directory(), require("net.sftp")
	local reach = world.program(world.need("sftp-server", "SFTP_SERVER"), { "-d", own.path }, {})
	local is_away = false
	local connection = sftp.connect(world.tools, { name = reach.name, open = function(done)
		if is_away then
			world.tools.wake(function() done(nil, "nobody is there") end, 0)
			return function() end
		end
		return reach.open(done)
	end }, sftp.service(text_of("sftp.packets")))
	return { folder = require("folders.sftp")({ tools = world.tools, connection = connection, path = "." }), put = own.write,
		leave = function() is_away = true connection.close() end, has = "add_file_in_pieces add_link move_to rename replace_in_pieces set_is_program" }
end

local function through(world, port) return function(connect)
	local is_away, reach = false, world.to(port)
	return connect({ name = reach.name, open = function(done) return (is_away and world.to(1) or reach).open(done) end }), function() is_away = true end
end end
function IMPLS.over_webdav(world)
	local own, dav, port = world.directory(), require("net.dav"), world.port()
	world.serve(world.need("rclone", "RCLONE"), { "serve", "webdav", own.path, "--addr", "127.0.0.1:" .. port, "--dir-cache-time", "0", "--config", "" }, {}, port)
	local connection, leave = through(world, port)(function(reach)
		return dav.connect(world.tools, reach, dav.service({ dav = text_of("rfc4918.dtd"), calendar = text_of("rfc4791.dtd"), contacts = text_of("rfc6352.dtd"),
			sync = text_of("rfc6578.dtd"), kinds = text_of("rfc5689.dtd"), added = text_of("dav.added.dtd") }, text_of("http-methods.txt")), { base = "", headers = {} })
	end)
	return { folder = require("folders.webdav")({ tools = world.tools, connection = connection, path = "/" }), put = own.write, leave = leave, has = "move_to rename" }
end
function IMPLS.in_s3(world)
	local port, connect = world.s3()
	local connection, leave = through(world, port)(connect)
	local function put(name, content)
		local ended
		connection.call("PutObject", { Bucket = "things", Key = "in here/" .. name, Body = content }, { ended = function(outcome) ended = outcome end })
		world.run(function() return ended end)
		assert(ended.is == "answer", ended.why)
	end
	return { folder = require("folders.s3")({ tools = world.tools, connection = connection, bucket = "things", path = "in here/" }), put = put, leave = leave, has = "add_file_in_pieces replace_in_pieces" }
end
-- Somebody else is another program.
local function in_archive(world, format_name, file_name, has, pack)
	local own, beside = world.directory(), world.directory()
	own.write(file_name, "")
	local all = { has = has }
	local function look() all.folder = inside(world, own, format_name, file_name).folder end
	look()
	function all.put(name, content)
		beside.write(name, content)
		pack(beside.path, own.path .. "/" .. file_name, name)
		look()
	end
	function all.put_all(names)
		for _, name in ipairs(names) do beside.write(name, "") end
		pack(beside.path, own.path .. "/" .. file_name, ".")
		look()
	end
	return all
end
function IMPLS.in_zip(world)
	return in_archive(world, "ZIP", "things.zip", "add_file_in_pieces add_link move_to rename replace_in_pieces set_is_program", function(from, archive, name)
		local ok, printed = support.run(20, "sh", "-c", 'cd "$1"; [ -s "$2" ] || rm "$2"; "$3" -q -r "$2" "$4"', "sh", from, archive, world.need("zip", "ZIP_PROGRAM"), name)
		assert(ok, printed)
	end)
end
function IMPLS.in_tar(world)
	return in_archive(world, "tar", "things.tar", "add_file_in_pieces add_link add_same_file move_to rename replace_in_pieces set_is_program", function(from, archive, name)
		local ok, printed = support.run(20, "sh", "-c", 'cd "$1"; "$3" --append --file "$2" "$4"', "sh", from, archive, world.need("tar", "TAR"), name)
		assert(ok, printed)
	end)
end
function IMPLS.in_asar(world)
	local own = in_archive(world, "asar", "things.asar", "move_to rename set_is_program", function(from, archive, name)
		-- asar can only pack all of it.
		local ok, printed = support.run(60, "sh", "-c", 'all=$(mktemp -d); if [ -s "$2" ]; then "$3" extract "$2" "$all/all"; else mkdir "$all/all"; fi; cp -R "$1/$4" "$all/all/"; "$3" pack "$all/all" "$2"; rm -r "$all"', "sh", from, archive, world.need("asar", "ASAR"), name)
		assert(ok, printed)
	end)
	own.has_no_times = true
	return own
end
function IMPLS.on_disk(world)
	local own = world.directory()
	return { folder = world.folder(own.path), put = own.write, has = ALL }
end
function IMPLS.on_disk_watched(world)
	local own = IMPLS.on_disk(world)
	own.folder = require("folders.folder_watched").Folder(own.folder, world.watcher)
	return own
end

local function named(entries)
	local found = {}
	for _, one in ipairs(entries) do
		assert(not found[one.name], "twice: " .. one.name)
		found[one.name] = one
	end
	return found
end
local function list(world, folder) return named(world.value(function(told) return results.list_all(folder.list, told) end)) end
local function names(world, folder)
	local all = {}
	for name, one in pairs(list(world, folder)) do all[#all + 1] = one.is .. " " .. name end
	table.sort(all)
	return table.concat(all, ", ")
end
local function add(world, folder, name, content) return world.value(function(told) return folder.add_file({ name = name, content = content }, told) end) end
-- one: placed, or a file
local function read(world, one) return world.value((one.file or one).read) end

function CHECKS.what_was_added_is_there(world, own, eq)
	local folder = own.folder
	eq(names(world, folder), "")
	-- What paths, addresses and XML have other uses for, and bytes that aren't text.
	local name, content = "a b?#%41&<é>+;=.txt", "one\r\n\0\255 two\n"
	local file = add(world, folder, name, content)
	eq(file.is, "file")
	eq(file.name, name)
	eq(file.file.size_bytes, #content)
	eq(read(world, file), content)
	local found = list(world, folder)[name]
	eq(found.file.size_bytes, #content)
	eq(read(world, found), content)
	local changed_at = found.file.changed_at_unix_seconds
	eq(changed_at == nil, own.has_no_times == true)
	local ago = changed_at and world.tools.unix_time() - changed_at or 0
	assert(ago > -5 and ago < 60, "changed " .. ago .. " s ago")
	eq(read(world, add(world, folder, "empty", "")), "")
	eq(names(world, folder), "file " .. name .. ", file empty")
	local empty = list(world, folder).empty
	for _, one in ipairs({ { found, empty, "is_same_place" }, { found.file, empty.file, "is_same_as" } }) do
		eq(one[1][one[3]](one[1] == found and file or file.file), true)
		eq(one[1][one[3]](one[2]), false)
	end
end

function CHECKS.nothing_is_overwritten(world, own, eq)
	local folder = own.folder
	add(world, folder, "a", "first")
	local result = world.ask(function(told) return folder.add_file({ name = "a", content = "second" }, told) end)
	eq(result.is, "failed")
	assert(result.why:find("already", 1, true), result.why)
	eq(world.ask(function(told) return folder.add_folder("a", told) end).is, "failed")
	eq(read(world, list(world, folder).a), "first")
	world.value(function(told) return folder.add_folder("b", told) end)
	eq(world.ask(function(told) return folder.add_folder("b", told) end).is, "failed")
	eq(world.ask(function(told) return folder.add_file({ name = "b", content = "" }, told) end).is, "failed")
	eq(names(world, folder), "file a, folder b")
end

function CHECKS.only_what_was_seen_is_replaced(world, own, eq)
	local placed = add(world, own.folder, "a", "first")
	local first = placed.file
	local second = world.value(function(told) return first.replace("the second", told) end)
	eq(second.size_bytes, 10)
	eq(first.size_bytes, 5)
	eq(read(world, second), "the second")
	-- It's the same file at the same place, with something else in it.
	eq(second.is_same_as(first), true)
	eq(list(world, own.folder).a.is_same_place(placed), true)
	eq(world.ask(function(told) return first.replace("x", told) end).is, "failed")
	placed = list(world, own.folder).a
	own.put("a", "by somebody else")
	eq(world.ask(function(told) return second.replace("x", told) end).is, "failed")
	eq(world.ask(placed.remove).is, "failed")
	local third = list(world, own.folder).a
	eq(read(world, third), "by somebody else")
	world.value(third.remove)
	eq(names(world, own.folder), "")
	eq(world.ask(third.file.read).is, "failed")
	eq(world.ask(third.remove).is, "failed")
	eq(world.ask(function(told) return third.file.replace("x", told) end).is, "failed")
	eq(names(world, own.folder), "")
end

-- Whoever changes a file and then its place knows both, and nobody else's change is lost.
function CHECKS.changing_a_file_and_then_its_place(world, own, eq)
	local function add(name) return world.value(function(told) return own.folder.add_file({ name = name, content = "one" }, told) end) end
	local function find(name) return world.value(function(told) return folders.find(own.folder, name, told) end) end
	local function replace(file, content) return world.value(function(told) return file.replace(content, told) end) end
	local placed = add("a")
	replace(replace(placed.file, "second"), "and third")
	if placed.rename then
		local renamed = world.value(function(told) return placed.rename("b", told) end)
		eq(world.value(renamed.file.read), "and third")
		if renamed.file.set_is_program then world.value(function(told) return renamed.file.set_is_program(true, told) end) end
		replace(find("b").file, "of somebody else")
		eq(world.ask(function(told) return renamed.rename("c", told) end).is, "failed")
		eq(world.ask(renamed.remove).is, "failed")
		placed = find("b")
		replace(placed.file, "the last")
	end
	world.value(placed.remove)
	eq(#world.value(function(told) return results.list_all(own.folder.list, told) end), 0)
	-- One's own first, and then somebody else's.
	placed = add("d")
	replace(placed.file, "second")
	replace(find("d").file, "of somebody else")
	eq(world.ask(placed.remove).is, "failed")
	eq(world.value(find("d").file.read), "of somebody else")
	-- What somebody else did is not one's own, whoever is told of it.
	local other = find("d")
	replace(other.file, "once more, longer")
	eq(world.ask(placed.remove).is, "failed")
	world.value(other.remove)
end

-- A place and what is there are two things: a renamed file is the same one at another place, and another one can come to the old place.
function CHECKS.the_same_file_and_the_same_place(world, own, eq)
	local placed = add(world, own.folder, "a", "1")
	local inner = world.value(function(told) return own.folder.add_folder("inner", told) end)
	local deep = add(world, inner, "a", "1")
	eq(deep.is_same_place(placed), false)
	eq(deep.file.is_same_as(placed.file), false)
	if placed.rename then
		local renamed = world.value(function(told) return placed.rename("b", told) end)
		eq(renamed.file.is_same_as(placed.file), true)
		eq(renamed.is_same_place(placed), false)
		eq(list(world, own.folder).b.file.is_same_as(placed.file), true)
		local moved = world.value(function(told) return inner.rename("another", told) end)
		eq(moved.is_same_as(inner), true)
		eq(moved.is_same_place(inner), false)
		eq(list(world, moved).a.file.is_same_as(deep.file), true)
	else world.value(placed.remove) end
	local new = add(world, own.folder, "a", "1")
	eq(new.is_same_place(placed), true)
	eq(new.file.is_same_as(placed.file), false)
end

function CHECKS.one_file_at_two_places(world, own, eq)
	local folder = own.folder
	local add_same_file, first = folder.add_same_file, add(world, folder, "a", "1")
	if not add_same_file then return end
	local inner = world.value(function(told) return folder.add_folder("inner", told) end)
	local second = world.value(function(told) return inner.add_same_file({ file = first.file, name = "b" }, told) end)
	eq(second.count_places, 2)
	eq(second.file.is_same_as(first.file), true)
	eq(second.is_same_place(first), false)
	first = list(world, folder).a
	eq(first.count_places, 2)
	eq(first.file.is_same_as(second.file), true)
	eq(world.ask(function(told) return add_same_file({ file = first.file, name = "inner" }, told) end).is, "failed")
	-- It could only be replaced at one of them.
	eq(first.file.replace, nil)
	eq(first.file.replace_in_pieces, nil)
	local separate = world.value(first.make_separate)
	eq(separate.count_places, 1)
	eq(separate.file.is_same_as(second.file), false)
	eq(read(world, world.value(function(told) return separate.file.replace("another", told) end)), "another")
	second = list(world, inner).b
	eq(second.count_places, 1)
	eq(read(world, second), "1")
	-- Taken out of one folder, it's still in the other.
	local third = world.value(function(told) return folder.add_same_file({ file = second.file, name = "c" }, told) end)
	world.value(list(world, inner).b.remove)
	eq(names(world, inner), "")
	eq(read(world, list(world, folder).c), "1")
	eq(list(world, folder).c.is_same_place(third), true)
end

function CHECKS.folders_in_folders(world, own, eq)
	local folder = own.folder
	local inner = world.value(function(told) return folder.add_folder("in ner", told) end)
	eq(inner.name, "in ner")
	eq(names(world, folder), "folder in ner")
	add(world, inner, "a", "1")
	local deep = world.value(function(told) return inner.add_folder("deep", told) end)
	add(world, deep, "b", "2")
	add(world, folder, "in ner 2", "beside it")
	eq(names(world, folder), "file in ner 2, folder in ner")
	eq(list(world, folder)["in ner"].is_same_as(inner), true)
	eq(list(world, folder)["in ner"].is_same_place(inner), true)
	eq(deep.is_same_as(inner), false)
	inner = list(world, folder)["in ner"]
	eq(names(world, inner), "file a, folder deep")
	eq(read(world, list(world, list(world, inner).deep).b), "2")
	eq(world.ask(inner.remove_if_empty).is, "failed")
	eq(names(world, inner), "file a, folder deep")
	world.value(function(told) return folders.remove_with_contents(inner, told) end)
	eq(names(world, folder), "file in ner 2")
end

function CHECKS.names_that_lead_elsewhere(world, own, eq)
	for _, name in ipairs({ "", ".", "..", "a/b", "../a", "/a", "a\0b" }) do
		eq(world.ask(function(told) return own.folder.add_file({ name = name, content = "" }, told) end).is, "failed", name)
		eq(world.ask(function(told) return own.folder.add_folder(name, told) end).is, "failed", name)
	end
	eq(names(world, own.folder), "")
end

function CHECKS.much(world, own, eq)
	local content = world.tools.random(65536):rep(48) .. "the end"
	local file = add(world, own.folder, "much", content)
	eq(file.file.size_bytes, #content)
	eq(read(world, file) == content, true)
	local all_names = {}
	for i = 1, 1100 do all_names[i] = ("%04d"):format(i) end
	if own.put_all then own.put_all(all_names) else for _, name in ipairs(all_names) do own.put(name, "") end end
	local all, count = list(world, own.folder), 0
	for _ in pairs(all) do count = count + 1 end
	eq(count, 1101)
	eq(all["1100"].is, "file")
end

function CHECKS.stopping(world, own, eq)
	local folder = own.folder
	local content = ("x"):rep(3000000)
	local file = add(world, folder, "a", content)
	local function stopped_at_once(start) return world.ask(function(told)
		local running = start(told)
		world.tools.wake(function() running.stop() running.stop() end, 0)
		return running
	end) end
	local result = stopped_at_once(file.file.read)
	assert(result.is == "stopped" or result.is == "done", result.is)
	result = stopped_at_once(function(told) return folder.add_file({ name = "b", content = content }, told) end)
	assert(result.is == "stopped" or result.is == "done" or result.is == "unclear", result.is)
	-- All of it or nothing.
	local found = list(world, folder).b
	if result.is ~= "unclear" then eq(found ~= nil, result.is == "done") end
	if found then eq(found.file.size_bytes, #content) end
end

function CHECKS.what_only_some_can_do(world, own, eq)
	local folder, found = own.folder, {}
	local file = add(world, folder, "a", "1")
	local inner = world.value(function(told) return folder.add_folder("b", told) end)
	for _, one in ipairs({ { folder, "add_file_in_pieces add_link add_same_file follow_changes" }, { file, "move_to rename" }, { file.file, "replace_in_pieces set_is_program" } }) do
		for name in one[2]:gmatch("%S+") do if one[1][name] then found[#found + 1] = name end end
	end
	eq(table.concat(found, " "), own.has)
	for _, name in ipairs({ "add_file_in_pieces", "add_link", "add_same_file", "follow_changes" }) do eq(inner[name] ~= nil, folder[name] ~= nil, name) end
	for _, name in ipairs({ "move_to", "rename" }) do eq(inner[name] ~= nil, file[name] ~= nil, name) end
	eq(file.file.is_program ~= nil, file.file.set_is_program ~= nil)
end

local function part(world, one, from, count)
	local file = one.file or one
	return world.ask(function(told) return file.read_part({ from_byte = from, count_bytes = count }, told) end)
end

function CHECKS.a_part_of_a_file(world, own, eq)
	local content = world.tools.random(1000):rep(200)
	local file = add(world, own.folder, "a", content)
	for _, one in ipairs({ { 0, 1 }, { 0, 200000 }, { 70001, 100000 }, { 199999, 1 }, { 199990, 100 }, { 200000, 5 }, { 300000, 5 }, { 5, 0 } }) do
		local got = part(world, file, one[1], one[2])
		eq(got.is, "done", got.why)
		eq(got.value == content:sub(one[1] + 1, one[1] + one[2]), true, one[1] .. ", " .. one[2])
	end
	local changed = world.value(function(told) return file.file.replace("another", told) end)
	eq(part(world, file, 0, 5).is, "failed")
	eq(part(world, changed, 1, 3).value, "not")
	eq(part(world, add(world, own.folder, "empty", ""), 0, 5).value, "")
end

local function begin(world, start) return world.value(start) end
local function write(world, writing, piece) return world.value(function(told) return writing.write(piece, told) end) end

function CHECKS.writing_in_pieces(world, own, eq)
	if not own.folder.add_file_in_pieces then return end
	-- Said or not, but where it has to be.
	local function new(name, size) return begin(world, function(told) return own.folder.add_file_in_pieces({ name = name, size_bytes = size }, told) end) end
	local function again(name, size)
		local file = list(world, own.folder)[name].file
		return begin(world, function(told) return file.replace_in_pieces({ size_bytes = size }, told) end)
	end
	local piece = world.tools.random(65536):rep(48)
	local writing = new("a", 6 * #piece + 7)
	for _ = 1, 6 do write(world, writing, piece) end
	write(world, writing, "the end")
	eq(list(world, own.folder).a, nil)
	local file = world.value(writing.finish)
	eq(file.file.size_bytes, 6 * #piece + 7)
	eq(names(world, own.folder), "file a")
	eq(read(world, file) == piece:rep(6) .. "the end", true)
	eq(part(world, file, 6 * #piece - 1, 8).value, piece:sub(-1) .. "the end")
	-- What is there already, at the beginning and at the end.
	eq(world.ask(function(told) return own.folder.add_file_in_pieces({ name = "a", size_bytes = 1 }, told) end).is, "failed")
	for _, size in ipairs({ 3, 9 * 2 ^ 20 }) do
		local name = "b" .. size
		local late = new(name, size)
		write(world, late, ("x"):rep(size))
		own.put(name, "by somebody else")
		eq(world.ask(late.finish).is, "failed")
		world.value(late.give_up)
		eq(read(world, list(world, own.folder)[name]), "by somebody else")
		local other = again(name, size + 1)
		write(world, other, ("y"):rep(size))
		write(world, other, "z")
		local replaced = world.value(other.finish)
		eq(replaced.size_bytes, size + 1)
		eq(part(world, replaced, size - 1, 5).value, "yz")
		other = again(name, size)
		write(world, other, ("w"):rep(size))
		own.put(name, "by somebody else again")
		eq(world.ask(other.finish).is, "failed")
		world.value(other.give_up)
		eq(read(world, list(world, own.folder)[name]), "by somebody else again")
	end
	-- Without the size, or with a wrong one.
	local any = own.folder.add_file_in_pieces
	local begun = world.ask(function(told) return any({ name = "c", size_bytes = nil }, told) end)
	eq(begun.is, list(world, own.folder).a.file.is_size_needed_first and "failed" or "done")
	if begun.is == "done" then world.value(begun.value.give_up) end
	local given_up = new("c", #piece)
	write(world, given_up, piece)
	world.value(given_up.give_up)
	eq(world.value(new("empty", 0).finish).file.size_bytes, 0)
	eq(names(world, own.folder), "file a, file b3, file b9437184, file empty")
	for _, name in ipairs({ "", "..", "a/b" }) do eq(world.ask(function(told) return own.folder.add_file_in_pieces({ name = name, size_bytes = 1 }, told) end).is, "failed", name) end
end

function CHECKS.renaming_and_moving(world, own, eq)
	local folder = own.folder
	local file = add(world, folder, "a", "1")
	if not file.rename then return end
	local other = add(world, folder, "b", "2")
	local renamed = world.value(function(told) return file.rename("c d#", told) end)
	eq(renamed.name, "c d#")
	eq(read(world, renamed), "1")
	eq(names(world, folder), "file b, file c d#")
	eq(world.ask(function(told) return file.rename("e", told) end).is, "failed")
	eq(world.ask(function(told) return renamed.rename("b", told) end).is, "failed")
	for _, name in ipairs({ "", "..", "a/b" }) do eq(world.ask(function(told) return renamed.rename(name, told) end).is, "failed", name) end
	eq(read(world, list(world, folder).b), "2")
	local inner = world.value(function(told) return folder.add_folder("inner", told) end)
	local second = world.value(function(told) return folder.add_folder("second", told) end)
	local moved = world.value(function(told) return renamed.move_to({ folder = inner, name = "a" }, told) end)
	eq(moved.name, "a")
	eq(names(world, inner), "file a")
	eq(world.ask(function(told) return other.move_to({ folder = inner, name = "a" }, told) end).is, "failed")
	-- As one of another place would be.
	local foreign = {}
	for key, value in pairs(inner) do foreign[key] = value end
	eq(world.ask(function(told) return other.move_to({ folder = foreign, name = "x" }, told) end).is, "failed")
	eq(names(world, folder), "file b, folder inner, folder second")
	-- Folders, with what is in them. Not even an empty one is replaced.
	eq(world.ask(function(told) return inner.rename("second", told) end).is, "failed")
	eq(world.ask(function(told) return inner.rename("b", told) end).is, "failed")
	inner = world.value(function(told) return inner.rename("third", told) end)
	eq(read(world, list(world, inner).a), "1")
	inner = world.value(function(told) return inner.move_to({ folder = second, name = "in ner" }, told) end)
	eq(inner.name, "in ner")
	eq(names(world, folder), "file b, folder second")
	eq(names(world, second), "folder in ner")
	eq(names(world, inner), "file a")
	world.value(function(told) return list(world, inner).a.move_to({ folder = folder, name = "back" }, told) end)
	eq(read(world, list(world, folder).back), "1")
	eq(names(world, inner), "")
end

function CHECKS.links(world, own, eq)
	local folder = own.folder
	local add_link = folder.add_link
	if not add_link then return end
	local function new(name, leads_to) return world.ask(function(told) return add_link({ name = name, leads_to = leads_to }, told) end) end
	add(world, folder, "a", "1")
	local inner = world.value(function(told) return folder.add_folder("inner", told) end)
	add(world, inner, "b", "2")
	for name, leads_to in pairs({ to_a = "a", to_inner = "inner", nowhere = "../no such <thing>/é", absolute = "/nonexistent" }) do
		local made = new(name, leads_to)
		eq(made.is, "done", made.why)
		eq(made.value.leads_to, leads_to)
		eq(list(world, folder)[name].leads_to, leads_to)
	end
	eq(names(world, folder), "file a, folder inner, link absolute, link nowhere, link to_a, link to_inner")
	eq(new("a", "inner").is, "failed")
	eq(new("to_a", "inner").is, "failed")
	eq(new("x", "").is, "failed")
	eq(new("a/b", "a").is, "failed")
	world.value(list(world, folder).to_a.remove)
	world.value(list(world, folder).to_inner.remove)
	eq(names(world, folder), "file a, folder inner, link absolute, link nowhere")
	eq(names(world, inner), "file b")
end

function CHECKS.programs(world, own, eq)
	local file = add(world, own.folder, "a", "1").file
	if not file.set_is_program then return end
	eq(file.is_program, false)
	file = world.value(function(told) return file.set_is_program(true, told) end)
	eq(file.is_program, true)
	eq(list(world, own.folder).a.file.is_program, true)
	file = world.value(function(told) return file.replace("22", told) end)
	eq(file.is_program, true)
	if list(world, own.folder).a.rename then file = world.value(function(told) return list(world, own.folder).a.rename("b", told) end).file end
	eq(file.is_program, true)
	file = world.value(function(told) return file.set_is_program(false, told) end)
	eq(file.is_program, false)
	eq(read(world, file), "22")
	eq(world.ask(function(told) return (list(world, own.folder).b or list(world, own.folder).a).file.replace("333", told) end).is, "done")
	eq(world.ask(function(told) return file.set_is_program(true, told) end).is, "failed")
end

function CHECKS.hearing_of_changes(world, own, eq)
	local folder = own.folder
	local follow = folder.follow_changes
	if not follow then return end
	local heard, is_started = {}, false
	local running = follow({ started = function() is_started = true end, heard = function(name) heard[name] = true end, interrupted = function() end, ended = function(trouble) heard["ended: " .. trouble.is] = true end })
	world.run(function() return is_started end)
	local file = add(world, folder, "a", "1")
	world.run(function() return heard.a end)
	eq(next(heard, "a"), nil)
	eq(next(heard), "a")
	heard = {}
	own.put("b", "1")
	world.run(function() return heard.b end)
	heard = {}
	world.value(function(told) return file.rename("c", told) end)
	world.run(function() return heard.a and heard.c end)
	heard = {}
	world.value(list(world, folder).c.remove)
	world.run(function() return heard.c end)
	running.stop()
	heard = {}
	add(world, folder, "d", "1")
	eq(next(heard), nil)
end

function CHECKS.copying(world, own, eq)
	local folder = own.folder
	local source = world.folder(world.directory().path)
	local content = world.tools.random(65536):rep(280) .. "the end"
	local large = add(world, source, "large", content)
	large = world.value(function(told) return large.file.set_is_program(true, told) end)
	local progress = nil
	local function copy(name) return world.ask(function(told)
		local running = folders.add_copy(large, { folder = folder, name = name }, told)
		running.follow_progress(function(now) progress = now end)
		return running
	end) end
	local copied = copy("copy")
	eq(copied.is, "done", copied.why)
	eq(copied.value.value.file.size_bytes, #content)
	eq(copied.value.value.file.is_program, copied.value.value.file.set_is_program and true or nil)
	eq(#copied.value.losses, copied.value.value.file.set_is_program and 0 or 1)
	eq(read(world, copied.value.value) == content, true)
	if folder.add_file_in_pieces then eq(progress.done, #content) eq(progress.total, #content) end
	eq(copy("copy").is, "failed")
	local inner = world.value(function(told) return source.add_folder("inner", told) end)
	local deep = world.value(function(told) return inner.add_folder("deep", told) end)
	add(world, deep, "b", "2")
	world.value(function(told) return inner.add_link({ name = "to b", leads_to = "deep/b" }, told) end)
	world.value(function(told) return deep.add_link({ name = "back", leads_to = "../deep/b" }, told) end)
	for name, leads_to in pairs({ out = "../large", ["far out"] = "/etc" }) do world.value(function(told) return inner.add_link({ name = name, leads_to = leads_to }, told) end) end
	local whole = world.value(function(told) return folders.copy_folder(inner, { folder = folder, name = "whole" }, nil, told) end)
	if folder.add_link then
		eq(#whole.losses, 2)
		for _, loss in ipairs(whole.losses) do eq(loss.what:match("out$") and loss.why, "it points outside of the copied folder") end
		eq(names(world, whole.value), "folder deep, link to b")
	else
		eq(#whole.losses, 4)
		eq(names(world, whole.value), "folder deep")
	end
	eq(read(world, list(world, list(world, whole.value).deep).b), "2")
	-- What can't be renamed can still be moved by who knows that it's a copy.
	-- Not more than was allowed.
	eq(world.ask(function(told) return folders.copy_folder(source, { folder = folder, name = "limited" }, 2000000, told) end).is, "failed")
	world.value(function(told) return folders.remove_with_contents(list(world, folder).limited, told) end)
	local moved = world.value(function(told) return folders.move_by_copying(list(world, folder).copy, { folder = whole.value, name = "moved" }, told) end)
	eq(moved.value.file.size_bytes, #content)
	eq(names(world, folder), "folder whole")
	world.value(function(told) return folders.remove_with_contents(whole.value, told) end)
	eq(names(world, folder), "")
end

function CHECKS.a_server_that_is_gone(world, own, eq)
	if not own.leave then return end
	local file = add(world, own.folder, "a", "1")
	own.leave()
	eq(world.ask(own.folder.list).is, "not now")
	eq(world.ask(file.file.read).is, "not now")
	eq(world.ask(function(told) return own.folder.add_file({ name = "b", content = "" }, told) end).is, "not now")
	eq(world.ask(file.remove).is, "not now")
end

local M = neighbors.each(support, IMPLS, CHECKS)

-- The process that waits for the disk is the only one that can't answer: nobody else does, and the next question starts it again.
function M.a_disk_whose_process_ends()
	local world = neighbors.new(support)
	local folder, eq = world.folder(world.directory().path), support.eq
	local function kill()
		local ok, printed = support.run(10, "sh", "-c", [[for p in /proc/[0-9]*; do if { tr '\0' ' ' < $p/cmdline; } 2>/dev/null | grep -q "disk_start\.lua [^ ]* $1 $"; then kill -9 ${p#/proc/}; echo killed; fi; done]], "sh", ("%d"):format(support.libc.getpid()))
		assert(ok and printed == "killed", printed)
	end
	add(world, folder, "a", "1")
	local file = list(world, folder).a
	local function while_it_ends(start) return world.ask(function(told)
		local running = start(told)
		kill()
		return running
	end) end
	local result = while_it_ends(function(told) return file.file.replace(("x"):rep(50000000), told) end)
	assert(result.is == "unclear" or result.is == "not now", result.is)
	eq(read(world, list(world, folder).a), "1")
	world.close()
end

function M.zip_and_other_programs()
	local world = neighbors.new(support)
	local own, eq = world.directory(), support.eq
	local zip_program, unzip = world.need("zip", "ZIP_PROGRAM"), world.need("unzip", "UNZIP_PROGRAM")
	local function shell(script)
		local ok, printed = support.run(20, "sh", "-c", 'cd "$1"; zip="$2" unzip="$3"; ' .. script, "sh", own.path, zip_program, unzip)
		assert(ok, printed)
		return printed
	end
	local text = ("a line that comes again\n"):rep(20000)
	own.write("text", text)
	-- Something before the archive, a comment, a folder that has no entry of its own, and one entry whose sizes come after it.
	shell('mkdir -p in/deep; echo 1 > in/deep/a; chmod +x in/deep/a; ln -s deep/a in/link; "$zip" -q -y -D -r made.zip in text; printf piped | "$zip" -q made.zip -; echo a comment | "$zip" -q -z made.zip; printf "something else\n" | cat - made.zip > things.zip')
	local folder = inside(world, own, "ZIP", "things.zip").folder
	eq(names(world, folder), "file -, file text, folder in")
	local all = list(world, folder)
	eq(read(world, all.text) == text, true)
	eq(read(world, all["-"]), "piped")
	local inner = all["in"]
	eq(names(world, inner), "folder deep, link link")
	eq(list(world, inner).link.leads_to, "deep/a")
	local a = list(world, list(world, inner).deep).a.file
	eq(a.is_program, true)
	eq(read(world, a), "1\n")
	assert(math.abs(a.changed_at_unix_seconds - world.tools.unix_time()) < 60)
	world.value(function(told) return inner.rename("the folder é", told) end)
	world.value(function(told) return all["-"].rename("was piped", told) end)
	world.value(function(told) return list(world, folder).text.file.replace(text .. "more", told) end)
	add(world, folder, "noise", world.tools.random(5000):rep(60))
	eq(shell('head -n 1 things.zip; "$unzip" -tqq things.zip || [ $? = 1 ]; "$unzip" -z things.zip | tail -n 1; "$unzip" -p things.zip "was piped"; echo'):match("^something else\n.*a comment\npiped$") ~= nil, true)
	shell('mkdir out; cd out; "$unzip" -qq ../things.zip || [ $? = 1 ]; mv "the folder é" in; [ -x in/deep/a ] && [ "$(readlink in/link)" = deep/a ] && [ "$(cat in/deep/a)" = 1 ]')
	eq(own.read("out/text") == text .. "more", true)
	-- Encrypted: it's there, and can be called something else, but not be read.
	shell('rm things.zip; "$zip" -q -P "made up" things.zip text')
	folder = inside(world, own, "ZIP", "things.zip").folder
	local secret = list(world, folder).text
	eq(world.ask(secret.file.read).is, "failed")
	world.value(function(told) return secret.rename("b", told) end)
	eq(shell('"$unzip" -P "made up" -p things.zip b') == text:gsub("\n$", ""), true)
	own.write("things.zip", "not an archive")
	eq(world.ask(folder.list).is, "failed")
	world.close()
end

return M
