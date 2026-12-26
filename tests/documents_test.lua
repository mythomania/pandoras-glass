-- Documents (lua/documents/document.lua): the same tests for each Reader whose Documents can be changed, with the same text in each format, and those that every Reader and Writer has to pass.
local documents = require("documents.document")
local neighbors = require("neighbors")
local support = ...

local FORMATS, CHECKS = {}, {}

-- Archives are made with our own ZIP, from an empty one.
local NO_ARCHIVE = "PK\5\6" .. ("\0"):rep(18)
local function archive_tools(world)
	return { now_ms = world.tools.now_ms, wake = world.tools.wake, unix_time = world.tools.unix_time, memory = support.memory }
end
local function archived(world, files)
	local archives, tools = require("documents.archive"), archive_tools(world)
	local empty = world.value(function(told) return archives.open(tools, NO_ARCHIVE, told) end)
	return world.value(function(told) return empty.write(files, told) end)
end
-- The files in it that aren't the same in both.
local function changed_files(world, before, after)
	local archives, tools, changed = require("documents.archive"), archive_tools(world), {}
	local a = world.value(function(told) return archives.open(tools, before, told) end)
	local b = world.value(function(told) return archives.open(tools, after, told) end)
	for path in pairs(b.files) do
		local new = world.value(function(told) return b.read(path, told) end)
		local old = a.files[path] and world.value(function(told) return a.read(path, told) end) or ""
		if new ~= old then changed[#changed + 1] = { path = path, before = old, after = new } end
	end
	for path in pairs(a.files) do assert(b.files[path], path .. " is gone") end
	return changed
end

FORMATS.markdown = function(world)
	return { reader = require("documents.markdown").reader(world.tools), format = "Markdown", is_text = true, has_suggestions = true, content = [[
---
title: Made up
---

# First part

Some *wor*ld, a **strong** word and [a link](https://example.org/a "There").[^1]
As somebody wrote [see @doe99, p. 3], and `code` too.

- one
- two

| Name | Count |
|------|-------|
| Pear | 3     |

> Quoted words.

```lua
return 1
```

[^1]: The note.

<!-- kept as it is -->
Last words & more.
]] }
end

local HTML_BODY = [[
<h1 id="first">First part</h1>
<p>Some <em>wor</em>ld, a <strong>strong</strong> word and <a href="https://example.org/a" title="There">a link</a>.<a href="#n1" role="doc-noteref"><sup>1</sup></a>
As somebody wrote <span class="citation" data-cites="doe99">(Doe 1999, p. 3)</span>, and <code>code</code> too.</p>
<ul>
  <li>one</li>
  <li>two</li>
</ul>
<table><tr><th>Name</th><th>Count</th></tr>
<tr><td>Pear</td><td>3</td></tr></table>
<blockquote><p>Quoted words.</p></blockquote>
<pre><code class="language-lua">return 1
</code></pre>
<aside id="n1" role="doc-footnote"><p>The note.</p></aside>
<!-- kept   as it is -->
<p   class='odd'>Last words &amp; more.</p>
]]
FORMATS.html = function(world)
	return { reader = require("documents.html").reader(world.tools), format = "HTML", is_text = true, has_suggestions = true, content = '<!DOCTYPE html>\n<html><head><title>Made up</title><script>if (a < b) {}</script></head><body>\n' .. HTML_BODY .. "</body></html>\n" }
end

FORMATS.epub = function(world)
	local cut = HTML_BODY:find("<blockquote>", 1, true)
	local function chapter(text) return '<?xml version="1.0" encoding="UTF-8"?>\n<html xmlns="http://www.w3.org/1999/xhtml"><head><title>c</title></head><body>\n' .. text .. "</body></html>\n" end
	local first, second = HTML_BODY:sub(1, cut - 1), HTML_BODY:sub(cut)
	local note = second:match("<aside.-</aside>\n")
	second = second:gsub("<aside.-</aside>\n", "")
	return { reader = require("documents.epub").reader(archive_tools(world)), format = "EPUB", has_suggestions = true, note_is_early = true, content = archived(world, { mimetype = "application/epub+zip",
		["META-INF/container.xml"] = '<?xml version="1.0"?><container version="1.0" xmlns="urn:oasis:names:tc:opendocument:xmlns:container"><rootfiles><rootfile full-path="OPS/package.opf" media-type="application/oebps-package+xml"/></rootfiles></container>',
		["OPS/package.opf"] = '<?xml version="1.0"?><package xmlns="http://www.idpf.org/2007/opf" version="3.0" unique-identifier="id"><metadata xmlns:dc="http://purl.org/dc/elements/1.1/"><dc:identifier id="id">x</dc:identifier><dc:title>Made up</dc:title><dc:language>en</dc:language></metadata>' ..
			'<manifest><item id="nav" href="nav.xhtml" media-type="application/xhtml+xml" properties="nav"/><item id="a" href="text/one.xhtml" media-type="application/xhtml+xml"/><item id="b" href="text/two%20.xhtml" media-type="application/xhtml+xml"/></manifest><spine><itemref idref="a"/><itemref idref="b"/></spine></package>',
		["OPS/nav.xhtml"] = chapter('<nav><ol><li><a href="text/one.xhtml">First part</a></li></ol></nav>'), ["OPS/text/one.xhtml"] = chapter(first .. note), ["OPS/text/two .xhtml"] = chapter(second) }) }
end

local W = 'xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main" xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships"'
FORMATS.docx = function(world)
	local function r(text, properties) return "<w:r>" .. (properties and "<w:rPr>" .. properties .. "</w:rPr>" or "") .. '<w:t xml:space="preserve">' .. text .. "</w:t></w:r>" end
	local function p(inner, properties) return "<w:p>" .. (properties and "<w:pPr>" .. properties .. "</w:pPr>" or "") .. inner .. "</w:p>" end
	local function cell(text) return "<w:tc><w:tcPr/>" .. p(r(text)) .. "</w:tc>" end
	local item = '<w:numPr><w:ilvl w:val="0"/><w:numId w:val="1"/></w:numPr>'
	-- As Word does it, a word is in several runs for no visible reason.
	local body = p(r("First ") .. r("part"), '<w:pStyle w:val="Heading1"/>') ..
		p(r("So") .. r("me ") .. r("wor", "<w:i/>") .. r("ld, a ") .. r("strong", "<w:b/>") .. r(" word and ") .. '<w:hyperlink r:id="rId9" w:tooltip="There">' .. r("a link") .. "</w:hyperlink>" .. r(".") ..
			'<w:r><w:rPr><w:vertAlign w:val="superscript"/></w:rPr><w:footnoteReference w:id="2"/></w:r>' .. r(" As somebody wrote ") ..
			'<w:r><w:fldChar w:fldCharType="begin"/></w:r><w:r><w:instrText xml:space="preserve"> CITATION doe99 \\p 3 \\l 1033 </w:instrText></w:r><w:r><w:fldChar w:fldCharType="separate"/></w:r>' .. r("(Doe 1999, p. 3)") .. '<w:r><w:fldChar w:fldCharType="end"/></w:r>' ..
			r(", and ") .. r("code", '<w:rFonts w:ascii="Courier New" w:hAnsi="Courier New"/>') .. r(" too.")) ..
		p(r("one"), item) .. p(r("two"), item) ..
		'<w:tbl><w:tblPr/><w:tblGrid><w:gridCol/><w:gridCol/></w:tblGrid><w:tr><w:trPr><w:tblHeader/></w:trPr>' .. cell("Name") .. cell("Count") .. "</w:tr><w:tr>" .. cell("Pear") .. cell("3") .. "</w:tr></w:tbl>" ..
		p(r("Quoted words."), '<w:pStyle w:val="Quote"/>') .. p(r("return 1"), '<w:pStyle w:val="SourceCode"/>') .. "<!-- kept as it is -->" .. '<w:p w:rsidR="00AB12CD"><w:r><w:t>Last words &amp; more.</w:t></w:r></w:p><w:sectPr/>'
	local OFFICE = "http://schemas.openxmlformats.org/officeDocument/2006/relationships/"
	return { reader = require("documents.docx").reader(archive_tools(world)), format = "Word (docx)", has_suggestions = true, content = archived(world, {
		["[Content_Types].xml"] = '<?xml version="1.0"?><Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types"><Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/><Default Extension="xml" ContentType="application/xml"/><Override PartName="/word/document.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.document.main+xml"/></Types>',
		["_rels/.rels"] = '<?xml version="1.0"?><Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships"><Relationship Id="rId1" Type="' .. OFFICE .. 'officeDocument" Target="word/document.xml"/></Relationships>',
		["docProps/core.xml"] = '<?xml version="1.0"?><cp:coreProperties xmlns:cp="http://schemas.openxmlformats.org/package/2006/metadata/core-properties" xmlns:dc="http://purl.org/dc/elements/1.1/"><dc:title>Made up</dc:title></cp:coreProperties>',
		["word/_rels/document.xml.rels"] = '<?xml version="1.0"?><Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships"><Relationship Id="rId2" Type="' .. OFFICE .. 'styles" Target="styles.xml"/><Relationship Id="rId3" Type="' .. OFFICE .. 'numbering" Target="numbering.xml"/><Relationship Id="rId4" Type="' .. OFFICE .. 'footnotes" Target="footnotes.xml"/><Relationship Id="rId9" Type="' .. OFFICE .. 'hyperlink" Target="https://example.org/a" TargetMode="External"/></Relationships>',
		["word/styles.xml"] = "<w:styles " .. W .. '><w:style w:type="paragraph" w:default="1" w:styleId="Normal"><w:name w:val="Normal"/></w:style><w:style w:type="paragraph" w:styleId="Heading1"><w:name w:val="heading 1"/><w:basedOn w:val="Normal"/><w:rPr><w:b/></w:rPr></w:style><w:style w:type="paragraph" w:styleId="Quote"><w:name w:val="Quote"/></w:style><w:style w:type="paragraph" w:styleId="SourceCode"><w:name w:val="Source Code"/></w:style></w:styles>',
		["word/numbering.xml"] = "<w:numbering " .. W .. '><w:abstractNum w:abstractNumId="0"><w:lvl w:ilvl="0"><w:numFmt w:val="bullet"/></w:lvl></w:abstractNum><w:num w:numId="1"><w:abstractNumId w:val="0"/></w:num></w:numbering>',
		["word/footnotes.xml"] = "<w:footnotes " .. W .. '><w:footnote w:type="separator" w:id="0"><w:p/></w:footnote><w:footnote w:id="2">' .. p(r("The note.")) .. "</w:footnote></w:footnotes>",
		["word/document.xml"] = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>\n<w:document ' .. W .. "><w:body>" .. body .. "</w:body></w:document>" }) }
end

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
	for _, mark in ipairs({ { is = "look", look = "strong" }, { is = "look", look = "emphasized" }, { is = "look", look = "struck" }, { is = "code" }, { is = "link", address = "https://example.org/b?c=d&e=f" } }) do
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

local tests = neighbors.each(support, FORMATS, CHECKS)
return tests
