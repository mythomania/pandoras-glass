-- Readers, Writers and Converters of documents (lua/documents): the same tests for each impl. PANDOC, TYPST, SOFFICE, PDFTOTEXT, PDFTOPPM and TESSERACT say where the programs are.
local comparing = require("documents.comparing")
local converters = require("documents.converter")
local documents = require("documents.document")
local formats = require("documents.formats")
local neighbors = require("neighbors")
local support = ...
local samples = require("document_samples")(support)

local tests = {}
local function add(impls, checks) for name, test in pairs(neighbors.each(support, impls, checks)) do tests[name] = test end end

local function options(world, name, variable, commands)
	commands = commands or world.commands
	local own = world.directory()
	local place = commands.place(own.path, "write")
	return { tools = world.tools, program = assert(commands.open(world.need(name, variable))), place = place, work = { folder = world.folder(own.path), place = place }, path = own.path }
end
local function pandoc_options(world, has_typst)
	local own = options(world, "pandoc", "PANDOC")
	own.typst = has_typst and world.need("typst", "TYPST") or nil
	return own
end
local function our_reader(world)
	local readers = {}
	readers[1], readers[2] = require("documents.markdown").reader(world.tools), require("documents.html").reader(world.tools)
	readers[3], readers[4] = require("documents.docx").reader(samples.archive_tools(world)), require("documents.epub").reader(samples.archive_tools(world))
	return documents.any_reader(world.tools, readers)
end
local function original(world, name) return { content = samples.FORMATS[name](world).content, format = formats[name] } end
local function read(world, reader, what) return world.value(function(told) return reader.read(what, told) end) end
local function named(losses)
	local all = {}
	for i, one in ipairs(losses) do all[i] = one.what .. (one.content and ": " .. one.content:gsub("%s+", " ") or "") .. " (" .. one.why .. ")" end
	return table.concat(all, "\n")
