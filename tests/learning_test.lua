-- lua/learning: the same checks with a real Anki, which runs without a window (ANKI, ANKI_CONNECT, PYTHON), and with cards in notes of a made-up vault. The plugin of Obsidian that has the same cards isn't run here.
local support = ...
local neighbors = require("neighbors")
local documents = require("documents.document")
local property = require("finding.property")
local results = require("results")

local NOW = 1798286400
local function clock() return require("notes.day_names").clock(function() return NOW end, function() return 3600 end) end

local IMPLS, CHECKS, CHECKS_OF = {}, {}, {}

function IMPLS.anki(world)
	local base, own_home, port = world.directory(), world.directory(), world.port()
	local python = world.need("python3", "PYTHON")
	assert(support.run(20, python, "-I", support.root .. "/tests/anki_profile.py", base.path))
	assert(support.run(20, "mkdir", "-p", base.path .. "/addons21"))
	assert(support.run(20, "cp", "-r", "--no-preserve=mode", world.need("anki-connect", "ANKI_CONNECT"), base.path .. "/addons21/anki_connect"))
	base.write("addons21/anki_connect/meta.json", ('{"config":{"apiKey":"made-up","apiLogPath":null,"webBindAddress":"127.0.0.1","webBindPort":%d,"webCorsOriginList":[],"ignoreOriginList":[]}}'):format(port))
	-- Nobody listens there, so that it can't ask for anything in the net.
	local nowhere = "http://127.0.0.1:9"
	local server = world.serve(world.need("anki", "ANKI"), { "-b", base.path, "-p", "User 1" }, { "HOME=" .. own_home.path, "XDG_RUNTIME_DIR=" .. own_home.path, "TMPDIR=" .. own_home.path, "ANKI_SINGLE_INSTANCE_KEY=" .. own_home.path, "QT_QPA_PLATFORM=offscreen", "LC_ALL=C.UTF-8",
		"http_proxy=" .. nowhere, "https_proxy=" .. nowhere, "HTTP_PROXY=" .. nowhere, "HTTPS_PROXY=" .. nowhere, "QTWEBENGINE_CHROMIUM_FLAGS=--disable-gpu" }, port)
	local json, module = require("web.json"), require("learning.anki")
	local read = assert(require("net.openapi").read(assert(json.read(support.read(support.root .. "/data/net/anki_connect.json"), 100))))
	local connection = require("net.routes").connect(world.tools, world.to(port), read.about, read.routes, { base = "", headers = {} })
	local function start() return module.open({ tools = world.tools, connection = connection, secret = "made-up", name = "Trees: \"old\" ones", note_type = "Basic" }) end
	local own = { deck = start(), again = start, server = server, connection = connection, module = module, tags = { property.tag("fruit") }, now = world.tools.unix_time, has_change = true }
	function own.ask(action, params)
		local answer
		require("services.anki_connect").ask(connection, { body = { action = action, version = 6, key = "made-up", params = params } }, function(value, outcome) answer = { value = value, outcome = outcome } end)
		world.run(function() return answer end, function() return action end)
		assert(answer.outcome.is == "answer" and not answer.value.error, answer.value and answer.value.error or answer.outcome.why)
		return answer.value.result
	end
	own.grade_elsewhere = function(card)
		local id = own.ask("findCards", { query = "Front:*" .. documents.plain(card.question):match("%w+") .. "*" }).items[1]
		own.ask("answerCards", { answers = { is = "list", items = { { is = "object", fields = { cardId = id, ease = 4 } } } } })
	end
	return own
end

function IMPLS.in_notes(world)
	local own, beside = world.directory(), world.directory()
	local canvas = require("boards.canvas").reader({ now_ms = world.tools.now_ms, wake = world.tools.wake, random = world.tools.random, unix_time = function() return NOW end })
	local function start()
		local notebook = world.value(function(told) return require("notes.obsidian").open({ tools = world.tools, clock = clock(), name = "made up", folder = world.folder(own.path), boards = canvas, unfinished = require("notes.in_folder").unfinished(world.tools, world.folder(beside.path), "unfinished") }, told) end)
		local module = require("learning.in_notes")
		return module.open({ tools = world.tools, clock = clock(), notebook = notebook, tag = "flashcards", rules = module.RULES }), notebook
	end
	local mine = { again = function() return (start()) end, own = own, tags = {}, now = function() return NOW end }
	mine.deck, mine.notebook = start()
	mine.read = function() return assert(support.files.read_file(own.path .. "/flashcards.md")) end
	mine.grade_elsewhere = function(card)
		local plain = documents.plain(card.question)
		own.write("flashcards.md", (mine.read():gsub("(\n" .. plain:gsub("%p", "%%%0") .. "::[^\n]*)\n<!%-%-SR:[^\n]*", "%1"):gsub("\n" .. plain:gsub("%p", "%%%0") .. "::[^\n]*", "%0\n<!--SR:!2027-01-01,6,270-->")))
	end
	return mine
