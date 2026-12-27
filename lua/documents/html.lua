-- HTML, also as it is in ebooks.
--
--   html.reader(tools) -> a Reader whose Documents can be changed in place. html.writer(tools) -> a Writer
--   html.FORMAT
-- For epub:
--   html.collect(reading, part, text, is_xhtml): adds what is in a page to a Reading (documents.source). Gives why, if it can't be read
--   html.language(read) -> the Language, with this function for reading
--   html.written(blocks, lose, first_note) -> the blocks as HTML; lose(what, why, content): as in a Loss of results; first_note: the number of the first note
--   html.around(mark, under, lose), html.suggested(place, new_text, suggestion, written): as Markdown needs them, too
--
-- Notes and citations are written as pandoc and ebooks write them: role="doc-noteref" and epub:type, data-cites. <del> is a deletion that somebody can reject, and <s> is a text that is struck.
-- What scripts add isn't there. Spaces that HTML doesn't show aren't in the texts: a text with two spaces next to each other can't be written, and that is told.
local documents = require("documents.document")
local nesting = require("documents.nesting")
local results = require("results")
local source = require("documents.source")
local tags = require("documents.tags")
local dates = require("documents.dates")

local M = {}

--: local Block = documents.Block
--: local Mark = documents.Mark
--: local Element = tags.Element
--: local Reading = source.Reading
--: Lose = Function({ String, String, Optional(String) }, {})

M.FORMAT = { name = "HTML", file_extension = "html" } --: is(M.FORMAT, documents.Format)

local LOOKS = { em = "emphasized", i = "emphasized", strong = "strong", b = "strong", s = "struck", strike = "struck", u = "underlined", sup = "raised", sub = "lowered", mark = "highlighted" }
--: is(LOOKS, Map(String, documents.LookOf))
local TAGS = { emphasized = "em", strong = "strong", struck = "s", underlined = "u", raised = "sup", lowered = "sub", highlighted = "mark" }
--: is(TAGS, Map(String, String))
local function set(text)
	--: is(text, String)
	local all = {}
	--: is(all, Set(String))
	for one in text:gmatch("%S+") do all[one] = true end
	return all
end
local CODES = set("code kbd samp tt")
local SKIPPED = set("script style template head title noscript")
local THROUGH = set("html body div section article main center form fieldset hgroup search address")
local GROUPS = { header = "header", footer = "footer", nav = "navigation", aside = "aside", details = "details", figure = "figure", figcaption = "caption", caption = "caption", dl = "definitions", dt = "term", dd = "definition", dialog = "dialog" }
--: is(GROUPS, Map(String, String))
local BLOCKS = set("p h1 h2 h3 h4 h5 h6 pre ul ol menu blockquote table hr")
local STRANGE = set("object video audio iframe svg canvas input button select textarea embed progress meter")

local function is_block(name)
	--: is(name, String)
	return BLOCKS[name] or THROUGH[name] or GROUPS[name] ~= nil or false
end

-- What an element is for ebooks and screen readers: "noteref" or "footnote", among others.
local function role_of(element)
	--: is(element, Element)
	return " " .. (element.attributes.role or ""):gsub("doc%-", "") .. " " .. (element.attributes["epub:type"] or "") .. " "
end
local function has_role(element, name)
	--: is(element, Element); is(name, String)
	return role_of(element):find(" " .. name .. " ", 1, true) ~= nil
end