end
local function marks(document, is)
	local all = {}
	for _, block in ipairs(documents.texts(document.blocks)) do for _, mark in ipairs(block.marks) do if mark.is == is then all[#all + 1] = mark end end end
	return all
end

-- Two readers of the same bytes say the same: each is a test of the other.
local BOTH = {}
for _, name in ipairs({ "markdown", "html", "docx", "epub" }) do BOTH[name] = function(world) return original(world, name) end end
add(BOTH, { pandoc_and_we_read_the_same = function(world, what, eq)
	local ours, theirs = read(world, our_reader(world), what).value, read(world, require("documents.pandoc").reader(pandoc_options(world)), what).value
	-- In Word pandoc takes the paragraph that looks like a title for it.
	if what.format.name ~= "Word (docx)" then eq(theirs.title, ours.title, "title") end
	local is_said_so = named(comparing.lost(ours.blocks, theirs.blocks))
	-- pandoc says less of these: it knows no citations in HTML, takes no title of a link in Word, and counts what looks like code there as nothing.
	is_said_so = is_said_so:gsub("[^\n]*doe99[^\n]*\n?", ""):gsub("[^\n]*: There [^\n]*\n?", ""):gsub("[^\n]*code[^\n]*\n?", ""):gsub("[^\n]*note[^\n]*\n?", what.format.name == "HTML" and "" or "%0"):gsub("[^\n]*note[^\n]*\n?", what.format.name == "EPUB" and "" or "%0")
	eq(is_said_so, "", "what pandoc doesn't see")
end })

local WRITERS = {
	markdown = function(world) return { writer = require("documents.markdown").writer(world.tools), format = formats.markdown } end,
	html = function(world) return { writer = require("documents.html").writer(world.tools), format = formats.html, loses = "p. 3" } end,
}
for _, name in ipairs({ "markdown", "html", "docx", "epub" }) do
	WRITERS["pandoc_as_" .. name] = function(world) return { writer = require("documents.pandoc").writer(pandoc_options(world)), format = formats[name] } end
end
add(WRITERS, { a_new_document_says_the_same = function(world, own, eq)
	local before = read(world, our_reader(world), original(world, "markdown")).value
	local written = world.value(function(told) return own.writer.write({ format = own.format, title = "Made up", blocks = before.blocks }, told) end)
	local after = read(world, our_reader(world), { content = written.value, format = own.format }).value
	local lost = {}
	for line in (named(comparing.lost(before.blocks, after.blocks)) .. "\n"):gmatch("([^\n]+)\n") do lost[#lost + 1] = line end
	for _, line in ipairs(lost) do assert(named(written.losses):find(line:match("^(.*) %("), 1, true), "lost, and not said: " .. line .. "\nsaid: " .. named(written.losses)) end
	eq(after.title, "Made up", "title")
end })

local function with_reader(own, world)
	own.reader = our_reader(world)
	return own
end
local CONVERTERS = {
	pandoc = function(world) return { converter = require("documents.pandoc").converter(with_reader(pandoc_options(world, true), world)), checks = "Word (docx)" } end,
	libreoffice = function(world)
		local own = options(world, "soffice", "SOFFICE", world.shut_in_commands())
		own.reader = our_reader(world)
		return { converter = require("documents.libreoffice").texts(own), checks = "Word (docx)" }
	end,
	reader_and_writer = function(world) return { converter = converters.from_reader_and_writer(world.tools, our_reader(world), require("documents.pandoc").writer(pandoc_options(world))), checks = "Word (docx)" } end,
}
local function order(what, target, more)
	local own = { original = what, target = target, has_contents = false, has_numbered_headings = false }
	for key, value in pairs(more or {}) do own[key] = value end
	return own
end
local CHECKS = {}
function CHECKS.each_target_can_be_made(world, own, eq)
	local what = original(world, "docx")
	for _, target in ipairs(own.converter.targets) do
		local result = world.ask(function(told) return own.converter.convert(order(what, target), told) end)
		assert(result.is == "done", target.format.name .. ": " .. (result.why or result.is))
		local made = result.value.value
		assert(#made.content > 100, target.format.name .. " has nothing in it")
		eq(made.format.name, target.format.name, "format")
		if target.format.name == "PDF" then
			eq(made.content:sub(1, 5), "%PDF-", "a PDF")
			eq(made.is_checked, false, "nobody has read it again")
			eq(require("printers.printer").problem_of_pdf({ title = "Made up", content = made.content }, { most_copies = 1, sides = {}, papers = {}, trays = {}, can_choose_pages = false }), nil, "it can be printed")
		end
	end
end
function CHECKS.the_text_is_there_and_losses_are_told(world, own, eq)
	local target = assert(converters.target(own.converter, formats.docx))
	local told = world.value(function(told) return own.converter.convert(order(original(world, "html"), target), told) end)
	eq(told.value.is_checked, true, "it was read again")
	local after = read(world, our_reader(world), { content = told.value.content, format = formats.docx }).value
	for _, text in ipairs({ "Some world, a strong word and a link", "Pear", "The note", "Last words & more" }) do eq(#documents.find(after.blocks, text, false) >= 1, true, text) end
	-- Word has no place for this citation in what these write, and none of them says so by itself.
	eq(#marks(after, "citation"), 0, "no citation is left")
	assert(named(told.losses):find("doe99", 1, true), "it isn't told that the citation is lost: " .. named(told.losses))
end
function CHECKS.what_cannot_be(world, own, eq)
	local target = assert(converters.target(own.converter, formats.docx))
	eq(world.ask(function(told) return own.converter.convert(order({ content = "x", format = formats.pdf }, target), told) end).is, "failed", "a source that it doesn't know")
	eq(world.ask(function(told) return own.converter.convert(order({ content = "not an archive", format = formats.docx }, target), told) end).is, "failed", "one that isn't what it says")
	eq(world.ask(function(told) return own.converter.convert(order(original(world, "html"), target, { look = { content = "x", format = formats.xlsx } }), told) end).is, "failed", "a look from something else")
	if not target.has_contents then eq(world.ask(function(told) return own.converter.convert(order(original(world, "html"), target, { has_contents = true }), told) end).is, "failed", "contents") end
end
add(CONVERTERS, CHECKS)

local function with_world(test)
	return function()
		local world = neighbors.new(support)
		local ok, why = xpcall(function() test(world, support.eq) end, function(e) return type(e) == "table" and e or support.traceback(e) end)
		world.close()
		if not ok then error(why, 0) end
	end
end

tests.pandoc_fulfills_wishes = with_world(function(world, eq)
	local own = pandoc_options(world, true)
	local converter = require("documents.pandoc").converter(own)
	local function convert(what, format, more) return world.value(function(told) return converter.convert(order(what, assert(converters.target(converter, format)), more), told) end) end
	local markdown = original(world, "markdown")
	local BIB = "@book{doe99, author = {Jane Doe}, title = {A Book}, year = {1999}, publisher = {Press}}"
	local cited = convert(markdown, formats.html, { citing = { entries = BIB } })
	assert(cited.value.content:find("Doe 1999", 1, true) and cited.value.content:find("<em>A Book</em>", 1, true), "written out")
	assert(not named(cited.losses):find("doe99", 1, true), named(cited.losses))
	assert(named(convert(markdown, formats.html, { citing = { entries = "" } }).losses):find("doe99", 1, true), "an entry that isn't there is told")
	local numbered = convert(markdown, formats.html, { has_contents = true, has_numbered_headings = true, title = "Another", look = { content = "p { color: #123456 }", format = formats.css } }).value.content
	for _, wanted in ipairs({ 'id="TOC"', 'class="header-section-number">1<', "<title>Another</title>", "#123456" }) do assert(numbered:find(wanted, 1, true), wanted) end
	local filled = convert(markdown, formats.html, { look = { content = "[$title$] $body$", format = require("documents.pandoc").TEMPLATE } }).value.content
	eq(filled:sub(1, 9), "[Made up]", "a template")
	local folder = world.directory()
	world.value(function(told) return world.folder(folder.path).add_file({ name = "a b.png", content = (assert(support.files.read_file("tests/picture/alpha.png"))) }, told) end)
	local pictured = { content = "A ![dot](a%20b.png) ![gone](../x.png) ![far](https://example.org/x.png)", format = formats.markdown }
	for _, name in ipairs({ "docx", "pdf", "html" }) do
		local told = convert(pictured, formats[name], { pictures = world.folder(folder.path) })
		local said = named(told.losses)
		assert(said:find("picture: ../x.png", 1, true) and said:find("picture: https:", 1, true) and not said:find("a%20b", 1, true), name .. ": " .. said)
	end
	local in_word = convert(pictured, formats.docx, { pictures = world.folder(folder.path) }).value.content
	local in_pdf = convert({ content = in_word, format = formats.docx }, formats.pdf).value.content
	assert(in_pdf:find("/Subtype%s*/Image"), "the picture of a Word file is in the PDF")
	assert(named(convert(pictured, formats.docx).losses):find("a%20b.png", 1, true), "a picture that nobody handed over")
	assert(convert(pictured, formats.html, { pictures = world.folder(folder.path) }).value.content:find("data:image/png;base64,", 1, true), "it is in the page")
	-- The styles of the other document, and not its text.
	local styled = convert(markdown, formats.docx, { look = original(world, "docx") }).value.content
	eq(#documents.find(read(world, our_reader(world), { content = styled, format = formats.docx }).value.blocks, "Some world", false), 1, "only one text")
	eq(#support.files.list(own.path), 0, "nothing is left")
	-- One that could get at everything isn't started.
	local loose = options(world, "soffice", "SOFFICE")
	local refused = world.ask(function(told) return require("documents.libreoffice").texts(loose).convert(order({ content = document.content, format = formats.docx }, assert(converters.target(office, formats.docx))), told) end)
	eq(refused.is .. refused.why, "failedLibreOffice has to be shut in", "not shut in")
	-- What the document names isn't read.
	world.value(function(told) return own.work.folder.add_file({ name = "secret.txt", content = "secret" }, told) end)
	local included = convert({ content = "\\documentclass{article}\\begin{document}a \\input{" .. own.path .. "/secret.txt} b\\end{document}", format = formats.latex }, formats.html).value.content
	assert(not included:find("secret</", 1, true) and not included:find(">secret", 1, true), included)
end)

tests.others_read_what_we_changed_in_word_files = with_world(function(world, eq)
	local reader, pandoc = our_reader(world), require("documents.pandoc").reader(pandoc_options(world))
	local document = read(world, reader, original(world, "docx")).value
	local function only(where, wanted) return assert(documents.find(where.blocks, wanted, false)[1], wanted) end
	local function new_text(where, wanted, text)
		local passage = only(where, wanted)
		return { is = "new text", block = passage.block, from_byte = passage.from_byte, to_byte = passage.to_byte, text = text }
	end
	local place = only(document, "Quoted")
	document = world.value(function(told) return document.change({ new_text(document, "strong", "very strong"), { is = "marking", block = place.block, mark = { is = "note", from_byte = 6, to_byte = 6, blocks = { { is = "paragraph", text = "Another note.", marks = {} } } } },
		{ is = "marking", block = only(document, "Last").block, mark = { is = "comment", from_byte = 0, to_byte = 4, by = "Ann", text = "Why?" } } }, told) end).value
	document = world.value(function(told) return document.suggest({ by = "Ann", at_unix_seconds = 1700000000, texts = { new_text(document, "words", "lines") } }, told) end).value
	local theirs = read(world, pandoc, { content = document.content, format = formats.docx }).value
	eq(#documents.find(theirs.blocks, "a very strong word", false), 1, "a changed text")
	eq(#documents.find(theirs.blocks, "Another note.", false), 1, "a new note")
	eq(marks(theirs, "comment")[1].text .. marks(theirs, "comment")[1].by, "Why?Ann", "a comment")
	local gone, new = marks(theirs, "deletion")[1], marks(theirs, "insertion")[1]
	eq(gone.by .. new.by .. new.at_unix_seconds, "AnnAnn1700000000", "a suggestion")
	-- LibreOffice reads it too, and writes it as its own.
	local own = options(world, "soffice", "SOFFICE", world.shut_in_commands())
	local office = require("documents.libreoffice").texts(own)
	local made = world.value(function(told) return office.convert(order({ content = document.content, format = formats.docx }, assert(converters.target(office, formats.docx))), told) end)
	eq(made.value.is_checked, false, "without a reader nobody knows")
	local again = read(world, reader, { content = made.value.content, format = formats.docx }).value
	eq(marks(again, "comment")[1].text .. marks(again, "insertion")[1].by .. #marks(again, "note"), "Why?Ann2", "all of it in what LibreOffice wrote")
	-- And what LibreOffice wrote can be changed in place.
	local later = world.value(function(told) return again.change({ new_text(again, "very strong", "weak") }, told) end)
	eq(#documents.find(later.value.blocks, "a weak word", false), 1, "changed again")
	eq(#support.files.list(own.path), 0, "nothing is left")
end)

tests.what_is_in_a_pdf_and_in_a_picture = with_world(function(world, eq)
	local own = pandoc_options(world, true)
	local converter = require("documents.pandoc").converter(own)
	local pdf = world.value(function(told) return converter.convert(order(original(world, "markdown"), assert(converters.target(converter, formats.pdf))), told) end).value.content
	local reader = require("documents.pdf").reader(options(world, "pdftotext", "PDFTOTEXT"))
	local told = read(world, reader, { content = pdf, format = formats.pdf })
	eq(#documents.find(told.value.blocks, "world, a strong word", false), 1, "the text of a PDF")
	eq(told.value.change, nil, "it can't be changed in place")
	assert(#told.losses > 0, "a loss is told")
	eq(world.ask(function(heard) return reader.read({ content = "no PDF", format = formats.pdf }, heard) end).is, "failed", "no PDF")
	local words = require("commands.words")
	local pages = options(world, "pdftoppm", "PDFTOPPM")
	local bytes, ended = {}, nil
	local run = assert(pages.program:run(words.call("pdftoppm", {}, { words.raw("-r"), words.raw("200"), words.raw("-png"), words.raw("-singlefile"), words.raw("-") }), { directory = pages.place, input = true }, { output = function(piece) bytes[#bytes + 1] = piece end, ended = function(ending) ended = ending end }))
	run:write(pdf)
	run:finish_input()
	world.run(function() return ended end)
	local pictures = options(world, "tesseract", "TESSERACT")
	pictures.languages = { "eng" }
	local seen = read(world, require("documents.tesseract").reader(pictures), { content = table.concat(bytes), format = formats.png }).value
	eq(#documents.find(seen.blocks, "strong word and a link", false), 1, "the text of a picture: " .. documents.plain(seen.blocks))
	eq(seen.change, nil, "it can't be changed in place")
end)

return tests
