-- Watching all that is done with an interface. That the wrappers are what they wrap, the tests of the interfaces check.
local neighbors = require("neighbors")
local results = require("results")
local watching = require("watching")
local support = ...
local eq = support.eq
local M = {}

function M.wrappers_are_what_the_interfaces_say()
	local function source_of(name) return support.read(support.root .. "/lua/" .. name:gsub("%.", "/") .. ".lua") end
	local module, syntax = support.made(support.root .. "/tools/watched/module.lua"), support.made(support.root .. "/check/syntax.lua")
	local ok, paths = support.run(support.LONGEST, "sh", "-c", 'cd "$1/lua" && ls */*_watched.lua', "sh", support.root)
	assert(ok, paths)
	for path in paths:gmatch("[^\n]+") do
		local name = path:gsub("_watched%.lua$", "")
		eq(module.write(syntax.parse, name:gsub("/", "."), source_of) == support.read(support.root .. "/lua/" .. path), true,
			"run bin/luajit tools/watched/write.lua, as an interface or lua/watching.lua changed: " .. path)
	end
	-- What is given back is what it was, also as what it extends. What isn't there isn't there in the wrapper, and what something contains is wrapped, too.
	local text = module.write(syntax.parse, "a.b", function() return "--: Thing = { do_it = Optional(Function({ results.Told(String) }, { results.Running })), word = results.Password(String) }\n--: Other = { list = List(Thing) }\n" end)
	assert(text:find("do_it = own_do_it and watching.called(", 1, true) and text:find("--: Thing = { do_it = ", 1, true) and not text:find("--: Thing = [^\n]*word") and text:find("list = watching.list(kinds.Thing(watcher)).unwrap(value.list)", 1, true), text)
	-- Types of another interface are wrapped where they are.
	local both = module.write(syntax.parse, "c.d", function(name)
		if name == "c.d" then return "local b = require(\"a.b\")\n--: Own = { find = Function({ results.Told(b.Thing) }, { results.Running }) }\n" end
		return "--: Thing = { do_it = Function({ results.Told(String) }, { results.Running }) }\n"
	end)
	assert(both:find("b_watched.kinds.Thing(b_watcher(watcher))", 1, true) and both:find("--: Call = OneOf(Own_find, b_watched.Thing_do_it)", 1, true) and both:find("Thing = Optional(Function({ b.Thing }, {}))", 1, true), both)
	-- What nobody is told of is passed on.
	local part = module.write(syntax.parse, "a.b", function() return "--: Often = { is = \"often\", count = Number }\n--: Seldom = { is = \"seldom\" }\n--: Happening = OneOf(results.Unwatched(Often), Seldom)\n--: Thing = { follow = Function({ results.Follower(Happening) }, { results.Running }), count = results.Unwatched(Function({}, { Number })), close = Function({}, {}) }\n" end)
	assert(part:find('watching.followed_in_part(', 1, true) and part:find('function(value) return value.is ~= "often" end)', 1, true) and part:find("count = value.count,", 1, true)
		and part:find("close = watching.ended(own_close, watcher.began", 1, true) and part:find("--: Call = OneOf(Thing_follow, Thing_close)", 1, true), part)
	local ok_, why = pcall(module.write, syntax.parse, "a.b", function() return "--: Thing = { do_it = Function({ String, String }, {}) }\n" end)
	eq(ok_, false)
	assert(why:find("can't be watched yet", 1, true), why)
end

local folder_watched, chat_watched = require("folders.folder_watched"), require("chats.chat_watched")
-- Each entry as a line, without its times.
local function lines(log, to_text)
	local all = {}
	for i, one in ipairs(log) do all[i] = one.number .. " " .. to_text(one.call):gsub("changed_at_unix_seconds = [%d.]+", "changed_at_unix_seconds = then") end
	return table.concat(all, "\n")
end
local function with_all(world) return { began = world.watcher.began, keeps_content = function() return true end } end

