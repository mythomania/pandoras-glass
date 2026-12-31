-- HTML, also as it is in ebooks.
--
--   html.reader(tools) -> a Reader whose Documents can be changed in place. html.writer(tools) -> a Writer
--   html.FORMAT
-- For epub:
--   html.collect(reading, part, text, is_xhtml): adds what is in a page to a Reading (documents.source_mapped_document). Gives why, if it can't be read
--   html.language(read) -> the Language, with this function for reading
--   html.written(blocks, lose, first_note) -> the blocks as HTML; lose(what, why, content): as in a Loss of results; first_note: the number of the first note
--   html.around(mark, under, lose), html.suggested(place, new_text, suggestion, written): as Markdown needs them, too
--
-- Notes and citations are written as pandoc and ebooks write them: role="doc-noteref" and epub:type, data-cites. <del> is a deletion that somebody can reject, and <s> is a text that is struck.
-- What scripts add isn't there. Spaces that HTML doesn't show aren't in the texts: a text with two spaces next to each other can't be written, and that is told.
local block_conversion = require("documents.block_conversion")
local content_kinds = require("documents.content_kinds")
local documents = require("documents.document")
local nesting = require("documents.nested_markup")
local results = require("results")
local source = require("documents.source_mapped_document")
local tags = require("documents.source_mapped_xml")
local dates = require("documents.timestamps")

local M = {}

--: local Block = documents.Block
--: local Mark = documents.Mark
--: local Element = tags.Element
--: local Reading = source.ParsedDocument
--: DataLossCallback = Function({ String, String, Optional(String) }, {})

M.FORMAT = { name = "HTML", file_extension = "html" } --: is(M.FORMAT, documents.Format)

local LOOKS = { em = "emphasized", i = "emphasized", strong = "strong", b = "strong", s = "struck", strike = "struck", u = "underlined", sup = "raised", sub = "lowered", mark = "highlighted" }
--: is(LOOKS, Map(String, documents.LookOf))
local TAGS = { emphasized = "em", strong = "strong", struck = "s", underlined = "u", raised = "sup", lowered = "sub", highlighted = "mark" }
--: is(TAGS, Map(String, String))
local function set(text)
	--: is(text, String)
	--: returns(Set(String))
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
	--: returns(Boolean)
	return BLOCKS[name] or THROUGH[name] or GROUPS[name] ~= nil or false
end

-- What an element is for ebooks and screen readers: "noteref" or "footnote", among others.
local function role_of(element)
	--: is(element, Element)
	--: returns(String)
	return " " .. (element.attributes.role or ""):gsub("doc%-", "") .. " " .. (element.attributes["epub:type"] or "") .. " "
end
local function has_role(element, name)
	--: is(element, Element); is(name, String)
	--: returns(Boolean)
	return role_of(element):find(" " .. name .. " ", 1, true) ~= nil
end

