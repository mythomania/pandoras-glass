-- The folders: the same tests for each impl of lua/folders/folder.lua, against real servers. SFTP_SERVER, RCLONE and VERSITYGW say where these programs are.
local folders = require("folders.folder")
local neighbors = require("neighbors")
local results = require("results")
local support = ...
local text_of = function(name) return support.read(support.root .. "/data/net/" .. name) end

local IMPLS, CHECKS = {}, {}

-- make(world) -> { folder, put(name, content): puts a file there past the interface, as somebody else would; leave(), come_back(): the server, if there is one }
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
		leave = function() is_away = true connection.close() end, link = own.path }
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
	return { folder = require("folders.webdav")({ tools = world.tools, connection = connection, path = "/" }), put = own.write, leave = leave }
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
	return { folder = require("folders.s3")({ tools = world.tools, connection = connection, bucket = "things", path = "in here/" }), put = put, leave = leave }
end
function IMPLS.on_disk(world)
	local own = world.directory()
	return { folder = world.folder(own.path), put = own.write }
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
	for i = 1, 1100 do own.put(("%04d"):format(i), "") end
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

function CHECKS.a_server_that_is_gone(world, own, eq)
	if not own.leave then return end
	local file = add(world, own.folder, "a", "1")
	own.leave()
	eq(world.ask(own.folder.list).is, "not now")
	eq(world.ask(file.read).is, "not now")
	eq(world.ask(function(told) return own.folder.add_file({ name = "b", content = "" }, told) end).is, "not now")
	eq(world.ask(file.remove).is, "not now")
end

return neighbors.each(support, IMPLS, CHECKS)