function M.a_log_of_a_folder()
	local world = neighbors.new(support)
	local folder = folder_watched.Folder(world.folder(world.directory().path), with_all(world))
	local inside = world.value(function(told) return folder.add_folder("d", told) end)
	local file = world.value(function(told) return inside.add_file({ name = "a", content = ("x\n"):rep(40) }, told) end)
	local new = world.value(function(told) return file.file.replace("new", told) end)
	eq(world.ask(function(told) return inside.remove_if_empty(told) end).is, "failed")
	local all = world.value(function(told) return results.list_all(inside.list, told) end)
	eq(#all, 1)
	world.value(all[1].remove)
	-- What is told to nobody is still seen.
	folder.list(function() end).stop()
	world.run(function() return world.log[14] end)
	local log, first, last = world.log, "File { size_bytes = 80, changed_at_unix_seconds = then, is_program = false }", "File { size_bytes = 3, changed_at_unix_seconds = then, is_program = false }"
	local function placed(file) return 'PlacedFile { name = "a", file = ' .. file .. ", count_places = 1 }" end
	eq((lines(log, folder_watched.to_text):gsub("(failed: )[^\n]+", "%1WHY")), table.concat({ '1 Folder: add_folder("d")', '1 Folder: add_folder("d") -> done: Subfolder { name = "d" }',
		'2 Subfolder { name = "d" }: add_file(NewFile { name = "a", content = "' .. ("x\\n"):rep(30) .. '"... (80 bytes) })',
		'2 Subfolder { name = "d" }: add_file(NewFile { name = "a", content = "' .. ("x\\n"):rep(30) .. '"... (80 bytes) }) -> done: ' .. placed(first),
		"3 " .. first .. ': replace("new")', "3 " .. first .. ': replace("new") -> done: ' .. last, '4 Subfolder { name = "d" }: remove_if_empty()', '4 Subfolder { name = "d" }: remove_if_empty() -> failed: WHY',
		'5 Subfolder { name = "d" }: list(part 1)', '5 Subfolder { name = "d" }: list(part 1) -> done: { ' .. placed(last) .. " }", "6 " .. placed(last) .. ": remove()", "6 " .. placed(last) .. ": remove() -> done",
		"7 Folder: list(part 1)", "7 Folder: list(part 1) -> stopped: it was stopped" }, "\n"))
	-- What was called, on which thing, with what, and what came of it, are what they were.
	local call = log[6].call
	eq(call.does, "file.File.replace")
	eq(call.on.is_same_as(file.file), true)
	eq(call.given.text, "new")
	eq(call.result.value, new)
	assert(log[6].began_at_ms <= log[6].now_ms)
	world.close()
end

-- Only what failed; and the same once more, from what the log has.
function M.a_log_can_be_searched_and_done_again()
	local world = neighbors.new(support)
	local folder = folder_watched.Folder(world.folder(world.directory().path), with_all(world))
	local function add(name) return world.ask(function(told) return folder.add_file({ name = name, content = "1" }, told) end) end
	local file = add("a").value
	eq(add("a").is, "failed")
	local failed = {}
	for _, one in ipairs(world.log) do if one.call.result and one.call.result.is ~= "done" then failed[#failed + 1] = one.call end end
	eq(#failed, 1)
	world.value(file.remove)
	eq(world.ask(function(told) return failed[1].on.add_file({ name = failed[1].given.name, content = failed[1].given.content.text }, told) end).is, "done")
	world.close()
end

function M.all_that_was_done_with_one_file()
	local world = neighbors.new(support)
	local folder = folder_watched.Folder(world.folder(world.directory().path), world.watcher)
	local function do_it(start) return world.value(start) end
	local function find(name) return do_it(function(told) return require("folders.folder").find(folder, name, told) end) end
	local inner = do_it(function(told) return folder.add_folder("inner", told) end)
	do_it(function(told) return folder.add_file({ name = "a", content = "1" }, told) end)
	local other = do_it(function(told) return folder.add_file({ name = "b", content = "1" }, told) end)
	do_it(find("a").file.read)
	do_it(other.file.read)
	local moved = do_it(function(told) return find("a").move_to({ folder = inner, name = "c" }, told) end)
	do_it(other.remove)
	do_it(function(told) return moved.file.replace("2", told) end)
	-- A log of several interfaces: those of a chat are in it, too.
	local chat = chat_watched.Chat({ can_have_lines = false, send_text = function(_, told) return results.later(world.tools, told, results.failed("no")) end, list_people = function() end, follow_messages = function() end }, world.watcher)
	world.ask(function(told) return chat.send_text("hi", told) end)
	local calls = {}
	for _, one in ipairs(world.log) do if not one.call.does:find("^chat") and one.call.result then calls[#calls + 1] = one.call end end
	-- Whatever it was called by then.
	for _, file in ipairs({ moved.file, calls[2].result.value.file }) do
		local is_about, found = require("folders.file_log").about(file), {}
		for _, call in ipairs(calls) do if is_about(call) then found[#found + 1] = call.does end end
		eq(table.concat(found, ", "), "folder.Folder.add_file, file.File.read, folder.PlacedFile.move_to, file.File.replace")
	end
	world.close()
end

-- A follower is one call, that hears until it's stopped. And a list goes on where it is.
function M.followers_and_parts()
	local world, heard, follower = neighbors.new(support), {}, nil
	local message
	message = { sender_name = "bob", text = "hi", said_at_unix_seconds = 1, is_mine = false, is_same_as = function(other) return other == message end }
	local function rest(told) return results.later(world.tools, told, results.part({ message }, nil)) end
	local function no() error("not asked for") end
	local chat = chat_watched.Chat({ can_have_lines = false, send_text = no, list_people = no, follow_messages = function(own) follower = own return { stop = function() heard[#heard + 1] = "stop" end } end,
		list_messages = function(told) return results.later(world.tools, told, results.part({ message, message }, rest)) end }, with_all(world))
	eq(chat.send_file, nil)
	local running = chat.follow_messages({ started = function() heard[#heard + 1] = "started" end, heard = function(own) heard[#heard + 1] = own.is .. " " .. own.message.text end, interrupted = function(why) heard[#heard + 1] = why end })
	follower.started({ can_have_missed_some = true })
	follower.heard({ is = "said", message = message })
	follower.interrupted("gone")
	running.stop()
	running.stop()
	eq(table.concat(heard, ", "), "started, said hi, gone, stop, stop")
	local all = world.value(function(told) return results.list_all(chat.list_messages, told) end)
	eq(#all, 3)
	eq(all[1].is_same_as(all[3]), true)
	local shown = 'Message { sender_name = "bob", text = "hi", said_at_unix_seconds = 1, is_mine = false }'
	local on = "Chat { can_have_lines = false }"
	local follows, lists = "1 " .. on .. ": follow_messages()", on .. ": list_messages(part "
	eq(lines(world.log, chat_watched.to_text), table.concat({ follows, follows .. " -> started, and can have missed some", follows .. " -> heard Said { message = " .. shown .. " }", follows .. " -> interrupted: gone", follows .. " -> stopped",
		"2 " .. lists .. "1)", "2 " .. lists .. "1) -> done: { " .. shown .. ", " .. shown .. " } and more", "3 " .. lists .. "2)", "3 " .. lists .. "2) -> done: { " .. shown .. " }" }, "\n"))
	-- The message can be opened again from its entry, by who was given all of it.
	local opened = nil
	chat_watched.visit(world.log[7].call, { Message = function(one) opened = chat_watched.whole_Message(one) end })
	eq(opened.text, "hi")
	eq(opened.is_same_as(message), true)
	world.close()
end

-- Unless somebody wants it otherwise, no content is in a log, whatever has it. A password never is.
function M.content_is_only_there_if_somebody_wants_that()
	local world = neighbors.new(support)
	local message
	message = { sender_name = "bob", text = "private", said_at_unix_seconds = 1, is_mine = false, is_same_as = function(other) return other == message end, remove = function(told) return results.later(world.tools, told, results.nothing) end }
	local plain = world.folder(world.directory().path)
	local chat = { can_have_lines = false, send_text = function(_, told) return results.later(world.tools, told, results.done(message)) end, list_people = function() end, follow_messages = function() end }
	local function all(watcher)
		world.log = {}
		watcher = { began = require("watching").entries(world.tools, function(entry) world.log[#world.log + 1] = entry end), keeps_content = watcher }
		local folder = folder_watched.Folder(plain, watcher)
		local file = world.value(function(told) return folder.add_file({ name = "a", content = "private" }, told) end)
		eq(world.value(file.file.read), "private")
		world.value(file.remove)
		local sent = world.value(function(told) return chat_watched.Chat(chat, watcher).send_text("private", told) end)
		eq(sent.text, "private")
		return world.log
	end
	local log = all(nil)
	-- The world's own function looks at its list, which is this one now.
	eq(world.texts_in_log():find("private", 1, true), nil)
	eq(log[1].call.given.content.is, "left out")
	eq(log[1].call.given.content.size_bytes, 7)
	local seen = log[8].call.result.value
	eq(chat_watched.whole_Message(seen), nil)
	-- What it is about can still be done.
	world.value(seen.remove)
	log = all(function(where) return where == "File.read" end)
	eq(log[1].call.given.content.is, "left out")
	eq(log[4].call.result.value.text, "private")
	eq(log[8].call.result.value.text.is, "left out")
	eq(watching.login.note({ user_name = "ann", password = "made up" }).password, nil)
	world.close()
end

return M
