-- Watching all that is done with an interface. That the wrappers are what they wrap, the tests of the interfaces check.
local neighbors = require("pdog_tests.neighbors")
local results = require("results")
local call_observer = require("call_observer")
local support = ...
local eq = support.eq
local M = {}

local folder_observer, chat_observer = require("folders.folder_observer"), require("chats.chat_observer")
-- Each entry as a line, without its times.
local function lines(log, to_text)
	local all = {}
	for i, one in ipairs(log) do all[i] = one.call_number .. " " .. to_text(one.call):gsub("changed_at_unix_seconds = [%d.]+", "changed_at_unix_seconds = then") end
	return table.concat(all, "\n")
end
local function with_all(world) return { began = world.watcher.began, keeps_content = function() return true end } end

function M.wrappers_are_what_the_interfaces_say()
	local function source_of(name) return support.read(support.root .. "/lua/" .. name:gsub("%.", "/") .. ".lua") end
	local module, syntax = support.load("../../lua/watching_from_annotations/generate_wrapper.lua"), support.load("../annotated_lua/syntax.lua")
	local ok, paths = support.run(20, "sh", "-c", 'cd "$1/lua" && ls */*_observer.lua', "sh", support.root)
	assert(ok, paths)
	for path in paths:gmatch("[^\n]+") do
		local name = path:gsub("_observer%.lua$", "")
		eq(module.write(syntax.parse, name:gsub("/", "."), source_of) == support.read(support.root .. "/lua/" .. path), true,
			"run bin/luajit lua/watching_from_annotations/write_wrappers.lua, as an interface or lua/call_observer.lua changed: " .. path)
	end
end

