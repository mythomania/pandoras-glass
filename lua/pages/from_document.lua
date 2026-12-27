-- A Document as a page: the same tree that HTML is read into, so that both are shown by the same code.
--
--   from_document.page(document, options) -> Page, sources: which block each element was made from
--   from_document.sheet(look) -> how it looks, as CSS
-- What stands in a document is put into the tree as text, never read as HTML.
local documents = require("documents.document")
local formulas = require("pages.formulas")
local results = require("results")
local syntax = require("documents.syntax")
local tree = require("pages.tree")

local M = {}

--: local Element = tree.Element
--: local Block = documents.Block
--: local Mark = documents.Mark
-- colored: how the text of a block of code is built, nil: it isn't known, or not yet.
-- instead(address): a link that stands where the picture with that address would be: what it says after the text of the picture, and where it leads, or nil: nowhere; nil: the picture is there. nil: always.
--: Options = { colored = Function({ documents.Code }, { Optional(syntax.Node) }), instead = Optional(Instead) }
--: Instead = Function({ String }, { Optional(Offer) })
--: Offer = { says = String, to = Optional(String) }
-- Colors as #rrggbb or #rrggbbaa. text_px: how large most text is. families: as CSS has them. fixed_part: how large code is, of the text around it, 0.9 if nil. spoken: of what somebody says; nil: as links. is_part: it's shown inside something else, such as a cell, which has the space around it.
--: Look = { is_part = Optional(Boolean), spoken = Optional(String), fixed_part = Optional(Number), text = String, faint = String, back = String, raised = String, line = String, accent = String, text_px = Number, families = String, fixed_families = String, word = String, number = String, comment = String, name = String, added = String, removed = String, marked = String }

local LOOKS = { emphasized = "em", strong = "strong", struck = "s", underlined = "u", raised = "sup", lowered = "sub" }
--: is(LOOKS, Map(String, String))

function M.sheet(look)
	--: is(look, Look)
	return ([[
html { color: TEXT; background: BACK; font: SIZEpx/1.5 FAMILIES }
body { margin: 0 auto; max-width: 46em; padding: AROUND }
h1, h2, h3, h4, h5, h6 { line-height: 1.25; margin: 1.4em 0 0.6em }
h1 { font-size: 1.8em } h2 { font-size: 1.45em } h3 { font-size: 1.2em } h4 { font-size: 1em } h5, h6 { font-size: 0.9em }
p, ul, ol, pre, table, blockquote { margin: 0.8em 0 }
li > ul, li > ol { margin: 0.2em 0 }
li { margin: 0.2em 0 }
a { color: ACCENT }
blockquote { padding: 0 0 0 1em; border-left: 3px solid LINE; color: FAINT }
code, pre { font-family: FIXED; font-size: PARTem }
code { background: RAISED; border-radius: 3px; padding: 0.1em 0.3em }
pre { background: RAISED; border-radius: 6px; padding: 0.8em 1em; overflow-x: auto; direction: ltr; text-align: left }
pre code { background: none; padding: 0; font-size: 1em }
table { border-collapse: collapse }
td, th { border: 1px solid LINE; padding: 0.3em 0.7em; vertical-align: top }
td:not([align]), th:not([align]) { text-align: start }
th { background: RAISED }
hr { border: 0; border-top: 1px solid LINE; margin: 1.5em 0 }
img { max-width: 100% }
ins { text-decoration-color: ADDED; background: ADDED }
del { background: REMOVED }
.comment-on { background: MARKED }
.said { color: FAINT; font-size: 0.9em }
.spoken { color: SPOKEN }
.substituted { display: inline-block; border-bottom: 1px dotted FAINT }
details { margin: 0.8em 0 }
summary { cursor: pointer; color: FAINT }
summary > p { display: inline; margin: 0 }
.unknown { color: FAINT; border: 1px dashed LINE; padding: 0.3em 0.7em }
.notes { border-top: 1px solid LINE; margin-top: 2em; font-size: 0.9em }
.task { list-style-type: none }
.s-text { color: WORD } .s-number { color: NUMBER } .s-comment { color: COMMENT; font-style: italic } .s-name { color: NAME }
INSIDE]]):gsub("%u%u%u%u+", { AROUND = look.is_part and "0" or "1.5em", INSIDE = look.is_part and "body > :first-child { margin-top: 0 }\nbody > :last-child { margin-bottom: 0 }\n" or "", PART = ("%g"):format(look.fixed_part or 0.9), TEXT = look.text, BACK = look.back, SIZE = ("%g"):format(look.text_px), FAMILIES = look.families, ACCENT = look.accent, LINE = look.line, FAINT = look.faint, SPOKEN = look.spoken or look.accent, FIXED = look.fixed_families, RAISED = look.raised, ADDED = look.added,
		REMOVED = look.removed, MARKED = look.marked, WORD = look.word, NUMBER = look.number, COMMENT = look.comment, NAME = look.name })
