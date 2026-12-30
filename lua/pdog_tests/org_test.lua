-- Org (lua/documents/org.lua). Whether Emacs reads what was written as it's meant isn't tried here.
local documents = require("documents.document")
local neighbors = require("pdog_tests.neighbors")
local org = require("documents.org")
local support = ...
local eq = support.eq

local tests = {}
local function test(name, run)
	tests[name] = function()
		local world = neighbors.new(support)
		local ok, why = xpcall(function() run(world) end, function(e) return type(e) == "table" and e or support.traceback(e) end)
		world.close()
		if not ok then error(why, 0) end
	end
end

local SAMPLE = [=[
#+title: Made up
#+author: Ann Example
# a comment
#+filetags: :a:b:

* TODO [#A] First *part* :work:x_y:
DEADLINE: <2026-12-26 Sat>
:PROPERTIES:
:ID: some-id
:END:
Some wo/rd, *strong /both/* and =co*de=, ~x=y~ and [[file:a b.org::*H][a *link*]].
A second line, https://example.org/a. a_b 2*3*4 +gone+ \\
broken \(x^2\) $y$ costs $5 or 6$ [[./x.png]]

- one
  more
  - inner
    1. deep
- [X] done
- [ ] to do

  another paragraph
+ other sign

#+begin_src lua :results none
  local x = "*no*"
    ,* star
#+end_src
#+begin_quote
Quoted
#+end_quote
: fixed
:  too

| Name | /Count/ |
|------+-------|
| Pear | 3     |

-----
** Second
Last words.
]=]

local function open(world, content) return (assert(org.open(world.tools, content))) end
local function shown(blocks, depth)
	local out = {}
	for _, block in ipairs(blocks) do
		local own = documents.text_block(block)
		local line = depth .. block.discriminator .. (block.level or "") .. (block.language and " " .. block.language or "")
		if own then
			line = line .. " " .. ("%q"):format(own.text)
			for _, mark in ipairs(own.marks) do line = line .. " " .. (mark.text_style or mark.discriminator) .. "(" .. own.text:sub(mark.from_byte + 1, mark.to_byte) .. (mark.address and " " .. mark.address or "") .. ")" end
			out[#out + 1] = line
		elseif block.discriminator == "list" then
			out[#out + 1] = line .. (block.is_numbered and " numbered" or "")
			for _, item in ipairs(block.items) do out[#out + 1] = depth .. " item" .. (item.is_checked ~= nil and " " .. tostring(item.is_checked) or "") .. "\n" .. shown(item.blocks, depth .. "  ") end
		elseif block.discriminator == "table" then
			out[#out + 1] = line
			for _, row in ipairs(block.rows) do for _, cell in ipairs(row) do out[#out + 1] = depth .. (cell.is_heading and " head" or " cell") .. "\n" .. shown(cell.blocks, depth .. "  ") end end
		else out[#out + 1] = line .. (#documents.get_child_blocks(block) > 0 and "\n" .. shown(documents.get_child_blocks(block), depth .. "  ") or "") end
	end
	return table.concat(out, "\n")
end

local SHOWN = [=[
heading1 "First part" strong(part)
paragraph "Some wo/rd, strong both and co*de, x=y and a link. A second line, https://example.org/a. a_b 2*3*4 gone \
broken x^2 y costs 5 or 6 ./x.png" strong(strong both) emphasized(both) code(co*de) code(x=y) link(a link file:a b.org::*H) strong(link) link(https://example.org/a https://example.org/a) struck(gone) formula(x^2) formula(y) formula(5 or 6) picture(./x.png ./x.png)
list
 item
  paragraph "one more"
  list
   item
    paragraph "inner"
    list numbered
     item
      paragraph "deep"
 item true
  paragraph "done"
 item false
  paragraph "to do"
  paragraph "another paragraph"
list
 item
  paragraph "other sign"
code lua "local x = \"*no*\"\
  * star"
quote
  paragraph "Quoted"
code "fixed\
 too"
table
 head
  paragraph "Name"
 head
  paragraph "Count" emphasized(Count)
 cell
  paragraph "Pear"
 cell
  paragraph "3"
line
heading2 "Second"
paragraph "Last words."]=]

test("reads", function(world)
	local document = open(world, SAMPLE)
	eq(document.title .. document.author_names[1], "Made upAnn Example", "who and what")
	eq(shown(document.blocks, ""), SHOWN, "blocks")
end)

test("writes_what_reads_the_same", function(world)
	local lost = {}
	local text = org.serialize(open(world, SAMPLE).blocks, function(what) lost[#lost + 1] = what end)
	eq(table.concat(lost, ", "), "", "nothing is lost")
	eq(shown(open(world, text).blocks, ""):gsub("list\n item\n  paragraph \"other", " item\n  paragraph \"other"), SHOWN:gsub("list\n item\n  paragraph \"other", " item\n  paragraph \"other"), "read again")
end)

local ODD = { "*a* /b/ _c_ +d+ =e= ~f~", "* star", "- item", "1. number", "# comment", "#+title: x", ": fixed", "| a |", "[[x]] and [[y][z]]", "https://example.org/x", "\\(x\\) $x$ \\[y\\]", "\\\\", "<<x>>", ":ID: x", "-----", "TODO x :tag:", "a\\", "\195\164 \226\130\172" }
test("signs_are_only_text", function(world)
	local document = open(world, SAMPLE)
	for _, text in ipairs(ODD) do
		for _, wanted in ipairs({ "Last", "Second", "inner", "Pear", "words" }) do
			local found = documents.find_text(document.blocks, wanted, false)[1]
			local told = world.ask(function(told) return document.change({ { discriminator = "new text", block = found.block, from_byte = found.from_byte, to_byte = found.to_byte, text = text } }, told) end)
			if told.discriminator == "done" then assert(#documents.find_text(told.value.value.blocks, text, false) >= 1, wanted .. ": " .. text)
			else assert(wanted == "Pear" and text:find("|") or told.error_message:find("only one line"), wanted .. ": " .. text .. ": " .. told.error_message) end
		end
		local written = org.serialize({ { discriminator = "paragraph", text = text, marks = {} }, { discriminator = "heading", level = 1, text = text, marks = {} }, { discriminator = "code", text = text, marks = {} } }, function(what) error(what) end)
		local again = open(world, written).blocks
		eq(#again .. again[1].text .. "|" .. again[2].text .. "|" .. again[3].text, "3" .. text .. "|" .. text .. "|" .. text, "written: " .. written)
	end
end)

test("changes_only_what_was_asked_for", function(world)
	local document = open(world, SAMPLE)
	local function change(wanted, make)
		local found = documents.find_text(document.blocks, wanted, false)[1]
		return world.value(function(told) return document.change({ make(found) }, told) end).value.content
	end
	eq(change("Last", function(at) return { discriminator = "new text", block = at.block, from_byte = at.from_byte, to_byte = at.to_byte, text = "First" } end), (SAMPLE:gsub("Last words", "First words")), "a word")
	eq(change("words", function(at) return { discriminator = "marking", block = at.block, mark = { discriminator = "look", from_byte = at.from_byte, to_byte = at.to_byte, text_style = "strong" } } end), (SAMPLE:gsub("Last words", "Last *words*")), "a mark")
	eq(change("ord", function(at) return { discriminator = "marking", block = at.block, mark = { discriminator = "look", from_byte = at.from_byte, to_byte = at.to_byte, text_style = "strong" } } end):find("Last w\226\128\139*ord*\226\128\139s", 1, true) ~= nil, true, "in a word")
	eq(change("strong", function(at) return { discriminator = "unmarking", block = at.block, mark = at.block.marks[1] } end), (SAMPLE:gsub("%*strong /both/%*", "strong /both/")), "without")
	eq(change("Last", function(at) return { discriminator = "addition", after = at.block, blocks = { { discriminator = "paragraph", text = "- new", marks = {} } } } end), SAMPLE:gsub("\n$", "") .. "\n\n\226\128\139- new\n", "a new one")
	eq(change("Second", function(at) return { discriminator = "removal", block = at.block } end), (SAMPLE:gsub("%*%* Second\n", "")), "a heading less")
end)

return tests
