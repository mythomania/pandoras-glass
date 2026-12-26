-- The folders: the same tests for each impl of lua/folders/folder.lua, against real servers. SFTP_SERVER, RCLONE and VERSITYGW say where these programs are.
local folders = require("folders.folder")
local neighbors = require("neighbors")
local results = require("results")
local support = ...
local text_of = function(name) return support.read(support.root .. "/data/net/" .. name) end

local IMPLS, CHECKS = {}, {}

-- things.zip in this directory, as a folder
local function zip(world, own)
	local outer, tools = world.folder(own.path), { memory = support.memory }
	for key, value in pairs(world.tools) do tools[key] = value end
	return require("folders.zip")({ tools = tools, look = function(told) return folders.find(outer, "things.zip", told) end })
end

-- make(world) -> { folder, put(name, content): puts a file there past the interface, as somebody else would; leave(): the server, if there is one;
--   has: what only some folders can do and this one can }
local ALL = "add_file_in_pieces add_link follow_changes move_to rename replace_in_pieces set_is_program"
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
	local own, port = world.directory(), world.port()
	support.run(5, "mkdir", own.path .. "/things")
	world.serve(world.need("versitygw", "VERSITYGW"), { "--port", "127.0.0.1:" .. port, "--access", "made-up", "--secret", "also made up", "--quiet", "posix", own.path }, {}, port)
	local read = assert(require("net.smithy").read(assert(require("web.json").read(text_of("s3.json"), 100))))
	local sign = require("net.sigv4").sign({ id = "made-up", secret = "also made up", region = "us-east-1", service = read.signs_as, host = "127.0.0.1:" .. port }, world.tools.unix_time)
	local connection, leave = through(world, port)(function(reach)
		return require("net.routes").connect(world.tools, reach, read.about, read.routes, { base = "", headers = {}, failure = read.failure, sign = sign })
	end)
	local function put(name, content)
		local ended
		connection.call("PutObject", { Bucket = "things", Key = "in here/" .. name, Body = content }, { ended = function(outcome) ended = outcome end })
		world.run(function() return ended end)
		assert(ended.is == "answer", ended.why)
	end
	return { folder = require("folders.s3")({ tools = world.tools, connection = connection, bucket = "things", path = "in here/" }), put = put, leave = leave, has = "add_file_in_pieces replace_in_pieces" }
end
-- Somebody else is Info-ZIP.
function IMPLS.in_zip(world)
	local own, inside = world.directory(), world.directory()
	own.write("things.zip", "")
	local function pack(name)
		local ok, printed = support.run(20, "sh", "-c", 'cd "$1" && [ -s "$2" ] || rm "$2"; cd "$1" && "$3" -q -r "$2" "$4"', "sh", inside.path, own.path .. "/things.zip", world.need("zip", "ZIP_PROGRAM"), name)
		assert(ok, printed)
	end
	return { folder = zip(world, own), put = function(name, content)
		inside.write(name, content)
		pack(name)
	end, has = "add_link move_to rename set_is_program", put_all = function(names)
		for _, name in ipairs(names) do inside.write(name, "") end
		pack(".")
	end }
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
local function read(world, file) return world.value(file.read) end