function M.collect(reading, part, text, is_xhtml)
	--: is(reading, Reading); is(part, Number); is(text, String); is(is_xhtml, Boolean)
	--: returns(Optional(String))
	local top, why = tags.read(text, true, is_xhtml)
	if not top then return why end
	local by_id, is_note, is_used = {}, {}, {}
	--: is(by_id, Map(String, Element)); is(is_note, Set(Element)); is(is_used, Set(Element))
	local refers = {}
	--: is(refers, Set(String))
	local body = top
	local function look(element)
		--: is(element, Element)
		--: returns()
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
	look(top)
	local ids = {} --: is(ids, Map(String, Number))
	for id, one in pairs(by_id) do ids[id] = one.start_byte end
	reading.ids[part] = ids

	-- The spaces before it belong to it, so that none are left when it's gone.
	local function place(from, to)
		--: is(from, Number); is(to, Number)
		--: returns(source.BlockPlace)
		local start = from
		while start > 0 and text:find("^%s", start) do start = start - 1 end
		return { part = part, source_start_byte = start, source_end_byte = to, line_prefix = text:sub(start + 1, from):match("\n([ \t]*)$") or "" }
	end

	--: Flow = { own = source.Builder, is_after_space = Boolean, is_code = Boolean }
	local function flow_of(is_code)
		--: is(is_code, Boolean)
		--: returns(Flow)
		return { own = source.texts(part, reading.marks), is_after_space = true, is_code = is_code }
	end
	local function say(flow, from, to, run)
		--: is(flow, Flow); is(from, Number); is(to, Number); is(run, String)
		--: returns()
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
		--: returns()
		local go = inline
		if go then for _, node in ipairs(element.nodes) do go(flow, node) end end
	end
	inline = function(flow, node)
		--: is(flow, Flow); is(node, tags.Node)
		--: returns()
		if node.discriminator == "text" then return say(flow, node.start_byte, node.end_byte, "text") end
		local name, own, attributes = node.name, flow.own, node.attributes
		if SKIPPED[name] then return end
		local from_byte = own.length()
		local function mark(one)
			--: is(one, Mark)
			--: returns()
			own.mark(one, node.start_byte, node.inner_from, node.inner_to, node.end_byte)
		end
		if name == "br" then
			-- Spaces around it aren't shown.
			own.add("\n", node.start_byte, node.end_byte, false, "text")
			flow.is_after_space = true
		elseif name == "img" then
			local from, to = text:sub(node.start_byte + 1, node.end_byte):match("%s[aA][lL][tT]%s*=%s*[\"']()[^\"']*()")
			if from and to then say(flow, node.start_byte + from - 1, node.start_byte + to - 1, "attribute") end
			own.mark({ discriminator = "picture", from_byte = from_byte, to_byte = own.length(), address = attributes.src or "", title = attributes.title }, node.start_byte, node.end_byte, node.end_byte, node.end_byte)
			flow.is_after_space = false
		elseif STRANGE[name] then own.mark({ discriminator = "unknown", from_byte = from_byte, to_byte = from_byte, description = name }, node.start_byte, node.end_byte, node.end_byte, node.end_byte)
		elseif name == "math" then
			own.add(tags.plain(text, node, true):gsub("%s+", " "), node.start_byte, node.end_byte, false, "formula")
			own.mark({ discriminator = "formula", from_byte = from_byte, to_byte = own.length(), notation = "MathML", source = text:sub(node.start_byte + 1, node.end_byte), is_display = attributes.display == "block" }, node.start_byte, node.end_byte, node.end_byte, node.end_byte)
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
				local at = place(target.start_byte, target.end_byte)
				local one = { discriminator = "note", from_byte = from_byte, to_byte = from_byte, blocks = noted }
				--: is(one, Mark)
				own.mark(one, node.start_byte, node.end_byte, node.end_byte, node.end_byte)
				reading.goes_with[one] = { { part = part, source_start_byte = at.source_start_byte, inner_from = at.source_start_byte, inner_to = at.source_end_byte, source_end_byte = at.source_end_byte } }
			end
		elseif has_role(node, "backlink") then return
		else
			local class = " " .. (attributes.class or "") .. " "
			if name == "span" and class:find(" math ", 1, true) then
				local said = tags.plain(text, node, true):gsub("^%s*\\[%(%[]", ""):gsub("\\[%)%]]%s*$", "")
				own.add(said, node.start_byte, node.end_byte, false, "formula")
				flow.is_after_space = false
				return own.mark({ discriminator = "formula", from_byte = from_byte, to_byte = own.length(), notation = "TeX", source = said, is_display = class:find(" display ", 1, true) ~= nil }, node.start_byte, node.end_byte, node.end_byte, node.end_byte)
			end
			each(flow, node)
			local to_byte = own.length()
			local look = LOOKS[name]
			if look then mark({ discriminator = "look", from_byte = from_byte, to_byte = to_byte, text_style = look })
			elseif CODES[name] then mark({ discriminator = "code", from_byte = from_byte, to_byte = to_byte })
			elseif name == "a" and attributes.href then mark({ discriminator = "link", from_byte = from_byte, to_byte = to_byte, address = attributes.href, title = attributes.title })
			elseif name == "ins" then mark({ discriminator = "insertion", from_byte = from_byte, to_byte = to_byte, by = attributes["data-by"], at_unix_seconds = dates.read(attributes.datetime or "") })
			elseif name == "del" then mark({ discriminator = "deletion", from_byte = from_byte, to_byte = to_byte, by = attributes["data-by"], at_unix_seconds = dates.read(attributes.datetime or "") })
			elseif name == "span" and attributes["data-cites"] then
				local cited = {}
				--: is(cited, List(documents.Cited))
				for key in (attributes["data-cites"] or ""):gmatch("%S+") do cited[#cited + 1] = { key = key, prefix = "", suffix = "" } end
				mark({ discriminator = "citation", from_byte = from_byte, to_byte = to_byte, cited = cited })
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
		--: returns(documents.TextBlock)
		return { discriminator = "paragraph", text = said, marks = marks }
	end
	local function put(out, block, at)
		--: is(out, List(Block)); is(block, Block); is(at, source.BlockPlace)
		--: returns()
		out[#out + 1] = block
		reading.blocks_at[block] = at
	end

	local function rows_of(element, rows)
		--: is(element, Element); is(rows, List(List(documents.Cell)))
		--: returns()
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

	-- Whether a block is in it, however deep, so that it can't be a part of a text.
	local function holds_blocks(element)
		--: is(element, Element)
		--: returns(Boolean)
		for _, one in ipairs(tags.children(element, nil)) do if is_block(one.name) or holds_blocks(one) then return true end end
		return false
	end

	local function one_block(element, out)
		--: is(element, Element); is(out, List(Block))
		--: returns()
		local name, at, go = element.name, place(element.start_byte, element.end_byte), blocks_in
		if not go or is_note[element] and refers[element.attributes.id or ""] then return end
		if has_role(element, "endnotes") or has_role(element, "footnotes") then
			local is_all = true
			for id in pairs(refers) do is_all = is_all and by_id[id] ~= nil end
			local notes = {}
			--: is(notes, List(Element))
			local function gather(own)
				--: is(own, Element)
				--: returns()
				for _, one in ipairs(tags.children(own, nil)) do if is_note[one] then notes[#notes + 1] = one else gather(one) end end
			end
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
				local is_text = begin ~= nil and begin.discriminator == "text"
				if begin and is_text and text:find("^\r?\n", begin.start_byte + 1) then begin.start_byte = (text:find("\n", begin.start_byte + 1, true) or 1) end
			end
			each(flow, inside)
			local block = finish(flow, function(said, marks)
				if name == "pre" then return { discriminator = "code", text = said, marks = marks, language = language } end
				if level then return { discriminator = "heading", text = said, marks = marks, level = tonumber(level) or 1, name = element.attributes.id } end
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
						--: returns()
						for i, node in ipairs(own.nodes) do
							if node.discriminator == "element" then
								if node.name == "input" and node.attributes.type == "checkbox" then
									is_checked = node.attributes.checked ~= nil
									table.remove(own.nodes, i)
								elseif deep < 2 then box(node, deep + 1) end
								return
							elseif text:find("^%s*%S", node.start_byte + 1) and (text:find("%S", node.start_byte + 1) or 0) <= node.end_byte then return end
						end
					end
					box(one, 0)
					go(one, inner)
					items[#items + 1] = { blocks = inner, is_checked = is_checked }
				end
			end
			if #items > 0 then put(out, { discriminator = "list", items = items, is_numbered = name == "ol", first_number = tonumber(element.attributes.start or "") or 1 }, at) end
		elseif name == "blockquote" then
			local inner = {}
			--: is(inner, List(Block))
			go(element, inner)
			put(out, { discriminator = "quote", blocks = inner }, at)
		elseif name == "table" then
			local rows, caption = {}, tags.child(element, "caption")
			--: is(rows, List(List(documents.Cell)))
			if caption then one_block(caption, out) end
			rows_of(element, rows)
			put(out, { discriminator = "table", rows = rows }, at)
		elseif name == "hr" then put(out, { discriminator = "line" }, at)
		elseif GROUPS[name] then
			local inner = {}
			--: is(inner, List(Block))
			go(element, inner)
			put(out, { discriminator = "group", group_role = GROUPS[name] or name, blocks = inner }, at)
		else go(element, out) end
	end

	blocks_in = function(element, out)
		--: is(element, Element); is(out, List(Block))
		--: returns()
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
			if node.discriminator == "element" and (is_block(node.name) or not SKIPPED[node.name] and holds_blocks(node)) then
				flush()
				one_block(node, out)
			else
				local own = flow or flow_of(false)
				if not flow then flow, first = own, node.start_byte end
				local before = own.own.length()
				local go = inline
				if go then go(own, node) end
				local is_element = node.discriminator == "element"
				if own.own.length() > before or is_element then last = node.end_byte end
			end
		end
		flush()
	end
	if not reading.begin_at then reading.begin_at = { part = part, source_start_byte = body.inner_from, source_end_byte = body.inner_from, line_prefix = "" } end
	local go = blocks_in
	if go then go(body, reading.blocks) end
	return nil
end

local function escape(text)
	--: is(text, String)
	--: returns(String)
	return (tags.escaped(text):gsub("\n", "<br/>\n"))
end

local function person(mark)
	--: is(mark, Mark)
	--: returns(String)
	local by, at = nil, nil
	--: is(by, Optional(String)); is(at, Optional(Number))
	if mark.discriminator == "insertion" then by, at = mark.by, mark.at_unix_seconds elseif mark.discriminator == "deletion" then by, at = mark.by, mark.at_unix_seconds else return "" end
	return (by and ' data-by="' .. tags.escaped(by) .. '"' or "") .. (at and ' datetime="' .. dates.write(at) .. '"' or "")
end

local function titled(title)
	--: is(title, Optional(String))
	--: returns(String)
	return title and ' title="' .. tags.escaped(title) .. '"' or ""
end

-- What a mark is written as depends on more than the mark. write_note: for a note, as only who writes all blocks knows its number and where its text goes.
--: function MarkSerializationContext(B) return { covered_text = String, write_note = Function({ documents.NoteOf(B) }, { Optional(nesting.Written) }) } end

local function write_tags(name, attributes)
	--: is(name, String); is(attributes, Optional(String))
	--: returns(nesting.Written)
	return { opening = "<" .. name .. (attributes or "") .. ">", closing = "</" .. name .. ">", instead = nil }
end

-- One function for each kind of mark: what stands around its text, or instead of it. nil: HTML has nothing for that. They are new each time, so one of them can be replaced.
function M.create_mark_serializers(on_data_loss)
	--: is(on_data_loss, DataLossCallback)
	--: returns(block_conversion.MarkConverters(results.Content(String), B, MarkSerializationContext(B), Optional(nesting.Written)))
	return {
		convert_look = function(mark) return write_tags(TAGS[mark.text_style] or "span") end,
		convert_inline_code = function() return write_tags("code") end,
		convert_link = function(mark) return write_tags("a", ' href="' .. tags.escaped(mark.address) .. '"' .. titled(mark.title)) end,
		convert_picture = function(mark, context) return { opening = '<img src="' .. tags.escaped(mark.address) .. '" alt="', closing = '"' .. titled(mark.title) .. "/>", instead = tags.escaped(context.covered_text) } end,
		convert_formula = function(mark, context)
			if mark.notation == "MathML" then return { opening = "", closing = "", instead = mark.source } end
			if mark.notation == "Office" then
				on_data_loss("a formula", "HTML has no such formulas", context.covered_text)
				return nil
			end
			return { opening = '<span class="math ' .. (mark.is_display and "display" or "inline") .. '">', closing = "</span>", instead = tags.escaped((mark.is_display and "\\[" or "\\(") .. mark.source .. (mark.is_display and "\\]" or "\\)")) }
		end,
		convert_note = function(mark, context) return context.write_note(mark) end,
		convert_citation = function(mark, context)
			local keys = {}
			--: is(keys, List(String))
			for _, one in ipairs(mark.cited) do
				keys[#keys + 1] = one.key
				if one.prefix .. one.suffix ~= "" and not context.covered_text:find(one.suffix, 1, true) then on_data_loss("what is said with a citation", "HTML only has what is cited", one.key) end
			end
			return write_tags("span", ' class="citation" data-cites="' .. tags.escaped(table.concat(keys, " ")) .. '"')
		end,
		convert_insertion = function(mark) return write_tags("ins", person(mark)) end,
		convert_deletion = function(mark) return write_tags("del", person(mark)) end,
		convert_comment = function(mark, context)
			on_data_loss("a comment", "HTML has no comments for readers", mark.text)
			return nil
		end,
		convert_tag = function(mark, context)
			on_data_loss("that something is a tag", "HTML has none", mark.name)
			return nil
		end,
		convert_embedded = function(mark, context)
			on_data_loss("embedded content", "it can't be found without the original location", mark.address)
			return nil
		end,
		convert_substituted = function() return nil end,
		convert_unknown_mark = function(mark, context)
			on_data_loss("something", "it wasn't understood when it was read", mark.description)
			return nil
		end,
	}
end

-- What stands around a text for a mark, but not for notes. nil: HTML has nothing for that.
function M.serialize_mark(mark, under, lose)
	--: is(mark, Mark); is(under, String); is(lose, DataLossCallback)
	--: returns(Optional(nesting.Written))
	return block_conversion.convert_mark(mark, M.create_mark_serializers(lose), { covered_text = under, write_note = function() return nil end })
end

local function reference(name)
	--: is(name, String)
	--: returns(String)
	return '<a href="#' .. name .. '" role="doc-noteref"><sup>' .. (name:match("%d+$") or "*") .. "</sup></a>"
end

-- serialize_blocks: what is inside of a block, indented by this. serialize_text: a text with its marks; the function escapes a part without marks.
--: function BlockSerializationContext(B, K) return { indentation = String, serialize_blocks = Function({ List(B), String }, { String }), serialize_text = Function({ String, List(K), Function({ String }, { String }) }, { String }) } end

local function write_around_blocks(name, attributes, blocks, context)
	--: is(name, String); is(attributes, String); is(blocks, List(B)); is(context, BlockSerializationContext(B, K))
	--: returns(String)
	return context.indentation .. "<" .. name .. attributes .. ">\n" .. context.serialize_blocks(blocks, context.indentation .. "\t") .. context.indentation .. "</" .. name .. ">\n"
end

-- One function for each kind of block. They are new each time, so one of them can be replaced.
function M.create_block_serializers(on_data_loss)
	--: is(on_data_loss, DataLossCallback)
	--: returns(block_conversion.BlockConverters(B, K, BlockSerializationContext(B, K), String))
	return {
		convert_paragraph = function(block, context) return context.indentation .. "<p>" .. context.serialize_text(block.text, block.marks, escape) .. "</p>\n" end,
		convert_heading = function(block, context)
			local text, level = context.serialize_text(block.text, block.marks, escape), math.min(block.level, 6)
			if block.level > 6 then on_data_loss(("level %d of a heading"):format(block.level), "HTML has six", block.text) end
			return context.indentation .. "<h" .. level .. (block.name and ' id="' .. tags.escaped(block.name) .. '"' or "") .. ">" .. text .. "</h" .. level .. ">\n"
		end,
		convert_code_block = function(block, context)
			return context.indentation .. "<pre><code" .. (block.language and ' class="language-' .. tags.escaped(block.language) .. '"' or "") .. ">" .. context.serialize_text(block.text, block.marks, tags.escaped) .. (block.text:sub(-1) == "\n" and "\n" or "") .. "</code></pre>\n"
		end,
		convert_list = function(block, context)
			local indentation, name = context.indentation, block.is_numbered and "ol" or "ul"
			local parts = { indentation .. "<" .. name .. (block.is_numbered and block.first_number ~= 1 and ' start="' .. block.first_number .. '"' or "") .. ">\n" }
			--: is(parts, List(String))
			for _, item in ipairs(block.items) do
				local checkbox = item.is_checked ~= nil and '<input type="checkbox" disabled=""' .. (item.is_checked and " checked=\"\"" or "") .. "/>" or ""
				parts[#parts + 1] = indentation .. "<li>" .. checkbox .. "\n" .. context.serialize_blocks(item.blocks, indentation .. "\t") .. indentation .. "</li>\n"
			end
			return table.concat(parts) .. indentation .. "</" .. name .. ">\n"
		end,
		convert_quote = function(block, context) return write_around_blocks("blockquote", "", block.blocks, context) end,
		convert_group = function(block, context)
			local name = nil
			--: is(name, Optional(String))
			for tag, role in pairs(GROUPS) do if role == block.group_role and (not name or tag < name) then name = tag end end
			if name == "caption" then name = "figcaption" end
			return write_around_blocks(name or "div", "", block.blocks, context)
		end,
		convert_table = function(block, context)
			local parts = { context.indentation .. "<table>\n" }
			--: is(parts, List(String))
			for _, row in ipairs(block.rows) do
				parts[#parts + 1] = context.indentation .. "<tr>\n"
				for _, cell in ipairs(row) do
					parts[#parts + 1] = write_around_blocks(cell.is_heading and "th" or "td", (cell.columns > 1 and ' colspan="' .. cell.columns .. '"' or "") .. (cell.rows > 1 and ' rowspan="' .. cell.rows .. '"' or ""), cell.blocks, context)
				end
				parts[#parts + 1] = context.indentation .. "</tr>\n"
			end
			return table.concat(parts) .. context.indentation .. "</table>\n"
		end,
		convert_line = function(_, context) return context.indentation .. "<hr/>\n" end,
		convert_unknown_block = function(block, context)
			on_data_loss("something", "it wasn't understood when it was read", block.description)
			return ""
		end,
	}
end

-- What a note becomes in a text, and where its own text is.
--: function NoteSerializers(B) return { write_note_reference = Function({ Number }, { nesting.Written }), write_note_text = Function({ Number, documents.NoteOf(B), String, Function({ List(B), String }, { String }) }, { String }) } end

function M.create_note_serializers()
	--: returns(NoteSerializers(B))
	return {
		write_note_reference = function(number) return { opening = reference("note-" .. number), closing = "", instead = nil } end,
		write_note_text = function(number, note, indentation, serialize_blocks)
			return indentation .. '<aside id="note-' .. number .. '" role="doc-footnote">\n' .. serialize_blocks(note.blocks, indentation .. "\t") .. indentation .. "</aside>\n"
		end,
	}
end

-- All that depends on which kinds there are.
--: function Serialization(B, K) return { get_serialized_span = Function({ K }, { documents.Span }), serialize_block = Function({ B, BlockSerializationContext(B, K) }, { String }), serialize_text_mark = Function({ K, MarkSerializationContext(B) }, { Optional(nesting.Written) }), note_serializers = NoteSerializers(B) } end

--: function UnwrittenNote(B) return { note_number = Number, unwritten_note = documents.NoteOf(B) } end

-- As ebooks have them, the notes of a text come right after the block that it is in.
function M.serialize_with(blocks, serialization, first_note)
	--: is(blocks, List(B)); is(serialization, Serialization(B, K)); is(first_note, Number)
	--: returns(String)
	local note_count, unwritten_notes = first_note - 1, {}
	--: is(unwritten_notes, List(UnwrittenNote(B)))
	local function write_note(note)
		--: is(note, documents.NoteOf(B))
		--: returns(Optional(nesting.Written))
		note_count = note_count + 1
		local unwritten = { note_number = note_count, unwritten_note = note }
		--: is(unwritten, UnwrittenNote(B))
		unwritten_notes[#unwritten_notes + 1] = unwritten
		return serialization.note_serializers.write_note_reference(note_count)
	end
	local function serialize_text(text, marks, escape_text)
		--: is(text, String); is(marks, List(K)); is(escape_text, Function({ String }, { String }))
		--: returns(String)
		return nesting.nest_any_marks(text, marks, serialization.get_serialized_span, escape_text, function(mark, under)
			return serialization.serialize_text_mark(mark, { covered_text = under, write_note = write_note })
		end)
	end
	local function serialize_blocks(inner_blocks, indentation)
		--: is(inner_blocks, List(B)); is(indentation, String)
		--: returns(String)
		-- Those of a text that the block around these has itself come after that block.
		local outer_notes, parts = unwritten_notes, {}
		--: is(parts, List(String))
		local context = { indentation = indentation, serialize_blocks = serialize_blocks, serialize_text = serialize_text }
		--: is(context, BlockSerializationContext(B, K))
		for _, block in ipairs(inner_blocks) do
			unwritten_notes = {}
			parts[#parts + 1] = serialization.serialize_block(block, context)
			for _, one in ipairs(unwritten_notes) do parts[#parts + 1] = serialization.note_serializers.write_note_text(one.note_number, one.unwritten_note, indentation, serialize_blocks) end
		end
		unwritten_notes = outer_notes
		return table.concat(parts)
	end
	return serialize_blocks(blocks, "")
end

function M.serialize(blocks, lose, first_note)
	--: is(blocks, List(Block)); is(lose, DataLossCallback); is(first_note, Number)
	--: returns(String)
	local block_serializers, mark_serializers = M.create_block_serializers(lose), M.create_mark_serializers(lose)
	return M.serialize_with(blocks, {
		get_serialized_span = content_kinds.get_built_in_mark_span,
		serialize_block = function(block, context) return block_conversion.convert_block(block, block_serializers, context) end,
		serialize_text_mark = function(mark, context) return block_conversion.convert_mark(mark, mark_serializers, context) end,
		note_serializers = M.create_note_serializers(),
	}, first_note)
end

-- The first number that no note has yet.
local function free_note(parts)
	--: is(parts, List(String))
	--: returns(Number)
	local most = 0
	for _, text in ipairs(parts) do for number in text:gmatch("note%-(%d+)") do most = math.max(most, tonumber(number) or 0) end end
	return most + 1
end

-- Edits for a suggestion. written: the new text
function M.suggested(place, new, suggestion, written)
	--: is(place, source.TextPlace); is(new, documents.NewText); is(suggestion, documents.Suggestion); is(written, String)
	--: returns(Optional(List(source.Edit)), Optional(String))
	local who = ' data-by="' .. tags.escaped(suggestion.by) .. '"' .. (suggestion.at_unix_seconds and ' datetime="' .. dates.write(suggestion.at_unix_seconds) .. '"' or "")
	local inserted, edits = "<ins" .. who .. ">" .. written .. "</ins>", {}
	--: is(edits, List(source.Edit))
	if new.from_byte == new.to_byte then
		local at, piece = source.find_source_position(place, new.from_byte)
		at = at or place.empty_at
		if not at or piece and piece.run ~= "text" then return nil, "suggestions can't be added there" end
		return { { part_index = place.part, source_start_byte = at, source_end_byte = at, text = inserted } }, nil
	end
	local pieces = source.covered(place, new.from_byte, new.to_byte)
	for i, piece in ipairs(pieces) do
		if piece.run ~= "text" then return nil, "suggestions can't be added there" end
		local is_first, is_last = i == 1, i == #pieces
		local previous, following = pieces[i - 1], pieces[i + 1]
		-- What follows without a tag in between is one deletion.
		if is_first or previous and previous.source_end_byte ~= piece.source_start_byte then edits[#edits + 1] = { part_index = piece.part, source_start_byte = piece.source_start_byte, source_end_byte = piece.source_start_byte, text = "<del" .. who .. ">" } end
		if is_last or following and following.source_start_byte ~= piece.source_end_byte then
			edits[#edits + 1] = { part_index = piece.part, source_start_byte = piece.source_end_byte, source_end_byte = piece.source_end_byte, text = "</del>" .. (is_last and new.text ~= "" and inserted or "") }
		end
	end
	return edits, nil
end

function M.language(read)
	--: is(read, Function({ List(String) }, { Optional(Reading), Optional(String) }))
	--: returns(source.Language)
	local notes = 1
	local function strict(blocks, first)
		--: is(blocks, List(Block)); is(first, Number)
		--: returns(Optional(String), Optional(String))
		local lost = nil
		--: is(lost, Optional(String))
		local text = M.serialize(blocks, function(what, why) lost = lost or what .. ": " .. why end, first)
		if lost then return nil, lost end
		return text, nil
	end
	return {
		read = function(parts)
			notes = free_note(parts)
			return read(parts)
		end,
		escape = function(text, place, piece)
			--: is(text, String)
			if piece.run == "formula" then return nil, "a formula is changed as a whole: take it away and add another" end
			if place.syntax_context == "code" then return tags.escaped(text), nil end
			if piece.run == "attribute" then return tags.escaped(text), nil end
			return escape(text), nil
		end,
		fresh = function(text, place)
			--: is(text, String)
			if place.syntax_context == "code" then return tags.escaped(text), nil end
			return escape(text), nil
		end,
		mark = function(parts, block, place, mark, reading)
			if mark.discriminator == "note" then
				local at = reading.blocks_at[block]
				if not at then return nil, "no note can be put here" end
				local number = free_note(parts)
				local name = "note-" .. number
				local text, why = strict(mark.blocks, number + 1)
				if not text then return nil, why end
				local edits = source.create_wrapping_edits(parts, block, place, mark, reading, reference(name), "")
				if not edits then return nil, "a note is at a place, and not on a text" end
				edits[#edits + 1] = { part_index = at.part, source_start_byte = at.source_end_byte, source_end_byte = at.source_end_byte, text = "\n" .. at.line_prefix .. '<aside id="' .. name .. '" role="doc-footnote">\n' .. text .. "</aside>" }
				return edits, nil
			end
			local lost = nil
			--: is(lost, Optional(String))
			local under = block.text:sub(mark.from_byte + 1, mark.to_byte)
			local own = M.serialize_mark(mark, under, function(what, why) lost = lost or what .. ": " .. why end)
			if not own or lost then return nil, lost or "HTML has nothing for this" end
			local instead = own.instead
			if not instead then return source.create_wrapping_edits(parts, block, place, mark, reading, own.opening, own.closing) end
			return source.instead(parts, block, place, mark, reading, own.opening .. instead .. own.closing)
		end,
		unmark = function(parts, block, place, mark, reading, has_text_kept)
			local at = reading.marks[mark]
			if at and has_text_kept and at.inner_from == at.inner_to and mark.from_byte < mark.to_byte then
				-- Its text is in an attribute, or was made of what is inside.
				return { { part_index = at.part, source_start_byte = at.source_start_byte, source_end_byte = at.source_end_byte, text = escape(block.text:sub(mark.from_byte + 1, mark.to_byte)) } }, nil
			end
			return source.unwrapped(parts, block, place, mark, reading, has_text_kept)
		end,
		blocks = function(blocks, at)
			local text, why = strict(blocks, notes)
			if not text then return nil, why end
			local before = at and at.line_prefix or ""
			-- Line breaks inside of <pre> belong to the text, so only what begins a line of ours is moved in.
			return "\n" .. before .. text:gsub("\n$", ""), nil
		end,
		suggest = function(_, _, place, new, suggestion) return M.suggested(place, new, suggestion, escape(new.text)) end,
		mend = function(_, edits) return edits end,
	}
end

local function read(parts)
	--: is(parts, List(String))
	--: returns(Optional(Reading), Optional(String))
	local reading, text = source.create_parsed_document(), parts[1] or ""
	local why = M.collect(reading, 1, text, text:find("^%s*<%?xml") ~= nil)
	if why then return nil, why end
	return reading, nil
end

function M.reader(tools)
	--: is(tools, results.EventLoop)
	--: returns(documents.DocumentReader)
	return { formats = { M.FORMAT }, read = function(original, told)
		--: is(original, documents.Original)
		--: is(told, results.ResultCallback(results.WithDataLosses(documents.Document)))
		local language, none = M.language(read), {}
		--: is(none, List(results.DataLoss))
		local reading, why = language.read({ original.content })
		if not reading then return results.deliver_later(tools, told, results.failed(why or "")) end
		return results.deliver_later(tools, told, results.success_with_data_losses(source.document(tools, M.FORMAT, language, { content = original.content, part_texts = { original.content }, parsed_document = reading, pack = source.pack_text(tools), finish = function(document, its) document.link_targets = source.find_link_targets(its, source.place_here) end, is_text = true }), none))
	end }
end

function M.writer(tools)
	--: is(tools, results.EventLoop)
	--: returns(documents.Writer)
	return { formats = { M.FORMAT }, write = function(new, told)
		--: is(new, documents.New)
		--: is(told, results.ResultCallback(results.WithDataLosses(String)))
		local losses = {}
		--: is(losses, List(results.DataLoss))
		local text = M.serialize(new.blocks, function(what, why, content) losses[#losses + 1] = { lost_item_description = what, identifying_content = content, reason = why } end, 1)
		return results.deliver_later(tools, told, results.success_with_data_losses("<!DOCTYPE html>\n<html>\n<head>\n<meta charset=\"utf-8\">\n<title>" .. tags.escaped(new.title or "") .. "</title>\n</head>\n<body>\n" .. text .. "</body>\n</html>\n", losses))
	end }
end

return M
