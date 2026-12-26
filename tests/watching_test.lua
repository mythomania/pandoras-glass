-- Watching all that is done with an interface. That the wrappers are what they wrap, the tests of the interfaces check.
local neighbors = require("neighbors")
local results = require("results")
local watching = require("watching")
local support = ...
local eq = support.eq
local M = {}

function M.wrappers_are_what_the_interfaces_say()
	local module, syntax = support.made(support.root .. "/tools/watched/module.lua"), support.made(support.root .. "/check/syntax.lua")
	local ok, paths = support.run(support.LONGEST, "sh", "-c", 'cd "$1/lua" && ls */*_watched.lua', "sh", support.root)
	assert(ok, paths)
	for path in paths:gmatch("[^\n]+") do
		local name = path:gsub("_watched%.lua$", "")
		eq(module.write(syntax.parse, name:gsub("/", "."), support.read(support.root .. "/lua/" .. name .. ".lua")) == support.read(support.root .. "/lua/" .. path), true,
			"run bin/luajit tools/watched/write.lua, as an interface or lua/watching.lua changed: " .. path)
	end
	-- What is given back is what it was, also as what it extends. What isn't there isn't there in the wrapper, and what something contains is wrapped, too.
	local text = module.write(syntax.parse, "a.b", "--: Thing = { do_it = Optional(Function({ results.Told(String) }, { results.Running })), password = String }\n--: Other = { list = List(Thing) }\n")
	assert(text:find("do_it = value.do_it and watching.called(", 1, true) and text:find("watching.secret.describe(value.password)", 1, true) and text:find("list = watching.list(kinds.Thing(watcher)).unwrap(value.list)", 1, true), text)
	local ok_, why = pcall(module.write, syntax.parse, "a.b", "--: Thing = { do_it = Function({ String }, {}) }\n")
	eq(ok_, false)
	assert(why:find("can't be watched yet", 1, true), why)
end

-- With the texts in it.
local function showing(world) return watching.log(world.tools, function(line) world.log[#world.log + 1] = line end, watching.beginnings(60)) end

function M.a_log_of_a_folder()
	local world = neighbors.new(support)
	local folder = require("folders.folder_watched").Folder(world.folder(world.directory().path), showing(world))
	local inside = world.value(function(told) return folder.add_folder("d", told) end)
	local file = world.value(function(told) return inside.add_file({ name = "a", content = ("x\n"):rep(40) }, told) end)
	file = world.value(function(told) return file.replace("new", told) end)
	eq(world.ask(function(told) return inside.remove_if_empty(told) end).is, "failed")
	eq(#world.value(function(told) return results.list_all(inside.list, told) end), 1)
	world.value(file.remove)
	-- What is told to nobody is still written down.
	folder.list(function() end).stop()
	world.run(function() return world.log[14] end)
	local text = table.concat(world.log, "\n"):gsub("after %d+ ms", "after some ms"):gsub("changed_at_unix_seconds = [%d.]+", "changed_at_unix_seconds = then")
	local expected = [[
1 Folder: add_folder("d")
1 done after some ms: Subfolder { name = "d" }
2 Subfolder { name = "d" }: add_file(NewFile { name = "a", content = "]] .. ("x\\n"):rep(30) .. [["... (80 bytes) })
2 done after some ms: File { name = "a", size_bytes = 80, changed_at_unix_seconds = then, is_program = false }
3 File { name = "a", size_bytes = 80, changed_at_unix_seconds = then, is_program = false }: replace("new")
3 done after some ms: File { name = "a", size_bytes = 3, changed_at_unix_seconds = then, is_program = false }
4 Subfolder { name = "d" }: remove_if_empty()
4 failed after some ms: WHY
5 Subfolder { name = "d" }: list()
5 done after some ms: { File { name = "a", size_bytes = 3, changed_at_unix_seconds = then, is_program = false } }
6 File { name = "a", size_bytes = 3, changed_at_unix_seconds = then, is_program = false }: remove()
6 done after some ms
7 Folder: list()
7 stopped after some ms: it was stopped]]
	eq((text:gsub("(4 failed after some ms: )[^\n]+", "%1WHY")), expected)
	world.close()
end

-- A follower is one call, that hears until it's stopped. And a list goes on where it is.
function M.followers_and_parts()
	local world, heard, follower = neighbors.new(support), {}, nil
	local watcher = showing(world)
	local message
	message = { sender_name = "bob", text = "hi", said_at_unix_seconds = 1, is_mine = false, is_same_as = function(other) return other == message end }
	local function rest(told) return results.later(world.tools, told, results.part({ message }, nil)) end
	local function no() error("not asked for") end
	local chat = require("chats.chat_watched").Chat({ can_have_lines = false, send_text = no, list_people = no, follow_messages = function(own) follower = own return { stop = function() heard[#heard + 1] = "stop" end } end,
		list_messages = function(told) return results.later(world.tools, told, results.part({ message, message }, rest)) end }, watcher)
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
	local shown = 'Message { sender_name = "bob", text = "hi", said_at_unix_seconds = 1, is_mine = false, answers = nil, file = nil }'
	local on = "Chat { can_have_lines = false }"
	eq((table.concat(world.log, "\n"):gsub("after %d+ ms", "after some ms")), table.concat({ "1 " .. on .. ": follow_messages()", "1 heard started, and can have missed some", "1 heard Said { message = " .. shown .. " }", "1 heard interrupted: gone", "1 stopped after some ms",
		"2 " .. on .. ": list_messages()", "2 done after some ms: { " .. shown .. ", " .. shown .. " } and more", "3 " .. on .. ": list_messages's list_more()", "3 done after some ms: { " .. shown .. " }" }, "\n"))
	world.close()
end

-- Unless somebody wants it otherwise, nothing private is in a log.
function M.texts_are_only_shown_if_somebody_wants_that()
	local world = neighbors.new(support)
	local folder = require("folders.folder_watched").Folder(world.folder(world.directory().path), world.watcher)
	local file = world.value(function(told) return folder.add_file({ name = "private name", content = "private" }, told) end)
	eq(world.value(file.read), "private")
	local text = table.concat(world.log, "\n")
	eq(text:find("private", 1, true), nil, text)
	assert(text:find("NewFile { name = (12 bytes), content = (7 bytes) }", 1, true), text)
	world.close()
	local asked = {}
	local watcher = watching.log(world.tools, function() end, function(where, own) asked[#asked + 1] = where return own end)
	eq(watching.login(watcher).describe({ user_name = "ann", password = "made up" }), "Login { user_name = ann, password = (secret) }")
	eq(table.concat(asked, " "), "Login.user_name")
	eq(watching.beginnings(60)("", "a\n\"b\""), '"a\\n\\"b\\""')
	eq(watching.beginnings(60)("", ("ä"):rep(100)):match("%(.*"), "(200 bytes)")
end

return M