function M.collect(reading, part, text, is_xhtml)
	--: is(reading, Reading); is(part, Number); is(text, String); is(is_xhtml, Boolean)
	local top, why = tags.read(text, true, is_xhtml)
	if not top then return why end
	local by_id, is_note, is_used = {}, {}, {}
	--: is(by_id, Map(String, Element)); is(is_note, Set(Element)); is(is_used, Set(Element))
	local refers = {}
	--: is(refers, Set(String))
	local body = top
	local function look(element)
		--: is(element, Element)
		for _, one in ipairs(tags.children(element, nil)) do
			local id = one.attributes.id or one.name == "a" and one.attributes.name or nil
			if id and not by_id[id] then by_id[id] = one end
			if has_role(one, "footnote") or has_role(one, "endnote") or has_role(one, "rearnote") then is_note[one] = true end
			if has_role(one, "noteref") then refers[(one.attributes.href or ""):match("^#(.+)$") or ""] = true end
			if one.name == "body" then body = one end
			if one.name == "title" and not reading.title and one.prefix == "" then reading.title = tags.plain(text, one, true):gsub("%s+", " "):match("^ ?(.-) ?$") end
			if one.name == "meta" and (one.attributes.name or ""):lower() == "author" then reading.author_names[#reading.author_names + 1] = one.attributes.content end
			look(one)
		end
	end
	--: is_function(look, { Element }, {})
	look(top)
	local ids = {} --: is(ids, Map(String, Number))
	for id, one in pairs(by_id) do ids[id] = one.from end
	reading.ids[part] = ids

	-- The spaces before it belong to it, so that none are left when it's gone.
	local function place(from, to)
		--: is(from, Number); is(to, Number)
		local start = from
		while start > 0 and text:find("^%s", start) do start = start - 1 end
		return { part = part, from_source = start, to_source = to, before = text:sub(start + 1, from):match("\n([ \t]*)$") or "" }
	end
	--: is_function(place, { Number, Number }, { source.BlockPlace })

	--: Flow = { own = source.Builder, is_after_space = Boolean, is_code = Boolean }
	local function flow_of(is_code)
		--: is(is_code, Boolean)
		return { own = source.texts(part, reading.marks), is_after_space = true, is_code = is_code }
	end
	--: is_function(flow_of, { Boolean }, { Flow })
	local function say(flow, from, to, run)
		--: is(flow, Flow); is(from, Number); is(to, Number); is(run, String)
		tags.decoded(text, from, to, true, function(said, at, stop, is_exact)
			if flow.is_code or not is_exact then
				if is_exact and said:find("\r", 1, true) then
					for line, newline in said:gmatch("([^\r]*)(\r?\n?)") do
						flow.own.add(line, at, at + #line, true, run)
						if newline ~= "" then flow.own.add("\n", at + #line, at + #line + #newline, #newline == 1 and newline == "\n", run) end
						at = at + #line + #newline
					end
					return
				end
				flow.is_after_space = false
				return flow.own.add(said, at, stop, is_exact, run)
			end
			local begins = 1
			while begins <= #said do
				local first, last = said:find("[ \t\r\n\f]+", begins)
				local word = said:sub(begins, (first or #said + 1) - 1)
				if word ~= "" then
					flow.own.add(word, at + begins - 1, at + begins - 1 + #word, true, run)
					flow.is_after_space = false
				end
				if not first or not last then break end
				if not flow.is_after_space then
					flow.own.add(" ", at + first - 1, at + last, first == last and said:sub(first, first) == " ", run)
					flow.is_after_space = true
				end
				begins = last + 1
			end
		end)
	end

	local blocks_in = nil
	--: is(blocks_in, Optional(Function({ Element, List(Block) }, {})))
	local inline = nil
	--: is(inline, Optional(Function({ Flow, tags.Node }, {})))
	local function each(flow, element)
		--: is(flow, Flow); is(element, Element)
		local go = inline
		if go then for _, node in ipairs(element.nodes) do go(flow, node) end end
	end
	inline = function(flow, node)
		--: is(flow, Flow); is(node, tags.Node)
		if node.is == "text" then return say(flow, node.from, node.to, "text") end
		local name, own, attributes = node.name, flow.own, node.attributes
		if SKIPPED[name] then return end
		local from_byte = own.length()
		local function mark(one)
			--: is(one, Mark)
			own.mark(one, node.from, node.inner_from, node.inner_to, node.to)
		end
		if name == "br" then
			-- Spaces around it aren't shown.
			own.add("\n", node.from, node.to, false, "text")
			flow.is_after_space = true
		elseif name == "img" then
			local from, to = text:sub(node.from + 1, node.to):match("%s[aA][lL][tT]%s*=%s*[\"']()[^\"']*()")
			if from and to then say(flow, node.from + from - 1, node.from + to - 1, "attribute") end
			own.mark({ is = "picture", from_byte = from_byte, to_byte = own.length(), address = attributes.src or "", title = attributes.title }, node.from, node.to, node.to, node.to)
			flow.is_after_space = false
		elseif STRANGE[name] then own.mark({ is = "unknown", from_byte = from_byte, to_byte = from_byte, what = name }, node.from, node.to, node.to, node.to)
		elseif name == "math" then
			own.add(tags.plain(text, node, true):gsub("%s+", " "), node.from, node.to, false, "formula")
			own.mark({ is = "formula", from_byte = from_byte, to_byte = own.length(), notation = "MathML", source = text:sub(node.from + 1, node.to), is_alone = attributes.display == "block" }, node.from, node.to, node.to, node.to)
			flow.is_after_space = false
		elseif has_role(node, "noteref") and by_id[(attributes.href or ""):match("^#(.+)$") or ""] then
			local target = by_id[(attributes.href or ""):match("^#(.+)$") or ""]
			local go = blocks_in
			local noted = {}
			--: is(noted, List(Block))
			-- One that is referred to twice, or from itself, is read where it's first referred to.
			if target and go and not is_used[target] then
				is_used[target] = true
				go(target, noted)
				local at = place(target.from, target.to)
				local one = { is = "note", from_byte = from_byte, to_byte = from_byte, blocks = noted }
				--: is(one, Mark)
				own.mark(one, node.from, node.to, node.to, node.to)
				reading.goes_with[one] = { { part = part, from_source = at.from_source, inner_from = at.from_source, inner_to = at.to_source, to_source = at.to_source } }
			end
		elseif has_role(node, "backlink") then return
		else
			local class = " " .. (attributes.class or "") .. " "
			if name == "span" and class:find(" math ", 1, true) then
				local said = tags.plain(text, node, true):gsub("^%s*\\[%(%[]", ""):gsub("\\[%)%]]%s*$", "")
				own.add(said, node.from, node.to, false, "formula")
				flow.is_after_space = false
				return own.mark({ is = "formula", from_byte = from_byte, to_byte = own.length(), notation = "TeX", source = said, is_alone = class:find(" display ", 1, true) ~= nil }, node.from, node.to, node.to, node.to)
			end
			each(flow, node)
			local to_byte = own.length()
			local look = LOOKS[name]
			if look then mark({ is = "look", from_byte = from_byte, to_byte = to_byte, look = look })
			elseif CODES[name] then mark({ is = "code", from_byte = from_byte, to_byte = to_byte })
			elseif name == "a" and attributes.href then mark({ is = "link", from_byte = from_byte, to_byte = to_byte, address = attributes.href, title = attributes.title })
			elseif name == "ins" then mark({ is = "insertion", from_byte = from_byte, to_byte = to_byte, by = attributes["data-by"], at_unix_seconds = dates.read(attributes.datetime or "") })
			elseif name == "del" then mark({ is = "deletion", from_byte = from_byte, to_byte = to_byte, by = attributes["data-by"], at_unix_seconds = dates.read(attributes.datetime or "") })
			elseif name == "span" and attributes["data-cites"] then
				local cited = {}
				--: is(cited, List(documents.Cited))
				for key in (attributes["data-cites"] or ""):gmatch("%S+") do cited[#cited + 1] = { key = key, before = "", after = "" } end
				mark({ is = "citation", from_byte = from_byte, to_byte = to_byte, cited = cited })
			end
		end
	end

	local function finish(flow, make, at, kind, empty_at)
		--: is(flow, Flow); is(make, Function({ String, List(Mark) }, { documents.TextBlock })); is(at, source.BlockPlace); is(kind, String); is(empty_at, Optional(Number))
		-- What nobody sees: a space at the end, or the line break after the last line of code.
		flow.own.trim(flow.is_code and "\n" or " ")
		local block = make(flow.own.text(), flow.own.marks)
		reading.texts[block] = flow.own.place(kind, empty_at, "")
		return block, at
	end
	local function paragraph(said, marks)
		--: is(said, String); is(marks, List(Mark))
		return { is = "paragraph", text = said, marks = marks }
	end
	--: is_function(paragraph, { String, List(Mark) }, { documents.TextBlock })
	local function put(out, block, at)
		--: is(out, List(Block)); is(block, Block); is(at, source.BlockPlace)
		out[#out + 1] = block
		reading.blocks_at[block] = at
	end

	local function rows_of(element, rows)
		--: is(element, Element); is(rows, List(List(documents.Cell)))
		for _, one in ipairs(tags.children(element, nil)) do
			if one.name == "tr" then
				local cells = {}
				--: is(cells, List(documents.Cell))
				for _, cell in ipairs(tags.children(one, nil)) do
					if cell.name == "td" or cell.name == "th" then
						local inner = {}
						--: is(inner, List(Block))
						local go = blocks_in
						if go then go(cell, inner) end
						cells[#cells + 1] = { blocks = inner, is_heading = cell.name == "th", columns = tonumber(cell.attributes.colspan or "") or 1, rows = tonumber(cell.attributes.rowspan or "") or 1 }
					end
				end
				rows[#rows + 1] = cells
			elseif one.name == "thead" or one.name == "tbody" or one.name == "tfoot" then rows_of(one, rows) end
		end
	end
	--: is_function(rows_of, { Element, List(List(documents.Cell)) }, {})

	-- Whether a block is in it, however deep, so that it can't be a part of a text.
	local function holds_blocks(element)
		--: is(element, Element)
		for _, one in ipairs(tags.children(element, nil)) do if is_block(one.name) or holds_blocks(one) then return true end end
		return false
	end
	--: is_function(holds_blocks, { Element }, { Boolean })

	local function one_block(element, out)
		--: is(element, Element); is(out, List(Block))
		local name, at, go = element.name, place(element.from, element.to), blocks_in
		if not go or is_note[element] and refers[element.attributes.id or ""] then return end
		if has_role(element, "endnotes") or has_role(element, "footnotes") then
			local is_all = true
			for id in pairs(refers) do is_all = is_all and by_id[id] ~= nil end
			local notes = {}
			--: is(notes, List(Element))
			local function gather(own)
				--: is(own, Element)
				for _, one in ipairs(tags.children(own, nil)) do if is_note[one] then notes[#notes + 1] = one else gather(one) end end
			end
			--: is_function(gather, { Element }, {})
			gather(element)
			local are_known = #notes > 0
			for _, one in ipairs(notes) do are_known = are_known and refers[one.attributes.id or ""] == true end
			if is_all and are_known then return end
		end
		local level = name:match("^h([1-6])$")
		if name == "p" or level or name == "pre" then
			local flow = flow_of(name == "pre")
			local inside, language = element, nil
			--: is(language, Optional(String))
			if name == "pre" then
				local begin = element.nodes[1]
				local first = tags.children(element, nil)[1]
				if #element.nodes == 1 and first and first.name == "code" then inside = first end
				language = (" " .. (inside.attributes.class or "") .. " " .. (element.attributes.class or "")):match("[ %-]language%-([^%s]+)") or (element.attributes.class or ""):match("^sourceCode ([^%s]+)")
				-- A line break right after the tag isn't there (13.1.2.5).
				local is_text = begin ~= nil and begin.is == "text"
				if begin and is_text and text:find("^\r?\n", begin.from + 1) then begin.from = (text:find("\n", begin.from + 1, true) or 1) end
			end
			each(flow, inside)
			local block = finish(flow, function(said, marks)
				if name == "pre" then return { is = "code", text = said, marks = marks, language = language } end
				if level then return { is = "heading", text = said, marks = marks, level = tonumber(level) or 1, name = element.attributes.id } end
				return paragraph(said, marks)
			end, at, name == "pre" and "code" or "text", inside.inner_from)
			-- An empty paragraph, as many programs leave them, is one that is there.
			return put(out, block, at)
		elseif name == "ul" or name == "ol" or name == "menu" then
			local items = {}
			--: is(items, List(documents.Item))
			for _, one in ipairs(tags.children(element, nil)) do
				if one.name == "li" and not (is_note[one] and refers[one.attributes.id or ""]) then
					local inner, is_checked = {}, nil
					--: is(inner, List(Block)); is(is_checked, Optional(Boolean))
					local function box(own, deep)
						--: is(own, Element); is(deep, Number)
						for i, node in ipairs(own.nodes) do
							if node.is == "element" then
								if node.name == "input" and node.attributes.type == "checkbox" then
									is_checked = node.attributes.checked ~= nil
									table.remove(own.nodes, i)
								elseif deep < 2 then box(node, deep + 1) end
								return
							elseif text:find("^%s*%S", node.from + 1) and (text:find("%S", node.from + 1) or 0) <= node.to then return end
						end
					end
					--: is_function(box, { Element, Number }, {})
					box(one, 0)
					go(one, inner)
					items[#items + 1] = { blocks = inner, is_checked = is_checked }
				end
			end
			if #items > 0 then put(out, { is = "list", items = items, is_numbered = name == "ol", first_number = tonumber(element.attributes.start or "") or 1 }, at) end
		elseif name == "blockquote" then
			local inner = {}
			--: is(inner, List(Block))
			go(element, inner)
			put(out, { is = "quote", blocks = inner }, at)
		elseif name == "table" then
			local rows, caption = {}, tags.child(element, "caption")
			--: is(rows, List(List(documents.Cell)))
			if caption then one_block(caption, out) end
			rows_of(element, rows)
			put(out, { is = "table", rows = rows }, at)
		elseif name == "hr" then put(out, { is = "line" }, at)
		elseif GROUPS[name] then
			local inner = {}
			--: is(inner, List(Block))
			go(element, inner)
			put(out, { is = "group", what = GROUPS[name] or name, blocks = inner }, at)
		else go(element, out) end
	end
	--: is_function(one_block, { Element, List(Block) }, {})

	blocks_in = function(element, out)
		--: is(element, Element); is(out, List(Block))
		local flow, first, last = nil, 0, 0
		--: is(flow, Optional(Flow))
		local function flush()
			local own = flow
			flow = nil
			if not own then return end
			own.own.trim(" ")
			if own.own.length() == 0 and #own.own.marks == 0 then return end
			local at = place(first, last)
			local block = finish(own, paragraph, at, "text", nil)
			put(out, block, at)
		end
		for _, node in ipairs(element.nodes) do
			if node.is == "element" and (is_block(node.name) or not SKIPPED[node.name] and holds_blocks(node)) then
				flush()
				one_block(node, out)
			else
				local own = flow or flow_of(false)
				if not flow then flow, first = own, node.from end
				local before = own.own.length()
				local go = inline
				if go then go(own, node) end
				local is_element = node.is == "element"
				if own.own.length() > before or is_element then last = node.to end
			end
		end
		flush()
	end
	if not reading.begin_at then reading.begin_at = { part = part, from_source = body.inner_from, to_source = body.inner_from, before = "" } end
	local go = blocks_in
	if go then go(body, reading.blocks) end
	return nil
end
--: is_function(M.collect, { Reading, Number, String, Boolean }, { Optional(String) })

local function escape(text) return (tags.escaped(text):gsub("\n", "<br/>\n")) end
--: is_function(escape, { String }, { String })

local function person(mark)
	--: is(mark, Mark)
	local by, at = nil, nil
	--: is(by, Optional(String)); is(at, Optional(Number))
	if mark.is == "insertion" then by, at = mark.by, mark.at_unix_seconds elseif mark.is == "deletion" then by, at = mark.by, mark.at_unix_seconds else return "" end
	return (by and ' data-by="' .. tags.escaped(by) .. '"' or "") .. (at and ' datetime="' .. dates.write(at) .. '"' or "")
end
--: is_function(person, { Mark }, { String })

local function titled(title)
	--: is(title, Optional(String))
	return title and ' title="' .. tags.escaped(title) .. '"' or ""
end

-- What stands around a text for a mark, but not for notes. nil: HTML has nothing for that.
function M.around(mark, under, lose)
	--: is(mark, Mark); is(under, String); is(lose, Lose)
	local function both(name, attributes)
		--: is(name, String); is(attributes, Optional(String))
		return { opening = "<" .. name .. (attributes or "") .. ">", closing = "</" .. name .. ">", instead = nil }
	end
	--: is_function(both, { String, Optional(String) }, { nesting.Written })
	if mark.is == "look" then return both(TAGS[mark.look] or "span")
	elseif mark.is == "code" then return both("code")
	elseif mark.is == "link" then return both("a", ' href="' .. tags.escaped(mark.address) .. '"' .. titled(mark.title))
	elseif mark.is == "picture" then return { opening = '<img src="' .. tags.escaped(mark.address) .. '" alt="', closing = '"' .. titled(mark.title) .. "/>", instead = tags.escaped(under) }
	elseif mark.is == "formula" then
		if mark.notation == "MathML" then return { opening = "", closing = "", instead = mark.source } end
		if mark.notation == "Office" then
			lose("a formula", "HTML has no such formulas", under)
			return nil
		end
		return { opening = '<span class="math ' .. (mark.is_alone and "display" or "inline") .. '">', closing = "</span>", instead = tags.escaped((mark.is_alone and "\\[" or "\\(") .. mark.source .. (mark.is_alone and "\\]" or "\\)")) }
	elseif mark.is == "citation" then
		local keys = {}
		--: is(keys, List(String))
		for _, one in ipairs(mark.cited) do
			keys[#keys + 1] = one.key
			if one.before .. one.after ~= "" and not under:find(one.after, 1, true) then lose("what is said with a citation", "HTML only has what is cited", one.key) end
		end
		return both("span", ' class="citation" data-cites="' .. tags.escaped(table.concat(keys, " ")) .. '"')
	elseif mark.is == "insertion" then return both("ins", person(mark))
	elseif mark.is == "deletion" then return both("del", person(mark))
	elseif mark.is == "comment" then lose("a comment", "HTML has no comments for readers", mark.text)
	elseif mark.is == "tag" then lose("that something is a tag", "HTML has none", mark.name)
	elseif mark.is == "embedded" then lose("embedded content", "it can't be found without the original location", mark.address)
	elseif mark.is == "unknown" then lose("something", "it wasn't understood when it was read", mark.what)
	else return nil end
	return nil
end
--: is_function(M.around, { Mark, String, Lose }, { Optional(nesting.Written) })

local function reference(name) return '<a href="#' .. name .. '" role="doc-noteref"><sup>' .. (name:match("%d+$") or "*") .. "</sup></a>" end
--: is_function(reference, { String }, { String })

function M.written(blocks, lose, first_note)
	--: is(blocks, List(Block)); is(lose, Lose); is(first_note, Number)
	local out, count = {}, first_note - 1
	--: is(out, List(String))
	local function put(text) out[#out + 1] = text end
	--: is_function(put, { String }, {})
	local function inner(list, indent)
		--: is(list, List(Block)); is(indent, String)
		for _, block in ipairs(list) do
			local own = documents.text_block(block)
			if own then
				local notes = {}
				--: is(notes, List({ name = String, blocks = List(Block) }))
				local text = nesting.nested(own.text, own.marks, own.is == "code" and tags.escaped or escape, function(mark, under)
					if mark.is == "note" then
						count = count + 1
						local name = "note-" .. count
						notes[#notes + 1] = { name = name, blocks = mark.blocks }
						return { opening = reference(name), closing = "", instead = nil }
					else return M.around(mark, under, lose) end
				end)
				if own.is == "heading" then
					local level = math.min(own.level, 6)
					if own.level > 6 then lose(("level %d of a heading"):format(own.level), "HTML has six", own.text) end
					put(indent .. "<h" .. level .. (own.name and ' id="' .. tags.escaped(own.name) .. '"' or "") .. ">" .. text .. "</h" .. level .. ">\n")
				elseif own.is == "code" then put(indent .. "<pre><code" .. (own.language and ' class="language-' .. tags.escaped(own.language) .. '"' or "") .. ">" .. text .. (own.text:sub(-1) == "\n" and "\n" or "") .. "</code></pre>\n")
				else put(indent .. "<p>" .. text .. "</p>\n") end
				for _, note in ipairs(notes) do
					put(indent .. '<aside id="' .. note.name .. '" role="doc-footnote">\n')
					inner(note.blocks, indent .. "\t")
					put(indent .. "</aside>\n")
				end
			elseif block.is == "list" then
				local name = block.is_numbered and "ol" or "ul"
				put(indent .. "<" .. name .. (block.is_numbered and block.first_number ~= 1 and ' start="' .. block.first_number .. '"' or "") .. ">\n")
				for _, item in ipairs(block.items) do
					put(indent .. "<li>" .. (item.is_checked ~= nil and '<input type="checkbox" disabled=""' .. (item.is_checked and " checked=\"\"" or "") .. "/>" or "") .. "\n")
					inner(item.blocks, indent .. "\t")
					put(indent .. "</li>\n")
				end
				put(indent .. "</" .. name .. ">\n")
			elseif block.is == "quote" then
				put(indent .. "<blockquote>\n")
				inner(block.blocks, indent .. "\t")
				put(indent .. "</blockquote>\n")
			elseif block.is == "group" then
				local name = nil
				--: is(name, Optional(String))
				for tag, what in pairs(GROUPS) do if what == block.what and (not name or tag < name) then name = tag end end
				if name == "caption" then name = "figcaption" end
				put(indent .. "<" .. (name or "div") .. ">\n")
				inner(block.blocks, indent .. "\t")
				put(indent .. "</" .. (name or "div") .. ">\n")
			elseif block.is == "table" then
				put(indent .. "<table>\n")
				for _, row in ipairs(block.rows) do
					put(indent .. "<tr>\n")
					for _, cell in ipairs(row) do
						local name = cell.is_heading and "th" or "td"
						put(indent .. "<" .. name .. (cell.columns > 1 and ' colspan="' .. cell.columns .. '"' or "") .. (cell.rows > 1 and ' rowspan="' .. cell.rows .. '"' or "") .. ">\n")
						inner(cell.blocks, indent .. "\t")
						put(indent .. "</" .. name .. ">\n")
					end
					put(indent .. "</tr>\n")
				end
				put(indent .. "</table>\n")
			elseif block.is == "line" then put(indent .. "<hr/>\n")
			elseif block.is == "unknown" then lose("something", "it wasn't understood when it was read", block.what)
			else continue end
		end
	end
	--: is_function(inner, { List(Block), String }, {})
	inner(blocks, "")
	return table.concat(out)
end
--: is_function(M.written, { List(Block), Lose, Number }, { String })

-- The first number that no note has yet.
local function free_note(parts)
	--: is(parts, List(String))
	local most = 0
	for _, text in ipairs(parts) do for number in text:gmatch("note%-(%d+)") do most = math.max(most, tonumber(number) or 0) end end
	return most + 1
end

-- Edits for a suggestion. written: the new text
function M.suggested(place, new, suggestion, written)
	--: is(place, source.TextPlace); is(new, documents.NewText); is(suggestion, documents.Suggestion); is(written, String)
	local who = ' data-by="' .. tags.escaped(suggestion.by) .. '"' .. (suggestion.at_unix_seconds and ' datetime="' .. dates.write(suggestion.at_unix_seconds) .. '"' or "")
	local inserted, edits = "<ins" .. who .. ">" .. written .. "</ins>", {}
	--: is(edits, List(source.Edit))
	if new.from_byte == new.to_byte then
		local at, piece = source.where(place, new.from_byte)
		at = at or place.empty_at
		if not at or piece and piece.run ~= "text" then return nil, "suggestions can't be added there" end
		return { { part = place.part, from_source = at, to_source = at, text = inserted } }, nil
	end
	local pieces = source.covered(place, new.from_byte, new.to_byte)
	for i, piece in ipairs(pieces) do
		if piece.run ~= "text" then return nil, "suggestions can't be added there" end
		local is_first, is_last = i == 1, i == #pieces
		local previous, following = pieces[i - 1], pieces[i + 1]
		-- What follows without a tag in between is one deletion.
		if is_first or previous and previous.to_source ~= piece.from_source then edits[#edits + 1] = { part = piece.part, from_source = piece.from_source, to_source = piece.from_source, text = "<del" .. who .. ">" } end
		if is_last or following and following.from_source ~= piece.to_source then
			edits[#edits + 1] = { part = piece.part, from_source = piece.to_source, to_source = piece.to_source, text = "</del>" .. (is_last and new.text ~= "" and inserted or "") }
		end
	end
	return edits, nil
end
--: is_function(M.suggested, { source.TextPlace, documents.NewText, documents.Suggestion, String }, { Optional(List(source.Edit)), Optional(String) })

function M.language(read)
	--: is(read, Function({ List(String) }, { Optional(Reading), Optional(String) }))
	local notes = 1
	local function strict(blocks, first)
		--: is(blocks, List(Block)); is(first, Number)
		local lost = nil
		--: is(lost, Optional(String))
		local text = M.written(blocks, function(what, why) lost = lost or what .. ": " .. why end, first)
		if lost then return nil, lost end
		return text, nil
	end
	--: is_function(strict, { List(Block), Number }, { Optional(String), Optional(String) })
	return {
		read = function(parts)
			notes = free_note(parts)
			return read(parts)
		end,
		escape = function(text, place, piece)
			--: is(text, String)
			if piece.run == "formula" then return nil, "a formula is changed as a whole: take it away and add another" end
			if place.kind == "code" then return tags.escaped(text), nil end
			if piece.run == "attribute" then return tags.escaped(text), nil end
			return escape(text), nil
		end,
		fresh = function(text, place)
			--: is(text, String)
			if place.kind == "code" then return tags.escaped(text), nil end
			return escape(text), nil
		end,
		mark = function(parts, block, place, mark, reading)
			if mark.is == "note" then
				local at = reading.blocks_at[block]
				if not at then return nil, "no note can be put here" end
				local number = free_note(parts)
				local name = "note-" .. number
				local text, why = strict(mark.blocks, number + 1)
				if not text then return nil, why end
				local edits = source.around(parts, block, place, mark, reading, reference(name), "")
				if not edits then return nil, "a note is at a place, and not on a text" end
				edits[#edits + 1] = { part = at.part, from_source = at.to_source, to_source = at.to_source, text = "\n" .. at.before .. '<aside id="' .. name .. '" role="doc-footnote">\n' .. text .. "</aside>" }
				return edits, nil
			end
			local lost = nil
			--: is(lost, Optional(String))
			local under = block.text:sub(mark.from_byte + 1, mark.to_byte)
			local own = M.around(mark, under, function(what, why) lost = lost or what .. ": " .. why end)
			if not own or lost then return nil, lost or "HTML has nothing for this" end
			local instead = own.instead
			if not instead then return source.around(parts, block, place, mark, reading, own.opening, own.closing) end
			return source.instead(parts, block, place, mark, reading, own.opening .. instead .. own.closing)
		end,
		unmark = function(parts, block, place, mark, reading, has_text_kept)
			local at = reading.marks[mark]
			if at and has_text_kept and at.inner_from == at.inner_to and mark.from_byte < mark.to_byte then
				-- Its text is in an attribute, or was made of what is inside.
				return { { part = at.part, from_source = at.from_source, to_source = at.to_source, text = escape(block.text:sub(mark.from_byte + 1, mark.to_byte)) } }, nil
			end
			return source.unwrapped(parts, block, place, mark, reading, has_text_kept)
		end,
		blocks = function(blocks, at)
			local text, why = strict(blocks, notes)
			if not text then return nil, why end
			local before = at and at.before or ""
			-- Line breaks inside of <pre> belong to the text, so only what begins a line of ours is moved in.
			return "\n" .. before .. text:gsub("\n$", ""), nil
		end,
		suggest = function(_, _, place, new, suggestion) return M.suggested(place, new, suggestion, escape(new.text)) end,
		mend = function(_, edits) return edits end,
	}
end
--: is_function(M.language, { Function({ List(String) }, { Optional(Reading), Optional(String) }) }, { source.Language })

local function read(parts)
	--: is(parts, List(String))
	local reading, text = source.reading(), parts[1] or ""
	local why = M.collect(reading, 1, text, text:find("^%s*<%?xml") ~= nil)
	if why then return nil, why end
	return reading, nil
end
--: is_function(read, { List(String) }, { Optional(Reading), Optional(String) })

function M.reader(tools)
	--: is(tools, results.Tools)
	return { formats = { M.FORMAT }, read = function(original, told)
		--: is(original, documents.Original)
		--: is(told, results.Told(results.WithLosses(documents.Document)))
		local language, none = M.language(read), {}
		--: is(none, List(results.Loss))
		local reading, why = language.read({ original.content })
		if not reading then return results.later(tools, told, results.failed(why or "")) end
		return results.later(tools, told, results.with_losses(source.document(tools, M.FORMAT, language, { content = original.content, parts = { original.content }, reading = reading, pack = source.pack_text(tools), finish = function(document, its) document.leads_to = source.leads_to(its, source.place_here) end, is_text = true }), none))
	end }
end
--: is_function(M.reader, { results.Tools }, { documents.Reader })

function M.writer(tools)
	--: is(tools, results.Tools)
	return { formats = { M.FORMAT }, write = function(new, told)
		--: is(new, documents.New)
		--: is(told, results.Told(results.WithLosses(String)))
		local losses = {}
		--: is(losses, List(results.Loss))
		local text = M.written(new.blocks, function(what, why, content) losses[#losses + 1] = { what = what, content = content, why = why } end, 1)
		return results.later(tools, told, results.with_losses("<!DOCTYPE html>\n<html>\n<head>\n<meta charset=\"utf-8\">\n<title>" .. tags.escaped(new.title or "") .. "</title>\n</head>\n<body>\n" .. text .. "</body>\n</html>\n", losses))
	end }
end
--: is_function(M.writer, { results.Tools }, { documents.Writer })

return M