end

local function new(name, attributes)
	--: is(name, String); is(attributes, Optional(Map(String, String)))
	return tree.element(name, attributes or {}, -1)
end
--: is_function(new, { String, Optional(Map(String, String)) }, { Element })

function M.page(document, options)
	--: is(document, documents.Document); is(options, Options)
	local sources, notes, names = {}, {}, {}
	--: is(names, Set(String))
	--: is(sources, Map(Element, Block)); is(notes, List(documents.Note))
	local add_blocks
	local leads, ids = {}, {} --: is(leads, Map(Mark, documents.TextBlock)); is(ids, Map(Block, String))
	for _, one in ipairs(document.leads_to or {}) do leads[one.link] = one.block end

	local function unique(plain)
		--: is(plain, String)
		local name, count = plain, 0
		while names[name] do
			count = count + 1
			name = plain .. "-" .. count
		end
		names[name] = true
		return name
	end
	--: is_function(unique, { String }, { String })
	-- What links call a heading that has no name of its own: as GitHub and most others have it, so that a list of contents works.
	local function named(text)
		--: is(text, String)
		local plain = text:lower():gsub("[%z\1-\31!-,./:-@%[-%^`{-~]", ""):gsub(" ", "-")
		return unique(plain)
	end
	-- What links call a block that they lead to.
	local function id_of(block)
		--: is(block, documents.TextBlock)
		local id = ids[block]
		if id then return id end
		local new_id = "place"
		if block.is == "heading" then
			local name = block.name
			new_id = name and unique(name) or named(block.text)
		else new_id = unique(new_id) end
		ids[block] = new_id
		return new_id
	end
	--: is_function(id_of, { documents.TextBlock }, { String })

	-- What a mark puts around its text, or instead of it; nil: nothing.
	local function around(mark, text)
		--: is(mark, Mark); is(text, String)
		if mark.is == "look" then return mark.look == "spoken" and new("span", { class = "spoken" }) or new(LOOKS[mark.look] or "span"), false
		-- data-written: what copying gives instead of the text in it (pages.viewing, page/everything/drawing_documents.js).
		elseif mark.is == "substituted" then return new("span", { class = "substituted", title = mark.written, ["data-written"] = mark.written }), false
		elseif mark.is == "code" then return new("code"), false
		elseif mark.is == "link" then
			local title = mark.title
			local target = leads[mark]
			local own = { href = target and "#" .. id_of(target) or mark.address }
			--: is(own, Map(String, String))
			if title then own.title = title end
			return new("a", own), false
		elseif mark.is == "picture" then
			local title, instead = mark.title, options.instead
			local other = instead and instead(mark.address)
			if other then
				local to = other.to
				local link = to and new("a", { href = to, title = mark.address }) or new("span", { class = "said", title = mark.address })
				tree.add(link, tree.text((text ~= "" and text .. " · " or "") .. other.says))
				return link, true
			end
			local own = { src = mark.address, alt = text }
			--: is(own, Map(String, String))
			if title then own.title = title end
			return new("img", own), true
		elseif mark.is == "formula" then
			local source = mark.source
			local made = formulas.read(source, mark.notation, mark.is_alone)
			if made then return made, true end
			-- As it's written, as long as we can't read it.
			local as_code = new("code")
			tree.add(as_code, tree.text(source))
			return as_code, true
		elseif mark.is == "note" then
			notes[#notes + 1] = mark
			local number = ("%d"):format(#notes)
			local above, link = new("sup"), new("a", { href = "#note-" .. number, id = "note-back-" .. number, role = "doc-noteref" })
			tree.add(link, tree.text(number))
			tree.add(above, link)
			return above, true
		elseif mark.is == "citation" then
			local parts = {}
			--: is(parts, List(String))
			for i, one in ipairs(mark.cited) do
				local before, after = one.before, one.after
				parts[i] = (before ~= "" and before .. " " or "") .. one.key .. (after ~= "" and " " .. after or "")
			end
			local own = new("span", { class = "said" })
			tree.add(own, tree.text("[" .. table.concat(parts, "; ") .. "]"))
			return own, true
		elseif mark.is == "insertion" then return new("ins"), false
		elseif mark.is == "deletion" then return new("del"), false
		elseif mark.is == "comment" then return new("span", { class = "comment-on", title = mark.text }), false
		elseif mark.is == "tag" then return new("span", { class = "said", title = mark.name }), false
		elseif mark.is == "embedded" then return new("span", { class = "said", title = mark.address }), false
		else return new("span", { class = "said", title = mark.what }), false end
	end
	--: is_function(around, { Mark, String }, { Element, Boolean })

	-- A text with its marks. They can cross each other; elements can't, so one that does is there more than once.
	local function add_text(into, text, marks)
		--: is(into, Element); is(text, String); is(marks, List(Mark))
		-- A line break in the text of a paragraph is one that is to be seen.
		local function add(to, some)
			--: is(to, Element); is(some, String)
			if into.name == "code" then return tree.add(to, tree.text(some)) end
			for line, ends in some:gmatch("([^\n]*)(\n?)") do
				if line ~= "" then tree.add(to, tree.text(line)) end
				if ends ~= "" then tree.add(to, new("br")) end
			end
		end
		--: is_function(add, { Element, String }, {})
		local cuts, seen = {}, {}
		--: is(cuts, List(Number)); is(seen, Set(Number))
		local function cut(at)
			--: is(at, Number)
			if not seen[at] then
				seen[at] = true
				cuts[#cuts + 1] = at
			end
		end
		cut(0)
		cut(#text)
		for _, mark in ipairs(marks) do
			cut(mark.from_byte)
			cut(mark.to_byte)
		end
		table.sort(cuts)
		-- Those around others first.
		local ordered, places = {}, {}
		--: is(ordered, List(Mark)); is(places, Map(Mark, Number))
		for i, mark in ipairs(marks) do ordered[i], places[mark] = mark, i end
		table.sort(ordered, function(a, b)
			--: is(a, Mark); is(b, Mark)
			if a.from_byte ~= b.from_byte then return a.from_byte < b.from_byte end
			if a.to_byte ~= b.to_byte then return a.to_byte > b.to_byte end
			return (places[a] or 0) < (places[b] or 0)
		end)
		--: Open = { mark = Mark, element = Element }
		local open, replaced_to = {}, 0
		--: is(open, List(Open))
		for i, from in ipairs(cuts) do
			local to = cuts[i + 1] or from
			-- Only as long as all around it is the same.
			local kept = 0
			for k, one in ipairs(open) do
				if one.mark.to_byte > from then if kept == k - 1 then kept = k end end
			end
			for k = #open, kept + 1, -1 do open[k] = nil end
			local is_open = {}
			--: is(is_open, Set(Mark))
			for _, one in ipairs(open) do is_open[one.mark] = true end
			for _, mark in ipairs(ordered) do
				local is_place = mark.from_byte == mark.to_byte and mark.from_byte == from
				if is_place or mark.from_byte <= from and mark.to_byte > from and not is_open[mark] then
					local last = open[#open]
					local parent = last and last.element or into
					if from >= replaced_to or is_place and from >= replaced_to then
						local element, is_instead = around(mark, text:sub(mark.from_byte + 1, mark.to_byte))
						tree.add(parent, element)
						if is_instead then replaced_to = math.max(replaced_to, mark.to_byte) elseif not is_place then open[#open + 1] = { mark = mark, element = element } end
					end
				end
			end
			if to > from and from >= replaced_to then
				local last = open[#open]
				add(last and last.element or into, text:sub(from + 1, to))
			end
		end
	end

	-- What of a program's text has a color, from its first byte on.
	local function add_colored(into, text, node)
		--: is(into, Element); is(text, String); is(node, syntax.Node)
		local at = 0
		local function put(from, to, class)
			--: is(from, Number); is(to, Number); is(class, String)
			if from < at or to <= from or to > #text then return end
			if from > at then tree.add(into, tree.text(text:sub(at + 1, from))) end
			local own = new("span", { class = class })
			tree.add(own, tree.text(text:sub(from + 1, to)))
			tree.add(into, own)
			at = to
		end
		local function walk(one, depth)
			--: is(one, syntax.Node); is(depth, Number)
			if one.what == "text" or one.what == "number" or one.what == "comment" then put(one.from_byte, one.to_byte, "s-" .. one.what) return end
			if one.what == "function" or one.what == "type" then
				local name = one.name and one.name
				local found = name and name ~= "" and text:find(name, one.from_byte + 1, true)
				if name and found and found + #name - 1 <= one.to_byte then put(found - 1, found - 1 + #name, "s-name") end
			end
			-- As deep as somebody writes by hand.
			if depth < 200 then for _, inner in ipairs(one.nodes) do walk(inner, depth + 1) end end
		end
		--: is_function(walk, { syntax.Node, Number }, {})
		walk(node, 0)
		if at < #text then tree.add(into, tree.text(text:sub(at + 1))) end
	end

	local function add_block(into, block)
		--: is(into, Element); is(block, Block)
		local own = nil
		--: is(own, Optional(Element))
		if block.is == "paragraph" then
			own = new("p", { dir = "auto" })
			add_text(own, block.text, block.marks)
		elseif block.is == "heading" then
			own = new("h" .. math.max(1, math.min(6, block.level)), { dir = "auto" })
			own.attributes.id = id_of(block)
			add_text(own, block.text, block.marks)
		elseif block.is == "code" then
			own = new("pre")
			local code, language = new("code"), block.language
			if language then code.attributes.class = "language-" .. language end
			tree.add(own, code)
			local text, node = block.text, options.colored(block)
			if node and #block.marks == 0 then add_colored(code, text, node) else add_text(code, text, block.marks) end
		elseif block.is == "list" then
			own = new(block.is_numbered and "ol" or "ul")
			if block.is_numbered and block.first_number ~= 1 then own.attributes.start = ("%d"):format(block.first_number) end
			-- Without room between them if none of them has more than one text.
			local is_tight = true
			for _, item in ipairs(block.items) do
				for i, one in ipairs(item.blocks) do
					local is_plain = one.is == "list" or one.is == "paragraph" and i == 1
					is_tight = is_tight and is_plain
				end
			end
			for _, item in ipairs(block.items) do
				local li = new("li", { dir = "auto" })
				tree.add(own, li)
				if item.is_checked ~= nil then
					li.attributes.class = "task"
					local box = new("input", { type = "checkbox", disabled = "" })
					if item.is_checked then box.attributes.checked = "" end
					tree.add(li, box)
					tree.add(li, tree.text(" "))
				end
				for i, one in ipairs(item.blocks) do
					if one.is == "paragraph" and i == 1 and (is_tight or item.is_checked ~= nil) then
						add_text(li, one.text, one.marks)
						sources[li] = one
					else add_block(li, one) end
				end
			end
		elseif block.is == "quote" then
			own = new("blockquote")
			add_blocks(own, block.blocks)
		elseif block.is == "group" then
			-- A browser folds <details> itself, and so does pages.boxes.
			if block.what == "details" or block.what == "summary" then own = new(block.what) else own = new("div", { class = "group", title = block.what }) end
			add_blocks(own, block.blocks)
		elseif block.is == "table" then
			own = new("table")
			for _, row in ipairs(block.rows) do
				local tr = new("tr")
				tree.add(own, tr)
				for _, cell in ipairs(row) do
					local td = new(cell.is_heading and "th" or "td", { dir = "auto" })
					local align = cell.align
					if align then td.attributes.align = align end
					if cell.columns > 1 then td.attributes.colspan = ("%d"):format(cell.columns) end
					if cell.rows > 1 then td.attributes.rowspan = ("%d"):format(cell.rows) end
					tree.add(tr, td)
					local only = cell.blocks[1]
					if only and #cell.blocks == 1 and only.is == "paragraph" then
						add_text(td, only.text, only.marks)
						sources[td] = only
					else add_blocks(td, cell.blocks) end
				end
			end
		elseif block.is == "line" then own = new("hr")
		else
			own = new("p", { class = "unknown" })
			tree.add(own, tree.text(block.what))
		end
		sources[own] = block
		tree.add(into, own)
	end
	--: is_function(add_block, { Element, Block }, {})
	function add_blocks(into, blocks)
		--: is(into, Element); is(blocks, List(Block))
		for _, block in ipairs(blocks) do add_block(into, block) end
	end

	local root, body = new("html"), new("body", { dir = "auto" })
	tree.add(root, new("head"))
	tree.add(root, body)
	add_blocks(body, document.blocks)
	if #notes > 0 then
		local section, list = new("div", { class = "notes", role = "doc-endnotes" }), new("ol")
		tree.add(section, list)
		tree.add(body, section)
		local i = 1
		-- A note can have notes.
		while notes[i] do
			local note = notes[i]
			if not note then break end
			local number = ("%d"):format(i)
			local li = new("li", { id = "note-" .. number })
			tree.add(list, li)
			add_blocks(li, note.blocks)
			local back = new("a", { href = "#note-back-" .. number, role = "doc-backlink" })
			tree.add(back, tree.text("↩"))
			local last = li.nodes[#li.nodes]
			local after = li
			if last and last.is == "element" and last.name == "p" then after = last else end
			tree.add(after, tree.text(" "))
			tree.add(after, back)
			i = i + 1
		end
	end
	-- Known only now, as a link can lead to what is after it.
	for element, block in pairs(sources) do element.attributes.id = element.attributes.id or ids[block] end
	local page = { root = root, quirks = "no" }
	--: is(page, tree.Page)
	return page, sources
end
--: is_function(M.page, { documents.Document, Options }, { tree.Page, Map(Element, Block) })

return M