-- Only what failed; and the same once more, from what the log has.
function M.a_log_can_be_searched_and_done_again()
	local world = neighbors.new(support)
	local folder = folder_observer.Folder(world.folder(world.directory().path), with_all(world))
	local function add(name) return world.ask(function(told) return folder.add_file({ name = name, content = "1" }, told) end) end
	local file = add("a").value
	eq(add("a").discriminator, "failed")
	local failed = {}
	for _, one in ipairs(world.log) do if one.call.result and one.call.result.discriminator ~= "done" then failed[#failed + 1] = one.call end end
	eq(#failed, 1)
	world.value(file.remove)
	eq(world.ask(function(told) return failed[1].on.add_file({ name = failed[1].given.name, content = failed[1].given.content.text }, told) end).discriminator, "done")
	world.close()
end

function M.all_that_was_done_with_one_file()
	local world = neighbors.new(support)
	local folder = folder_observer.Folder(world.folder(world.directory().path), world.watcher)
	local function do_it(start) return world.value(start) end
	local function find(name) return do_it(function(told) return require("folders.folder").get_entry_by_name(folder, name, told) end) end
	local inner = do_it(function(told) return folder.add_folder("inner", told) end)
	do_it(function(told) return folder.add_file({ name = "a", content = "1" }, told) end)
	local other = do_it(function(told) return folder.add_file({ name = "b", content = "1" }, told) end)
	do_it(find("a").file.read)
	do_it(other.file.read)
	local moved = do_it(function(told) return find("a").move_to({ folder = inner, name = "c" }, told) end)
	do_it(other.remove)
	do_it(function(told) return moved.file.replace("2", told) end)
	-- A log of several interfaces: those of a chat are in it, too.
	local chat = chat_observer.Chat({ can_have_lines = false, send_text = function(_, told) return results.deliver_later(world.tools, told, results.failed("no")) end, list_people = function() end, follow_messages = function() end }, world.watcher)
	world.ask(function(told) return chat.send_text("hi", told) end)
	local calls = {}
	for _, one in ipairs(world.log) do if not one.call.does:find("^chat") and one.call.result then calls[#calls + 1] = one.call end end
	-- Whatever it was called by then.
	for _, file in ipairs({ moved.file, calls[2].result.value.file }) do
		local is_about, found = require("folders.file_call_filter").create_file_filter(file), {}
		for _, call in ipairs(calls) do if is_about(call) then found[#found + 1] = call.does end end
		eq(table.concat(found, ", "), "folder.Folder.add_file, folder.Folder.find_entry_by_name, file.File.read, folder.Folder.find_entry_by_name, folder.FileEntry.move_to, file.File.replace")
	end
	world.close()
end

-- A follower is one call, that hears until it's stopped. And a list goes on where it is.
function M.followers_and_parts()
	local world, heard, follower = neighbors.new(support), {}, nil
	local message
	message = { sender_name = "bob", text = "hi", said_at_unix_seconds = 1, is_mine = false, is_same_as = function(other) return other == message end }
	local function rest(told) return results.deliver_later(world.tools, told, results.success_with_list_page({ message }, nil)) end
	local function no() error("not asked for") end
	local chat = chat_observer.Chat({ can_have_lines = false, send_text = no, list_people = no, follow_messages = function(own) follower = own return { cancel = function() heard[#heard + 1] = "stop" end } end,
		list_messages = function(told) return results.deliver_later(world.tools, told, results.success_with_list_page({ message, message }, rest)) end }, with_all(world))
	eq(chat.send_file, nil)
	local running = chat.follow_messages({ on_started = function() heard[#heard + 1] = "started" end, on_event = function(own) heard[#heard + 1] = own.discriminator .. " " .. own.message.text end, on_interrupted = function(why) heard[#heard + 1] = why end })
	follower.on_started({ can_have_missed_events = true })
	follower.on_event({ discriminator = "said", message = message })
	follower.on_interrupted("gone")
	running.cancel()
	running.cancel()
	eq(table.concat(heard, ", "), "started, said hi, gone, stop, stop")
	local all = world.value(function(told) return results.list_all_ignoring_data_losses(chat.list_messages, told) end)
	eq(#all, 3)
	eq(all[1].is_same_as(all[3]), true)
	local shown = 'Message { sender_name = "bob", text = "hi", said_at_unix_seconds = 1, is_mine = false }'
	local on = "Chat { can_have_lines = false }"
	local follows, lists = "1 " .. on .. ": follow_messages()", on .. ": list_messages(part "
	eq(lines(world.log, chat_observer.to_text), table.concat({ follows, follows .. " -> started, and can have missed some", follows .. " -> heard Said { message = " .. shown .. " }", follows .. " -> interrupted: gone", follows .. " -> stopped",
		"2 " .. lists .. "1)", "2 " .. lists .. "1) -> done: { " .. shown .. ", " .. shown .. " } and more", "3 " .. lists .. "2)", "3 " .. lists .. "2) -> done: { " .. shown .. " }" }, "\n"))
	-- The message can be opened again from its entry, by who was given all of it.
	local opened = nil
	chat_observer.visit(world.log[7].call, { Message = function(one) opened = chat_observer.whole_Message(one) end })
	eq(opened.text, "hi")
	eq(opened.is_same_as(message), true)
	world.close()
end

-- Unless somebody wants it otherwise, no content is in a log, whatever has it. A password never is.
function M.content_is_only_there_if_somebody_wants_that()
	local world = neighbors.new(support)
	local message
	message = { sender_name = "bob", text = "private", said_at_unix_seconds = 1, is_mine = false, is_same_as = function(other) return other == message end, remove = function(told) return results.deliver_later(world.tools, told, results.success_without_value) end }
	local plain = world.folder(world.directory().path)
	local chat = { can_have_lines = false, send_text = function(_, told) return results.deliver_later(world.tools, told, results.success(message)) end, list_people = function() end, follow_messages = function() end }
	local function all(watcher)
		world.log = {}
		watcher = { began = require("call_observer").create_call_log_callback(world.tools, function(entry) world.log[#world.log + 1] = entry end), keeps_content = watcher }
		local folder = folder_observer.Folder(plain, watcher)
		local file = world.value(function(told) return folder.add_file({ name = "a", content = "private" }, told) end)
		eq(world.value(file.file.read), "private")
		world.value(file.remove)
		local sent = world.value(function(told) return chat_observer.Chat(chat, watcher).send_text("private", told) end)
		eq(sent.text, "private")
		return world.log
	end
	local log = all(nil)
	-- The world's own function looks at its list, which is this one now.
	eq(world.texts_in_log():find("private", 1, true), nil)
	eq(log[1].call.given.content.discriminator, "left out")
	eq(log[1].call.given.content.size_bytes, 7)
	local seen = log[8].call.result.value
	eq(chat_observer.whole_Message(seen), nil)
	-- What it is about can still be done.
	world.value(seen.remove)
	log = all(function(where) return where == "File.read" end)
	eq(log[1].call.given.content.discriminator, "left out")
	eq(log[4].call.result.value.text, "private")
	eq(log[8].call.result.value.text.discriminator, "left out")
	eq(call_observer.credentials_wrapper.create_observed_value({ user_name = "ann", password = "made up" }).password, nil)
	world.close()
end

return M