end

local function text(own_text, marks) return { { is = "paragraph", text = own_text, marks = marks or {} } } end
local function plain(blocks) return (documents.plain(blocks):gsub("%s+$", "")) end
local function all_cards(world, deck, wanted) return world.value(function(told) return results.list_all(function(hear) return deck.find(wanted or property.anything, hear) end, told) end) end
local function due(world, deck)
	local all = {}
	for i, one in ipairs(world.value(deck.list_due)) do all[i] = plain(one.question) end
	return table.concat(all, ", ")
end

function CHECKS.learns(world, own, eq)
	local deck = own.deck
	eq(#world.value(deck.list_due), 0, "nothing yet")
	local function add(question, answer, marks) return world.value(function(told) return deck.add_card({ question = text(question, marks), answer = text(answer), properties = own.tags }, told) end) end
	local pear = add("What is a pear? <b> & 1 < 2", "A *fruit*", { { is = "look", from_byte = 5, to_byte = 7, look = "strong" } })
	eq(plain(pear.question) .. "/" .. plain(pear.answer), "What is a pear? <b> & 1 < 2/A *fruit*", "as it was written")
	eq(documents.texts(pear.question)[1].marks[1].look, "strong", "with its looks")
	assert(pear.is_due and not pear.comes_back_at_unix_seconds, "a new one")
	add("Plum", "Another")
	add("Quince", "A third")
	eq(#all_cards(world, own.again()), 3, "all")
	eq(#all_cards(world, deck, { words = "another", conditions = {} }), 1, "found by the answer")
	eq(#world.value(deck.list_due), 3, "all are due")
	-- Better known, later asked.
	local function card(name) for _, one in ipairs(all_cards(world, deck)) do if plain(one.question):find(name, 1, true) then return one end end error("no " .. name) end
	local easy = world.value(function(told) return card("pear").grade("easy", told) end)
	assert(easy.is_same_as(pear) and not easy.is_due, "it isn't due any more")
	assert(easy.comes_back_at_unix_seconds > own.now() + 86400, "not before tomorrow")
	eq(due(world, own.again()):find("pear") ~= nil, false, "others are asked first")
	local forgotten = world.value(function(told) return card("Plum").grade("forgotten", told) end)
	assert(forgotten.comes_back_at_unix_seconds <= own.now() + 86400, "soon again")
	-- Twice doesn't count twice.
	eq(world.ask(function(told) return pear.grade("good", told) end).is, "failed", "it was graded since")
	local quince = card("Quince")
	own.grade_elsewhere(quince)
	eq(world.ask(function(told) return quince.grade("forgotten", told) end).is, "failed", "somebody else did it")
	assert(not card("Quince").is_due, "and that counts")
	if own.has_change then
		local changed = world.value(function(told) return card("Plum").change(text("Plums?"), text("Many"), told) end)
		eq(plain(changed.question) .. plain(changed.answer), "Plums?Many", "changed")
	else assert(not card("Plum").change, "where it's written") end
	world.value(card("Plum").remove)
	eq(#all_cards(world, own.again()), 2, "removed")
	eq(world.ask(easy.remove).is, "done", "another")
end

function CHECKS_OF.anki(world, own, eq)
	eq(world.ask(function(told) return own.deck.add_card({ question = text("x"), answer = text("y"), properties = { property.tag("two words") } }, told) end).is, "failed", "a tag with a space")
	-- Both cards of a note that Anki makes two of, and a formula that others have written.
	own.ask("createDeck", { deck = "Trees: \"old\" ones::Below" })
	own.ask("addNote", { note = { is = "object", fields = { deckName = "Trees: \"old\" ones::Below", modelName = "Basic (and reversed card)", fields = { is = "object", fields = { Front = "one<br>two", Back = "<b>zwei</b>" } }, tags = { is = "list", items = { "x" } } } } })
	own.ask("addNote", { note = { is = "object", fields = { deckName = "Trees: \"old\" ones", modelName = "Cloze", fields = { is = "object", fields = { Text = "The {{c1::pear}} is {{c2::green}}", ["Back Extra"] = "" } } } } })
	local all = all_cards(world, own.deck)
	local said = {}
	for i, one in ipairs(all) do said[i] = plain(one.question):gsub("\n", "|") .. "=" .. plain(one.answer):gsub("\n", "|") end
	table.sort(said)
	eq(table.concat(said, "; "), "The [...] is green=The pear is green; The pear is [...]=The pear is green; one|two=zwei; zwei=one|two", "cards")
	for _, one in ipairs(all) do
		if plain(one.question) == "zwei" then
			eq(property.texts(one.properties, "tag")[1], "x", "its tag")
			world.value(function(told) return one.change(text("two"), text("deux"), told) end)
		end
	end
	eq(#all_cards(world, own.deck, { words = "deux", conditions = {} }), 2, "both sides of it")
	assert(world.ask(function(told) return own.deck.add_card({ question = text("a"), answer = text("b"), properties = {} }, told) end).is == "done")
	local twice = world.ask(function(told) return own.deck.add_card({ question = text("a"), answer = text("c"), properties = {} }, told) end)
	assert(twice.is == "failed" and twice.why:find("duplicate", 1, true), "Anki has it already")
	local wrong = own.module.open({ tools = world.tools, connection = own.connection, secret = "another", name = "Default", note_type = "Basic" })
	eq(world.ask(wrong.list_due).is, "failed", "a wrong key")
	own.server.stop()
	eq(world.ask(own.deck.list_due).is, "not now", "Anki isn't running")
end

function CHECKS_OF.in_notes(world, own, eq)
	local content = "---\ntags: [flashcards/trees]\nx: a::b\n---\n# Pears\n\nPear::Birne ^id\n<!--SR:!2026-12-20,4,270-->\nNo card here `a::b`\n\nOne\nway\n?\nor\nanother\n\nThis ==is== a ==text== of two\n<!--SR:!2026-12-30,3,250!2000-01-01,1,250-->\n\n<!-- a::b -->\n```\nc::d\n```\n\nA:::B\n<!--SR:!fsrs,2026-12-20T00:00:00Z,1,2,3,2,1,0,0,x!2026-12-01,2,250,suspended-->\n"
	own.own.write("Trees.md", content)
	own.own.write("Other.md", "a::b\n")
	local said = {}
	for i, one in ipairs(all_cards(world, own.deck)) do
		said[i] = plain(one.question):gsub("\n", "|") .. "=" .. plain(one.answer):gsub("\n", "|") .. (one.is_due and "!" or "")
	end
	eq(table.concat(said, "\n"), "Pear=Birne ^id!\nOne way=or another!\nThis [...] a text of two=This is a text of two\nThis is a [...] of two=This is a text of two!\nA=B\nB=A", "cards")
	eq(due(world, own.deck), "Pear, One way, This is a [...] of two", "the late one first")
	-- As the plugin's osrSchedule has it: 7 days instead of 4: (4 + 6 / 2) * 2.7 = 18.9; new: 1 * 2.5; (3 + 0) * 2.3 for one that was hard.
	local all = all_cards(world, own.deck)
	world.value(function(told) return all[1].grade("good", told) end)
	all = all_cards(world, own.deck)
	world.value(function(told) return all[2].grade("good", told) end)
	all = all_cards(world, own.deck)
	world.value(function(told) return all[4].grade("easy", told) end)
	all = all_cards(world, own.deck)
	world.value(function(told) return all[3].grade("hard", told) end)
	local wanted = content:gsub("!2026%-12%-20,4,270", "!2027-01-14,19,270"):gsub("another\n", "another\n<!--SR:!2026-12-29,3,250-->\n"):gsub("!2026%-12%-30,3,250!2000%-01%-01,1,250", "!2026-12-28,2,230!2026-12-30,4,270")
	eq(assert(support.files.read_file(own.own.path .. "/Trees.md")), wanted, "only that")
	all = all_cards(world, own.deck)
	eq(world.ask(function(told) return all[5].grade("good", told) end).is .. world.ask(function(told) return all[6].grade("good", told) end).is, "failedfailed", "kept by other rules, and put aside")
	eq(world.value(all[1].read_note).note.title, "Trees", "where it's written")
	-- Somebody writes elsewhere in the note between.
	own.own.write("Trees.md", "Above.\n\n" .. wanted:gsub("^%-%-%-.-%-%-%-\n", "#flashcards\n"))
	world.value(function(told) return all[2].grade("forgotten", told) end)
	assert(support.files.read_file(own.own.path .. "/Trees.md"):find("another\n<!--SR:!2026-12-26,0,230-->", 1, true), "found again")
	eq(world.ask(function(told) return own.deck.add_card({ question = text("x"), answer = { text("a")[1], text("b")[1] }, properties = {} }, told) end).is, "failed", "an empty line would end it")
end

local tests = neighbors.each(support, IMPLS, CHECKS)
for of, check in pairs(CHECKS_OF) do tests["own_" .. of] = neighbors.each(support, { [of] = IMPLS[of] }, { own = check })["own_" .. of] end
return tests
