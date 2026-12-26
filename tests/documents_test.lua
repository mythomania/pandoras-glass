-- Documents (lua/documents/document.lua): the same tests for each Reader whose Documents can be changed, with the same text in each format, and those that every Reader and Writer has to pass.
local documents = require("documents.document")
local neighbors = require("neighbors")
local support = ...

local samples = require("document_samples")(support)
local FORMATS, CHECKS, changed_files = samples.FORMATS, {}, samples.changed_files

local function format_of(reader, name) return assert(documents.format(reader.formats, name)) end
local function read(world, own, content)
	return world.value(function(told) return own.reader.read({ content = content or own.content, format = format_of(own.reader, own.format) }, told) end).value
end
local function change(world, document, ...)
	local changes = { ... }
	return world.value(function(told) return document.change(changes, told) end)
end
local function only(document, wanted)
	local found = documents.find(document.blocks, wanted, false)
	assert(#found == 1, ("%q is there %d times"):format(wanted, #found))
	return found[1]
end
local function new_text(passage, text) return { is = "new text", block = passage.block, from_byte = passage.from_byte, to_byte = passage.to_byte, text = text } end
local function marks(block, is)
	local all = {}
	for _, mark in ipairs(block.marks) do if mark.is == is then all[#all + 1] = mark end end
	return all
end
local function texts(document)
	local all = {}
	for i, block in ipairs(documents.texts(document.blocks)) do all[i] = block.text end
	return all
end
-- What is different between two texts: as much of both as isn't the same at the beginning or the end.
local function differing(before, after)
	local from, last = 1, 0
	while from <= #before and before:byte(from) == after:byte(from) do from = from + 1 end
	while last < #before - from + 1 and last < #after - from + 1 and before:byte(#before - last) == after:byte(#after - last) do last = last + 1 end
	return before:sub(from, #before - last), after:sub(from, #after - last)
end
local function differing_source(world, own, before, after)
	if own.is_text then return differing(before, after) end
	local changed = changed_files(world, before, after)
	assert(#changed == 1, "there are " .. #changed .. " changed files")
	return differing(changed[1].before, changed[1].after)
end

function CHECKS.what_it_says(world, own, eq)
	local document = read(world, own)
	eq(document.title, "Made up", "title")
	local first = document.blocks[1]
	eq(first.is .. first.level .. first.text, "heading1First part", "heading")
	local paragraph = only(document, "Some world, a strong word and a link.").block
	eq(#marks(paragraph, "look"), 2, "looks")
	local emphasized, link, citation, note, code = marks(paragraph, "look")[1], marks(paragraph, "link")[1], marks(paragraph, "citation")[1], marks(paragraph, "note")[1], marks(paragraph, "code")[1]
	eq(paragraph.text:sub(emphasized.from_byte + 1, emphasized.to_byte), "wor", "emphasized")
	eq(link.address .. " " .. link.title .. " " .. paragraph.text:sub(link.from_byte + 1, link.to_byte), "https://example.org/a There a link", "link")
	eq(citation.cited[1].key, "doe99", "citation")
	eq(documents.plain(note.blocks), "The note.", "note")
	eq(paragraph.text:sub(code.from_byte + 1, code.to_byte), "code", "code")
	local kinds = {}
	for _, block in ipairs(document.blocks) do
		if block.is ~= "unknown" then kinds[#kinds + 1] = block.is end
	end
	eq(table.concat(kinds, " "), "heading paragraph list table quote code paragraph", "blocks")
	local list, rows = document.blocks[3], document.blocks[4].rows
	eq(#list.items .. tostring(list.is_numbered), "2false", "list")
	eq(documents.plain(rows[2][1].blocks) .. #rows .. tostring(rows[1][1].is_heading) .. tostring(rows[2][1].is_heading), "Pear2truefalse", "table")
end

function CHECKS.one_word_changes_only_that_word(world, own, eq)
	local document = read(world, own)
	for _, case in ipairs({ { "strong", "bold" }, { "First", "Second" }, { "Pear", "Plum" }, { "Quoted", "Said" }, { "two", "2" }, { "return", "local" }, { "Last", "Some" }, { "The note", "A note" }, { "a link", "one" } }) do
		local told = change(world, document, new_text(only(document, case[1]), case[2]))
		eq(#told.losses, 0, case[1] .. ": losses")
		local before, after = differing_source(world, own, document.content, told.value.content)
		assert(#before <= #case[1] + 1 and #after <= #case[2] + (own.format == "Word (docx)" and 27 or 0), ("%s: %q became %q"):format(case[1], before, after))
		local wanted, got = texts(document), texts(told.value)
		eq(#got, #wanted, "how many texts")
		for i, text in ipairs(wanted) do
			local passage = only(document, case[1])
			if documents.texts(document.blocks)[i] == passage.block then text = text:sub(1, passage.from_byte) .. case[2] .. text:sub(passage.to_byte + 1) end
			eq(got[i], text, "text " .. i)
		end
		eq(#marks(only(told.value, ", and code").block, "citation"), 1, "the citation is still there")
	end
	-- What was read stays as it was.
	eq(document.content, own.content, "the old one")
end

function CHECKS.a_word_that_is_split_by_a_look(world, own, eq)
	local document = read(world, own)
	local told = change(world, document, new_text(only(document, "world"), "globe"))
	local block = only(told.value, "Some globe, a strong word").block
	eq(#marks(block, "link") + #marks(block, "note") + #marks(block, "citation"), 3, "the other marks")
	-- It looks like its first letter now, so all of it is emphasized. That is said.
	local look = marks(block, "look")[1]
	eq(look and block.text:sub(look.from_byte + 1, look.to_byte), "globe", "emphasized")
	-- A part that has only one look changes without any loss.
	told = change(world, document, new_text(only(document, "ld, a"), "k, a"))
	eq(#told.losses, 0, "losses")
	look = marks(only(told.value, "work, a").block, "look")[1]
	eq(look.to_byte - look.from_byte, 3, "still only three letters")
end

function CHECKS.signs_of_the_format_are_only_text(world, own, eq)
	local document = read(world, own)
	for _, text in ipairs({ "a*b*c", "<b>&amp; &lt;", "[x](y)", "`q` _r_ __s__ ~~t~~", "\\*", "# no | cell ^[n] $x$", "]]> --> \"'", "\195\164\226\130\172\240\159\152\128", "https://example.org/_a_ @doe99" }) do
		for _, where in ipairs({ "strong", "Last", "Pear", "First" }) do
			local told = world.ask(function(told) return document.change({ new_text(only(document, where), text) }, told) end)
			assert(told.is == "done", where .. ": " .. text .. ": " .. (told.why or told.is))
			eq(#documents.find(told.value.value.blocks, text, false), 1, where .. ": " .. text)
		end
	end
end

function CHECKS.marks_come_and_go(world, own, eq)
	local document = read(world, own)
	for _, mark in ipairs({ { is = "look", look = "strong" }, { is = "look", look = "emphasized" }, { is = "look", look = "struck" }, { is = "look", look = "highlighted" }, { is = "code" }, { is = "link", address = "https://example.org/b?c=d&e=f" } }) do
		local passage = only(document, "words & more")
		mark.from_byte, mark.to_byte = passage.from_byte, passage.to_byte
		local with = change(world, document, { is = "marking", block = passage.block, mark = mark }).value
		local block = only(with, "Last words & more.").block
		eq(#block.marks, 1, mark.is)
		local got = block.marks[1]
		eq(got.is .. (got.look or got.address or "") .. got.from_byte .. "-" .. got.to_byte, mark.is .. (mark.look or mark.address or "") .. "5-17", "what was asked for")
		local without = change(world, with, { is = "unmarking", block = block, mark = got }).value
		eq(#only(without, "Last words & more.").block.marks, 0, mark.is .. " is gone")
	end
	-- Taking the look of a part of a word away leaves the word.
	local block = only(document, "Some world").block
	local plain = change(world, document, { is = "unmarking", block = block, mark = marks(block, "look")[1] }).value
	eq(#marks(only(plain, "Some world").block, "look"), 1, "only the other look is left")
	local passage = only(document, "Quoted")
	local noted = change(world, document, { is = "marking", block = passage.block, mark = { is = "note", from_byte = passage.to_byte, to_byte = passage.to_byte, blocks = { { is = "paragraph", text = "Another note.", marks = {} } } } }).value
	local note = marks(only(noted, "Quoted words.").block, "note")[1]
	eq(note.from_byte .. documents.plain(note.blocks), "6Another note.", "a new note")
	eq(documents.plain(marks(only(noted, "Some world").block, "note")[1].blocks), "The note.", "the old one is as it was")
	local gone = change(world, noted, { is = "unmarking", block = only(noted, "Quoted words.").block, mark = note }).value
	eq(#documents.find(gone.blocks, "Another note", false), 0, "the note is gone with its text")
end

function CHECKS.blocks_come_and_go(world, own, eq)
	local document = read(world, own)
	local count = #documents.texts(document.blocks)
	local quote = document.blocks[5]
	local more = change(world, document, { is = "addition", after = document.blocks[2], blocks = { { is = "heading", level = 2, text = "New part", marks = {} }, { is = "paragraph", text = "New & strong", marks = { { is = "look", look = "strong", from_byte = 6, to_byte = 12 } } } } }).value
	eq(more.blocks[3].is .. more.blocks[3].level .. more.blocks[3].text .. more.blocks[4].text .. more.blocks[4].marks[1].from_byte, "heading2New partNew & strong6", "added")
	eq(#documents.texts(more.blocks), count + 2, "and nothing else")
	local again = change(world, more, { is = "removal", block = more.blocks[3] }, { is = "removal", block = more.blocks[4] }).value
	eq(table.concat(texts(again), "|"), table.concat(texts(document), "|"), "removed again")
	local first = change(world, document, { is = "addition", after = nil, blocks = { { is = "paragraph", text = "Before all.", marks = {} } } }).value
	eq(first.blocks[1].text .. first.blocks[2].text, "Before all.First part", "at the beginning")
	eq(first.title, "Made up", "the title is still there")
	local list = change(world, document, { is = "addition", after = quote, blocks = { { is = "list", is_numbered = false, first_number = 1, items = { { blocks = { { is = "paragraph", text = "x", marks = {} } } }, { blocks = { { is = "paragraph", text = "y", marks = {} } } } } } } }).value
	eq(#only(list, "x").block.text, 1, "a list")
end

function CHECKS.suggestions(world, own, eq)
	local document = read(world, own)
	local suggestion = { by = "Somebody & <Co>", at_unix_seconds = 1700000000, texts = { new_text(only(document, "words & more"), "word") } }
	local told = world.value(function(told) return document.suggest(suggestion, told) end)
	local block = only(told.value, "Last words & more").block
	eq(block.text, "Last words & moreword.", "both are there")
	eq(documents.accepted(block), "Last word.", "as if it were accepted")
	local gone, new = marks(block, "deletion")[1], marks(block, "insertion")[1]
	eq(gone.by, "Somebody & <Co>", "by whom")
	eq(new.at_unix_seconds, 1700000000, "when")
	local accepted = change(world, told.value, { is = "acceptance", block = block, mark = gone }, { is = "acceptance", block = block, mark = new }).value
	eq(texts(accepted)[#texts(accepted)], "Last word.", "accepted")
	eq(#only(accepted, "Last word.").block.marks, 0, "no marks are left")
	local rejected = change(world, told.value, { is = "rejection", block = block, mark = gone }, { is = "rejection", block = block, mark = new }).value
	eq(#only(rejected, "Last words & more.").block.marks, 0, "rejected")
end

function CHECKS.what_cannot_be(world, own, eq)
	local document = read(world, own)
	local other = read(world, own)
	eq(world.ask(function(told) return document.change({ new_text(only(other, "strong"), "x") }, told) end).is, "failed", "of another document")
	local passage = only(document, "strong")
	eq(world.ask(function(told) return document.change({ { is = "new text", block = passage.block, from_byte = 5, to_byte = 9999, text = "x" } }, told) end).is, "failed", "outside of the text")
	eq(world.ask(function(told) return document.change({ new_text(passage, "x"), new_text(passage, "y") }, told) end).is, "failed", "twice the same place")
	-- Several changes at once are all about the document as it was.
	local both = change(world, document, new_text(only(document, "strong"), "very strong"), new_text(only(document, "Some"), "S"), new_text(only(document, "Pear"), "")).value
	eq(#documents.find(both.blocks, "S world, a very strong word", false), 1, "several")
	eq(#documents.find(both.blocks, "Pear", false), 0, "an empty cell")
end

-- Whatever is changed where: either the text is exactly what it should be then, or it says that it can't.
function CHECKS.random_changes(world, own, eq)
	local state, document, done, failed = 7, read(world, own), 0, {}
	local function random(count)
		state = (state * 1103515245 + 12345) % 2 ^ 31
		return math.floor(state / 65536) % count
	end
	local PARTS = { "a", " ", "*", "_", "&", "<", ">", "`", "[", "]", "\\", "|", "#", "-", "1.", "\195\164", "word", "\240\159\152\128", "~", "$", "^", "@", "!", ":", "  " }
	for _ = 1, 150 do
		local all = documents.texts(document.blocks)
		local block = all[random(#all) + 1]
		local starts = {}
		for at in (block.text .. "x"):gmatch("()[^\128-\191]") do starts[#starts + 1] = at - 1 end
		local from = random(#starts) + 1
		local to = math.min(#starts, from + random(6))
		local text = {}
		for i = 1, random(5) do text[i] = PARTS[random(#PARTS) + 1] end
		local new = table.concat(text)
		local wanted = block.text:sub(1, starts[from]) .. new .. block.text:sub(starts[to] + 1)
		local number
		for i, one in ipairs(all) do if one == block then number = i end end
		local result = world.ask(function(told) return document.change({ { is = "new text", block = block, from_byte = starts[from], to_byte = starts[to], text = new } }, told) end)
		if result.is == "done" then
			done = done + 1
			local got = documents.texts(result.value.value.blocks)
			eq(#got, #all, "as many texts")
			for i, one in ipairs(got) do eq(one.text, i == number and wanted or all[i].text, "text " .. i) end
			document = result.value.value
		else failed[#failed + 1] = ("%q: %q instead of %q: %s"):format(block.text:sub(1, 60), new, block.text:sub(starts[from] + 1, starts[to]), result.why or result.is) end
	end
	assert(done >= 120, done .. " of 150 worked:\n" .. table.concat(failed, "\n"))
end

local IMPLS = {}
for name, make in pairs(FORMATS) do IMPLS[name] = make end
-- Two are enough to see that the wrapper changes nothing: one that is a text and one that isn't.
for _, name in ipairs({ "markdown", "docx" }) do
	IMPLS[name .. "_watched"] = function(world)
		local own = FORMATS[name](world)
		own.reader = require("documents.document_watched").Reader(own.reader, world.watcher)
		return own
	end
end
local tests = neighbors.each(support, IMPLS, CHECKS)

local function with_world(test)
	return function()
		local world = neighbors.new(support)
		local ok, why = xpcall(function() test(world, support.eq) end, function(e) return type(e) == "table" and e or support.traceback(e) end)
		world.close()
		if not ok then error(why, 0) end
	end
end

tests.a_log_has_what_was_done_and_not_what_was_written = with_world(function(world, eq)
	local own = IMPLS.markdown_watched(world)
	local document = read(world, own)
	change(world, document, new_text(only(document, "strong"), "very secret"))
	-- What is lost is in the words of whoever wrote it, and so could be why something fails.
	local lost = change(world, document, new_text(only(document, "me world, a stro"), "x"))
	assert(#lost.losses > 0, "something is lost")
	local failed = 0
	for _, new in ipairs({ "very secret\n\n# very secret", "\n- very secret\n\n", "\0very secret" }) do
		if world.ask(function(told) return document.change({ new_text(only(document, "Last"), new) }, told) end).is == "failed" then failed = failed + 1 end
	end
	assert(failed > 0, "something fails")
	local writer = require("documents.document_watched").Writer(require("documents.plain").writer(world.tools), world.watcher)
	local written = world.value(function(told) return writer.write({ format = writer.formats[1], title = nil, blocks = document.blocks }, told) end)
	assert(#written.losses > 3, "a text alone loses a lot")
	local text = world.texts_in_log()
	assert(#world.log > 0, "there is a log")
	for _, content in ipairs({ "very secret", "world", "Made up", "doe99", "example.org", "The note", "strong word", "Last words" }) do assert(not text:find(content, 1, true), content .. " is in the log") end
	assert(text:find("document.Document.change", 1, true), "what was done is in it")
end)

-- What somebody else made of it becomes suggestions in the first. What is different is the same for all, whatever format the other has.
tests.two_versions_become_suggestions = with_world(function(world, eq)
	local comparing = require("documents.comparing")
	local markdown = FORMATS.markdown(world)
	local newer = read(world, markdown, (markdown.content:gsub("a %*%*strong%*%* word", "a very **strong** term"):gsub("Pear", "Plum"):gsub("Quoted words%.", "Quoted words, and more."):gsub("%- two", "- two\n- three"):gsub("<!%-%-.-Last[^\n]*", "")))
	for _, name in ipairs({ "markdown", "html", "epub", "docx" }) do
		local own = FORMATS[name](world)
		local before = read(world, own)
		local counts, whole = { same = 0, changed = 0, added = 0, removed = 0 }, {}
		local differences = comparing.compare(before.blocks, newer.blocks)
		for _, one in ipairs(differences) do
			counts[one.is] = counts[one.is] + 1
			if one.is == "changed" then
				local old, new = "", ""
				for _, part in ipairs(one.parts) do
					if part.is ~= "added" then old = old .. part.text end
					if part.is ~= "removed" then new = new .. part.text end
				end
				eq(old, one.before.text, "the parts are the old text")
				eq(new, one.after.text, "and the new one")
				whole[#whole + 1] = one.after.text
			end
		end
		-- "Pear" and "Plum" have nothing in common.
eq(counts.changed .. " " .. counts.added .. " " .. counts.removed, "2 2 2", name .. ": what is different")
		-- How a citation is said is calculated in some formats, so nobody can suggest what Markdown has there.
		local other = change(world, before, new_text(only(before, "a strong word"), "a very strong term"), new_text(only(before, "Quoted words"), "Quoted words, and more"), new_text(only(before, "link"), "")).value
		differences, whole = comparing.compare(before.blocks, other.blocks), {}
		for _, one in ipairs(differences) do if one.is == "changed" then whole[#whole + 1] = one.after.text end end
		eq(#whole, 2, "of the same format")
		local suggested = world.value(function(told) return before.suggest({ texts = comparing.new_texts(differences), by = "Somebody", at_unix_seconds = 1700000000 }, told) end).value
		local all = {}
		for _, block in ipairs(documents.texts(suggested.blocks)) do all[documents.accepted(block)] = true end
		for _, text in ipairs(whole) do assert(all[text], name .. ": it isn't suggested: " .. text) end
	end
end)

tests.searching_in_many = with_world(function(world, eq)
	local searching = require("documents.searching")
	local results = require("results")
	local own, tools = world.directory(), samples.archive_tools(world)
	local folder = world.folder(own.path)
	local markdown, docx = FORMATS.markdown(world), FORMATS.docx(world)
	local reader = documents.any_reader(world.tools, { markdown.reader, docx.reader, require("documents.plain").reader(world.tools) })
	local function add(to, name, content) world.value(function(told) return to.add_file({ name = name, content = content }, told) end) end
	add(folder, "b.md", markdown.content)
	add(folder, "a.txt", "The WORLD is there, and the world again.\n")
	add(folder, "c.bin", "world")
	add(folder, "d.docx", "this is no archive, world")
	add(folder, "e.txt", "nothing here\n")
	add(folder, "f.txt", ("x"):rep(5000) .. "world")
	local inner = world.value(function(told) return folder.add_folder("deep", told) end)
	add(world.value(function(told) return inner.add_folder("er", told) end), "One.DOCX", docx.content)
	local function find(wanted, ignores_case, most_bytes, from)
		return function(told) return searching.find(world.tools, from or folder, { wanted = wanted, ignores_case = ignores_case, reader = reader, format_of = searching.by_name(reader.formats), most_bytes = most_bytes }, told) end
	end
	local function shown(list)
		local all = {}
		for i, one in ipairs(world.value(function(told) return results.list_all(list, told) end)) do
			local path = table.concat(one.folder_names, "/") .. (#one.folder_names > 0 and "/" or "") .. one.placed.name
			all[i] = path .. ":" .. (one.is == "found" and #one.passages or "?")
		end
		return table.concat(all, " ")
	end
	-- "world" is split by its look in two of them.
	eq(shown(find("world", true, 100000)), "a.txt:2 b.md:1 d.docx:? deep/er/One.DOCX:1 f.txt:1", "ignoring case")
	eq(shown(find("world", false, 100000)), "a.txt:1 b.md:1 d.docx:? deep/er/One.DOCX:1 f.txt:1", "with case")
	eq(shown(find("world", false, 5000)), "a.txt:1 b.md:1 d.docx:? deep/er/One.DOCX:1 f.txt:?", "too large")
	eq(shown(find("isn't anywhere", false, 100000)), "d.docx:?", "nothing")
	eq(world.ask(find("", false, 1)).is, "failed", "nothing to search for")
	-- What was found can be changed and written back where it was.
	local part = world.value(find("world", false, 100000))
	eq(#part.items, 1, "the first comes by itself")
	local found = part.items[1]
	local changed = change(world, found.document, new_text(found.passages[1], "sea")).value
	world.value(function(told) return found.placed.file.replace(changed.content, told) end)
	eq(support.files.read_file(own.path .. "/a.txt"), "The WORLD is there, and the sea again.\n", "in the file")
	eq(shown(part.list_more), shown(part.list_more), "a part can be asked for twice")
	local running
	local stopped = world.ask(function(told)
		running = find("world", false, 100000)(told)
		running.stop()
		return running
	end)
	eq(stopped.is, "stopped", "it can be stopped")
end)

return tests
