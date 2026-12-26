-- Finding across things of many kinds, and one shelf for all of them. The mails are in a real Mailpit, the files on the disk, the game is part of this program, the page is
-- from a made-up site, and the chat is made up here.
local finding = require("finding.finding")
local json = require("web.json")
local kinds = require("marks.kinds")
local made_up_site = require("made_up_site")
local neighbors = require("neighbors")
local property = require("finding.property")
local results = require("results")
local tasks = require("tasks.task")
local support = ...
local eq = support.eq

local ANN, BOB = { name = "Ann", address = "ann@example.org" }, { name = "Bob", address = "bob@example.org" }
local function here(clock) return clock end

local function mailbox(world)
	local http, port, own = world.port(), world.port(), world.directory()
	world.serve(world.need("mailpit", "MAILPIT"), { "--listen", "127.0.0.1:" .. http, "--smtp", "127.0.0.1:" .. port, "--database", own.path .. "/mails.db", "--disable-version-check" }, {}, http)
	local read = assert(require("net.openapi").read(assert(json.read(support.read(support.root .. "/data/net/mailpit.json"), 100))))
	local connection, module = require("net.routes").connect(world.tools, world.to(http), read.about, read.routes, { base = "", headers = {} }), require("mails.mailpit")
	local sender = module.sender({ tools = world.tools, connection = connection, from = ANN })
	for _, subject in ipairs({ "Tea on Monday", "Other", "Tea on Monday" }) do
		world.value(function(told) return sender.send_mail({ recipients = { BOB }, copy_recipients = {}, hidden_recipients = {}, subject = subject, text = "Bring a green cup.", attachments = {} }, told) end)
	end
	for _, one in ipairs(world.value(module.account({ tools = world.tools, connection = connection, poll_ms = 100 }).list_mailboxes)) do if one.is_for == "inbox" then return one end end
end
local function library(world)
	local list = {}
	for i, title in ipairs({ "Tea Party", "Green Mines", "Twice", "Twice" }) do list[i] = { about = require("games.game").about(title), start = function() return function() end end } end
	return require("games.built_in")({ tools = world.tools, name = "Here", list = list })
end
local function chat(world)
	local function message(id, text) return { id = id, sender_name = "ann b", said_at_unix_seconds = 1772442000, text = text, is_same_as = function(other) return other.id == id end } end
	local all = { message(3, "c"), message(2, "b"), message(1, "a") }
	return { list_messages = function(told) return results.later(world.tools, told, results.part({ all[1] }, function(more) return results.later(world.tools, more, results.part({ all[2], all[3] }, nil)) end)) end }, all
end

local tests = {}