function CHECKS.what_was_added_is_there(world, own, eq)
	local folder = own.folder
	eq(names(world, folder), "")
	-- What paths, addresses and XML have other uses for, and bytes that aren't text.
	local name, content = "a b?#%41&<é>+;=.txt", "one\r\n\0\255 two\n"
	local file = add(world, folder, name, content)
	eq(file.is, "file")
	eq(file.name, name)
	eq(file.size_bytes, #content)
	eq(read(world, file), content)
	local found = list(world, folder)[name]
	eq(found.size_bytes, #content)
	eq(read(world, found), content)
	local ago = world.tools.unix_time() - found.changed_at_unix_seconds
	assert(ago > -5 and ago < 60, "changed " .. ago .. " s ago")
	eq(read(world, add(world, folder, "empty", "")), "")
	eq(names(world, folder), "file " .. name .. ", file empty")
	eq(found.is_same_as(file), true)
	eq(found.is_same_as(list(world, folder).empty), false)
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
	local folder = own.folder
	local first = add(world, folder, "a", "first")
	local second = world.value(function(told) return first.replace("the second", told) end)
	eq(second.size_bytes, 10)
	eq(first.size_bytes, 5)
	eq(read(world, second), "the second")
	eq(world.ask(function(told) return first.replace("x", told) end).is, "failed")
	eq(world.ask(first.remove).is, "failed")
	own.put("a", "by somebody else")
	eq(world.ask(function(told) return second.replace("x", told) end).is, "failed")
	eq(world.ask(second.remove).is, "failed")
	local third = list(world, folder).a
	eq(read(world, third), "by somebody else")
	world.value(third.remove)
	eq(names(world, folder), "")
	eq(world.ask(third.read).is, "failed")
	eq(world.ask(third.remove).is, "failed")
	eq(world.ask(function(told) return third.replace("x", told) end).is, "failed")
	eq(names(world, folder), "")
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
	eq(file.size_bytes, #content)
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
	local result = stopped_at_once(file.read)
	assert(result.is == "stopped" or result.is == "done", result.is)
	result = stopped_at_once(function(told) return folder.add_file({ name = "b", content = content }, told) end)
	assert(result.is == "stopped" or result.is == "done" or result.is == "unclear", result.is)
	-- All of it or nothing.
	local found = list(world, folder).b
	if result.is ~= "unclear" then eq(found ~= nil, result.is == "done") end
	if found then eq(found.size_bytes, #content) end
end

function CHECKS.what_only_some_can_do(world, own, eq)
	local folder, found = own.folder, {}
	local file = add(world, folder, "a", "1")
	local inner = world.value(function(told) return folder.add_folder("b", told) end)
	for _, one in ipairs({ { folder, "add_file_in_pieces add_link follow_changes" }, { file, "move_to rename replace_in_pieces set_is_program" } }) do
		for name in one[2]:gmatch("%S+") do if one[1][name] then found[#found + 1] = name end end
	end
	eq(table.concat(found, " "), own.has)
	for _, name in ipairs({ "add_file_in_pieces", "add_link", "follow_changes" }) do eq(inner[name] ~= nil, folder[name] ~= nil, name) end
	for _, name in ipairs({ "move_to", "rename" }) do eq(inner[name] ~= nil, file[name] ~= nil, name) end
	eq(file.is_program ~= nil, file.set_is_program ~= nil)
end

local function part(world, file, from, count) return world.ask(function(told) return file.read_part({ from_byte = from, count_bytes = count }, told) end) end

function CHECKS.a_part_of_a_file(world, own, eq)
	local content = world.tools.random(1000):rep(200)
	local file = add(world, own.folder, "a", content)
	for _, one in ipairs({ { 0, 1 }, { 0, 200000 }, { 70001, 100000 }, { 199999, 1 }, { 199990, 100 }, { 200000, 5 }, { 300000, 5 }, { 5, 0 } }) do
		local got = part(world, file, one[1], one[2])
		eq(got.is, "done", got.why)
		eq(got.value == content:sub(one[1] + 1, one[1] + one[2]), true, one[1] .. ", " .. one[2])
	end
	local changed = world.value(function(told) return file.replace("another", told) end)
	eq(part(world, file, 0, 5).is, "failed")
	eq(part(world, changed, 1, 3).value, "not")
	eq(part(world, add(world, own.folder, "empty", ""), 0, 5).value, "")
end

local function begin(world, start) return world.value(start) end
local function write(world, writing, piece) return world.value(function(told) return writing.write(piece, told) end) end

function CHECKS.writing_in_pieces(world, own, eq)
	local folder = own.folder
	local in_pieces = folder.add_file_in_pieces
	if not in_pieces then return end
	local function new(name) return begin(world, function(told) return in_pieces(name, told) end) end
	local writing, piece = new("a"), world.tools.random(65536):rep(48)
	for _ = 1, 6 do write(world, writing, piece) end
	write(world, writing, "the end")
	eq(list(world, folder).a, nil)
	local file = world.value(writing.finish)
	eq(file.size_bytes, 6 * #piece + 7)
	eq(names(world, folder), "file a")
	eq(read(world, file) == piece:rep(6) .. "the end", true)
	eq(part(world, file, 6 * #piece - 1, 8).value, piece:sub(-1) .. "the end")
	-- What is there already, at the beginning and at the end.
	eq(world.ask(function(told) return in_pieces("a", told) end).is, "failed")
	for _, size in ipairs({ 3, 9 * 2 ^ 20 }) do
		local name = "b" .. size
		local late = new(name)
		write(world, late, ("x"):rep(size))
		own.put(name, "by somebody else")
		eq(world.ask(late.finish).is, "failed")
		world.value(late.give_up)
		eq(read(world, list(world, folder)[name]), "by somebody else")
		local replaced = list(world, folder)[name]
		local other = begin(world, replaced.replace_in_pieces)
		write(world, other, ("y"):rep(size))
		write(world, other, "z")
		replaced = world.value(other.finish)
		eq(replaced.size_bytes, size + 1)
		eq(part(world, replaced, size - 1, 5).value, "yz")
		other = begin(world, replaced.replace_in_pieces)
		write(world, other, ("w"):rep(size))
		own.put(name, "by somebody else again")
		eq(world.ask(other.finish).is, "failed")
		world.value(other.give_up)
		eq(read(world, list(world, folder)[name]), "by somebody else again")
	end
	local given_up = new("c")
	write(world, given_up, piece)
	world.value(given_up.give_up)
	eq(world.value(new("empty").finish).size_bytes, 0)
	eq(names(world, folder), "file a, file b3, file b9437184, file empty")
	for _, name in ipairs({ "", "..", "a/b" }) do eq(world.ask(function(told) return in_pieces(name, told) end).is, "failed", name) end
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
	local file = add(world, own.folder, "a", "1")
	if not file.set_is_program then return end
	eq(file.is_program, false)
	file = world.value(function(told) return file.set_is_program(true, told) end)
	eq(file.is_program, true)
	eq(list(world, own.folder).a.is_program, true)
	file = world.value(function(told) return file.replace("22", told) end)
	eq(file.is_program, true)
	file = world.value(function(told) return file.rename("b", told) end)
	eq(file.is_program, true)
	file = world.value(function(told) return file.set_is_program(false, told) end)
	eq(file.is_program, false)
	eq(read(world, file), "22")
	eq(world.ask(function(told) return list(world, own.folder).b.replace("333", told) end).is, "done")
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
	large = world.value(function(told) return large.set_is_program(true, told) end)
	local progress = nil
	local function copy(name) return world.ask(function(told)
		local running = folders.copy_file(large, { folder = folder, name = name }, told)
		running.follow_progress(function(now) progress = now end)
		return running
	end) end
	local copied = copy("copy")
	eq(copied.is, "done", copied.why)
	eq(copied.value.value.size_bytes, #content)
	eq(copied.value.value.is_program, copied.value.value.set_is_program and true or nil)
	eq(#copied.value.losses, copied.value.value.set_is_program and 0 or 1)
	eq(read(world, copied.value.value) == content, true)
	if folder.add_file_in_pieces then eq(progress.done, #content) eq(progress.total, #content) end
	eq(copy("copy").is, "failed")
	local inner = world.value(function(told) return source.add_folder("inner", told) end)
	local deep = world.value(function(told) return inner.add_folder("deep", told) end)
	add(world, deep, "b", "2")
	world.value(function(told) return inner.add_link({ name = "to b", leads_to = "deep/b" }, told) end)
	local whole = world.value(function(told) return folders.copy_folder(inner, { folder = folder, name = "whole" }, told) end)
	if folder.add_link then
		eq(#whole.losses, 0)
		eq(names(world, whole.value), "folder deep, link to b")
	else
		eq(#whole.losses, 1)
		eq(whole.losses[1].what, "to b")
		eq(names(world, whole.value), "folder deep")
	end
	eq(read(world, list(world, list(world, whole.value).deep).b), "2")
	-- What can't be renamed can still be moved by who knows that it's a copy.
	local moved = world.value(function(told) return folders.move_by_copying(list(world, folder).copy, { folder = whole.value, name = "moved" }, told) end)
	eq(moved.value.size_bytes, #content)
	eq(names(world, folder), "folder whole")
	world.value(function(told) return folders.remove_with_contents(whole.value, told) end)
	eq(names(world, folder), "")
end

function CHECKS.a_server_that_is_gone(world, own, eq)
	if not own.leave then return end
	local file = add(world, own.folder, "a", "1")
	own.leave()
	eq(world.ask(own.folder.list).is, "not now")
	eq(world.ask(file.read).is, "not now")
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
	local result = while_it_ends(function(told) return file.replace(("x"):rep(50000000), told) end)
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
	local folder = zip(world, own)
	eq(names(world, folder), "file -, file text, folder in")
	local all = list(world, folder)
	eq(read(world, all.text) == text, true)
	eq(read(world, all["-"]), "piped")
	local inner = all["in"]
	eq(names(world, inner), "folder deep, link link")
	eq(list(world, inner).link.leads_to, "deep/a")
	local a = list(world, list(world, inner).deep).a
	eq(a.is_program, true)
	eq(read(world, a), "1\n")
	assert(math.abs(a.changed_at_unix_seconds - world.tools.unix_time()) < 60)
	world.value(function(told) return inner.rename("the folder é", told) end)
	world.value(function(told) return all["-"].rename("was piped", told) end)
	world.value(function(told) return list(world, folder).text.replace(text .. "more", told) end)
	add(world, folder, "noise", world.tools.random(5000):rep(60))
	eq(shell('head -n 1 things.zip; "$unzip" -tqq things.zip || [ $? = 1 ]; "$unzip" -z things.zip | tail -n 1; "$unzip" -p things.zip "was piped"; echo'):match("^something else\n.*a comment\npiped$") ~= nil, true)
	shell('mkdir out; cd out; "$unzip" -qq ../things.zip || [ $? = 1 ]; mv "the folder é" in; [ -x in/deep/a ] && [ "$(readlink in/link)" = deep/a ] && [ "$(cat in/deep/a)" = 1 ]')
	eq(own.read("out/text") == text .. "more", true)
	-- Encrypted: it's there, and can be called something else, but not be read.
	shell('rm things.zip; "$zip" -q -P "made up" things.zip text')
	local secret = list(world, folder).text
	eq(world.ask(secret.read).is, "failed")
	world.value(function(told) return secret.rename("b", told) end)
	eq(shell('"$unzip" -P "made up" -p things.zip b') == text:gsub("\n$", ""), true)
	own.write("things.zip", "not an archive")
	eq(world.ask(folder.list).is, "failed")
	world.close()
end

return M
