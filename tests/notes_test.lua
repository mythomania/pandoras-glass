-- Notes: the same tests for each impl of lua/notes/notebook.lua, with real programs where they run without a window, a license or an account.
local days = require("times.days")
local documents = require("documents.document")
local neighbors = require("neighbors")
local notebooks = require("notes.notebook")
local property = require("finding.property")
local results = require("results")
local support = ...

-- make(world) -> { notebook, again() -> another Notebook of the same, by a program that knows nothing of this one
--   raw(): everything there, by path or id, as text, but for what was thrown away. type(title, text): somebody else adds text to the end of this note, in another program
--   has_tasks, has_task_dates, has_sayings, has_headings_to_link: what such notes can have. one_folder: a note is in one, and its name is told as property "folder" }
local IMPLS, CHECKS = {}, {}
-- Those of a single one.
local CHECKS_OF, IMPLS_OF = {}, {}
-- 2026-12-26 12:00:00 UTC, a Saturday
local NOW = 1798286400

local function paragraph(text, marks) return { is = "paragraph", text = text, marks = marks or {} } end
local function heading(level, text) return { is = "heading", level = level, text = text, marks = {} } end
local function clock() return require("notes.day_names").clock(function() return NOW end, function() return 3600 end) end
local function real_clock(world) return require("notes.day_names").clock(world.tools.unix_time, function() return 3600 end) end

local function add(world, notebook, title, blocks, properties)
	return world.value(function(told) return notebooks.add(notebook, { is = "new note", title = title, blocks = blocks, properties = properties or {} }, told) end).notes[1]
end
local function change(world, notebook, edits) return world.value(function(told) return notebook.change(edits, told) end) end
local function all_notes(world, notebook, wanted) return world.value(function(told) return results.list_all(function(hear) return notebook.find(wanted or property.anything, hear) end, told) end) end
local function titles(world, notebook, wanted)
	local all = {}
	for i, one in ipairs(all_notes(world, notebook, wanted)) do all[i] = one.title end
	table.sort(all)
	return table.concat(all, ", ")
end
local function called(world, notebook, title)
	for _, one in ipairs(all_notes(world, notebook)) do if one.title == title then return one end end
	error("there is no note called " .. title, 2)
end
local function read(world, note) return world.value(note.read) end
local function page_of(world, notebook, title) return read(world, called(world, notebook, title)) end
local function plain(page) return documents.plain(page.document.blocks) end
local function only(page) return (plain(page):gsub("%s+$", "")) end
local function text_block(page, text)
	for _, one in ipairs(documents.texts(page.document.blocks)) do if one.text:find(text, 1, true) then return one end end
	error("no text has " .. text .. " in " .. page.document.content, 2)
end
local function link(page, text, to, is_embedded, block)
	block = block or text_block(page, text)
	local from, last = block.text:find(text, 1, true)
	return { is = "new link", page = page, block = block, from_byte = from - 1, to_byte = last, is_embedded = is_embedded or false, to = to }
