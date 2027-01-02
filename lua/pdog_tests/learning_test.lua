-- lua/learning, with cards in notes of a made-up vault. The plugin of Obsidian that has the same cards isn't run here.
local support = ...
local neighbors = require("pdog_tests.neighbors")
local documents = require("documents.document")
local property = require("search.property")
local results = require("results")
local html_serializer, markup_parsers_and_serializers = require("pdog.startup.html_serializer").create_html_serializer(), require("pdog.startup.markup_parsers_and_serializers")

local NOW = 1798286400
local function clock() return require("notes.day_names").clock(function() return NOW end, function() return 3600 end) end

local IMPLS, CHECKS, CHECKS_OF = {}, {}, {}

function IMPLS.in_notes(world)
	local own, beside, obsidian = world.directory(), world.directory(), require("notes.obsidian")
	local canvas = require("boards.canvas").reader({ now_ms = world.tools.now_ms, schedule = world.tools.schedule, random_bytes = world.tools.random_bytes, now_unix_seconds = function() return NOW end })
	local function start()
		local notebook = world.value(function(told) return obsidian.open({ markdown_parser = markup_parsers_and_serializers.create_markdown_parser(html_serializer, world.tools, obsidian.OBSIDIAN_MARKDOWN_SYNTAX), markdown_serializer = markup_parsers_and_serializers.create_markdown_serializer(html_serializer, obsidian.OBSIDIAN_MARKDOWN_SYNTAX), tools = world.tools, clock = clock(), name = "made up", folder = world.folder(own.path), boards = canvas, unfinished = require("notes.note_folder").unfinished(world.tools, world.folder(beside.path), "unfinished") }, told) end)
		local module = require("flashcards.note_flashcards")
		return module.open({ markdown_parser = markup_parsers_and_serializers.create_markdown_parser(html_serializer, world.tools, module.FLASHCARD_MARKDOWN_SYNTAX), markdown_serializer = markup_parsers_and_serializers.create_markdown_serializer(html_serializer, module.FLASHCARD_MARKDOWN_SYNTAX), tools = world.tools, clock = clock(), notebook = notebook, tag = "flashcards", rules = module.RULES }), notebook
	end
	local mine = { again = function() return (start()) end, own = own, tags = {}, now = function() return NOW end }
	mine.deck, mine.notebook = start()
	mine.read = function() return assert(support.files.read_file(own.path .. "/flashcards.md")) end
	mine.grade_elsewhere = function(card)
		local plain = documents.plain_text_from_blocks(card.question)
		own.write("flashcards.md", (mine.read():gsub("(\n" .. plain:gsub("%p", "%%%0") .. "::[^\n]*)\n<!%-%-SR:[^\n]*", "%1"):gsub("\n" .. plain:gsub("%p", "%%%0") .. "::[^\n]*", "%0\n<!--SR:!2027-01-01,6,270-->")))
	end
	return mine
end

local function text(own_text, marks) return { { discriminator = "paragraph", text = own_text, marks = marks or {} } } end
local function plain(blocks) return (documents.plain_text_from_blocks(blocks):gsub("%s+$", "")) end
local function all_cards(world, deck, wanted) return world.value(function(told) return results.list_all_ignoring_data_losses(function(hear) return deck.find_items(wanted or {}, hear) end, told) end) end
local function due(world, deck)
	local all = {}
	for i, one in ipairs(world.value(deck.list_due)) do all[i] = plain(one.question) end
	return table.concat(all, ", ")
end

function CHECKS.learns(world, own, eq)
	local deck = own.deck
	eq(#world.value(deck.list_due), 0, "nothing yet")
	local function add(question, answer, marks) return world.value(function(told) return deck.add_flashcard({ question = text(question, marks), answer = text(answer), properties = own.tags }, told) end) end
	local pear = add("What is a pear? <b> & 1 < 2", "A *fruit*", { { discriminator = "style", start_byte = 5, end_byte = 7, text_style = "strong" } })
	eq(plain(pear.question) .. "/" .. plain(pear.answer), "What is a pear? <b> & 1 < 2/A *fruit*", "as it was written")
	eq(documents.list_text_blocks(pear.question)[1].marks[1].text_style, "strong", "with its looks")
	assert(pear.is_due and not pear.comes_back_at_unix_seconds, "a new one")
	add("Plum", "Another")
	add("Quince", "A third")
	eq(#all_cards(world, own.again()), 3, "all")
	eq(#all_cards(world, deck, property.conditions_from_search_text("another")), 1, "found by the answer")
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
	eq(world.ask(function(told) return pear.grade("good", told) end).discriminator, "failed", "it was graded since")
	local quince = card("Quince")
	own.grade_elsewhere(quince)
	eq(world.ask(function(told) return quince.grade("forgotten", told) end).discriminator, "failed", "somebody else did it")
	assert(not card("Quince").is_due, "and that counts")
	if own.has_change then
		local changed = world.value(function(told) return card("Plum").change(text("Plums?"), text("Many"), told) end)
		eq(plain(changed.question) .. plain(changed.answer), "Plums?Many", "changed")
	else assert(not card("Plum").change, "where it's written") end
	world.value(card("Plum").remove)
	eq(#all_cards(world, own.again()), 2, "removed")
	eq(world.ask(easy.remove).discriminator, "done", "another")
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
	eq(world.ask(function(told) return all[5].grade("good", told) end).discriminator .. world.ask(function(told) return all[6].grade("good", told) end).discriminator, "failedfailed", "kept by other rules, and put aside")
	eq(world.value(all[1].read_note).note.title, "Trees", "where it's written")
	-- Somebody writes elsewhere in the note between.
	own.own.write("Trees.md", "Above.\n\n" .. wanted:gsub("^%-%-%-.-%-%-%-\n", "#flashcards\n"))
	world.value(function(told) return all[2].grade("forgotten", told) end)
	assert(support.files.read_file(own.own.path .. "/Trees.md"):find("another\n<!--SR:!2026-12-26,0,230-->", 1, true), "found again")
	eq(world.ask(function(told) return own.deck.add_flashcard({ question = text("x"), answer = { text("a")[1], text("b")[1] }, properties = {} }, told) end).discriminator, "failed", "an empty line would end it")
end

local tests = neighbors.each(support, IMPLS, CHECKS)
for of, check in pairs(CHECKS_OF) do tests["own_" .. of] = neighbors.each(support, { [of] = IMPLS[of] }, { own = check })["own_" .. of] end
return tests