local function a_shelf_for_anything(world, watch)
	local tools, own = world.tools, world.directory()
	local site = made_up_site(world, function() return 200, { ["Content-Type"] = "text/html" }, "<title>About tea</title>" end)
	local visitor = require("net.visiting")({ tools = tools, reach_of = function() return world.to(site.port) end, headers = {}, keeps_cookies = false })
	local names = support.read(support.root .. "/data/net/html-entities.txt")
	local web = require("pages.fetched")({ tools = tools, visitor = visitor, read = require("pages.html").reader(names), most_bytes = 1e6 })
	local inbox, games, talk, said = mailbox(world), library(world), chat(world)
	local folder = world.folder(own.path)
	local sub = world.value(function(told) return folder.add_folder("notes", told) end)
	local file = world.value(function(told) return sub.add_file({ name = "tea.txt", content = "hot" }, told) end)
	local entry = world.value(games.list_games).value[1]
	local mail = world.value(function(told) return results.list_all(inbox.list_mails, told) end)[1]
	local page = world.value(function(told) return web.open("http://tea.example/a?b=c", told) end)

	local kind = kinds.things(tools, { pages = kinds.pages(tools, web), games = kinds.games(tools, { games }), mails = kinds.mails(tools, { inbox }), messages = kinds.messages(tools, { { name = "tea room", chat = talk } }), files = kinds.files(folder) })
	local shelf = watch(require("marks.in_file").open({ tools = tools, folder = world.folder(world.directory().path), file_name = "marks.jsonl", name = "Mine", kind = kind, form = require("marks.lines") }))
	local function put(is, thing) return world.ask(function(told) return shelf.put_on({ thing = { is = is, [is] = thing }, properties = { property.tag("tea"), property.title("private " .. is) } }, told) end) end
	for _, one in ipairs({ { "page", page }, { "game", entry }, { "mail", mail }, { "message", said[2] }, { "file", file } }) do eq(put(one[1], one[2]).is, "done") end
	eq(put("file", file).is, "failed")
	-- Two games with one title.
	eq(put("game", world.value(games.list_games).value[3]).is, "failed")

	local opened = {}
	for _, one in ipairs(world.value(function(told) return shelf.find({ words = "", conditions = { { is = "text is", name = "tag", text = "tea" } } }, told) end).items) do
		local thing = world.value(one.open)
		opened[thing.is] = thing[thing.is]
	end
	eq(opened.page.title, "About tea")
	eq(opened.game.about.title, "Tea Party")
	assert(opened.game.game.launch)
	assert(opened.mail.is_same_as(mail))
	eq(opened.message.text, "b")
	eq(world.value(opened.file.file.read), "hot")
	-- It's gone from there, and the mark stays.
	world.value(opened.file.remove)
	local left = world.value(function(told) return shelf.find({ words = "file", conditions = {} }, told) end).items
	eq(#left, 1)
	eq(world.ask(left[1].open).is, "failed")
	-- Without the files' own kind, files aren't taken.
	eq(world.ask(function(told) return kinds.things(tools, {}).note({ is = "file", file = file }, told) end).is, "failed")
end
function tests.a_shelf_for_anything()
	local world = neighbors.new(support)
	a_shelf_for_anything(world, function(shelf) return shelf end)
	world.close()
end
function tests.a_shelf_for_anything_while_watched()
	local world = neighbors.new(support)
	a_shelf_for_anything(world, function(shelf) return require("marks.things_watched").Shelf(shelf, world.watcher) end)
	-- What is behind a mark is watched, too, and what is said there isn't in the log.
	local does = {}
	for _, one in ipairs(world.log) do does[one.call.does] = true end
	assert(does["things.Shelf.put_on"] and does["things.Mark.open"] and does["file.File.read"])
	assert(not world.texts_in_log():find("private ", 1, true))
	world.close()
end

function tests.one_search_for_mails_games_and_tasks()
	local world = neighbors.new(support)
	local tools, own = world.tools, world.directory()
	own.write("todo.txt", "(A) Buy green tea +shopping due:2026-03-02\nx Drink tea\nSleep\n")
	local list = require("tasks.todo_txt")({ tools = tools, folder = world.folder(own.path), name = "todo.txt" })
	local function titled(findable, title_of) return finding.changed(findable, title_of) end
	local games = require("games.game")
	local all = finding.all(tools, {
		{ name = "mails", findable = titled(mailbox(world), function(mail) return mail.subject end) },
		{ name = "games", findable = titled(games.findable(library(world)), function(entry) return entry.about.title end) },
		{ name = "tasks", findable = titled(tasks.findable(list, here), function(task) return task.title end) },
	})
	local function found(wanted)
		local names = {}
		for _, one in ipairs(world.value(function(told) return results.list_all(function(part) return all.find(wanted, part) end, told) end)) do
			names[#names + 1] = one.is == "found" and one.source_name .. ": " .. one.thing or one.source_name .. "? " .. results.why(one.result)
		end
		table.sort(names)
		return table.concat(names, ", ")
	end
	eq(found({ words = "TEA", conditions = {} }), "games: Tea Party, mails: Tea on Monday, mails: Tea on Monday, tasks: Buy green tea, tasks: Drink tea")
	eq(found({ words = "tea green", conditions = {} }), "mails: Tea on Monday, mails: Tea on Monday, tasks: Buy green tea")
	eq(found({ words = "", conditions = { { is = "is so", name = "is_done", is_so = false } } }), "tasks: Buy green tea, tasks: Sleep")
	eq(found({ words = "", conditions = { { is = "time from before", name = "due_at", from_unix_seconds = 1772496000, before_unix_seconds = 1772496001 } } }), "tasks: Buy green tea")
	world.close()
end

return tests