end
local function values(note, name)
	local all = {}
	for _, one in ipairs(note.properties) do if one.name == name then all[#all + 1] = tostring(one.text or one.number or one.is_so) end end
	table.sort(all)
	return table.concat(all, ",")
end
local function same_raw(eq, now, before, what)
	for key, content in pairs(before) do eq(now[key], content, what .. ": " .. key) end
	for key in pairs(now) do assert(before[key], what .. ": there is also " .. key) end
end

-- Notes in files.
local function files_of(path)
	return function()
		local all = {}
		local function look(before)
			for _, entry in ipairs(assert(support.files.list(path .. "/" .. before))) do
				local name, own = entry.name, before .. entry.name
				if name:sub(1, 1) == "." then name = nil
				elseif entry.kind == "dir" then look(own .. "/")
				else all[own] = assert(support.files.read_file(path .. "/" .. own)) end
			end
		end
		look("")
		return all
	end
end
local function put(own, name, content)
	support.run(5, "mkdir", "-p", (own.path .. "/" .. name):match("^(.*)/"))
	own.write(name, content)
end
local function canvas_reader(world) return require("boards.canvas").reader({ now_ms = world.tools.now_ms, wake = world.tools.wake, random = world.tools.random, unix_time = function() return NOW end }) end
local function in_files(world, open, files)
	local own, beside = world.directory(), world.directory()
	for name, content in pairs(files or {}) do put(own, name, content) end
	local function start()
		return world.value(function(told) return open({ tools = world.tools, clock = own.clock or clock(), name = "made up", folder = world.folder(own.path), boards = canvas_reader(world), unfinished = require("notes.in_folder").unfinished(world.tools, world.folder(beside.path), "unfinished") }, told) end)
	end
	return { notebook = start(), again = start, path = own.path, beside = beside.path, raw = files_of(own.path), put = function(name, content) put(own, name, content) end, own = own }
end

-- Somebody else types at the end of the file that is called like the title.
local function typing(own, written)
	return function(title, text)
		for path, content in pairs(own.raw()) do if path:match("([^/]*)%.%w+$") == title then own.put(path, content .. written(text)) return end end
		error("no " .. title)
	end
end

function IMPLS.obsidian(world)
	local own = in_files(world, require("notes.obsidian").open, { [".obsidian/app.json"] = "{}" })
	own.has_tasks, own.has_task_dates, own.has_headings_to_link, own.one_folder = true, true, true, true
	own.type = typing(own, function(text) return "\n" .. text .. "\n" end)
	own.box = function(text) return "- [ ] " .. text end
	return own
end

function IMPLS.logseq(world)
	local own = in_files(world, require("notes.logseq").open, { ["logseq/config.edn"] = "{:meta/version 1\n ;; :journal/page-title-format \"no\"\n :journal/page-title-format \"MMM do, yyyy\"\n :file/name-format :triple-lowbar}\n" })
	own.has_tasks, own.has_task_dates, own.has_headings_to_link, own.has_sayings, own.parts_stay, own.tags_are_links = true, true, true, true, true, true
	own.type = typing(own, function(text) return "\n- " .. text .. "\n" end)
	own.box = function(text) return "TODO " .. text end
	own.moving_loses = "Pears: the property Kind tree"
	return own
end

function IMPLS.org(world)
	local own = in_files(world, require("notes.org").open)
	own.has_tasks, own.has_task_dates, own.has_headings_to_link, own.has_sayings, own.one_folder = true, true, true, true, true
	own.type = typing(own, function(text) return "\n" .. text .. "\n" end)
	own.box = function(text) return "* TODO " .. text end
	own.has_other_tasks, own.moving_loses = true, "Pears: that something is a task buy them\nPears: that something is a task water them\nPears: the property Kind tree"
	return own
end

function IMPLS.our_store(world)
	local path = world.directory().path .. "/things"
	-- Its helping processes only end a moment after it's closed, and would make files where the folder is just being removed.
	world.finally(function()
		local ends = world.tools.now_ms() + 150
		world.tools.wake(function() end, ends)
		world.run(function() return world.tools.now_ms() >= ends end, function() return "a moment" end)
	end)
	local open = require("linux.stores")({ c = support.libc, memory = support.memory, library = support.rows, architecture = support.architecture, root = support.root, socket = world.sockets, files = support.files,
		random = world.tools.random, unix_time = world.tools.unix_time, now_ms = world.tools.now_ms, log = function() end })
	local function start()
		local keeper = assert(open(path))
		world.finally(keeper.close)
		-- As a program does it that shares its store: it looks before whatever it does.
		local tools = { now_ms = world.tools.now_ms, wake = function(f, at) world.tools.wake(function()
			keeper.notice()
			f()
		end, at) end }
		return require("notes.own").open({ tools = tools, clock = clock(), name = "made up", store = keeper.person }), keeper
	end
	local own = { has_tasks = true, has_task_dates = true, has_headings_to_link = true, has_same_titles = true, parts_stay = true }
	local keeper
	own.notebook, keeper = start()
	own.again = function() return (start()) end
	own.raw = function()
		keeper.notice()
		local all = {}
		for _, id in ipairs(keeper.person.find({ kind = "note" }).ids()) do
			local thing = keeper.person.thing(id)
			local said = { thing.text("title"), thing.text("day") or "", thing.text("text") }
			for _, tag in ipairs(thing.links("tagged")) do said[#said + 1] = "tag " .. tag.text("title") end
			for _, part in ipairs(thing.parts()) do said[#said + 1] = part.text("name") .. " " .. tostring(part.text("text") or part.number("number")) end
			table.sort(said)
			all[id] = table.concat(said, "\n")
		end
		return all
	end
	own.type = function(title, text)
		keeper.notice()
		for _, id in ipairs(keeper.person.find({ kind = "note" }).ids()) do
			local thing = keeper.person.thing(id)
			if thing.text("title") == title then return keeper.person.change({ "typed" }, function() thing.set("text", thing.text("text") .. "\n" .. text .. "\n") end) end
		end
		error("no " .. title)
	end
	own.box = function(text) return "- [ ] " .. text end
	return own
end

-- The real one, without a window: Joplin's program for the terminal has the same data API. JOPLIN says where it is.
function IMPLS.joplin(world)
	local port, profile = world.port(), world.directory()
	local settings = { ["api.token"] = "made-up", ["api.port"] = tostring(port) }
	for name, value in pairs(settings) do assert(support.run(60, "env", "HOME=" .. profile.path, world.need("main.js", "JOPLIN"), "--profile", profile.path, "config", name, value)) end
	local server = world.serve(world.need("main.js", "JOPLIN"), { "--profile", profile.path, "server", "start" }, { "HOME=" .. profile.path }, port)
	local json = require("web.json")
	local read = assert(require("net.openapi").read(assert(json.read(support.read(support.root .. "/data/net/joplin.json"), 100))))
	local module, service = require("notes.joplin"), require("services.joplin")
	local connection = require("net.routes").connect(world.tools, world.to(port), read.about, read.routes, { base = "", headers = {}, sign = module.sign("made-up") })
	local beside = world.directory()
	local function start()
		return world.value(function(told) return module.open({ tools = world.tools, clock = clock(), name = "made up", connection = connection, folder = nil, poll_ms = 100, unfinished = require("notes.in_folder").unfinished(world.tools, world.folder(beside.path), "unfinished") }, told) end)
	end
	local own = { again = start, has_tasks = true, has_headings_to_link = true, has_same_titles = true, one_folder = true, moving_loses = ": a link Not yet\nPears: the property Kind tree", has_folder = "Inbox", links_need_a_note = true, only_headings = true, first = "author", second = "source_url", connection = connection, server = server }
	own.notebook = start()
	function own.ask(name, arguments)
		local answer
		service[name](connection, arguments, function(value, outcome) answer = { value = value, outcome = outcome } end)
		world.run(function() return answer end, function() return name end)
		assert(answer.outcome.is == "answer", answer.outcome.why)
		return answer.value
	end
	own.raw = function()
		local all, folders = {}, {}
		for _, one in ipairs(own.ask("list_folders", {}).items) do folders[one.id] = one.title end
		for _, note in ipairs(own.ask("list_notes", { fields = "id,title,body,parent_id,author,source_url,is_todo,todo_due,todo_completed" }).items) do
			local tags = {}
			for i, tag in ipairs(own.ask("list_tags_of_note", { id = note.id }).items) do tags[i] = tag.title end
			table.sort(tags)
			all[note.id] = table.concat({ note.title, folders[note.parent_id], note.author, note.source_url, note.is_todo, note.todo_due, note.todo_completed, table.concat(tags, ","), note.body }, "\n")
		end
		return all
	end
	own.type = function(title, text)
		for _, note in ipairs(own.ask("list_notes", { fields = "id,title,body" }).items) do
			if note.title == title then return own.ask("change_note", { id = note.id, body = { body = note.body .. "\n" .. text .. "\n" } }) end
		end
		error("no " .. title)
	end
	own.box = function(text) return "- [ ] " .. text end
	return own
end

-- There is no account, so this isn't Notion, but tests/notion_server.lua.
function IMPLS.notion(world)
	local columns = { Name = "title", Tags = "multi_select", Kind = "rich_text", When = "date", Stage = "select", Count = "number", Done = "checkbox", Site = "url" }
	local there = require("notion_server").new(world.tools, "made-up", columns, function() return NOW end)
	local json, module, beside = require("web.json"), require("notes.notion"), world.directory()
	local read = assert(require("net.openapi").read(assert(json.read(support.read(support.root .. "/data/net/notion.json"), 100))))
	local connection = require("net.routes").connect(world.tools, there.reach, read.about, read.routes, { base = "", headers = module.HEADERS, sign = module.sign("made-up") })
	local function start()
		return world.value(function(told) return module.open({ tools = world.tools, clock = clock(), name = "made up", connection = connection, data_source_id = there.source_id, poll_ms = 100, unfinished = require("notes.in_folder").unfinished(world.tools, world.folder(beside.path), "unfinished") }, told) end)
	end
	local own = { again = start, moving_loses = ": a link Not yet\n: to which part a link leads the dried ones\nPlums: a file that it shows a pear.png\nPlums: the property folder in", there = there, connection = connection, has_tasks = true, has_same_titles = true, links_need_a_note = true, only_notes = true, first = "Kind", second = "Stage" }
	own.notebook = start()
	local function find(title) for _, page in pairs(there.pages) do if page.values.Name == title then return page end end error("no " .. title) end
	own.find = find
	own.raw = function()
		local all = {}
		for _, page in pairs(there.pages) do
			if not page.is_in_trash then
				local lines = { page.text }
				for name, value in pairs(page.values) do if value ~= "" and value ~= false then lines[#lines + 1] = name .. "=" .. (type(value) == "table" and (value.start or table.concat(value, ",")) or tostring(value)) end end
				table.sort(lines)
				all[page.id] = table.concat(lines, "\n")
			end
		end
		return all
	end
	own.type = function(title, text) local page = find(title) page.text = page.text .. (page.text == "" and "" or "\n\n") .. text end
	own.box = function(text) return "- [ ] " .. text end
	return own
end

function CHECKS.adds_and_finds(world, own, eq)
	local book = own.notebook
	eq(titles(world, book), "", "empty")
	local pears = add(world, book, "Pears", { heading(1, "Sorts"), paragraph("Williams and *not bold* [[nor a link]] #nor_a_tag.") }, { property.tag("fruit"), { is = "text", name = own.first or "origin", text = "garden: back" } })
	add(world, book, "Apples", { paragraph("They keep long.") }, { property.tag("fruit"), property.tag("winter") })
	eq(pears.title, "Pears", "title")
	eq(values(pears, "tag"), "fruit", "tags")
	eq(values(pears, own.first or "origin"), "garden: back", "a property")
	eq(titles(world, book), "Apples, Pears", "both")
	eq(titles(world, book, { words = "", conditions = { { is = "text is", name = "tag", text = "winter" } } }), "Apples", "by a tag")
	eq(titles(world, book, { words = "keep long", conditions = {} }), "Apples", "by words")
	local page = read(world, pears)
	assert(plain(page):find("Williams and *not bold* [[nor a link]] #nor_a_tag.", 1, true), plain(page))
	eq(#page.links, own.tags_are_links and 1 or 0, "links")
	eq(titles(world, own.again()), "Apples, Pears", "another program")
	eq(values(called(world, own.again(), "Pears"), own.first or "origin"), "garden: back", "there too")
	eq(world.ask(function(told) return notebooks.add(book, { is = "new note", title = "Pears", blocks = {}, properties = {} }, told) end).is, own.has_same_titles and "done" or "failed", "a title that is there")
end

function CHECKS.links_lead_somewhere(world, own, eq)
	local book = own.notebook
	add(world, book, "Goal", { heading(1, "First"), paragraph("one"), heading(2, "Second part"), paragraph("The paragraph that is meant.") })
	add(world, book, "Start", { paragraph("See the goal, its part, this one, nothing and the net.") })
	local goal, start = page_of(world, book, "Goal"), page_of(world, book, "Start")
	local nothing = link(start, "nothing", { is = "nothing yet", title = "Not written" })
	if own.links_need_a_note then
		eq(world.ask(function(told) return book.change({ nothing }, told) end).is, "failed", "a link to nothing")
		nothing.to = { is = "address", address = "https://example.org/nothing" }
	end
	change(world, book, { nothing })
	start = page_of(world, book, "Start")
	change(world, book, { link(start, "the net", { is = "address", address = "https://example.org/a_b?c=d%20e" }) })
	start = page_of(world, book, "Start")
	change(world, book, { link(start, "the goal", { is = "note", page = goal }) })
	start, goal = page_of(world, book, "Start"), page_of(world, book, "Goal")
	local its_part = link(start, "its part", { is = "note", page = goal, block = text_block(goal, "Second part") })
	if own.only_notes then
		eq(world.ask(function(told) return book.change({ its_part }, told) end).is, "failed", "a link to a heading")
		its_part.to.block = nil
	end
	change(world, book, { its_part })
	start, goal = page_of(world, book, "Start"), page_of(world, book, "Goal")
	local this_one = link(start, "this one", { is = "note", page = goal, block = text_block(goal, "that is meant") })
	if own.only_headings then
		eq(world.ask(function(told) return book.change({ this_one }, told) end).is, "failed", "a link to a paragraph")
		this_one.to.block = text_block(goal, "First")
	elseif own.only_notes then this_one.to.block = nil end
	change(world, book, { this_one })
	start = page_of(world, own.again(), "Start")
	eq(only(start), "See the goal, its part, this one, nothing and the net.", "the text is what it was")
	eq(#start.links, 5, "links")
	local texts = { "the goal", "its part", "this one", "nothing", "the net" }
	for i, one in ipairs(start.links) do eq(one.block.text:sub(one.from_byte + 1, one.to_byte), texts[i], "text of a link") end
	local whole, part, this, none, net = start.links[1].to, start.links[2].to, start.links[3].to, start.links[4].to, start.links[5].to
	eq(whole.is .. part.is .. this.is .. none.is .. net.is, own.links_need_a_note and "notenotenoteaddressaddress" or "notenotenotenothing yetaddress", "where they lead")
	if not own.links_need_a_note then eq(none.title, "Not written", "what isn't there yet") end
	eq(net.address, "https://example.org/a_b?c=d%20e", "address")
	local spot = world.value(whole.open)
	eq(spot.page.note.title, "Goal", "opened")
	assert(spot.block == nil and not spot.is_part_lost, "all of it")
	if not own.only_notes then
		spot = world.value(part.open)
		eq(spot.block.text, "Second part", "a heading")
		spot = world.value(this.open)
		eq(documents.plain({ spot.block }):gsub("%s+$", ""), own.only_headings and "First" or "The paragraph that is meant.", "a paragraph")
	end
	local here = world.value(called(world, book, "Goal").list_links_here)
	eq(#here, 3, "links here")
	eq(here[1].page.note.title, "Start", "from there")
	-- Once there is such a note, the link leads there.
	add(world, book, "Not written", { paragraph("now") })
	eq(page_of(world, book, "Start").links[4].to.is, own.links_need_a_note and "address" or "note", "it's written")
end

function CHECKS.renaming_keeps_links(world, own, eq)
	local book = own.notebook
	add(world, book, "Old name", { heading(1, "Part"), paragraph("Itself.") })
	for _, title in ipairs({ "A", "B" }) do
		add(world, book, title, { paragraph("To there and the part.") })
		change(world, book, { link(page_of(world, book, title), "there", { is = "note", page = page_of(world, book, "Old name") }) })
		local goal = page_of(world, book, "Old name")
		change(world, book, { link(page_of(world, book, title), "the part", { is = "note", page = goal, block = not own.only_notes and text_block(goal, "Part") or nil }) })
	end
	local itself = page_of(world, book, "Old name")
	change(world, book, { link(itself, "Itself", { is = "note", page = itself }) })
	local before = own.raw()
	local note = called(world, book, "Old name")
	local changed = world.value(function(told) return notebooks.rename(book, note, "New name", told) end)
	eq(changed.notes[1].title, "New name", "renamed")
	assert(changed.notes[1].is_same_as(note), "the same note")
	local again = own.again()
	eq(titles(world, again), "A, B, New name", "titles")
	for _, title in ipairs({ "A", "B" }) do
		local page = page_of(world, again, title)
		eq(only(page), "To there and the part.", "the text")
		eq(world.value(page.links[1].to.open).page.note.title, "New name", "it leads there")
		if not own.only_notes then eq(world.value(page.links[2].to.open).block.text, "Part", "and to the part") end
	end
	eq(world.value(page_of(world, again, "New name").links[1].to.open).page.note.title, "New name", "to itself")
	eq(#world.value(called(world, book, "New name").list_links_here), 5, "links here")
	world.value(changed.undo)
	same_raw(eq, own.raw(), before, "undone")
	-- Undoing fails, and does nothing, once somebody has written.
	changed = world.value(function(told) return notebooks.rename(book, called(world, book, "Old name"), "Newer", told) end)
	own.type("A", "more")
	before = own.raw()
	eq(world.ask(changed.undo).is, changed.count_others > 0 and "failed" or "done", "undo")
	if changed.count_others > 0 then same_raw(eq, own.raw(), before, "not undone") end
end

function CHECKS.renaming_a_heading(world, own, eq)
	if not own.has_headings_to_link then return end
	local book = own.notebook
	add(world, book, "Goal", { heading(1, "Old part"), paragraph("one"), heading(2, "Other") })
	add(world, book, "Start", { paragraph("To the part and the other.") })
	local goal = page_of(world, book, "Goal")
	change(world, book, { link(page_of(world, book, "Start"), "the part", { is = "note", page = goal, block = text_block(goal, "Old part") }) })
	goal = page_of(world, book, "Goal")
	change(world, book, { link(page_of(world, book, "Start"), "the other", { is = "note", page = goal, block = text_block(goal, "Other") }) })
	local before = own.raw()
	goal = page_of(world, book, "Goal")
	local changed = change(world, book, { { is = "new heading", page = goal, block = text_block(goal, "Old part"), text = "New: part" } })
	local start = page_of(world, own.again(), "Start")
	eq(world.value(start.links[1].to.open).block.text, "New: part", "it leads there")
	eq(world.value(start.links[2].to.open).block.text, "Other", "the other stays")
	world.value(changed.undo)
	same_raw(eq, own.raw(), before, "undone")
	-- Without that, the part is lost, and that's told.
	own.type("Goal", "end")
	goal = page_of(world, book, "Goal")
	local block = text_block(goal, "Other")
	local done = world.value(function(told) return goal.document.change({ { is = "new text", block = block, from_byte = 0, to_byte = 5, text = "Gone" } }, told) end).value
	change(world, book, { { is = "new content", page = goal, document = done } })
	local spot = world.value(page_of(world, book, "Start").links[2].to.open)
	assert(spot.is_part_lost or own.parts_stay and spot.block.text == "Gone", "lost")
end

function CHECKS.properties(world, own, eq)
	local book, when, odd = own.notebook, own.first or "when", own.second or "odd"
	local note = add(world, book, "Thing", { paragraph("Text.") }, { property.tag("one") })
	note = change(world, book, { { is = "new properties", note = note, taken = { property.tag("one") }, put = { property.tag("two"), property.tag("three"), { is = "text", name = when, text = "2026-12-26" }, { is = "text", name = odd, text = "yes" } } } }).notes[1]
	eq(values(note, "tag") .. " " .. values(note, when) .. " " .. values(note, odd), "three,two 2026-12-26 yes", "changed")
	note = called(world, own.again(), "Thing")
	eq(values(note, "tag") .. " " .. values(note, when) .. " " .. values(note, odd), "three,two 2026-12-26 yes", "for others")
	eq(only(page_of(world, book, "Thing")), "Text.", "the text")
	note = called(world, book, "Thing")
	note = world.value(function(told) return notebooks.set(book, note, { is = "text", name = odd, text = "no: \"way\" #x" }, told) end).notes[1]
	eq(values(called(world, own.again(), "Thing"), odd), "no: \"way\" #x", "another")
	local before = own.raw()
	eq(world.ask(function(told) return book.change({ { is = "new properties", note = note, taken = { property.tag("four") }, put = {} } }, told) end).is, "failed", "one that it hasn't")
	same_raw(eq, own.raw(), before, "nothing changed")
	if own.one_folder then
		note = change(world, book, { { is = "new properties", note = note, taken = own.has_folder and { { is = "text", name = "folder", text = own.has_folder } } or {}, put = { { is = "text", name = "folder", text = "some/where" } } } }).notes[1]
		eq(values(note, "folder"), "some/where", "folder")
		eq(titles(world, own.again(), { words = "", conditions = { { is = "text is", name = "folder", text = "some/where" } } }), "Thing", "found by it")
	end
end

function CHECKS.nothing_is_lost(world, own, eq)
	local book, other = own.notebook, own.again()
	add(world, book, "One", { paragraph("first") })
	add(world, book, "Two", { paragraph("second") })
	local one, two = page_of(world, book, "One"), page_of(world, book, "Two")
	local theirs = page_of(world, other, "Two")
	own.type("Two", "from somebody else")
	local before = own.raw()
	local function edit(page, text) return world.value(function(told) return page.document.change({ { is = "new text", block = text_block(page, ""), from_byte = 0, to_byte = 0, text = text } }, told) end).value end
	local mine = { { is = "new content", page = one, document = edit(one, "mine ") }, { is = "new content", page = two, document = edit(two, "mine ") } }
	eq(world.ask(function(told) return book.change(mine, told) end).is, "failed", "one of them was changed")
	same_raw(eq, own.raw(), before, "so none is")
	eq(world.ask(function(told) return other.change({ { is = "removal", note = theirs.note } }, told) end).is, "failed", "nor is it removed")
	-- Both write at the same time.
	local done = {}
	for i, own_book in ipairs({ book, other }) do own_book.write_down("written down by " .. i, function(result) done[i] = result end) end
	world.run(function() return done[1] and done[2] end, function() return "both to be written down" end)
	eq(done[1].is .. done[2].is, "donedone", "both are written: " .. (done[1].why or "") .. (done[2].why or ""))
	for i = 1, 2 do eq(#all_notes(world, book, { words = "written down by " .. i, conditions = {} }), 1, "it's there: " .. i) end
	assert(plain(page_of(world, book, "Two")):find("from somebody else", 1, true), "theirs is there")
end

-- What both have changed is put together, where it isn't in the same place.
function CHECKS.joining(world, own, eq)
	local book = own.notebook
	add(world, book, "Both", { paragraph("one two three"), paragraph("last") })
	local page = page_of(world, book, "Both")
	local function edit(own_page, find, new) return world.value(function(told) return own_page.document.change({ { is = "new text", block = text_block(own_page, find), from_byte = 0, to_byte = #find, text = new } }, told) end).value end
	local mine = edit(page, "one", "1")
	local other = own.again()
	local theirs = page_of(world, other, "Both")
	change(world, other, { { is = "new content", page = theirs, document = edit(theirs, "last", "the end") } })
	eq(world.ask(function(told) return book.change({ { is = "new content", page = page, document = mine } }, told) end).is, "failed", "not unless it's asked for")
	local changed = change(world, book, { { is = "new content", page = page, document = mine, joins = true } })
	eq((only(read(world, changed.notes[1])):gsub("\n+", "/")), "1 two three/the end", "both")
	-- The same place.
	page, theirs = page_of(world, book, "Both"), page_of(world, other, "Both")
	mine = edit(page, "1 two", "one or two")
	change(world, other, { { is = "new content", page = theirs, document = edit(theirs, "1 two", "nothing") } })
	local before = own.raw()
	local result = world.ask(function(told) return book.change({ { is = "new content", page = page, document = mine, joins = true } }, told) end)
	eq(result.is, "failed", "both changed that")
	assert(result.why:find("same place", 1, true), result.why)
	same_raw(eq, own.raw(), before, "theirs stays")
end

-- Notes that lead to each other are made in one step.
function CHECKS.several_new_ones(world, own, eq)
	local book = own.notebook
	add(world, book, "There", { paragraph("before") })
	local before = own.raw()
	local first, last = { is = "new note", title = "First", properties = { property.tag("new") } }, { is = "new note", title = "Last", properties = {} }
	local text, more, part = paragraph("To the last and its part, to itself, and to one that was there."), paragraph("Back to first."), heading(1, "Part")
	first.blocks, last.blocks = { text, paragraph("Behind.") }, { part, more }
	local function to(block, said, goal) local from, till = block.text:find(said, 1, true) return { block = block, from_byte = from - 1, to_byte = till, is_embedded = false, to = goal } end
	first.links = { to(text, "the last", { is = "new note", note = last }), to(text, "its part", { is = "new note", note = last, block = part }), to(text, "itself", { is = "new note", note = first }), to(text, "one that was there", { is = "note", page = page_of(world, book, "There") }) }
	last.links = { to(more, "first", { is = "new note", note = first }) }
	local foreseen = world.value(function(told) return book.foresee({ first, last }, told) end)
	same_raw(eq, own.raw(), before, "nothing is written")
	eq(#foreseen.losses, own.only_notes and 1 or 0, "lost: " .. (foreseen.losses[1] and foreseen.losses[1].why or ""))
	eq(foreseen.pages[1].note.title .. " " .. #foreseen.pages[1].links .. " " .. #foreseen.pages[2].links, "First " .. (own.tags_are_links and 5 or 4) .. " 1", "as it would be")
	eq(world.ask(foreseen.pages[1].note.read).is, "failed", "it isn't there")
	local changed = change(world, book, { first, last })
	eq(#changed.notes .. " " .. #changed.losses, "2 " .. #foreseen.losses, "both")
	local again = own.again()
	local page = page_of(world, again, "First")
	eq(only(page):match("^[^\n]*"), text.text, "the text")
	local goals = {}
	for _, one in ipairs(page.links) do
		if one.to.is ~= "note" then break end
		local spot = world.value(one.to.open)
		goals[#goals + 1] = one.block.text:sub(one.from_byte + 1, one.to_byte) .. ": " .. spot.page.note.title .. (spot.block and " " .. spot.block.text or "")
	end
	eq(table.concat(goals, "; "), "the last: Last; " .. (own.only_notes and "its part: Last; " or "its part: Last Part; ") .. "itself: First; one that was there: There", "links")
	eq(world.value(page_of(world, again, "Last").links[1].to.open).page.note.title, "First", "and back")
	for _, content in pairs(own.raw()) do assert(not content:find("f00dfeed", 1, true), content) end
	world.value(changed.undo)
	same_raw(eq, own.raw(), before, "both are gone again")
end

function CHECKS.removing_and_undoing(world, own, eq)
	local book = own.notebook
	add(world, book, "Goal", { paragraph("here") })
	add(world, book, "Start", { paragraph("To the goal.") })
	change(world, book, { link(page_of(world, book, "Start"), "the goal", { is = "note", page = page_of(world, book, "Goal") }) })
	local before = own.raw()
	local note = called(world, book, "Goal")
	local changed = world.value(function(told) return notebooks.remove(book, note, told) end)
	eq(titles(world, own.again()), "Start", "it's gone")
	local target = page_of(world, book, "Start").links[1].to.is
	assert(target == "nothing yet" or target == "unknown", "the link leads nowhere: " .. target)
	eq(world.ask(note.read).is, "failed", "nothing to read")
	world.value(changed.undo)
	if not own.gets_another_id then same_raw(eq, own.raw(), before, "it's back") end
	eq(page_of(world, book, "Start").links[1].to.is, own.gets_another_id and target or "note", "and the link leads there")
end

function CHECKS.writing_down(world, own, eq)
	local book = own.notebook
	local first = world.value(function(told) return book.write_down("Buy *pears*\n# not a heading\n- nor a list\n\nand [[this]] #neither", told) end)
	local second = world.value(function(told) return book.write_down("Second thought", told) end)
	local page = read(world, first)
	local text = plain(page)
	for _, wanted in ipairs({ "Buy *pears*", "# not a heading", "- nor a list", "and [[this]] #neither" }) do assert(text:find(wanted, 1, true), wanted .. " in " .. text) end
	eq(#page.links, 0, "no link")
	eq(values(page.note, "tag"), "", "no tag")
	assert(plain(read(world, second)):find("Second thought", 1, true), "the second")
	eq(#all_notes(world, own.again(), { words = "pears", conditions = {} }), 1, "found")
end

function CHECKS.days(world, own, eq)
	local book = own.notebook
	if not book.note_of_day then return end
	local day = { year = 2026, month = 12, day = 24 }
	local note = world.value(function(told) return book.note_of_day(day, told) end)
	eq(days.number(note.day), days.number(day), "its day")
	assert(world.value(function(told) return own.again().note_of_day(day, told) end).title == note.title, "the same")
	eq(#all_notes(world, book), 1, "only one")
	eq(world.ask(function(told) return book.note_of_day({ year = 2026, month = 2, day = 30 }, told) end).is, "failed", "there is no such day")
end

function CHECKS.tasks(world, own, eq)
	if not own.has_tasks then return end
	local book = own.notebook
	add(world, book, "To do", { paragraph("What is left:") })
	own.type("To do", own.box("water the pears"))
	own.type("To do", own.box("water the plums"))
	local function list() return world.value(function(told) return notebooks.list_all_tasks(book, told) end) end
	local all = list()
	eq(#all, 2, "tasks")
	eq(all[1].task.title .. (all[1].task.is_done and " done" or ""), "water the pears", "the first")
	local later = all[2].task
	local task = world.value(all[1].task.finish)
	assert(task.is_done and list()[1].task.is_done, "finished")
	-- The other one was told before that.
	local done = world.value(later.finish)
	eq(done.title .. tostring(done.is_done), "water the plumstrue", "the second")
	eq(world.value(done.reopen).is_done, false, "opened again")
	if own.has_task_dates then
		task = world.value(function(told) return list()[2].task.change({ due = { is = "day", day = { year = 2027, month = 1, day = 2 } }, priority = "high", labels = { "garden" }, title = "water #1 & all" }, told) end)
		eq(task.title .. " " .. task.priority .. " " .. table.concat(task.labels, ",") .. " " .. task.due.day.month, "water #1 & all high garden 1", "changed")
		task = world.value(function(told) return task.change({ is_without_due = true, is_without_priority = true, labels = {} }, told) end)
		assert(not task.due and not task.priority and #task.labels == 0 and task.title == "water #1 & all", "taken away")
	end
	world.value(list()[1].task.remove)
	eq(#list(), 1, "removed")
	if own.has_task_dates then eq(world.ask(later.finish).is, "failed", "it's another by now") end
end

function CHECKS.files(world, own, eq)
	local book = own.notebook
	if not book.add_file then return end
	local bytes = "\137PNG\r\n\26\n made up \0\255"
	local file = world.value(function(told) return book.add_file({ name = "a pear.png", content = bytes }, told) end)
	local again = world.value(function(told) return book.add_file({ name = "a pear.png", content = "another" }, told) end)
	assert(not again.is_same_as(file), "two files")
	add(world, book, "Shows", { paragraph("Here it is: x") })
	local page = page_of(world, book, "Shows")
	local block = text_block(page, "Here it is")
	change(world, book, { { is = "new link", page = page, block = block, from_byte = #block.text - 1, to_byte = #block.text, is_embedded = true, to = { is = "file", file = file } } })
	page = page_of(world, own.again(), "Shows")
	eq(#page.links, 1, "one link")
	eq(page.links[1].to.is .. tostring(page.links[1].is_embedded), "filetrue", "it's shown")
	eq(world.value(page.links[1].to.file.read), bytes, "the bytes")
	eq(#all_notes(world, book), 1, "a file is no note")
end

function CHECKS.hears_of_changes(world, own, eq)
	local book = own.notebook
	if not book.follow_changes then return end
	add(world, book, "First", { paragraph("x") })
	local heard, is_started = {}, false
	local running = book.follow_changes({ started = function() is_started = true end, interrupted = function(why) error(why) end, heard = function(one) heard[#heard + 1] = one.is .. " " .. one.note.title end })
	world.run(function() return is_started end, function() return "following" end)
	own.type("First", "more")
	world.run(function() return heard[1] end, function() return "the change" end)
	eq(heard[1], "changed First", "changed")
	local other = own.again()
	add(world, other, "Second", { paragraph("y") }, own.one_folder and { { is = "text", name = "folder", text = "new" } } or {})
	world.run(function() for _, one in ipairs(heard) do if one == "added Second" then return true end end end, function() return "the new one: " .. table.concat(heard, ", ") end)
	heard = {}
	world.value(function(told) return notebooks.remove(other, called(world, other, "Second"), told) end)
	world.run(function() return heard[1] end, function() return "the removal" end)
	eq(heard[1], "removed Second", "removed")
	running.stop()
end

-- What Obsidian says about its links, blocks and tags (https://obsidian.md/help), as it was written there.
function CHECKS_OF.obsidian(world, own, eq)
	own.put("Notes/Goal.md", "---\ntags: [a, b/c]\naliases:\n  - Another name\nrelated: \"[[Start|s]]\"\nmore:\n  - '[[No]]' # x\n---\n# One\n\ntext **bold** ^id-1\n\n## Two: the \"second\"?\n\n- item ^in-list\n- other\n\n> quoted\n^quote\n\n| a | b |\n| - | - |\n| 1 | 2 |\n\n^table\n\n# Three\n\n## Two\n\nlast #c #1 #2nd #x/y-z, http://a.b/#no `#code` %%#hidden%% ==marked==\n")
	own.put("Goal.md", "The other.\n")
	own.put("Notes/Start.md", "[[Notes/Goal]] [[Notes/Goal#Two the second]] [[notes/goal#Three#Two|t]] [[./Goal#^id-1]] [[./Goal#^in-list]] [[./Goal#^quote]] [[./Goal#^table]] [[/Goal]] [[../Goal]] [m](./Goal.md#Three) [n](../Goal.md) ![[Goal]] [[Another name]] [[No.such]] [[#Own]]\n\n# Own\n")
	local page = page_of(world, own.notebook, "Start")
	local goals = {}
	for i, one in ipairs(page.links) do
		if one.to.is ~= "note" then goals[i] = one.to.is .. " " .. (one.to.title or "")
		else
			local spot = world.value(one.to.open)
			local where = values(spot.page.note, "folder") .. "/" .. spot.page.note.title
			goals[i] = where .. (one.to.part and ":" .. (spot.block and documents.plain({ spot.block }):gsub("%s+", " "):gsub(" $", "") or "lost") or "")
		end
	end
	eq(table.concat(goals, "\n"), table.concat({ "Notes/Goal", 'Notes/Goal:Two: the "second"?', "Notes/Goal:Two", "Notes/Goal:text bold", "Notes/Goal:item", "Notes/Goal:quoted", "Notes/Goal:a b 1 2", "/Goal", "/Goal", "Notes/Goal:Three", "/Goal", "/Goal",
		"nothing yet Another name", "nothing yet No.such", "Notes/Start:Own" }, "\n"), "goals")
	local goal = world.value(page.links[1].to.open).page
	eq(values(goal.note, "tag"), "2nd,a,b/c,c,x/y-z", "tags")
	eq(values(goal.note, "alias"), "Another name", "alias")
	-- A second one with the same name: links that would lead to it now have its path.
	local before = own.raw()
	own.put("Notes/Deep/Start 2.md", "[[Start]] ![[Start#Own|x]] [s](Start.md)\n")
	local changed = world.value(function(told) return notebooks.rename(own.notebook, called(world, own.notebook, "Start"), "Goal 2", told) end)
	eq(own.raw()["Notes/Deep/Start 2.md"], "[[Goal 2]] ![[Goal 2#Own|x]] [s](Goal%202.md)\n", "written as before")
	eq(own.raw()["Notes/Goal 2.md"], before["Notes/Start.md"], "itself unchanged")
	assert(own.raw()["Notes/Goal.md"]:find("related: \"[[Goal 2|s]]\"\nmore:\n  - '[[No]]' # x\n", 1, true), "a link in a property")
	world.value(changed.undo)
	local moved = change(world, own.notebook, { { is = "new properties", note = goal.note, taken = { { is = "text", name = "folder", text = "Notes" } }, put = { { is = "text", name = "folder", text = "Elsewhere" } } } })
	assert(own.raw()["Notes/Start.md"]:find("[[Elsewhere/Goal]] [[Elsewhere/Goal#Two the second]] [[Elsewhere/Goal#Three#Two|t]]", 1, true), own.raw()["Notes/Start.md"])
	world.value(moved.undo)
	eq(own.raw()["Notes/Start.md"], before["Notes/Start.md"], "back")
end

-- A canvas is a note among the others: what it shows is a link, and goes along.
function CHECKS_OF.canvases(world, own, eq)
	local book, properties = own.notebook, require("finding.property")
	own.put("in/Pears.md", "# Sorts\n\nMany. ^m\n")
	own.put("pic.png", "\137PNG")
	local content = '{\n\t"nodes":[\n\t\t{"id":"a","type":"file","file":"in/Pears.md","subpath":"#Sorts","x":0,"y":0,"width":1,"height":1,"its":[1.0]},\n\t\t{"id":"b","type":"text","text":"\\u00e4 \\"see\\" [[Pears#Sorts|the]] and\\n[[Pears]]","x":5,"y":0,"width":1,"height":1},\n\t\t{"id":"c","type":"file","file":"pic.png","x":0,"y":9,"width":1,"height":1}\n\t],\n\t"edges":[{"id":"e","fromNode":"a","toNode":"b"}]\n}'
	own.put("Plan.canvas", content)
	eq(titles(world, book), "Pears, Plan", "both are notes")
	eq(titles(world, book, { words = "see", conditions = {} }), "Plan", "found by what is written on it")
	local page = page_of(world, book, "Plan")
	eq(#page.board.things .. " " .. #page.board.lines, "3 1", "the board")
	local kinds = {}
	for i, one in ipairs(page.links) do kinds[i] = one.to.is .. (one.is_embedded and " shown" or "") .. (one.to.is == "note" and " " .. tostring(world.value(one.to.open).block and world.value(one.to.open).block.text) or "") end
	eq(table.concat(kinds, ", "), "note shown Sorts, note Sorts, note nil, file shown", "links")
	eq(#world.value(called(world, book, "Pears").list_links_here), 3, "what links here")
	local changed = world.value(function(told) return notebooks.rename(book, called(world, book, "Pears"), "Big \195\164 pears", told) end)
	eq(own.raw()["Plan.canvas"], (content:gsub("in/Pears", "in/Big \195\164 pears"):gsub("%[%[Pears", "[[Big \195\164 pears")), "only the names")
	world.value(changed.undo)
	eq(own.raw()["Plan.canvas"], content, "undone")
	local goal = page_of(world, book, "Pears")
	changed = change(world, book, { { is = "new heading", page = goal, block = text_block(goal, "Sorts"), text = "Kinds" } })
	assert(own.raw()["Plan.canvas"]:find('"subpath":"#Kinds"', 1, true) and own.raw()["Plan.canvas"]:find("[[Pears#Kinds|the", 1, true), "a heading")
	-- Changed as a board, and as nothing else.
	page = page_of(world, book, "Plan")
	assert(not page.document.change, "it's no text")
	local board = world.value(function(told) return page.board.change({ { is = "removal", thing = page.board.things[3] } }, told) end)
	change(world, book, { { is = "new board", page = page, board = board } })
	eq(#page_of(world, own.again(), "Plan").board.things, 2, "one is gone")
	eq(world.ask(function(told) return book.change({ { is = "new board", page = goal, board = board } }, told) end).is, "failed", "a text is no board")
	eq(world.ask(function(told) return notebooks.set(book, called(world, book, "Plan"), properties.tag("x"), told) end).is, "failed", "it has no properties")
	changed = change(world, book, { { is = "new title", note = called(world, book, "Plan"), title = "Way" }, { is = "new note", title = "Empty", blocks = {}, properties = { { is = "text", name = "folder", text = "in" } }, board = canvas_reader(world).new() } })
	assert(own.raw()["Way.canvas"] and own.raw()["in/Empty.canvas"], "called as canvases are")
	own.put("See.md", "![[Way.canvas]] [w](Way.canvas)\n")
	world.value(function(told) return notebooks.rename(book, called(world, book, "Way"), "Path", told) end)
	eq(own.raw()["See.md"], "![[Path.canvas]] [w](Path.canvas)\n", "links to it")
end
IMPLS_OF.canvases = IMPLS.obsidian

local ID = "63f1c2f0-1111-4111-8111-1111111111"
-- What Logseq's own parser makes of a file (https://github.com/logseq/mldoc, of npm): the links, tags, properties and tasks in it, one after the other. NODE and MLDOC say where these are.
local function read_by_logseq(world, content)
	local node, mldoc = support.program("NODE", "node"), support.program("MLDOC")
	if not node or not mldoc then return nil end
	local own = world.directory()
	own.write("in.md", content)
	own.write("read.js", [[
const { Mldoc } = require(process.argv[2]);
const config = JSON.stringify({ toc: false, parse_outline_only: false, heading_number: false, keep_line_break: true, format: "Markdown", heading_to_list: false, exporting_keep_properties: false, inline_type_with_pos: false, inline_skip_macro: false, export_md_indent_style: "dashes", export_md_remove_options: [], hiccup_in_block: true, enable_drawers: true });
const out = [];
const look = (one) => {
	if (!Array.isArray(one)) {
		if (one && typeof one === "object") {
			if (one.marker) out.push("task " + one.marker + (one.priority ? " " + one.priority : ""));
			if (one.level) out.push("block " + one.level);
			if (one.name) out.push(one.name + " " + one.arguments);
			for (const key of ["title", "properties"]) if (one[key]) look(one[key]);
		}
		return;
	}
	if (one[0] === "Link") out.push("link " + one[1].url.flat().map((x) => typeof x === "string" ? x : x.protocol + "://" + x.link).join(" ") + (one[1].label.length && one[1].label[0][1] ? " " + one[1].label[0][1] : ""));
	else if (one[0] === "Tag") { out.push("tag"); look(one[1]); }
	else if (one[0] === "Plain") out.push("'" + one[1] + "'");
	else if (one[0] === "Emphasis") { out.push(one[1][0][0]); look(one[1][1]); }
	else if (one[0] === "Property_Drawer") for (const [name, value] of one[1]) out.push(name + ":: " + value);
	else if (one[0] === "Timestamp") out.push(one[1][0] + " " + one[1][1].date.year + "-" + one[1][1].date.month + "-" + one[1][1].date.day);
	else one.forEach(look);
};
JSON.parse(Mldoc.parseJson(require("fs").readFileSync(process.argv[3], "utf8"), config)).forEach(look);
console.log(out.join("\n"));
]])
	local ok, printed = support.run(20, node, own.path .. "/read.js", mldoc, own.path .. "/in.md")
	assert(ok, printed)
	return printed
end

function CHECKS_OF.logseq(world, own, eq)
	own.put("pages/Fruit.md", "alias:: Obst, All fruit\ntags:: food, [[of trees, too]]\nrating:: 3\n\n- They grow.\n")
	own.put("pages/a___b%3F.md", "- one\n  id:: " .. ID .. "01\n  color:: [[Fruit]]\n\t- LATER [#B] pick **pears** #Fruit #[[of trees, too]]\n\t  DEADLINE: <2026-12-26 Sat 10:30 .+1w>\n\t  :LOGBOOK:\n\t  CLOCK: [2026-12-26 Sat 12:00:00]\n\t  :END:\n\t\t- below\n- DONE it\n")
	own.put("journals/2026_12_24.md", "- [[fruit]] [[Obst]] ((" .. ID .. "01)) [t]([[a/b?]]) [u](((" .. ID .. "01))) {{embed [[Fruit]]}} {{embed ((" .. ID .. "02))}} #Fruit ==x== ^^y^^ {{query (todo now)}}\n")
	local book = own.notebook
	eq(titles(world, book), "Dec 24th, 2026, Fruit, a/b?", "titles")
	local fruit = called(world, book, "Fruit")
	eq(values(fruit, "tag") .. " " .. values(fruit, "alias") .. " " .. values(fruit, "rating"), "food,of trees, too All fruit,Obst 3", "properties")
	local ab = page_of(world, book, "a/b?")
	eq(plain(ab):gsub("%s+$", ""), "one\npick pears #Fruit #[[of trees, too]]\nbelow\nit", "what is hidden is hidden")
	eq(ab.sayings[1].properties[1].name .. " " .. values(ab.sayings[1], "color"), "id [[Fruit]]", "sayings")
	local task = ab.tasks[1].task
	eq(task.title .. "|" .. table.concat(task.labels, "|") .. "|" .. task.priority .. "|" .. task.due.unix_seconds, "pick pears|Fruit|of trees, too|normal|" .. (days.clock({ year = 2026, month = 12, day = 26 }, 10, 30, 0) - 3600), "a task")
	assert(task.comes_back and not task.finish and ab.tasks[2].task.is_done, "it comes back, and nobody here can say when")
	local page = page_of(world, book, "Dec 24th, 2026")
	local goals = {}
	for i, one in ipairs(page.links) do
		if one.to.is == "note" then
			local spot = world.value(one.to.open)
			goals[i] = spot.page.note.title .. (one.is_embedded and "!" or "") .. (spot.block and ":" .. spot.block.text or "")
		else goals[i] = one.to.is end
	end
	eq(table.concat(goals, "\n"), table.concat({ "Fruit", "Fruit", "a/b?:one", "a/b?", "a/b?:one", "Fruit!", "unknown", "Fruit" }, "\n"), "goals")
	-- Everything that calls it by its name, and nothing else.
	local before = own.raw()
	local changed = world.value(function(told) return notebooks.rename(book, fruit, "New, #1 fruit/x", told) end)
	local now = own.raw()
	eq(now["pages/New, %231 fruit___x.md"], before["pages/Fruit.md"], "the page itself")
	eq(now["journals/2026_12_24.md"], (before["journals/2026_12_24.md"]:gsub("%[%[fruit%]%]", "[[New, #1 fruit/x]]"):gsub("%[%[Fruit%]%]", "[[New, #1 fruit/x]]"):gsub("#Fruit", "#[[New, #1 fruit/x]]")), "links")
	eq(now["pages/a___b%3F.md"], (before["pages/a___b%3F.md"]:gsub("%[%[Fruit%]%]", "[[New, #1 fruit/x]]"):gsub("#Fruit", "#[[New, #1 fruit/x]]")), "a tag, and a property of a block")
	local said = read_by_logseq(world, now["pages/a___b%3F.md"])
	if said then assert(said:find("tag\nlink Page_ref New, #1 fruit/x", 1, true) and said:find("task LATER B", 1, true), said) end
	world.value(changed.undo)
	same_raw(eq, own.raw(), before, "undone")
	-- What is said about a block.
	local first = ab.document.blocks[1].items[2].blocks[1]
	change(world, book, { { is = "new sayings", page = ab, block = first, taken = {}, put = { { is = "text", name = "note", text = "a word" } } } })
	assert(own.raw()["pages/a___b%3F.md"]:find("\n- DONE it\n  note:: a word\n$"), own.raw()["pages/a___b%3F.md"])
	-- What is typed is a text for Logseq, too.
	local text = "TODO [[x]] #y ((z)) {{q}} ==h== ^^i^^ [a](b) \\ `c`\nkey:: value\n- no list"
	eq(read(world, world.value(function(told) return book.write_down(text, told) end)).document.blocks[1].items[1].blocks[1].text:gsub("\194\160", " "), text, "read back")
	said = read_by_logseq(world, own.raw()["journals/2026_12_26.md"])
	if not said then support.skip("there is no parser of Logseq (NODE, MLDOC)") end
	assert(not said:find("tag") and not said:find("link") and not said:find("task") and not said:find("Highlight") and not said:find("key::", 1, true), said)
end

-- Where Emacs goes when somebody follows each link of a file, and what it says is odd in that file. EMACS says where it is.
local FOLLOW = [[;; -*- lexical-binding: t -*-
(require 'org) (require 'org-id) (require 'org-lint)
(setq org-id-track-globally t org-id-locations-file (expand-file-name "~/ids") org-confirm-elisp-link-function nil org-link-search-must-match-exact-headline t org-agenda-files nil)
(let ((all (directory-files-recursively (getenv "NOTES") "\\.org\\'")) (file (expand-file-name (getenv "NOTE") (getenv "NOTES"))))
 (org-id-update-id-locations all t)
 (find-file file)
 (dolist (one (org-lint)) (princ (format "odd %S\n" (aref (cadr one) 2))))
 (let ((places (org-element-map (org-element-parse-buffer) 'link (lambda (it) (cons (org-element-property :begin it) (org-element-property :type it))))))
  (dolist (at places)
   (find-file file) (widen) (goto-char (car at))
   (if (member (cdr at) '("https" "http" "roam")) (princ (format "%s\n" (cdr at)))
    (condition-case why
     (progn (org-link-open (org-element-context)) (princ (format "%s:%s\n" (file-relative-name (buffer-file-name) (getenv "NOTES")) (string-trim (buffer-substring (line-beginning-position) (line-end-position))))))
     (error (princ (format "nothing: %S\n" why))))))))
]]
local function followed(world, path, name)
	local emacs = support.program("EMACS", "emacs")
	if not emacs then return nil end
	local own = world.directory()
	own.write("follow.el", (FOLLOW:gsub('%(format "', '(format "> ')))
	local ok, printed = support.run(60, "env", "HOME=" .. own.path, "NOTES=" .. path, "NOTE=" .. name, emacs, "-Q", "--batch", "-l", own.path .. "/follow.el")
	assert(ok, printed)
	-- Emacs says other things in between.
	local lines = {}
	for line in printed:gmatch("%f[^\n%z]> ([^\n]*)") do lines[#lines + 1] = line end
	return table.concat(lines, "\n")
end

local FRUIT = "11111111-2222-4333-8444-55555555555"
function CHECKS_OF.org(world, own, eq)
	own.put("fruit.org", ":PROPERTIES:\n:ID: " .. FRUIT .. "5\n:ROAM_ALIASES: \"All fruit\" Obst\n:RATING: 3\n:SEE: [[file:more/other.org][o]]\n:END:\n#+title: Fruit\n#+author: Ann Example\n#+filetags: :food:garden:\n\n* TODO [#A] Pick *pears* [1/2] :work:\nSCHEDULED: <2026-12-26 Sat> DEADLINE: <2026-12-26 Sat 10:30 +1w>\n:PROPERTIES:\n:ID: "
		.. FRUIT .. "6\n:Effort: 0:30\n:END:\n:LOGBOOK:\nCLOCK: [2026-12-26 Sat 12:00]\n:END:\nBelow.\n** DONE It\nCLOSED: [2026-12-25 Fri 09:00]\n* Twice\n* Twice\n:PROPERTIES:\n:CUSTOM_ID: second\n:END:\n<<spot>> A paragraph.\n#+name: tab\n| a | b |\n")
	own.put("more/other.org", "No title. [[id:" .. FRUIT .. "5][a]] [[id:" .. FRUIT .. "6][b]] [[file:../fruit.org::*Twice][c]] [[file:../fruit.org::#second][d]] [[file:../fruit.org::spot][e]] [[file:../fruit.org::tab]] [[roam:Obst]] [[roam:None]] [[file:none.org]] [[*Own]] [[id:none]] [[https://example.org]] [[file:../x.png]]\n* Own\n")
	own.put("x.png", "x")
	local book = own.notebook
	eq(titles(world, book), "Fruit, other", "titles")
	local fruit = page_of(world, book, "Fruit")
	eq(values(fruit.note, "tag") .. " " .. values(fruit.note, "alias") .. " " .. values(fruit.note, "rating") .. " " .. values(fruit.note, "author"), "food,garden,work All fruit,Obst 3 Ann Example", "properties")
	local task = fruit.tasks[1].task
	eq(task.title .. "|" .. table.concat(task.labels, "|") .. "|" .. task.priority .. "|" .. task.due.unix_seconds, "Pick pears [1/2]|work|high|" .. (days.clock({ year = 2026, month = 12, day = 26 }, 10, 30, 0) - 3600), "a task")
	assert(task.comes_back and not task.finish and fruit.tasks[2].task.is_done, "it comes back")
	eq(fruit.tasks[2].task.done_at_unix_seconds, days.clock({ year = 2026, month = 12, day = 25 }, 9, 0, 0) - 3600, "when it was done")
	eq(values(fruit.sayings[1], "tag") .. " " .. values(fruit.sayings[1], "effort"), "work 0:30", "what is said about a heading")
	local other = page_of(world, book, "other")
	local goals = {}
	for i, one in ipairs(other.links) do
		if one.to.is == "note" then
			local spot = world.value(one.to.open)
			goals[i] = spot.page.note.title .. (spot.block and ":" .. documents.plain({ spot.block }):gsub("%s+", " "):gsub(" $", "") or spot.is_part_lost and " lost" or "")
		else goals[i] = one.to.is .. " " .. (one.to.title or one.to.address or "") end
	end
	eq(table.concat(goals, "\n"), table.concat({ "Fruit", "Fruit:Pick pears [1/2]", "Fruit:Twice", "Fruit:Twice", "Fruit:A paragraph.", "Fruit:a b", "Fruit", "nothing yet None", "nothing yet none", "other:Own", "unknown ", "address https://example.org", "file " }, "\n"), "goals")
	local before = own.raw()
	-- Its links have its id, and its file stays.
	local changed = world.value(function(told) return notebooks.rename(book, fruit.note, "New fruit", told) end)
	eq(own.raw()["fruit.org"], (before["fruit.org"]:gsub("title: Fruit", "title: New fruit")), "one line")
	eq(own.raw()["more/other.org"], (before["more/other.org"]:gsub("roam:Obst", "roam:Obst")), "the others")
	world.value(changed.undo)
	changed = world.value(function(told) return notebooks.rename(book, other.note, "another", told) end)
	eq(own.raw()["more/another.org"], before["more/other.org"], "a file without a title")
	eq(own.raw()["fruit.org"], (before["fruit.org"]:gsub("more/other", "more/another")), "a link in a property")
	world.value(changed.undo)
	same_raw(eq, own.raw(), before, "undone")
	-- What is said about the file, and about a heading.
	fruit = page_of(world, book, "Fruit")
	change(world, book, { { is = "new properties", note = fruit.note, taken = { property.tag("food"), { is = "number", name = "rating", number = 3 } }, put = { property.tag("sweet"), { is = "text", name = "alias", text = "Third one" }, { is = "text", name = "color", text = "red" } } } })
	eq(own.raw()["fruit.org"], (before["fruit.org"]:gsub(":food:garden:", ":sweet:garden:"):gsub(":RATING: 3\n", ""):gsub("Obst\n", "Obst \"Third one\"\n"):gsub("%]%[o%]%]\n", "][o]]\n:COLOR: red\n", 1)), "properties")
	eq(world.ask(function(told) return book.change({ { is = "new properties", note = called(world, book, "Fruit"), taken = { property.tag("work") }, put = {} } }, told) end).is, "failed", "a tag of a heading")
	before = own.raw()
	fruit = page_of(world, book, "Fruit")
	change(world, book, { { is = "new sayings", page = fruit, block = text_block(fruit, "Pick"), taken = { property.tag("work") }, put = { property.tag("home"), { is = "text", name = "why", text = "ripe" } } } })
	eq(own.raw()["fruit.org"], (before["fruit.org"]:gsub(":work:", ":home:"):gsub("0:30\n", "0:30\n:WHY: ripe\n")), "a heading")
	-- Links that are made here lead where they should for Emacs, too.
	add(world, book, "Goal [1]: x", { heading(1, "Plain part"), paragraph("one"), heading(2, "Same"), heading(2, "Same"), paragraph("- The paragraph."), { is = "code", language = "lua", text = "* x", marks = {} } })
	add(world, book, "From here", { paragraph("a b c d e f g h") })
	local wanted = { "", "Plain part", "Same", "Same", "The paragraph", "* x", "\"" }
	for i, letter in ipairs({ "a", "b", "c", "d", "e", "f" }) do
		local goal, blocks = page_of(world, book, "Goal [1]: x"), nil
		blocks = documents.texts(goal.document.blocks)
		local at = ({ 0, 1, 3, 4, 5, 6 })[i]
		change(world, book, { link(page_of(world, book, "From here"), letter, { is = "note", page = goal, block = blocks[at] }) })
	end
	local path
	for name, content in pairs(own.raw()) do if content:find("title: From here", 1, true) then path = name end end
	local page = page_of(world, book, "From here")
	for i, one in ipairs(page.links) do
		local spot = world.value(one.to.open)
		assert(not spot.is_part_lost and (i == 1) == (spot.block == nil), "link " .. i)
	end
	local said = followed(world, own.path, path)
	if not said then support.skip("there is no Emacs (EMACS)") end
	local lines = {}
	for line in said:gmatch("[^\n]+") do lines[#lines + 1] = line:gsub("^[^:]*org:", "") end
	eq(#lines, 6, said)
	for i, one in ipairs({ ":PROPERTIES:", "* Plain part", "** Same", "** Same", ">> \226\128\139- The paragraph.", "#+name:" }) do assert(lines[i]:find(one, 1, true), i .. ": " .. said) end
	said = followed(world, own.path, "more/other.org")
	assert(said:find("fruit.org:* TODO [#A] Pick", 1, true) and said:find("<<spot>> A paragraph", 1, true), said)
	-- What is typed has no signs for Emacs either.
	own.type("other", "")
	world.value(function(told) return book.write_down("* TODO [[id:x]] <<y>> #+title: z\n#+title: q\n: fixed :tag:", told) end)
	said = assert(support.run(20, "true") and followed(world, own.path, "inbox.org"))
	eq(said, "", "nothing odd, and no link")
end

function CHECKS_OF.our_store(world, own, eq)
	local book = own.notebook
	local all = { property.tag("a tag, with a comma"), { is = "time", name = "seen", unix_seconds = 1798286400.5 }, { is = "number", name = "seen", number = 0.1 }, { is = "yes or no", name = "good", is_so = false }, { is = "text", name = "Any \"name\"\\ at: all", text = "a\nb" }, { is = "text", name = "seen", text = "1" } }
	local note = add(world, book, "Everything", { paragraph("x") }, all)
	eq(#note.properties, #all, "as many")
	for _, one in ipairs(all) do
		local found = false
		for _, other in ipairs(called(world, own.again(), "Everything").properties) do found = found or other.name == one.name and other.is == one.is and other.text == one.text and other.number == one.number and other.unix_seconds == one.unix_seconds and other.is_so == one.is_so end
		assert(found, one.name .. " " .. one.is)
	end
	-- Only the thing itself has the title, so nothing else is written.
	add(world, book, "Leads", { paragraph("there") })
	change(world, book, { link(page_of(world, book, "Leads"), "there", { is = "note", page = page_of(world, book, "Everything") }) })
	local before = own.raw()
	eq(world.value(function(told) return notebooks.rename(book, called(world, book, "Everything"), "Other", told) end).count_others, 0, "others")
	local count = 0
	for key, content in pairs(own.raw()) do if before[key] ~= content then count = count + 1 end end
	eq(count, 1, "one thing is another")
	eq(world.value(page_of(world, book, "Leads").links[1].to.open).page.note.title, "Other", "it leads there")
end

-- What Joplin's own renderer makes of a text.
local function shown_by_joplin(world, content)
	local main = world.need("main.js", "JOPLIN")
	local own = world.directory()
	own.write("in.md", content)
	own.write("show.js", [[
const packages = require("path").resolve(process.argv[2], "../../..");
const MdToHtml = require(packages + "/renderer/MdToHtml").default;
const { themeStyle } = require(packages + "/lib/theme");
const files = { isResourceUrl: () => false, urlToId: (url) => url, filename: () => "x", isSupportedImageMimeType: () => true };
new MdToHtml({ ResourceModel: files, pluginOptions: {} }).render(require("fs").readFileSync(process.argv[3], "utf8"), themeStyle(1), { resources: {}, bodyOnly: true }).then((made) => console.log(made.html));
]])
	local ok, printed = support.run(30, "env", "HOME=" .. own.path, world.need("node", "NODE"), own.path .. "/show.js", main, own.path .. "/in.md")
	assert(ok, printed)
	return printed
end

function CHECKS_OF.joplin(world, own, eq)
	local book = own.notebook
	-- Headings are called as Joplin calls them.
	local names = { "Part: \"x\" & y_z — é ß", "Part", "Part", "1. A/b, [c] ^d", "日本 語", "part-2", "ÄÖ~ü" }
	local blocks = {}
	for i, name in ipairs(names) do blocks[i] = heading(1, name) end
	add(world, book, "Headings", blocks)
	add(world, book, "Start", { paragraph("a b c d e f g") })
	for i = 1, #names do
		local goal = page_of(world, book, "Headings")
		change(world, book, { link(page_of(world, book, "Start"), ("abcdefg"):sub(i, i), { is = "note", page = goal, block = documents.texts(goal.document.blocks)[i] }) })
	end
	local id, body
	for _, note in ipairs(own.ask("list_notes", { fields = "id,title,body" }).items) do if note.title == "Headings" then id, body = note.id, note.body end end
	local html, start = shown_by_joplin(world, body), nil
	for _, note in ipairs(own.ask("list_notes", { fields = "title,body" }).items) do if note.title == "Start" then start = note.body end end
	local wanted, got = {}, {}
	for name in html:gmatch('<h1 id="([^"]*)"') do wanted[#wanted + 1] = name end
	for address in start:gmatch("%]%(([^)]*)%)") do got[#got + 1] = (address:gsub("^:/" .. id .. "#", ""):gsub("%%(%x%x)", function(digits) return string.char(tonumber(digits, 16)) end)) end
	eq(table.concat(got, " "), table.concat(wanted, " "), "what they're called")
	eq(select(2, shown_by_joplin(world, start):gsub("joplin://" .. id .. "#", "")), #names, "links for Joplin")
	-- A note that is a task.
	own.ask("add_note", { body = { title = "Water it", body = "all of them", is_todo = 1, todo_due = (NOW + 60) * 1000 } })
	local task = page_of(world, book, "Water it").tasks[1]
	assert(task.block == nil and task.task.due.unix_seconds == NOW + 60, "the note is the task")
	local done = world.value(task.task.finish)
	assert(done.is_done, "done")
	eq(own.ask("list_notes", { fields = "title,todo_completed", order_by = "title" }).items[3].todo_completed, NOW * 1000, "and for Joplin")
	eq(world.value(function(told) return done.change({ title = "Water them", labels = { "garden" } }, told) end).title, "Water them", "another title")
	eq(values(called(world, book, "Water them"), "tag"), "garden", "and a tag")
	eq(world.ask(function(told) return notebooks.add(book, { is = "new note", title = "x", blocks = {}, properties = { property.tag("Garden") } }, told) end).why, '"Garden" can\'t be a tag in Joplin: they\'re in small letters', "tags")
	-- Somebody writes between looking and writing.
	local page, first = page_of(world, book, "Water them"), own.connection.call
	own.connection.call = function(name, arguments, hearing)
		if name ~= "change_note" then return first(name, arguments, hearing) end
		own.connection.call = first
		require("services.joplin").change_note(own.connection, { id = arguments.id, body = { body = "from somebody else" } }, function(note) assert(note) first(name, arguments, hearing) end)
		return { stop = function() end }
	end
	local edited = world.value(function(told) return page.document.change({ { is = "new text", block = text_block(page, "all"), from_byte = 0, to_byte = 3, text = "each" } }, told) end).value
	local result = world.ask(function(told) return book.change({ { is = "new content", page = page, document = edited } }, told) end)
	eq(result.is, "unclear", "told")
	assert(result.why:find("history", 1, true), result.why)
	own.server.stop()
	eq(world.ask(function(told) return book.find(property.anything, told) end).is, "not now", "Joplin isn't running")
end

function CHECKS_OF.notion(world, own, eq)
	local book, there = own.notebook, own.there
	there.new_page({ Name = "Sub", Tags = { "one" } }, "Inside.")
	local text = "<callout icon=\"x\" color=\"blue_bg\">\nMind <this>\n</callout>\n\nSee <mention url=\"https://www.notion.so/Sub-" .. "00000001111141118111000000000001?pvs=4\">Sub</mention> and [the net](https://example.org).\n\n<page url=\"https://www.notion.so/00000001111141118111000000000001\">Sub</page>\n\nLast."
	there.new_page({ Name = "Main", Count = 3, Done = true, When = { start = "2026-12-26" }, Site = "https://example.org/" }, text)
	there.new_page({ Name = "Spans", When = { start = "2026-12-26", ["end"] = "2026-12-28" } }, "")
	local page = page_of(world, book, "Main")
	eq(#page.links, 3, "links")
	for i, title in ipairs({ "Sub", false, "Sub" }) do if title then eq(world.value(page.links[i].to.open).page.note.title, title, "a link of Notion's own") end end
	eq(page.links[2].to.address, "https://example.org", "an address")
	eq(values(page.note, "When") .. values(page.note, "Count") .. values(page.note, "Done"), "2026-12-263true", "what it says")
	eq(values(called(world, book, "Spans"), "When"), "", "a span is no day")
	local function edit(own_page, find, new) return world.value(function(told) return own_page.document.change({ { is = "new text", block = text_block(own_page, find), from_byte = 0, to_byte = #find, text = new } }, told) end).value end
	change(world, book, { { is = "new content", page = page, document = edit(page, "Last", "The *end*, <b>") } })
	eq(there.pages["00000002-1111-4111-8111-000000000002"].text, (text:gsub("Last%.$", "The \\*end\\*, \\<b>.")), "only this was changed")
	eq(plain(page_of(world, book, "Main")):match("The .*$"):gsub("%s+$", ""), "The *end*, <b>.", "and it's read so")
	-- What a column takes.
	local function set(title, one) return world.ask(function(told) return notebooks.set(book, called(world, book, title), one, told) end) end
	for _, one in ipairs({ { is = "text", name = "When", text = "2026-02-30" }, { is = "text", name = "Count", text = "3" }, { is = "text", name = "Stage", text = "a, b" }, { is = "text", name = "nowhere", text = "x" } }) do eq(set("Sub", one).is, "failed", one.name) end
	set("Sub", { is = "time", name = "When", unix_seconds = NOW })
	eq(there.pages["00000001-1111-4111-8111-000000000001"].values.When.start, require("documents.dates").write(NOW), "a time")
	local long = ("ä"):rep(3000)
	eq(set("Sub", { is = "text", name = "Kind", text = long }).is, "done", "a long text")
	eq(there.pages["00000001-1111-4111-8111-000000000001"].values.Kind, long, "all of it")
	-- A page inside of another goes only if somebody says so to Notion.
	page = page_of(world, book, "Main")
	local short = world.value(function(told) return page.document.change({ { is = "removal", block = page.links[3].block } }, told) end)
	local result = world.ask(function(told) return book.change({ { is = "new content", page = page, document = short.value } }, told) end)
	eq(result.is, "failed", "it would be lost")
	assert(result.why:find("child pages", 1, true), result.why)
	-- Too many requests, and then too many for too long.
	there.refuse_next = 2
	eq(#all_notes(world, book), 3, "asked again")
	there.refuse_next = 100
	eq(world.ask(function(told) return book.find(property.anything, told) end).is, "not now", "not now")
	there.refuse_next = 0
	-- Somebody writes between looking and writing: in the middle nothing is changed, and behind it stays.
	for _, theirs in ipairs({ "Mind <that>", "added" }) do
		page = page_of(world, book, "Main")
		local mine, first = edit(page, "The *end*", "My *end*"), own.connection.call
		if theirs == "added" then mine = edit(page, "The *end*", "Our *end*") end
		own.connection.call = function(name, arguments, hearing)
			if name == "change_markdown" then
				own.connection.call = first
				local at = there.pages[arguments.page_id]
				at.text = theirs == "added" and at.text .. "\n\nadded" or at.text:gsub("Mind <this>", theirs)
			end
			return first(name, arguments, hearing)
		end
		eq(world.ask(function(told) return book.change({ { is = "new content", page = page, document = mine } }, told) end).is, theirs == "added" and "done" or "failed", theirs)
		own.connection.call = first
	end
	local now = there.pages["00000002-1111-4111-8111-000000000002"].text
	assert(now:find("Mind <that>", 1, true) and now:find("Our \\*end\\*", 1, true) and now:find("\n\nadded$"), now)
end

-- Everything of a vault of Obsidian goes to each of the others, and comes back.
local MOVED = {
	["Pears.md"] = "---\ntags: [fruit]\nKind: \"tree\"\n---\n# Sorts\n\nWilliams and **Conference**, see [[Plums#Dried|the dried ones]], [[Plums]] and [[Not yet]].\n\n- [ ] water them\n- [x] buy *them*\n",
	["in/Plums.md"] = "Back to [[Pears]] and [the net](https://example.org/).\n\n## Dried\n\nHere: ![[a pear.png]]\n\n| a | b |\n| - | - |\n| 1 | 2 |\n",
	["a pear.png"] = "\137PNG\r\n\26\n made up",
}
function CHECKS.moving(world, own, eq)
	local moving = require("notes.moving")
	local vault = IMPLS.obsidian(world)
	for name, content in pairs(MOVED) do vault.put(name, content) end
	local before, there = own.raw(), vault.raw()
	local plan = world.value(function(told) return moving.plan(vault.notebook, own.notebook, told) end)
	same_raw(eq, own.raw(), before, "nothing is written yet")
	eq(plan.count_notes .. " " .. plan.count_files, "2 " .. (own.notebook.add_file and 1 or 0), "what would be moved")
	local lost = {}
	for _, one in ipairs(plan.losses) do
		assert(one.loss.why ~= "", "why")
		lost[#lost + 1] = one.title .. ": " .. one.loss.what .. " " .. (one.loss.content or "")
	end
	table.sort(lost)
	eq(table.concat(lost, "\n"), own.moving_loses or "", "what is lost")
	local moved = world.value(plan.move)
	eq(#moved.notes, 2, "both")
	local book = own.again()
	eq(titles(world, book), "Pears, Plums", "titles")
	local pears, plums = page_of(world, book, "Pears"), page_of(world, book, "Plums")
	eq(values(pears.note, "tag"), "fruit", "a tag")
	assert(plain(pears):find("Williams and Conference, see the dried ones, Plums and Not yet.", 1, true), plain(pears))
	local spots = {}
	for _, link in ipairs(pears.links) do
		if link.to.is == "note" then
			local spot = world.value(link.to.open)
			spots[#spots + 1] = spot.page.note.title .. (spot.block and " " .. spot.block.text or "")
		elseif link.to.is == "nothing yet" and link.to.title ~= "fruit" then spots[#spots + 1] = link.to.title end
	end
	eq(table.concat(spots, ", "), (own.only_notes and "Plums" or "Plums Dried") .. ", Plums" .. (own.links_need_a_note and "" or ", Not yet"), "links")
	eq(world.value(plums.links[1].to.open).page.note.title, "Pears", "and back")
	if own.notebook.add_file then
		local shown
		for _, link in ipairs(plums.links) do if link.to.is == "file" then shown = link end end
		assert(shown and shown.is_embedded, "it's shown")
		eq(world.value(shown.to.file.read), MOVED["a pear.png"], "the picture")
	end
	if own.has_tasks and not own.has_other_tasks then
		eq(#pears.tasks, 2, "tasks")
		eq(tostring(pears.tasks[1].task.is_done) .. pears.tasks[2].task.title, "falsebuy them", "as they were")
	end
	same_raw(eq, vault.raw(), there, "the old ones are untouched")
	-- And back, into an empty vault.
	local home = IMPLS.obsidian(world)
	plan = world.value(function(told) return moving.plan(own.again(), home.notebook, told) end)
	for _, one in ipairs(plan.losses) do error(one.title .. ": " .. one.loss.what .. ": " .. one.loss.why) end
	world.value(plan.move)
	local returned = home.raw()
	local prefix = own.has_folder and own.has_folder .. "/" or ""
	local body = returned[prefix .. "Pears.md"]:gsub("^%-%-%-.-\n%-%-%-\n", "")
	local wanted = MOVED["Pears.md"]:gsub("^%-%-%-.-\n%-%-%-\n", "")
	if own.links_need_a_note then wanted = wanted:gsub("%[%[Not yet%]%]", "Not yet") end
	if own.only_notes then wanted = wanted:gsub("#Dried", "") end
	-- There everything is an item of a list.
	if own.tags_are_links then body, wanted = ("\n" .. body):gsub("\n%- ([^%[])", "\n%1"):sub(2), wanted:gsub("\n\n", "\n") end
	eq((body:gsub("%s+$", "")), (wanted:gsub("%s+$", "")), "the same text again")
	assert(returned[prefix .. "Pears.md"]:find("fruit", 1, true), "with its tag")
	-- A second time all titles are there; whoever minds gets others.
	plan = world.value(function(told) return moving.plan(vault.notebook, own.notebook, told) end)
	local others = 0
	for _, one in ipairs(plan.losses) do if one.loss.what == "its title" then others = others + 1 end end
	eq(others, own.has_same_titles and 0 or 2, "called another way")
	world.value(moved.undo)
	eq(titles(world, own.again()), "", "undone")
end

-- The first one isn't there now, so the second one gets it.
function CHECKS_OF.writing_down_somewhere(world, own, eq)
	local away = { name = "away", write_down = function(_, told) return results.later(world.tools, told, { is = "not now", why = "no network" }) end }
	local unclear = { name = "unclear", write_down = function(_, told) return results.later(world.tools, told, { is = "unclear", why = "who knows" }) end }
	local note = world.value(function(told) return notebooks.write_down({ away, own.notebook }, "a thought", told) end)
	assert(plain(read(world, note)):find("a thought", 1, true), "written")
	eq(world.ask(function(told) return notebooks.write_down({ unclear, own.notebook }, "another", told) end).is, "unclear", "not twice")
	eq(world.ask(function(told) return notebooks.write_down({ away }, "another", told) end).is, "not now", "none")
	eq(#all_notes(world, own.notebook, { words = "another", conditions = {} }), 0, "nowhere")
	own.put("To do.md", "- [ ] sow \240\159\147\133 2026-12-27\n- [x] reap\n")
	local list = world.value(notebooks.task_list(own.notebook).list_tasks)
	eq(#list .. list[1].title .. list[1].due.day.day .. tostring(list[2].is_done), "2sow27true", "tasks as in any list")
end
IMPLS_OF.writing_down_somewhere = IMPLS.obsidian

local tests = neighbors.each(support, IMPLS, CHECKS)
for of, check in pairs(CHECKS_OF) do tests["own_" .. of] = neighbors.each(support, { [of] = IMPLS[of] or IMPLS_OF[of] }, { own = check })["own_" .. of] end

-- A vault that somebody else wrote, such as that with Obsidian's own help (https://github.com/obsidianmd/obsidian-help). OBSIDIAN_VAULT says where it is; the test works on a copy.
function tests.a_vault_of_others()
	local from = support.program("OBSIDIAN_VAULT")
	if not from then support.skip("there is no vault of others (OBSIDIAN_VAULT)") end
	local world = neighbors.new(support)
	local own = in_files(world, require("notes.obsidian").open)
	assert(support.run(60, "cp", "-r", from .. "/.", own.path))
	local book = own.again()
	local before = own.raw()
	-- With SHOWS=1 it fails at the end, and says what it saw.
	local shows, told_of = support.setting("SHOWS", 0) == 1, {}
	local function show(...) told_of[#told_of + 1] = string.format(...) end
	local counts, count_links, heads = {}, {}, all_notes(world, book)
	for _, note in ipairs(heads) do
		local page = read(world, note)
		for _, one in ipairs(page.links) do
			counts[one.to.is] = (counts[one.to.is] or 0) + 1
			if one.to.is == "note" then
				local spot = one.to.part and world.value(one.to.open)
				if spot and spot.is_part_lost then
					counts["lost part"] = (counts["lost part"] or 0) + 1
					show("%s: %s", note.title, one.to.part)
				end
			elseif one.to.is == "nothing yet" then show("%s -> %s", note.title, one.to.title) end
		end
	end
	for _, note in ipairs(heads) do count_links[note] = 0 end
	local said = {}
	for name, number in pairs(counts) do said[#said + 1] = number .. " " .. name end
	table.sort(said)
	show("%d notes; links: %s", #heads, table.concat(said, ", "))
	assert((counts.note or 0) > 100, "links between them")
	-- Each note that has the most links to it.
	local best, most = nil, 0
	for i = 1, #heads, math.ceil(#heads / 40) do
		local number = #world.value(heads[i].list_links_here)
		if number > most then best, most = heads[i], number end
	end
	local renamed = world.value(function(told) return notebooks.rename(book, best, "Renamed by a test", told) end)
	show("%q, with %d links to it, was renamed; %d others were changed", best.title, most, renamed.count_others)
	support.eq(#world.value(renamed.notes[1].list_links_here), most, "links here")
	local count_changed = 0
	for key, content in pairs(own.raw()) do if before[key] ~= content then count_changed = count_changed + 1 end end
	support.eq(count_changed, renamed.count_others + 1, "no other is touched")
	world.value(renamed.undo)
	same_raw(support.eq, own.raw(), before, "undone")
	world.close()
	assert(not shows, table.concat(told_of, "\n"))
end

return tests
